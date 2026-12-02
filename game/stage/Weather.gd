extends Node2D
## Custom-drawn weather particles in world space around the camera view.
## kinds: none, rain, snow, petals, leaves, reeds, fireflies, embers, dust,
## light_rays ("mist" is handled by the stage fog strips).
##
## The stage updates `view` (visible world rect) and `ground_y` every frame.

const COUNTS := {
	"rain": 340, "snow": 230, "petals": 70, "leaves": 46, "reeds": 90,
	"fireflies": 46, "embers": 90, "dust": 110, "light_rays": 40,
}
const RAYS_SHADER := preload("res://game/stage/shaders/rays.gdshader")

var kind := "none"
var intensity := 1.0
var view := Rect2(0, 0, 1280, 720)
var ground_y := 580.0
var wind := 0.0

var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _z := PackedFloat32Array()
var _rot := PackedFloat32Array()
var _ph := PackedFloat32Array()
var _life := PackedFloat32Array()
var _splash_pos := PackedVector2Array()
var _splash_t := PackedFloat32Array()
var _t := 0.0
var _add_mat: CanvasItemMaterial
var _rays: ColorRect
var _rays_mat: ShaderMaterial
var _target_count := 0
var _fill := false
var _prev_view_x := INF


func _ready() -> void:
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_rays = ColorRect.new()
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays_mat = ShaderMaterial.new()
	_rays_mat.shader = RAYS_SHADER
	_rays.material = _rays_mat
	_rays.visible = false
	_rays.z_index = -1
	_rays.z_as_relative = true
	add_child(_rays)


func set_weather(k: String, amount: float = 1.0) -> void:
	if k == "mist":
		k = "none"
	if k != kind:
		_pos.clear()
		_vel.clear()
		_z.clear()
		_rot.clear()
		_ph.clear()
		_life.clear()
		_splash_pos.clear()
		_splash_t.clear()
	if k != kind:
		_fill = true
	kind = k
	intensity = clampf(amount, 0.0, 3.0)
	_target_count = int(float(COUNTS.get(kind, 0)) * intensity)
	material = _add_mat if kind in ["fireflies", "embers", "dust", "light_rays"] else null
	_rays.visible = kind == "light_rays" or (kind == "dust" and intensity > 0.0)
	_rays_mat.set_shader_parameter("intensity", (0.9 if kind == "light_rays" else 0.35) * minf(intensity, 1.5))
	wind = {"rain": -120.0, "snow": -18.0, "petals": -30.0, "leaves": -45.0, "reeds": 62.0}.get(kind, 0.0)
	queue_redraw()


func _spawn(initial: bool) -> void:
	var m := 80.0
	var r := view.grow(m)
	var p := Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y))
	var z := randf()
	var v := Vector2.ZERO
	match kind:
		"rain":
			if not initial:
				p.y = r.position.y - randf() * 120.0
			v = Vector2(wind * (0.6 + 0.4 * z), 900.0 + 600.0 * z)
		"snow":
			if not initial:
				p.y = r.position.y - randf() * 40.0
			v = Vector2(wind, 26.0 + 48.0 * z)
		"petals", "leaves":
			if not initial:
				p.y = r.position.y - randf() * 60.0
				p.x = randf_range(r.position.x, r.end.x + 200.0)
			v = Vector2(wind * (0.6 + 0.6 * z), 30.0 + 40.0 * z if kind == "petals" else 45.0 + 50.0 * z)
		"reeds":
			# Reed fluff enters at the LEFT edge and sweeps to the right.
			if not initial:
				p.x = r.position.x - randf() * 60.0
			p.y = randf_range(ground_y - 380.0, ground_y + 30.0)
			v = Vector2(wind * (0.75 + 0.9 * z), randf_range(-6.0, 6.0))
		"fireflies":
			p.y = randf_range(ground_y - 300.0, ground_y + 20.0)
			v = Vector2(randf_range(-14.0, 14.0), randf_range(-8.0, 8.0))
		"embers":
			if not initial:
				p.y = minf(r.end.y, ground_y + 40.0) + randf() * 30.0
			v = Vector2(randf_range(-10.0, 18.0), -30.0 - 60.0 * z)
		"dust", "light_rays":
			v = Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 3.0))
	_pos.append(p)
	_vel.append(v)
	_z.append(z)
	_rot.append(randf() * TAU)
	_ph.append(randf() * TAU)
	_life.append(randf_range(2.0, 7.0))


func _process(delta: float) -> void:
	if preload("res://game/combat/CombatState.gd").is_hit_stopped_for(self):
		return
	_t += delta
	if _rays.visible:
		_rays.position = view.position
		_rays.size = view.size
	if kind == "none" or _target_count <= 0:
		if _pos.size() > 0:
			_pos.clear()
			_vel.clear()
			_z.clear()
			_rot.clear()
			_ph.clear()
			_life.clear()
			queue_redraw()
		return
	while _pos.size() < _target_count:
		_spawn(_fill or _t < 0.2)
	_fill = false
	while _pos.size() > _target_count:
		_remove(_pos.size() - 1)
	var r := view.grow(100.0)
	var n := _pos.size()
	# How far the camera travelled this frame: reed fluff is carried along with
	# the view (mostly), so it always reads left-to-right on screen, even while
	# the camera pans right faster than the fluff drifts.
	var view_dx := 0.0
	if _prev_view_x != INF and absf(view.position.x - _prev_view_x) < 200.0:
		view_dx = view.position.x - _prev_view_x
	_prev_view_x = view.position.x
	for i in range(n - 1, -1, -1):
		var p := _pos[i]
		var v := _vel[i]
		var z := _z[i]
		match kind:
			"rain":
				p += v * delta
				var floor_y := ground_y + (z - 0.5) * 70.0
				if p.y >= floor_y:
					if z > 0.35 and randf() < 0.55 and _splash_pos.size() < 120:
						_splash_pos.append(Vector2(p.x, floor_y))
						_splash_t.append(0.0)
					_remove(i)
					continue
			"snow":
				p.x += (v.x + sin(_t * 0.9 + _ph[i]) * 22.0) * delta
				p.y += v.y * delta
				if p.y > ground_y + 60.0 + z * 40.0:
					_remove(i)
					continue
			"petals", "leaves":
				var sway := sin(_t * 1.7 + _ph[i]) * (40.0 if kind == "petals" else 55.0)
				p.x += (v.x + sway) * delta
				p.y += (v.y + cos(_t * 2.3 + _ph[i]) * 14.0) * delta
				_rot[i] += delta * (2.4 if kind == "leaves" else 1.6) * (0.5 + z)
				if p.y > ground_y + 50.0 + z * 30.0:
					_remove(i)
					continue
			"reeds":
				p.x += (v.x + sin(_t * 1.3 + _ph[i]) * 10.0) * delta + view_dx * (1.0 - 0.22 * z)
				p.y += (v.y + sin(_t * 2.1 + _ph[i]) * 12.0) * delta
			"fireflies":
				v = v.rotated(sin(_t * 0.7 + _ph[i]) * delta * 1.5)
				_vel[i] = v
				p += v * delta
				p.y = clampf(p.y, ground_y - 320.0, ground_y + 30.0)
			"embers":
				p.x += (v.x + sin(_t * 2.6 + _ph[i]) * 16.0) * delta
				p.y += v.y * delta
				_life[i] -= delta
				if _life[i] <= 0.0 or p.y < r.position.y:
					_remove(i)
					continue
			"dust", "light_rays":
				p += (v + Vector2(sin(_t * 0.4 + _ph[i]) * 5.0, cos(_t * 0.31 + _ph[i]) * 4.0)) * delta
		# Wrap horizontally (and vertically for drifting kinds) around the view.
		if p.x < r.position.x:
			p.x += r.size.x
		elif p.x > r.end.x:
			if kind == "reeds":
				# gone off the right edge: a fresh filament drifts in from the left
				p.x = r.position.x + randf() * 40.0
				p.y = randf_range(ground_y - 380.0, ground_y + 30.0)
			else:
				p.x -= r.size.x
		if kind in ["dust", "light_rays", "fireflies", "reeds"]:
			if p.y < r.position.y:
				p.y += r.size.y
			elif p.y > r.end.y:
				p.y -= r.size.y
		_pos[i] = p
	for i in range(_splash_t.size() - 1, -1, -1):
		_splash_t[i] += delta
		if _splash_t[i] > 0.28:
			_splash_t.remove_at(i)
			_splash_pos.remove_at(i)
	queue_redraw()


func _remove(i: int) -> void:
	_pos.remove_at(i)
	_vel.remove_at(i)
	_z.remove_at(i)
	_rot.remove_at(i)
	_ph.remove_at(i)
	_life.remove_at(i)


func _draw() -> void:
	var n := _pos.size()
	match kind:
		"rain":
			var near := PackedVector2Array()
			var mid := PackedVector2Array()
			var far := PackedVector2Array()
			for i in n:
				var z := _z[i]
				var v := _vel[i].normalized()
				var seg_len := 12.0 + 22.0 * z
				var a := _pos[i]
				var b := a - v * seg_len
				if z > 0.66:
					near.append(a)
					near.append(b)
				elif z > 0.33:
					mid.append(a)
					mid.append(b)
				else:
					far.append(a)
					far.append(b)
			if far.size() > 0:
				draw_multiline(far, Color(0.78, 0.84, 0.92, 0.16), 1.0)
			if mid.size() > 0:
				draw_multiline(mid, Color(0.82, 0.88, 0.95, 0.26), 1.2)
			if near.size() > 0:
				draw_multiline(near, Color(0.88, 0.92, 0.98, 0.38), 1.6)
			for i in _splash_pos.size():
				var k := _splash_t[i] / 0.28
				var c := Color(0.85, 0.9, 0.97, 0.45 * (1.0 - k))
				var sp := _splash_pos[i]
				var w := 3.0 + 9.0 * k
				draw_arc(sp + Vector2(0, -1), w, PI * 1.05, PI * 1.95, 7, c, 1.0)
				draw_line(sp + Vector2(-2, -2), sp + Vector2(-4 - 4 * k, -5 - 6 * k * (1.0 - k)), c, 1.0)
				draw_line(sp + Vector2(2, -2), sp + Vector2(4 + 4 * k, -5 - 6 * k * (1.0 - k)), c, 1.0)
		"snow":
			for i in n:
				var z := _z[i]
				draw_circle(_pos[i], 0.8 + 2.2 * z, Color(0.96, 0.97, 1.0, 0.35 + 0.5 * z))
		"petals":
			for i in n:
				var z := _z[i]
				var s := 2.2 + 3.2 * z
				var c := Color(0.98, 0.82, 0.86, 0.55 + 0.4 * z) if i % 3 != 0 else Color(1.0, 0.95, 0.95, 0.6 + 0.35 * z)
				_draw_leaf(_pos[i], s * 1.4, s * 0.8, _rot[i], c)
		"leaves":
			for i in n:
				var z := _z[i]
				var s := 3.0 + 4.0 * z
				var hue := float(i % 4)
				var c := Color(0.72 + hue * 0.06, 0.38 + hue * 0.07, 0.16, 0.7 + 0.3 * z)
				_draw_leaf(_pos[i], s * 1.6, s * 0.7 * absf(cos(_rot[i] * 0.7)) + 0.8, _rot[i], c)
		"reeds":
			for i in n:
				var z := _z[i]
				var c := Color(0.97, 0.95, 0.9, 0.4 + 0.45 * z)
				var p := _pos[i]
				var ang := -0.25 + 0.5 * sin(float(i) * 1.7 + p.x * 0.01)
				var dir := Vector2(cos(ang), sin(ang))
				var nrm := Vector2(-dir.y, dir.x)
				var half := 5.0 + 7.0 * z
				var wd := 0.5 + 0.7 * z
				var bend := nrm * sin(float(i) * 2.3 + p.y * 0.02) * half * 0.18
				var pts := PackedVector2Array()
				for k in 7:
					var t := float(k) / 6.0
					pts.append(p + dir * lerpf(-half, half, t) + bend * sin(t * PI) + nrm * wd * sin(t * PI))
				for k in 7:
					var t2 := 1.0 - float(k) / 6.0
					pts.append(p + dir * lerpf(-half, half, t2) + bend * sin(t2 * PI) - nrm * wd * sin(t2 * PI))
				draw_colored_polygon(pts, c)
		"fireflies":
			for i in n:
				var z := _z[i]
				var glow := 0.5 + 0.5 * sin(_t * (1.6 + z) + _ph[i] * 3.0)
				glow = glow * glow
				var p := _pos[i]
				draw_circle(p, 6.0 + 6.0 * z, Color(0.75, 0.95, 0.45, 0.05 * glow))
				draw_circle(p, 2.5 + 2.0 * z, Color(0.8, 1.0, 0.5, 0.16 * glow))
				draw_circle(p, 1.0 + 0.6 * z, Color(0.95, 1.0, 0.75, 0.85 * glow))
		"embers":
			for i in n:
				var z := _z[i]
				var fl := 0.6 + 0.4 * sin(_t * 9.0 + _ph[i] * 5.0)
				var life_k := clampf(_life[i] / 2.0, 0.0, 1.0)
				var p := _pos[i]
				draw_circle(p, 3.5 + 2.5 * z, Color(1.0, 0.45, 0.12, 0.08 * fl * life_k))
				draw_circle(p, 1.0 + 0.8 * z, Color(1.0, 0.72, 0.35, 0.9 * fl * life_k))
		"dust", "light_rays":
			for i in n:
				var z := _z[i]
				var tw := 0.5 + 0.5 * sin(_t * 0.8 + _ph[i] * 4.0)
				draw_circle(_pos[i], 0.7 + 1.1 * z, Color(1.0, 0.93, 0.78, (0.12 + 0.3 * z) * tw))


func _draw_leaf(p: Vector2, length: float, width: float, rot: float, c: Color) -> void:
	var a := Vector2(cos(rot), sin(rot))
	var b := Vector2(-a.y, a.x)
	var pts := PackedVector2Array([p + a * length, p + b * width, p - a * length, p - b * width])
	draw_colored_polygon(pts, c)

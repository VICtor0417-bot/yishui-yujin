extends Node2D
## Procedural combat effects (ink-wash style). One node per effect; it draws
## itself, fades and frees itself.
##
##   FX.spawn(root, "slash", pos, {"dir": 1, "a0": -120, "a1": 35, "r": 120})
##   FX.ghost(root, sprite, world_pos, Color(...), 0.3)
##
## Kinds: slash, thrust, spark, ring, dust, crack, chips, inkline, wind, frost.

const INK := Color(0.07, 0.06, 0.06)
const MOVE_ART := {
	"bc_charge": "bandit_dust", "cap_slam": "captain_slam", "king_lunge": "king_gold",
	"king_slash": "king_gold", "king_combo1": "king_gold", "king_combo2": "king_gold",
	"king_combo3": "king_gold", "qw_sweep": "wuyang_staff", "qs_cut1": "sword_flash",
	"qs_single": "sabre_flash", "qs_cleave": "halberd_crescent", "qp_thrust": "spear_wind",
	"qp_jab1": "spear_wind", "qp_sweep": "staff_wind", "qc_bash": "staff_wind"
}
static var _sheet_frames: Dictionary = {}

var kind := ""
var t := 0.0
var dur := 0.3
var p: Dictionary = {}
var _bits: Array = []


static func spawn(root: Node, fx_kind: String, pos: Vector2, params: Dictionary = {}) -> Node2D:
	if root == null or not is_instance_valid(root) or not root.is_inside_tree():
		return null
	if fx_kind == "spark":
		var art := "shield_block" if params.has("col") and not bool(params.get("heavy", false)) else "hit_spark"
		var size := Vector2(72, 54) if bool(params.get("heavy", false)) else Vector2(49, 41)
		var effect := spawn_sheet(root, art, pos, float(params.get("dir", 1.0)), size, 0.22)
		if effect != null:
			return effect
	var n: Node2D = new()
	n.set("kind", fx_kind)
	n.set("p", params)
	n.z_index = int(params.get("z", 20))
	root.add_child(n)
	n.global_position = pos
	n.call("_begin")
	return n


## Fading copy of the current sprite frame (dodge / dash afterimage).
static func ghost(root: Node, sprite: AnimatedSprite2D, pos: Vector2, col: Color, time: float = 0.3) -> void:
	if root == null or sprite == null or not is_instance_valid(root) or not root.is_inside_tree():
		return
	var sf := sprite.sprite_frames
	if sf == null or not sf.has_animation(sprite.animation):
		return
	var count := sf.get_frame_count(sprite.animation)
	if count <= 0:
		return
	var s := Sprite2D.new()
	s.texture = sf.get_frame_texture(sprite.animation, clampi(sprite.frame, 0, count - 1))
	s.centered = true
	s.offset = sprite.offset
	s.scale = sprite.scale
	s.flip_h = sprite.flip_h
	s.rotation = sprite.rotation
	s.texture_filter = sprite.texture_filter
	s.modulate = col
	s.z_index = -1
	root.add_child(s)
	s.global_position = pos
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, maxf(time, 0.05))
	tw.tween_callback(s.queue_free)


const FreezeState = preload("res://game/combat/CombatState.gd")


func _begin() -> void:
	var heavy: bool = bool(p.get("heavy", false))
	var d: float = float(p.get("dir", 1.0))
	match kind:
		"slash":
			dur = float(p.get("dur", 0.2))
		"thrust":
			dur = float(p.get("dur", 0.15))
		"spark":
			dur = 0.3 if heavy else 0.22
			var n := 9 if heavy else 6
			for i in n:
				var a := randf_range(-1.1, 1.1) + (0.0 if d > 0.0 else PI)
				_bits.append({"a": a, "l": randf_range(16.0, 46.0) * (1.5 if heavy else 1.0), "s": randf_range(150.0, 420.0),
					"ink": i % 2 == 0, "r": randf_range(2.0, 5.5)})
		"ring":
			dur = 0.26
			for i in 6:
				_bits.append({"a": randf() * TAU, "l": randf_range(26.0, 60.0)})
		"dust":
			dur = 0.42
			for i in 5:
				_bits.append({"x": randf_range(-16.0, 16.0), "vx": randf_range(20.0, 90.0) * -d, "vy": randf_range(-50.0, -12.0),
					"r": randf_range(5.0, 10.0)})
		"crack":
			dur = 2.4
			for i in 9:
				var pts: Array = []
				var a := randf() * TAU
				var pos := Vector2.ZERO
				var steps := randi_range(3, 5)
				for j in steps:
					pos += Vector2(cos(a), sin(a) * 0.22) * randf_range(14.0, 30.0) * float(p.get("size", 1.0))
					a += randf_range(-0.6, 0.6)
					pts.append(pos)
				_bits.append(pts)
		"chips":
			dur = 0.55
			for i in 7:
				_bits.append({"vx": randf_range(60.0, 320.0) * d, "vy": randf_range(-380.0, -120.0), "r": randf() * TAU,
					"w": randf_range(3.0, 7.0), "rs": randf_range(-12.0, 12.0)})
		"inkline":
			dur = float(p.get("dur", 0.5))
			for i in 5:
				_bits.append({"k": randf(), "off": randf_range(-16.0, 16.0), "r": randf_range(2.0, 6.0)})
		"wind":
			dur = 0.42
		"frost_gather":
			dur = float(p.get("dur", 0.20))
		"frost":
			dur = 0.36
			for i in 8:
				_bits.append({"a": randf() * TAU, "l": randf_range(18.0, 44.0), "s": randf_range(80.0, 240.0)})
		_:
			dur = 0.3
	queue_redraw()


func _process(delta: float) -> void:
	if FreezeState.is_hit_stopped_for(self):
		return
	t += delta
	if t >= dur:
		queue_free()
		return
	queue_redraw()


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([col, col, col, col]), PackedVector2Array())


func _blob(c: Vector2, r: float, col: Color) -> void:
	if r < 0.6 or col.a <= 0.004:
		return
	draw_circle(c, r, col)


## Crescent ribbon between angles a_tail..a_head (radians), widest at the head.
func _ribbon(a_tail: float, a_head: float, r: float, thick: float, sx: float, sy: float, col: Color, edge: Color) -> void:
	var segs := 16
	var prev_o := Vector2.ZERO
	var prev_i := Vector2.ZERO
	var prev_e := Vector2.ZERO
	for i in segs + 1:
		var k := float(i) / float(segs)
		var a := lerpf(a_tail, a_head, k)
		var w := thick * (0.08 + 0.92 * pow(k, 1.6)) * (1.0 - 0.55 * pow(k, 8.0))
		var dir := Vector2(cos(a) * sx, sin(a) * sy)
		var o := dir * r
		var inn := dir * (r - w)
		var e := dir * (r - minf(w, 3.5))
		if i > 0:
			var c := col
			c.a *= 0.35 + 0.65 * k
			_quad(prev_i, prev_o, o, inn, c)
			var ec := edge
			ec.a *= k
			_quad(prev_e, prev_o, o, e, ec)
		prev_o = o
		prev_i = inn
		prev_e = e


func _draw() -> void:
	var k := clampf(t / maxf(dur, 0.001), 0.0, 1.0)
	var fade := 1.0 - k * k
	var d: float = float(p.get("dir", 1.0))
	match kind:
		"slash":
			var a0 := deg_to_rad(float(p.get("a0", -120.0)))
			var a1 := deg_to_rad(float(p.get("a1", 30.0)))
			var r: float = float(p.get("r", 120.0))
			var head := lerpf(a0, a1, 1.0 - pow(1.0 - clampf(k / 0.4, 0.0, 1.0), 2.0))
			var tail := lerpf(a0, a1, pow(clampf((k - 0.12) / 0.88, 0.0, 1.0), 1.5))
			var col: Color = p.get("col", INK)
			col.a = 0.8 * fade
			var edge: Color = p.get("edge", Color(1, 1, 1))
			edge.a = 0.95 * fade
			_ribbon(tail, head, r, r * float(p.get("w", 0.3)), d, float(p.get("squash", 1.0)), col, edge)
		"thrust":
			var len: float = float(p.get("len", 140.0))
			var adv := len * (0.55 + 0.45 * minf(k / 0.3, 1.0))
			var back := len * 0.9 * k
			var hw := 7.0 * (1.0 - k) + 1.0
			var col2: Color = p.get("col", INK)
			col2.a = 0.7 * fade
			_quad(Vector2(back * d, 0.0), Vector2((adv - 26.0) * d, -hw), Vector2(adv * d, 0.0), Vector2((adv - 26.0) * d, hw), col2)
			var white := Color(1, 1, 1, 0.95 * fade)
			_quad(Vector2((back + len * 0.15) * d, 0.0), Vector2((adv - 20.0) * d, -hw * 0.35), Vector2((adv + 10.0) * d, 0.0),
				Vector2((adv - 20.0) * d, hw * 0.35), white)
		"spark":
			var tint: Color = p.get("col", Color(1, 1, 1))
			for b in _bits:
				var bd: Dictionary = b
				var dirv := Vector2(cos(float(bd["a"])), sin(float(bd["a"])))
				var dist := float(bd["s"]) * t * (1.0 - 0.5 * k)
				if bool(bd["ink"]):
					var pos := dirv * dist + Vector2(0.0, 500.0 * t * t)
					_blob(pos, float(bd["r"]) * (1.0 - k * 0.6), Color(INK.r, INK.g, INK.b, 0.85 * fade))
				else:
					var l := float(bd["l"]) * (1.0 - k)
					var c := tint
					c.a = fade
					draw_line(dirv * dist, dirv * (dist + l), c, 2.2)
			_blob(Vector2.ZERO, (16.0 if bool(p.get("heavy", false)) else 10.0) * (1.0 - k), Color(1, 1, 1, 0.9 * (1.0 - k)))
		"ring":
			var r2 := lerpf(10.0, float(p.get("r", 64.0)), 1.0 - pow(1.0 - k, 3.0))
			var c2: Color = p.get("col", Color(1.0, 0.96, 0.82))
			c2.a = fade
			draw_arc(Vector2.ZERO, r2, 0.0, TAU, 28, c2, 3.0 * (1.0 - k) + 1.0)
			draw_arc(Vector2.ZERO, r2 * 0.62, 0.0, TAU, 22, Color(INK.r, INK.g, INK.b, 0.5 * fade), 2.0)
			for b in _bits:
				var bd2: Dictionary = b
				var dv := Vector2(cos(float(bd2["a"])), sin(float(bd2["a"])))
				draw_line(dv * r2 * 0.5, dv * (r2 * 0.5 + float(bd2["l"]) * (1.0 - k)), c2, 2.0)
			_blob(Vector2.ZERO, 14.0 * (1.0 - k), Color(1, 1, 1, 1.0 - k))
		"dust":
			for b in _bits:
				var bd3: Dictionary = b
				var pos2 := Vector2(float(bd3["x"]) + float(bd3["vx"]) * t, float(bd3["vy"]) * t - 3.0)
				_blob(pos2, float(bd3["r"]) * (0.6 + k), Color(0.78, 0.74, 0.68, 0.34 * (1.0 - k)))
		"crack":
			var a := clampf((1.0 - k) / 0.4, 0.0, 1.0)
			var grow := clampf(t / 0.08, 0.0, 1.0)
			for b in _bits:
				var pts: Array = b
				var prev := Vector2.ZERO
				for i in pts.size():
					var q: Vector2 = (pts[i] as Vector2) * grow
					draw_line(prev, q, Color(INK.r, INK.g, INK.b, 0.8 * a), maxf(1.0, 3.2 - float(i) * 0.7))
					prev = q
		"chips":
			for b in _bits:
				var bd4: Dictionary = b
				var pos3 := Vector2(float(bd4["vx"]) * t, float(bd4["vy"]) * t + 700.0 * t * t)
				var rot := float(bd4["r"]) + float(bd4["rs"]) * t
				var ax := Vector2(cos(rot), sin(rot)) * float(bd4["w"])
				var ay := Vector2(-ax.y, ax.x) * 0.4
				_quad(pos3 - ax - ay, pos3 + ax - ay, pos3 + ax + ay, pos3 - ax + ay, Color(0.62, 0.45, 0.26, fade))
		"inkline":
			var to: Vector2 = p.get("to", Vector2(200, 0))
			var grow2 := clampf(t / 0.06, 0.0, 1.0)
			var endp := to * grow2
			var nrm := Vector2(-to.y, to.x).normalized()
			var w2 := float(p.get("w", 9.0)) * (1.0 - k * 0.7)
			var mid := endp * 0.55
			var ic := Color(INK.r, INK.g, INK.b, 0.9 * fade)
			_quad(Vector2.ZERO, mid + nrm * w2, endp, mid - nrm * w2, ic)
			var wc: Color = p.get("col", Color(1, 1, 1))
			wc.a = clampf(1.0 - k * 2.2, 0.0, 1.0)
			_quad(endp * 0.08, mid + nrm * w2 * 0.3, endp * 0.97, mid - nrm * w2 * 0.3, wc)
			for b in _bits:
				var bd5: Dictionary = b
				_blob(to * float(bd5["k"]) + nrm * float(bd5["off"]) * (1.0 + k), float(bd5["r"]) * (1.0 - k * 0.5), ic)
		"wind":
			var r3 := lerpf(70.0, float(p.get("r", 230.0)), 1.0 - pow(1.0 - k, 2.5))
			var spin := t * 16.0 * d
			var wcol := Color(0.86, 0.96, 0.9, 0.75 * fade)
			var wink := Color(INK.r, INK.g, INK.b, 0.5 * fade)
			for i in 3:
				var base := spin + TAU * float(i) / 3.0
				_ribbon(base, base + 1.7 * d, r3 * (1.0 - 0.14 * float(i)), r3 * 0.13, 1.0, 0.42, wink, wcol)
		"frost_gather":
			var radius := lerpf(88.0, 7.0, k)
			for i in 10:
				var angle := float(i) * TAU / 10.0 + k * 1.7
				var heading := Vector2.from_angle(angle)
				var from := heading * radius * Vector2(1.0, 0.7)
				draw_line(from, from + heading * (8.0 + 9.0 * k), Color(0.61, 0.89, 1.0, 0.7), 2.5, true)
			draw_circle(Vector2.ZERO, lerpf(3.0, 16.0, k), Color(0.61, 0.89, 1.0, 0.45 * k))
			draw_circle(Vector2.ZERO, lerpf(1.0, 7.0, k), Color(0.88, 0.98, 1.0, k))
		"frost":
			for b in _bits:
				var bd6: Dictionary = b
				var dv2 := Vector2(cos(float(bd6["a"])), sin(float(bd6["a"])))
				var dist2 := float(bd6["s"]) * t
				draw_line(dv2 * dist2, dv2 * (dist2 + float(bd6["l"]) * (1.0 - k)), Color(0.75, 0.93, 1.0, fade), 2.4)
			_blob(Vector2.ZERO, 20.0 * (1.0 - k), Color(0.85, 0.96, 1.0, 0.7 * (1.0 - k)))


static func spawn_sheet(root: Node, id: String, pos: Vector2, direction: float,
		size: Vector2, duration: float) -> AnimatedSprite2D:
	if not is_instance_valid(root) or not root.is_inside_tree():
		return null
	var sf: SpriteFrames = _sheet_frames.get(id)
	if sf == null:
		var sheet := SpriteLib.texture("res://assets/combat_art/%s.png" % id)
		if sheet == null:
			return null
		sf = SpriteFrames.new()
		sf.set_animation_loop(&"default", false)
		sf.set_animation_speed(&"default", 8.0 / maxf(duration, 0.01))
		var tile := Vector2(float(sheet.get_width()) / 8.0, sheet.get_height())
		for i in 8:
			var tex := AtlasTexture.new()
			tex.atlas = sheet
			tex.region = Rect2(Vector2(tile.x * i, 0.0), tile)
			tex.filter_clip = true
			sf.add_frame(&"default", tex)
		_sheet_frames[id] = sf
	var effect := AnimatedSprite2D.new()
	effect.sprite_frames = sf
	effect.scale = size / sf.get_frame_texture(&"default", 0).get_size()
	effect.flip_h = direction < 0.0
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	effect.z_index = 20
	root.add_child(effect)
	effect.global_position = pos
	effect.animation_finished.connect(effect.queue_free)
	effect.play()
	return effect

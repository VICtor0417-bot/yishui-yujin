extends Node2D
## Combat projectile: arrow (crossbow), frost (易水寒), wave (king's sword
## wave), shock2 (captain's slam shockwave). Data in Moves.PROJECTILES.

const Moves = preload("res://game/combat/Moves.gd")
const CombatState = preload("res://game/combat/CombatState.gd")
const FX = preload("res://game/combat/FX.gd")

var kind := "arrow"
var team := 1
var dir := 1.0
var speed := 700.0
var life := 2.0
var data: Dictionary = {}
var owner_f: Node2D = null
var fx_root: Node = null
var ground_y := 580.0
var scale_k := 1.0
var damage_mult := 1.0
var deflected := false
var t := 0.0
var _hit: Dictionary = {}
var _dead := false


func setup(p_kind: String, p_owner: Node2D, p_dir: float, p_ground_y: float, p_fx_root: Node) -> void:
	kind = p_kind
	data = Moves.projectile(p_kind).duplicate()
	owner_f = p_owner
	dir = 1.0 if p_dir >= 0.0 else -1.0
	speed = float(data.get("speed", 700.0))
	life = float(data.get("life", 2.0))
	ground_y = p_ground_y
	fx_root = p_fx_root
	if p_owner != null:
		team = int(p_owner.get("team"))
	add_to_group("projectiles")
	z_index = 3


func center() -> Vector2:
	return Vector2(global_position.x, global_position.y)


## Turn the projectile around (perfect parry / 风萧萧). It now belongs to `by`.
func deflect(by: Node2D) -> void:
	if _dead:
		return
	dir = -dir
	speed *= 1.35
	life = maxf(life - t, 0.0) + 1.2
	t = 0.0
	deflected = true
	damage_mult = 2.5
	if by != null and is_instance_valid(by):
		team = int(by.get("team"))
		owner_f = by
	_hit.clear()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if CombatState.is_time_stopped_for(self):
		return
	t += delta
	if t >= life:
		_finish(false)
		return
	global_position.x += dir * speed * delta
	if bool(data.get("ground", false)):
		global_position.y = ground_y + float(data.get("y", -30.0)) * scale_k
	var hw: float = float(data.get("hw", 20.0)) * scale_k
	var hh: float = float(data.get("hh", 8.0)) * scale_k
	var c := global_position
	for n in get_tree().get_nodes_in_group("fighters"):
		var v: Node2D = n
		if int(v.get("team")) == team or bool(v.get("dead")) or _hit.has(v.get_instance_id()):
			continue
		var box: Rect2 = v.call("hurt_rect")
		if c.x + hw < box.position.x or c.x - hw > box.end.x or c.y + hh < box.position.y or c.y - hh > box.end.y:
			continue
		_hit[v.get_instance_id()] = true
		var mv := data
		if damage_mult != 1.0:
			mv = data.duplicate()
			mv["damage"] = float(data.get("damage", 0.0)) * damage_mult
			mv["posture"] = float(data.get("posture", 0.0)) * damage_mult
		var att: Node2D = owner_f if owner_f != null and is_instance_valid(owner_f) else null
		var res: String = str(v.call("receive_hit", att, mv, kind, dir, self))
		match res:
			"hit":
				if att != null:
					att.call("on_projectile_hit", v, mv, kind)
				if float(data.get("chill", 0.0)) > 0.0 and is_instance_valid(v) and not bool(v.get("dead")):
					v.call("apply_chill", float(data["chill"]))
					FX.spawn(fx_root, "frost", Vector2(v.global_position.x, c.y))
				if not bool(data.get("pierce", false)):
					_finish(true)
					return
			"block":
				if kind == "arrow" or not bool(data.get("pierce", false)):
					_finish(true)
					return
			"parry":
				if kind == "arrow":
					deflect(v)
					return
				_finish(true)
				return
			_:
				pass
	queue_redraw()


func _finish(burst: bool) -> void:
	_dead = true
	if burst:
		if kind == "frost":
			FX.spawn(fx_root, "frost", global_position)
		else:
			FX.spawn(fx_root, "spark", global_position, {"dir": -dir})
	queue_free()


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([col, col, col, col]), PackedVector2Array())


func _draw() -> void:
	var s := scale_k
	var fade := clampf((life - t) / 0.18, 0.0, 1.0) * clampf(t / 0.05, 0.2, 1.0)
	var ink := Color(0.07, 0.06, 0.06, 0.85 * fade)
	match kind:
		"arrow":
			var shaft := Color(0.2, 0.15, 0.1, fade)
			draw_line(Vector2(-24.0 * dir, 0.0), Vector2(14.0 * dir, 0.0), shaft, 2.0)
			_quad(Vector2(22.0 * dir, 0.0), Vector2(12.0 * dir, -3.5), Vector2(14.0 * dir, 0.0), Vector2(12.0 * dir, 3.5),
				Color(0.85, 0.86, 0.9, fade))
			draw_line(Vector2(-24.0 * dir, 0.0), Vector2(-31.0 * dir, -4.0), Color(0.9, 0.88, 0.8, fade), 1.5)
			draw_line(Vector2(-24.0 * dir, 0.0), Vector2(-31.0 * dir, 4.0), Color(0.9, 0.88, 0.8, fade), 1.5)
			draw_line(Vector2(-30.0 * dir, 0.0), Vector2(-70.0 * dir, 0.0), Color(1, 1, 1, 0.25 * fade), 1.0)
			if deflected:
				draw_line(Vector2(-20.0 * dir, 0.0), Vector2(-90.0 * dir, 0.0), Color(1.0, 0.95, 0.7, 0.6 * fade), 2.0)
		"frost":
			_draw_frost(fade)
		"wave":
			_draw_ground_wave(fade, s, true)
		"shock2":
			_draw_ground_spikes(fade, s)


## v1.7: 地面剑浪（地刺波）——墨色浪身 + 金色锋口 + 拖尾飞沫（改回这个版本）。
## tall=true 是秦王的「地面波」（竖得高、带金星），false 是卫尉/山匪的震地波（低而宽）。
func _draw_ground_wave(fade: float, s: float, tall: bool) -> void:
	var h := (46.0 if tall else 40.0) * s
	var base := Vector2(0.0, float(data.get("hh", 28.0)) * s)
	# 拖尾：后面几道低矮的墨浪
	for k in 3:
		var kk := float(k)
		var center := _wave_center(base - Vector2(dir * (30.0 + 48.0 * kk) * s, 0.0), h * (0.55 - 0.12 * kk), s)
		draw_colored_polygon(_ribbon(center, maxf(2.0, (13.0 - 3.0 * kk) * s)),
			Color(0.06, 0.05, 0.05, (0.30 - 0.07 * kk) * fade))
	# 主浪：粗墨 → 暖金 → 亮金
	var main := _wave_center(base, h, s)
	draw_colored_polygon(_ribbon(main, 24.0 * s), Color(0.07, 0.06, 0.06, 0.92 * fade))
	draw_colored_polygon(_ribbon(main, 11.0 * s), Color(0.95, 0.68, 0.30, 0.72 * fade))
	draw_colored_polygon(_ribbon(main, 4.0 * s), Color(1.0, 0.88, 0.58, 0.95 * fade))
	# 浪峰上卷的小钩
	var crest := main[main.size() / 3]
	draw_arc(crest + Vector2(-dir * 4.0 * s, -6.0 * s), 16.0 * s, PI * 0.15, PI * 1.15, 10,
		Color(1.0, 0.9, 0.62, 0.75 * fade), 3.0 * s, true)
	# 地面亮线 + 飞沫
	draw_line(base + Vector2(-dir * 88.0 * s, 0.0), base + Vector2(dir * 28.0 * s, 0.0),
		Color(1.0, 0.85, 0.55, 0.35 * fade), 2.0 * s)
	for i in 6:
		var fi := float(i)
		var u := fmod(t * 2.6 + fi * 0.17, 1.0)
		var px := (28.0 + 130.0 * u) * dir * s
		var py := -h * (0.12 + 0.62 * u) * s
		var r := maxf(1.0, (3.6 - 0.3 * fi) * s * (1.0 - 0.45 * u))
		draw_circle(base + Vector2(px, py), r, Color(0.9, 0.82, 0.68, (0.36 - 0.045 * fi) * fade))
	# 锋口前方的金色碎光
	if tall:
		for i in 3:
			var ang := -0.55 - 0.42 * float(i)
			draw_circle(base + Vector2(dir * (24.0 + 10.0 * float(i)) * s, ang * h * 0.5),
				(2.6 - 0.45 * float(i)) * s, Color(1, 0.95, 0.8, 0.7 * fade))


## v1.7: 震地 / 匪首砸地的「地刺」——土石尖刺从地里窜出来，和秦王那种墨金剑浪完全两路：
## 土褐配色、锯齿三根、碎石尘土，不画金色。
func _draw_ground_spikes(fade: float, s: float) -> void:
	var hh: float = float(data.get("hh", 26.0)) * s
	var base := Vector2(0.0, hh)
	var rise := clampf(t / 0.05, 0.0, 1.0)
	var tail := clampf((life - t) / 0.16, 0.0, 1.0)
	var k := minf(rise, tail) * fade
	# 地面裂缝（暗色擦痕）
	draw_line(base + Vector2(-dir * 72.0 * s, 0.0), base + Vector2(dir * 72.0 * s, 0.0),
		Color(0.12, 0.09, 0.07, 0.5 * fade), 2.6 * s)
	draw_line(base + Vector2(-dir * 44.0 * s, 1.0 * s), base + Vector2(-dir * 8.0 * s, 1.0 * s),
		Color(0.10, 0.08, 0.06, 0.4 * fade), 1.4 * s)
	# 四根土石尖刺（中间最高，两侧依次矮、往外斜）
	var spikes := [
		[-34.0, 44.0, 14.0, 0.55], [-9.0, 66.0, 16.0, 0.85], [22.0, 48.0, 13.0, 0.6], [47.0, 32.0, 10.0, 0.4],
	]
	for si in spikes.size():
		var sp: Array = spikes[si]
		var x0: float = float(sp[0]) * dir * s
		var hgt: float = float(sp[1]) * s * k
		if hgt < 3.0:
			continue
		var hw: float = float(sp[2]) * s
		var lean: float = float(sp[3]) * dir * s * 16.0
		var bl := base + Vector2(x0 - hw, 0.0)
		var br := base + Vector2(x0 + hw, 0.0)
		var mid := (bl + br) * 0.5
		var tip := base + Vector2(x0 + lean, -hgt)
		var l1 := base + Vector2(x0 - hw * 1.05, -hgt * 0.22)
		var r1 := base + Vector2(x0 + hw * 1.02, -hgt * 0.24)
		# 暗色外轮廓：主体三角 + 左右肩三角（都是凸三角，绕开多边形三角化）
		draw_colored_polygon(PackedVector2Array([bl, tip, br]), Color(0.09, 0.07, 0.05, 0.95 * fade))
		draw_colored_polygon(PackedVector2Array([bl, l1, mid]), Color(0.09, 0.07, 0.05, 0.95 * fade))
		draw_colored_polygon(PackedVector2Array([br, r1, mid]), Color(0.09, 0.07, 0.05, 0.95 * fade))
		# 土色内芯
		var bl2 := bl.lerp(mid, 0.16)
		var br2 := br.lerp(mid, 0.16)
		draw_colored_polygon(PackedVector2Array([bl2, tip + Vector2(0.0, 2.0 * s), br2]),
			Color(0.32, 0.23, 0.13, 0.96 * fade))
		# 受光面（左棱三角）
		draw_colored_polygon(PackedVector2Array([bl2, bl2.lerp(br2, 0.32), tip]),
			Color(0.47, 0.35, 0.21, 0.6 * fade))
		# 石缝 + 尖顶碎土
		draw_line(mid + Vector2(0.0, -2.0 * s), tip, Color(0.13, 0.10, 0.07, 0.5 * fade), 1.1 * s)
		draw_circle(tip + Vector2(0.0, 1.0 * s), 1.8 * s, Color(0.50, 0.37, 0.22, 0.9 * fade))
	# 土刺根部的土堆
	for i in 3:
		var mx := (-26.0 + 30.0 * float(i)) * dir * s
		draw_circle(base + Vector2(mx, -2.0 * s), (11.0 - 2.0 * float(i)) * s, Color(0.16, 0.12, 0.08, 0.75 * fade))
		draw_circle(base + Vector2(mx, -4.0 * s), (7.0 - 1.4 * float(i)) * s, Color(0.30, 0.22, 0.13, 0.6 * fade))
	# 碎石飞溅
	for i in 8:
		var fi := float(i)
		var u := fmod(t * 2.8 + fi * 0.16, 1.0)
		var px := (-46.0 + 92.0 * fi / 7.0 + 26.0 * (u * 2.0 - 1.0)) * dir * s
		var py := -hh * 0.6 - (34.0 * s) * sin(PI * u)
		draw_circle(base + Vector2(px, py), maxf(0.8, (2.8 - 0.25 * fi) * s * (1.0 - 0.45 * u)),
			Color(0.33, 0.24, 0.15, 0.8 * fade))
	# 尘土团
	for i in 3:
		draw_circle(base + Vector2(float(-22 + 22 * i) * dir * s, -8.0 * s),
			(9.0 + 4.0 * float(i)) * s * (0.35 + 0.65 * fade), Color(0.30, 0.24, 0.18, 0.16 * fade))


## 浪的中线：前脚贴地 → 陡起 → 浪峰 → 长尾落回地面。
func _wave_center(base: Vector2, height: float, s: float) -> PackedVector2Array:
	var prof := [Vector2(0.0, 0.0), Vector2(0.10, -0.62), Vector2(0.24, -1.0), Vector2(0.40, -0.82),
		Vector2(0.58, -0.55), Vector2(0.78, -0.28), Vector2(1.0, 0.0)]
	var pts := PackedVector2Array()
	var n := 26
	for i in n + 1:
		var u := float(i) / float(n)
		var j := 0
		while j < prof.size() - 2 and u > float(prof[j + 1].x):
			j += 1
		var a: Vector2 = prof[j]
		var b: Vector2 = prof[j + 1]
		var tt := clampf((u - a.x) / maxf(b.x - a.x, 0.001), 0.0, 1.0)
		tt = tt * tt * (3.0 - 2.0 * tt)
		var x := 26.0 - 118.0 * u
		pts.append(base + Vector2(dir * x * s, lerpf(a.y, b.y, tt) * height))
	return pts


## 把中线加粗成两端收尖的笔触（返回多边形）。
func _ribbon(center: PackedVector2Array, width: float) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var n := center.size()
	for i in n:
		var u := float(i) / float(maxi(n - 1, 1))
		var prev := center[maxi(i - 1, 0)]
		var nxt := center[mini(i + 1, n - 1)]
		var tangent := (nxt - prev).normalized()
		if tangent.length() < 0.001:
			tangent = Vector2(1.0, 0.0)
		var normal := Vector2(-tangent.y, tangent.x)
		var w := width * pow(clampf(sin(PI * u), 0.0, 1.0), 0.55) * (1.0 - 0.35 * u) * 0.5
		left.append(center[i] + normal * w)
		right.append(center[i] - normal * w)
	var poly := left
	for i in range(n - 1, -1, -1):
		poly.append(right[i])
	return poly


func _draw_frost(fade: float) -> void:
	var forming := t <= 0.0 and CombatState.is_hit_stopped_for(self)
	var opacity := 1.0 if forming else fade
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(dir, 1.0) * scale_k)

	# All three washes share a cutting edge, like ink laid along one brushstroke.
	var top := Vector2(-60, -62)
	var shoulder := Vector2(54, -49)
	var belly := Vector2(68, 14)
	var foot := Vector2(-30, 59)
	var shadow := Color(0.07, 0.28, 0.34, opacity * 0.68)
	var jade := Color(0.31, 0.72, 0.75, opacity * 0.88)
	var silver := Color(0.93, 1.0, 0.94, opacity)
	_frost_stroke(top, shoulder, belly, foot, 24.0, Vector2.LEFT, shadow, jade)
	_frost_stroke(top, shoulder, belly, foot, 12.5, Vector2.LEFT, jade, silver)
	_frost_stroke(top, shoulder, belly, foot, 3.5, Vector2.LEFT, silver, silver)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A tapered stroke with a translucent trailing edge. The two tips share a
## single vertex each so the ribbon can be triangulated in either direction.
func _frost_stroke(a: Vector2, b: Vector2, c: Vector2, d: Vector2, width: float,
		offset_dir: Vector2, inner: Color, outer: Color) -> void:
	const SEGMENTS := 24
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in range(SEGMENTS + 1):
		var u := float(i) / SEGMENTS
		points.append(a.bezier_interpolate(b, c, d, u))
		colors.append(Color(outer, outer.a * lerpf(0.22, 1.0, sin(PI * u))))
	for i in range(SEGMENTS - 1, 0, -1):
		var u := float(i) / SEGMENTS
		var thickness := width * sin(PI * u) * (0.65 + 0.65 * u)
		points.append(a.bezier_interpolate(b, c, d, u) + offset_dir * thickness)
		colors.append(Color(inner, inner.a * sin(PI * u)))
	draw_polygon(points, colors)

extends Node2D
## Small ink speech bubble that follows an actor's head: emotes ("!", "?",
## "…", "怒", "泪", "心") and interaction prompts ("F 交谈").

var target: Node2D = null
var head := 120.0
var text := ""
var kind := "emote"
var _t := 0.0
var _life := 1.7
var _dismiss := false
var _alpha := 0.0
var _font: Font


func setup_emote(t: Node, k: String, head_h: float) -> void:
	target = t as Node2D
	head = head_h
	text = k
	kind = "emote"
	_life = 1.8
	_font = Game.font("brush")
	z_index = 300
	_follow()


func setup_prompt(t: Node, label: String, head_h: float) -> void:
	target = t as Node2D
	head = head_h
	text = label
	kind = "prompt"
	_life = 1e9
	_font = Game.font("body")
	z_index = 300
	_follow()


func dismiss() -> void:
	_dismiss = true


func _follow() -> void:
	if target != null and is_instance_valid(target):
		global_position = target.global_position + Vector2(0, -head - 14.0)


func _process(delta: float) -> void:
	_t += delta
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		queue_free()
		return
	_follow()
	if _dismiss or _t > _life:
		_alpha = move_toward(_alpha, 0.0, delta * 5.0)
		if _alpha <= 0.0:
			queue_free()
			return
	else:
		_alpha = move_toward(_alpha, 1.0, delta * 7.0)
	queue_redraw()


func _draw() -> void:
	var pop := 1.0
	if kind == "emote":
		pop = 1.0 + 0.35 * exp(-_t * 9.0) * sin(_t * 22.0)
	var a := _alpha
	if kind == "prompt":
		var bob := sin(_t * 3.0) * 2.0
		var fs := 17
		var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22.0
		var r := Rect2(-w * 0.5, -16.0 + bob, w, 26.0)
		draw_rect(r, Color(0.06, 0.05, 0.045, 0.78 * a))
		draw_rect(r, Color(0.85, 0.78, 0.62, 0.6 * a), false, 1.0)
		draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), Color(0.72, 0.16, 0.12, 0.95 * a))
		draw_string(_font, Vector2(-w * 0.5 + 11.0, 3.0 + bob), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.96, 0.92, 0.84, a))
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(pop, pop))
	var rx := 19.0
	var ry := 16.0
	var paper := Color(0.97, 0.94, 0.88, 0.94 * a)
	var ink := Color(0.08, 0.06, 0.05, 0.92 * a)
	# Tail.
	draw_colored_polygon(PackedVector2Array([Vector2(-5, ry - 4), Vector2(5, ry - 5), Vector2(-2, ry + 9)]), paper)
	var pts := PackedVector2Array()
	for i in 28:
		var t := TAU * float(i) / 28.0
		var wob := 1.0 + 0.05 * sin(t * 3.0 + 1.3)
		pts.append(Vector2(cos(t) * rx * wob, sin(t) * ry * wob))
	draw_colored_polygon(pts, paper)
	pts.append(pts[0])
	draw_polyline(pts, ink, 1.6, true)
	var col := ink
	match text:
		"怒":
			col = Color(0.72, 0.1, 0.08, a)
		"心":
			col = Color(0.78, 0.18, 0.2, a)
		"泪":
			col = Color(0.2, 0.3, 0.5, a)
	var glyph := text
	if glyph == "心":
		_draw_heart(col)
	else:
		var fs := 24 if glyph.length() == 1 else 18
		var sz := _font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(_font, Vector2(-sz.x * 0.5, fs * 0.36), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_heart(col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var t := TAU * float(i) / 32.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(Vector2(x, y) * 0.52 + Vector2(0, -1))
	draw_colored_polygon(pts, col)

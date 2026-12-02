extends "res://game/story/minigames/MinigameBase.gd"
## "qte" — a sudden cut-in: an ink ring closes on a keycap. Press the action
## inside the window -> finished(true); otherwise finished(false) when the
## window ends. opts: action ("attack"), text (<= 16 chars), window (0.8 s).
## Runs in real time, so it reads as slow motion whatever Engine.time_scale is.

const CENTER := Vector2(640, 322)
const R_END := 66.0
const R_START := 250.0

var action := "attack"
var text := ""
var window := 0.8

var _hit_t := -1.0
var _miss_t := -1.0
var _cap: Control


func _start() -> void:
	action = str(opts.get("action", "attack"))
	if not InputMap.has_action(action):
		action = "attack"
	text = str(opts.get("text", "")).substr(0, 16)
	window = maxf(float(opts.get("window", 0.8)), 0.15)
	var keys: Array[String] = _keys_for(action, 1)
	_cap = _make_cap(keys[0] if keys.size() > 0 else action, 50)
	_cap.size = _cap.custom_minimum_size
	_cap.position = CENTER - _cap.size * 0.5
	_cap.pivot_offset = _cap.size * 0.5
	_root.add_child(_cap)
	_prompt("[%s]" % action, 640.0, 20)
	UI.sfx("sword_draw", -8.0, 1.25)
	UI.sfx("heartbeat", -2.0, 1.1)


func _input(event: InputEvent) -> void:
	if _is_over() or _hit_t >= 0.0 or _miss_t >= 0.0:
		return
	if event.is_echo():
		return
	if event.is_action_pressed(action):
		_succeed()
		get_viewport().set_input_as_handled()


func _succeed() -> void:
	_hit_t = _t
	UI.sfx("ui_confirm", -2.0, 1.1)
	UI.sfx("drum_hit", -3.0)


func _tick(_dt: float) -> void:
	if Game.story_cinema and _hit_t < 0.0 and _miss_t < 0.0 and _t >= window * 0.72:
		_succeed()
	if _hit_t >= 0.0:
		if _t - _hit_t > 0.3:
			_finish(true, 0.22)
	elif _miss_t >= 0.0:
		if _t - _miss_t > 0.3:
			_finish(false, 0.25)
	elif _t >= window:
		_miss_t = _t
		UI.sfx("ui_back", -4.0, 0.8)
	var pulse := 1.0 + 0.05 * sin(_t * 22.0)
	if _hit_t >= 0.0:
		pulse = 1.0 + 0.3 * D.ease_out(_t, _hit_t, _hit_t + 0.15)
	elif _miss_t >= 0.0:
		pulse = 1.0 - 0.15 * D.seg(_t, _miss_t, _miss_t + 0.2)
		_cap.modulate.a = 1.0 - 0.6 * D.seg(_t, _miss_t, _miss_t + 0.2)
	_cap.scale = Vector2(pulse, pulse)


func _ring(c: CanvasItem, r: float, w: float, col: Color, sd: int, sweep: float = 0.97, rot: float = 0.0) -> void:
	var p := PackedVector2Array()
	for i in 33:
		var th := rot + float(i) / 32.0 * TAU * sweep
		p.append(CENTER + Vector2(cos(th), sin(th)) * (r + sin(float(i) * 0.45 + float(sd)) * r * 0.015))
	D.stroke(c, p, w, col, 1.0, 0.06, 0.4, sd, 2)


func _paint(c: CanvasItem) -> void:
	var a := D.seg(_t, 0.0, 0.07)
	var u := clampf(_t / window, 0.0, 1.0)
	if _hit_t >= 0.0:
		u = clampf(_hit_t / window, 0.0, 1.0)
	# slow-motion veil: darkened edges, speed streaks towards the centre
	c.draw_rect(Rect2(-80, -80, W + 160, H + 160), Color(0.05, 0.045, 0.04, 0.5 * a))
	D.grad(c, Rect2(-80, -80, W + 160, 240), Color(0.03, 0.03, 0.03, 0.75 * a), Color(0.03, 0.03, 0.03, 0.0))
	D.grad(c, Rect2(-80, 560, W + 160, 240), Color(0.03, 0.03, 0.03, 0.0), Color(0.03, 0.03, 0.03, 0.75 * a))
	for i in 18:
		var ang := float(i) / 18.0 * TAU + D.h(i) * 0.3
		var d := Vector2(cos(ang), sin(ang) * 0.62)
		var r0 := 330.0 + D.h(i + 5) * 120.0 - u * 40.0
		D.line(c, CENTER + d * (r0 + 420.0), CENTER + d * r0, 5.0 + D.h(i + 9) * 6.0, Color(UI.PAPER, 0.1 * a), 1.0, 0.3, 0.6, i)
	# target ring (where the closing ring lands)
	c.draw_arc(CENTER, R_END, 0.0, TAU, 48, Color(UI.PAPER, 0.55 * a), 2.0, true)
	D.disc(c, CENTER, R_END - 3.0, Color(0.05, 0.045, 0.04, 0.6 * a))
	if _hit_t >= 0.0:
		var k := D.ease_out(_t, _hit_t, _hit_t + 0.3)
		_ring(c, lerpf(R_START, R_END, u) + 150.0 * k, 16.0 * (1.0 - k) + 2.0, Color(UI.VERMILION_BRIGHT, 1.0 - k), 3)
		_ring(c, R_END + 8.0, 13.0, Color(UI.VERMILION_BRIGHT, 1.0), 5, 1.0)
		c.draw_rect(Rect2(-80, -80, W + 160, H + 160), Color(1, 1, 1, 0.35 * (1.0 - D.seg(_t, _hit_t, _hit_t + 0.16))))
	elif _miss_t >= 0.0:
		var k2 := D.seg(_t, _miss_t, _miss_t + 0.3)
		for i in 5:
			_ring(c, R_END + 6.0 + k2 * 26.0, 9.0, Color(UI.INK_GREY, 0.9 * (1.0 - k2)), i, 0.12, float(i) * 1.3 + k2 * 0.4)
	else:
		var r := lerpf(R_START, R_END + 6.0, u)
		var hot := D.seg(u, 0.55, 1.0)
		_ring(c, r, lerpf(13.0, 17.0, u), UI.PAPER.lerp(UI.VERMILION_BRIGHT, hot), 3, 0.97, -1.2 + u * 2.4)
		_ring(c, r + 20.0, 3.0, Color(UI.PAPER, 0.35), 7, 0.6, 1.0 - u * 3.0)
	# the line
	if text != "":
		var col := UI.PAPER
		if _miss_t >= 0.0:
			col = Color(UI.PAPER, 1.0 - 0.6 * D.seg(_t, _miss_t, _miss_t + 0.25))
		var shake := Vector2(sin(_t * 47.0), cos(_t * 39.0)) * 2.0 * (1.0 - u)
		_center_text(c, text, Vector2(640, 520) + shake, 62, Color(col, col.a * a), "title", Color(0.03, 0.03, 0.03, 0.85 * a))
		var tw := UI.font("title").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 62).x
		D.stroke(c, D.pts([640.0 - tw * 0.5 - 30.0, 570, 640, 566, 640.0 + tw * 0.5 + 40.0, 571]), 7.0, Color(UI.VERMILION, 0.95 * a), D.seg(_t, 0.0, 0.14), 0.05, 0.7, 2)

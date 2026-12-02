extends "res://game/story/minigames/MinigameBase.gd"
## "unroll_map" — 徐徐展开督亢地图. Hold `move_right` (or `advance`) to unroll;
## the longer you keep pulling the faster it goes, and speed makes the king's
## suspicion rise — release to let it settle. If suspicion fills, the roll
## stops for a beat (heartbeat thud) and suspicion drops to half; there is no
## failure. At ~96 % the last stretch slows by itself, the screen tightens and
## the game ends with finished(true) just before the dagger would show.

const MAP_TEX := "res://assets/props/map_scroll_open_nodagger.png"
const X0 := 96.0
const MW := 1088.0
const MH := 272.0
const TOP := 262.0
const ACCEL := 0.07
const VMAX := 0.11
const V_SAFE := 0.06
const AUTO_AT := 0.96
const P_END := 0.988
const SKIN := Color(0.91, 0.86, 0.75)
const WOOD := Color(0.2, 0.14, 0.1)
const MARKS := [[0.13, "燕山"], [0.3, "涞水"], [0.47, "督亢"], [0.63, "方城"], [0.8, "巨马水"]]

var _p := 0.035
var _v := 0.0
var _sus := 0.0
var _pause := 0.0
var _auto_t := -1.0
var _idle := 0.0
var _held := false
var _mark_t: Array[float] = []
var _thud := 0.0
var _tex: Texture2D
var _kp: Control
var _lean := 0.0
var _grip := 0.0

## Unrolled fraction 0..1 (exposed for tests).
var progress: float:
	get:
		return _p
## Suspicion 0..1 (exposed for tests).
var suspicion: float:
	get:
		return _sus


func _start() -> void:
	_tex = UI.load_texture(MAP_TEX)
	for m in MARKS:
		_mark_t.append(-1.0)
	_kp = _prompt("按住 [move_right] 徐徐展图　太快则秦王生疑，松手稍待", 652.0, 20)
	UI.sfx("page_turn", -5.0, 0.85)


func _tick(dt: float) -> void:
	_thud = maxf(0.0, _thud - dt * 2.5)
	_hand_tick(dt)
	_held = Input.is_action_pressed("move_right") or Input.is_action_pressed("advance")
	if _auto_t >= 0.0:
		# the last stretch: slow, inevitable
		var k := D.ease(_t, _auto_t, _auto_t + 2.4)
		_p = lerpf(AUTO_AT, P_END, k)
		_sus = UI.approach(_sus, 0.0, 1.5, dt)
		_v = 0.0
		_kp.modulate.a = 1.0 - D.seg(_t, _auto_t, _auto_t + 0.5)
		if _t - _auto_t >= 2.9:
			_finish(true, 0.35)
		return
	if _pause > 0.0:
		_pause -= dt
		_v = 0.0
		return
	# never soft-lock: after a very long time the roll creeps on by itself
	var pulling := _held or _t > 75.0 or Game.story_cinema
	_idle = 0.0 if _held else _idle + dt
	if pulling:
		_v = minf(_v + ACCEL * dt, VMAX if _held else V_SAFE * 0.9)
	else:
		_v = maxf(_v - 0.3 * dt, 0.0)
	_p += _v * dt
	if _v > V_SAFE:
		_sus += (_v - V_SAFE) * 12.0 * dt
	else:
		_sus -= (0.2 if not _held else 0.05) * dt
	_sus = clampf(_sus, 0.0, 1.0)
	if _sus >= 1.0:
		# the king says nothing. A beat.
		_pause = 1.0
		_sus = 0.5
		_v = 0.0
		_thud = 1.0
		UI.sfx("heartbeat", 2.0, 0.8)
	for i in MARKS.size():
		if _mark_t[i] < 0.0 and _p >= float(MARKS[i][0]):
			_mark_t[i] = _t
			UI.sfx("brush_stroke", -9.0, 1.1, 0.08)
	if _p >= AUTO_AT:
		_p = AUTO_AT
		_auto_t = _t
		UI.sfx("heartbeat", 0.0, 0.7)
	_kp.modulate.a = 0.75 + 0.25 * sin(_t * 5.0) if _idle > 5.0 else 1.0


func _paint(c: CanvasItem) -> void:
	var ink := UI.INK
	var a := D.ease(_t, 0.0, 0.5)
	var tight := D.ease(_t, _auto_t, _auto_t + 2.4) if _auto_t >= 0.0 else 0.0
	c.draw_rect(Rect2(-80, -80, W + 160, H + 160), Color(0.06, 0.054, 0.05, 0.88 * a))
	# table
	D.grad(c, Rect2(-80, 200, W + 160, 420), Color(0.2, 0.15, 0.11, 0.0), Color(0.2, 0.15, 0.11, 0.5 * a))
	var shake := Vector2(sin(_t * 60.0), cos(_t * 53.0)) * 3.0 * _thud
	var x0 := X0 + shake.x
	var top := TOP + shake.y
	var r := lerpf(30.0, 15.0, _p)
	var rx := x0 + _p * MW
	# the unrolled silk
	c.draw_rect(Rect2(x0 + 8, top + 12, _p * MW + r * 2.0, MH), Color(0, 0, 0, 0.4 * a))
	if _tex != null:
		c.draw_texture_rect_region(_tex, Rect2(x0, top, _p * MW, MH), Rect2(0, 0, _p * _tex.get_width(), _tex.get_height()), Color(1, 1, 1, a))
	else:
		c.draw_rect(Rect2(x0, top, _p * MW, MH), Color(UI.PAPER, a))
	c.draw_rect(Rect2(x0, top, _p * MW, MH), Color(ink, 0.85 * a), false, 2.0)
	c.draw_rect(Rect2(x0 - 14, top - 14, 16, MH + 28), Color(WOOD.lightened(0.12), a))
	# faint outline of where the silk will lie
	c.draw_rect(Rect2(rx + r * 2.0, top, maxf(X0 + MW - rx - r * 2.0, 0.0), MH), Color(UI.PAPER, 0.045 * a))
	# the roll
	var w := r * 2.0
	c.draw_rect(Rect2(rx, top - 5, w, MH + 10), Color(0.87, 0.81, 0.67, a))
	c.draw_rect(Rect2(rx, top - 5, w * 0.16, MH + 10), Color(ink, 0.4 * a))
	c.draw_rect(Rect2(rx + w * 0.42, top - 5, w * 0.16, MH + 10), Color(1, 1, 1, 0.3 * a))
	c.draw_rect(Rect2(rx + w * 0.78, top - 5, w * 0.22, MH + 10), Color(ink, 0.3 * a))
	c.draw_rect(Rect2(rx, top - 5, w, MH + 10), Color(ink, 0.9 * a), false, 2.0)
	c.draw_rect(Rect2(rx + r - 7, top - 21, 14, 16), Color(WOOD.lightened(0.12), a))
	c.draw_rect(Rect2(rx + r - 7, top + MH + 5, 14, 16), Color(WOOD.lightened(0.12), a))
	# speed streaks behind the roll when pulling fast
	var fast := clampf((_v - V_SAFE) / (VMAX - V_SAFE), 0.0, 1.0)
	for i in 5:
		var sy := top + 30.0 + float(i) * 52.0
		c.draw_line(Vector2(rx - 10.0 - 60.0 * fast, sy), Vector2(rx - 6.0, sy), Color(UI.VERMILION_BRIGHT, 0.6 * fast * a), 2.0, true)
	_hand(c, rx, top, a)
	# landmarks appearing as the silk opens
	var f := UI.font("brush")
	for i in MARKS.size():
		if _mark_t[i] < 0.0:
			continue
		var ma := D.ease(_t, _mark_t[i], _mark_t[i] + 0.6) * a
		var mx := X0 + float(MARKS[i][0]) * MW - 24.0
		var nm := str(MARKS[i][1])
		D.line(c, Vector2(mx, TOP - 8.0), Vector2(mx, TOP - 30.0), 2.0, Color(UI.GOLD_PALE, 0.7 * ma), 1.0, 0.1, 0.5, i)
		var nw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		c.draw_string(f, Vector2(mx - nw * 0.5, TOP - 40.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(UI.GOLD_PALE, 0.95 * ma))
	# --- the king's eye
	_eye(c, Vector2(640, 118), a * (1.0 - D.seg(tight, 0.0, 0.2)), rx)
	# --- progress ticks under the scroll
	var py := TOP + MH + 40.0
	c.draw_line(Vector2(X0, py), Vector2(X0 + MW, py), Color(UI.PAPER, 0.14 * a), 1.0)
	c.draw_line(Vector2(X0, py), Vector2(X0 + MW * _p, py), Color(UI.PAPER, 0.6 * a), 2.0)
	# --- tightening at the end
	if tight > 0.0:
		D.bar(c, W, 0.0, 104.0 * tight, true, Color(0.02, 0.02, 0.02, 1.0), 3)
		D.bar(c, W, H, 104.0 * tight, false, Color(0.02, 0.02, 0.02, 1.0), 8)
		c.draw_rect(Rect2(-80, -80, W + 160, H + 160), Color(0.3, 0.02, 0.02, 0.22 * tight))
		_center_text(c, "图……将穷", Vector2(640, 158), 46, Color(UI.PAPER, D.ease(tight, 0.25, 0.7)), "title", Color(0, 0, 0, 0.6))
	if _thud > 0.0:
		c.draw_rect(Rect2(-80, -80, W + 160, H + 160), Color(0.35, 0.03, 0.02, 0.3 * _thud))


## Jing Ke's right hand on the roll, seen from above: the knuckles ride on top
## of the roller, the fingers hook down its far side, the thumb braces the
## near side; the forearm comes in from the lower left inside a wide sleeve.
## It travels with the roll: the wrist rocks a little with every palm-width
## of silk let out (hand-over-hand), leans into the push with speed, and
## trembles when the pace is making the king suspicious.
func _hand(c: CanvasItem, rx: float, top: float, a: float) -> void:
	var come := D.ease_out(_t, 0.15, 0.95)
	var ph := _p * MW / 44.0
	var rock := sin(ph)
	var fast := clampf((_v - V_SAFE) / (VMAX - V_SAFE), 0.0, 1.0)
	var fear := maxf(fast * 0.7, D.seg(_sus, 0.55, 1.0))
	var tremor := Vector2(sin(_t * 47.0), cos(_t * 39.0)) * (2.4 * fear + 3.0 * _thud) + Vector2(0.0, sin(_t * 1.7) * 0.7)
	var caught := clampf(_pause, 0.0, 1.0)
	var pos := Vector2(rx + 5.0 + rock * 4.0 + _lean * 7.0 - caught * 5.0, top + MH * 0.7 + cos(ph) * 2.0)
	pos += Vector2(-210.0, 270.0) * (1.0 - come) + tremor
	var rot := -0.6 + cos(ph) * 0.05 - _lean * 0.1 + caught * 0.05 + (1.0 - come) * 0.25 + sin(_t * 43.0) * 0.012 * fear
	var curl := lerpf(0.18, lerpf(0.68, 0.88, _p), D.ease(come, 0.55, 1.0)) + 0.05 * _grip + 0.03 * rock + 0.08 * caught
	var xf := Transform2D(rot, Vector2(1.16, -1.16), 0.0, pos)
	var wrist := xf * Vector2(-104.0, 0.0)
	# forearm: a little straighter than the hand, swinging gently with it
	var arm := Vector2(-0.5, 0.866).rotated(-0.1 + (rot + 0.6) * 0.5 + _lean * 0.06)
	# contact shadow on the silk
	D.blob(c, (Transform2D(0.0, Vector2(7.0, 11.0)) * xf) * D.pts([-100, -30, -20, -44, 44, -30, 50, 26, 6, 56, -60, 44, -104, 30]), Color(0, 0, 0, 0.28 * a))
	D.hand_back(c, xf, SKIN, UI.INK, curl, D.ease(come, 0.5, 1.0))
	D.han_sleeve(c, wrist, arm, 60.0, 150.0, 420.0, Color(0.075, 0.07, 0.075, 1.0), Color(UI.PAPER, 0.3), 0.55, 2)


func _hand_tick(dt: float) -> void:
	_lean = UI.approach(_lean, clampf(_v / VMAX, 0.0, 1.0), 2.2, dt)
	_grip = UI.approach(_grip, 1.0 if _held else 0.0, 5.0, dt)


func _eye(c: CanvasItem, e: Vector2, a: float, look_x: float) -> void:
	var s := _sus
	var open := lerpf(11.0, 30.0, s) * (1.0 + 0.3 * _thud)
	var hw := 74.0
	var col := UI.PAPER.lerp(UI.VERMILION_BRIGHT, D.seg(s, 0.45, 0.95))
	var jit := Vector2(sin(_t * 41.0), cos(_t * 37.0)) * 1.6 * D.seg(s, 0.7, 1.0)
	e += jit
	var up := PackedVector2Array([e + Vector2(-hw, 4), e + Vector2(-hw * 0.4, -open), e + Vector2(hw * 0.3, -open * 0.9), e + Vector2(hw, 0)])
	var dn := PackedVector2Array([e + Vector2(-hw, 4), e + Vector2(-hw * 0.3, open * 0.62), e + Vector2(hw * 0.4, open * 0.55), e + Vector2(hw, 0)])
	var lid := D.cr(up, 8)
	var low := D.cr(dn, 8)
	var poly := PackedVector2Array(lid)
	for i in low.size():
		poly.append(low[low.size() - 1 - i])
	D.blob(c, poly, Color(0.9, 0.87, 0.8, 0.16 * a), 1, false)
	# pupil follows the roll
	var px := clampf((look_x - 640.0) / 640.0, -1.0, 1.0) * hw * 0.36
	var pr := minf(open * 0.78, 17.0)
	D.disc(c, e + Vector2(px, 1.0), pr, Color(col, 0.95 * a))
	D.disc(c, e + Vector2(px, 1.0), pr * 0.45, Color(0.03, 0.03, 0.03, a))
	D.stroke(c, up, 7.0, Color(col, 0.95 * a), 1.0, 0.08, 0.35, 3)
	D.stroke(c, dn, 3.2, Color(col, 0.75 * a), 1.0, 0.2, 0.5, 5)
	# brow
	D.stroke(c, PackedVector2Array([e + Vector2(-hw - 8, -open - 14 + 10.0 * s), e + Vector2(0, -open - 30), e + Vector2(hw + 14, -open - 12 - 8.0 * s)]), 9.0, Color(UI.PAPER, 0.5 * a), 1.0, 0.1, 0.6, 7)
	# suspicion meter
	var mx := 500.0
	var mw := 280.0
	var my := 186.0
	D.line(c, Vector2(mx, my), Vector2(mx + mw, my), 5.0, Color(UI.PAPER, 0.22 * a), 1.0, 0.05, 0.1, 4)
	if s > 0.01:
		D.line(c, Vector2(mx, my), Vector2(mx + mw * s, my), 10.0, Color(col, 0.95 * a), 1.0, 0.05, 0.25, 6)
	var f := UI.font("brush")
	c.draw_string(f, Vector2(mx - 40.0, my + 9.0), "疑", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(col, 0.95 * a))

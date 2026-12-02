extends "res://game/story/minigames/MinigameBase.gd"
## "calm" — 稳住秦舞阳的呼吸.
##
## What the player sees and does:
##   * a GOLD BAND breathes by itself (the steady rhythm to follow): it grows
##     for one beat, shrinks for one beat;
##   * the player's own breath is an INK RING: it grows while `advance` (or
##     `attack`) is held and shrinks when released;
##   * a breath is "稳住" when the ink ring stayed inside the gold band for
##     >= 55 % of it (and the player really did breathe in and out). Five breaths, finished(good >= 3).
## Everything else only explains that: chevrons on the band show its
## direction, the lane under the circle shows the coming 按住 / 松开 stretches
## running into a "now" line, each breath is answered with 好 or a hint
## (太急了 / 太慢了), and the beads are labelled 「稳住 n / 5」.
## The first breath starts only when the player first presses (it never
## soft-locks: after a few seconds it starts by itself), has a much wider
## band and a lower threshold.

const CENTER := Vector2(640, 306)
const R_MIN := 66.0
const R_MAX := 164.0
const INTRO := 1.0
const HALF := 1.4      # seconds per inhale / exhale
const CYCLES := 5
const OUTRO := 1.2
const TOL := 0.3      # half-width of the band, in breath units (0..1)
const TOL_FIRST := 0.4
const NEED := 0.55      # share of a breath that must be inside the band
const NEED_FIRST := 0.35
const SPEED := 1.3     # the player's ring is a little quicker than the band, so a late start can catch up
const WAIT_MAX := 6.0
const LANE_X0 := 330.0
const LANE_X1 := 950.0
const LANE_HEAD := 480.0
const LANE_Y := 500.0
const LANE_H := 30.0
const LANE_PPS := 90.0

var _gt := 0.0                    # breathing clock, runs from the first press
var _started := false
var _wait := 0.0
var _me := 0.0                    # the player's breath 0..1
var _cycle := 0
var _results: Array[int] = []     # 1 good, 0 missed
var _match_time := 0.0
var _ahead := 0.0                 # > 0: mostly too early, < 0: mostly late (this breath)
var _held_time := 0.0
var _off_time := 0.0              # how long the ring has been outside the band
var _off_sign := 0.0
var _calm := 0.25                 # 0..1 smoothed sync
var _beat := 0.3
var _beat_flash := 0.0
var _held := false
var _in_sync := false
var _end_t := -1.0
var _good := 0
var _fb_t := -10.0                # feedback after each breath
var _fb_main := ""
var _fb_sub := ""
var _fb_good := false

## True while the band expands, i.e. while the key should be held (exposed for
## tests / hints). Also true while waiting for the very first press.
var inhale := false


func _start() -> void:
	_prompt("按住 [advance] 吸气　松开 呼气", 648.0, 20)


func _guide(t: float) -> float:
	# 0..1 openness of the gold band at breathing time t
	var ph := fmod(maxf(t, 0.0), HALF * 2.0) / HALF
	var tri := ph if ph < 1.0 else 2.0 - ph
	return lerpf(tri, 0.5 - 0.5 * cos(ph * PI), 0.4)


func _tol() -> float:
	return TOL_FIRST if _cycle == 0 else TOL


func _tick(dt: float) -> void:
	_held = Input.is_action_pressed("advance") or Input.is_action_pressed("attack")
	if Game.story_cinema:
		_held = fmod(_gt + dt, HALF * 2.0) < HALF
	_beat_flash = maxf(0.0, _beat_flash - dt * 3.0)
	if _end_t >= 0.0:
		_me = UI.approach(_me, 0.35, 3.0, dt)
		if _t - _end_t >= OUTRO:
			_finish(_good >= 3, 0.5)
		return
	# heartbeat: fast and loud when out of sync, slow and soft when calm
	_beat -= dt
	if _beat <= 0.0:
		_beat = lerpf(0.5, 1.2, _calm)
		_beat_flash = 1.0
		UI.sfx("heartbeat", lerpf(0.0, -9.0, _calm), lerpf(1.25, 0.85, _calm))
	if _t < INTRO:
		inhale = false
		return
	if not _started:
		# the first breath waits for the player
		inhale = true
		_wait += dt
		if not _held and _wait < WAIT_MAX:
			return
		_started = true
	_gt += dt
	var cyc := int(_gt / (HALF * 2.0))
	if cyc != _cycle:
		_score_cycle()
		_cycle = cyc
		_match_time = 0.0
		_ahead = 0.0
		_held_time = 0.0
		if _cycle >= CYCLES:
			_end_t = _t
			inhale = false
			UI.sfx("bell_toll" if _good >= 3 else "ui_back", -6.0)
			return
	inhale = fmod(_gt, HALF * 2.0) < HALF
	_me = clampf(_me + (1.0 if _held else -1.0) * SPEED * dt / HALF, 0.0, 1.0)
	if _held:
		_held_time += dt
	var diff := _me - _guide(_gt)
	_in_sync = absf(diff) <= _tol()
	if _in_sync:
		_match_time += dt
		_off_time = 0.0
	else:
		_off_sign = signf(diff) * (1.0 if inhale else -1.0)
		_ahead += _off_sign * dt
		_off_time += dt
	_calm = clampf(_calm + (0.2 if _in_sync else -0.3) * dt, 0.0, 1.0)


func _score_cycle() -> void:
	var breathed := _held_time >= 0.3 and _held_time <= HALF * 2.0 - 0.3
	var ok := breathed and _match_time >= HALF * 2.0 * (NEED_FIRST if _cycle == 0 else NEED)
	_results.append(1 if ok else 0)
	_fb_t = _t
	_fb_good = ok
	if ok:
		_good += 1
		_fb_main = "好"
		_fb_sub = "稳住了" if _good < 3 else ("就这样" if _good < CYCLES else "气息已稳")
		UI.sfx("zhu_note", -8.0, 0.9 + 0.05 * float(_good))
	elif _held_time < 0.3:
		_fb_main = "没有吸气"
		_fb_sub = "金环变大时，按住不放"
	elif _held_time > HALF * 2.0 - 0.3:
		_fb_main = "没有呼气"
		_fb_sub = "金环变小时，松开"
	elif _ahead > 0.0:
		_fb_main = "太急了"
		_fb_sub = "慢一点，等金环"
	else:
		_fb_main = "太慢了"
		_fb_sub = "跟上金环"


func _circle(c: CanvasItem, r: float, w: float, col: Color, sd: int, wob: float = 0.0) -> void:
	var p := PackedVector2Array()
	for i in 41:
		var th := -1.9 + float(i) / 40.0 * TAU * 0.985
		var rr := r * (1.0 + sin(float(i) * 1.3 + float(sd)) * 0.008) + sin(float(i) * 2.9 + _t * 31.0) * wob
		p.append(CENTER + Vector2(cos(th), sin(th)) * rr)
	D.stroke(c, p, w, col, 1.0, 0.05, 0.35, sd, 2)


func _paint(c: CanvasItem) -> void:
	var a := D.ease(_t, 0.0, 0.5)
	var playing := _started and _end_t < 0.0
	var waiting := not _started and _t >= INTRO
	var gold := UI.GOLD_PALE
	var red := UI.VERMILION_BRIGHT
	c.draw_rect(Rect2(-80, -80, W + 160, H + 160), Color(0.055, 0.05, 0.047, 0.84 * a))
	var edge := lerpf(0.75, 0.3, _calm) + 0.2 * _beat_flash * (1.0 - _calm)
	D.grad(c, Rect2(-80, -80, W + 160, 300), Color(0.25, 0.03, 0.02, edge * a), Color(0.25, 0.03, 0.02, 0.0))
	D.grad(c, Rect2(-80, 500, W + 160, 300), Color(0.25, 0.03, 0.02, 0.0), Color(0.25, 0.03, 0.02, edge * a))
	# title + the rule, in one plain line
	_center_text(c, "稳住他的呼吸", Vector2(640, 44), 30, Color(UI.PAPER, 0.9 * a), "brush")
	_center_text(c, "跟着金环：金环变大时按住，变小时松开，让墨圈一直贴在金环里", Vector2(640, 88), 19,
		Color(UI.PAPER, (0.95 if _cycle == 0 else 0.6) * a), "body", Color(0, 0, 0, 0.4 * a))
	if _end_t >= 0.0:
		_paint_end(c, a)
		_paint_beads(c, a, false)
		return
	# limits
	c.draw_arc(CENTER, R_MAX, 0.0, TAU, 72, Color(UI.PAPER, 0.12 * a), 1.2, true)
	c.draw_arc(CENTER, R_MIN, 0.0, TAU, 48, Color(UI.PAPER, 0.12 * a), 1.2, true)
	var gv := _guide(_gt) if _started else 0.0
	var rg := lerpf(R_MIN, R_MAX, gv)
	var rp := lerpf(R_MIN, R_MAX, _me)
	var band := _tol() * (R_MAX - R_MIN)
	var ok_now := _in_sync or not playing
	# the gold band: where the ink ring has to be
	var ba := (0.34 if (ok_now and playing) else 0.2) + 0.08 * sin(_t * 5.0) * (1.0 if waiting else 0.0)
	c.draw_arc(CENTER, rg, 0.0, TAU, 96, Color(gold, ba * a), band * 2.0, true)
	c.draw_arc(CENTER, rg + band, 0.0, TAU, 96, Color(gold, 0.75 * a), 1.6, true)
	c.draw_arc(CENTER, maxf(rg - band, 4.0), 0.0, TAU, 96, Color(gold, 0.75 * a), 1.6, true)
	# chevrons on the band: which way it is going
	if playing or waiting:
		var sgn := 1.0 if inhale else -1.0
		for i in 8:
			var d := Vector2.RIGHT.rotated(float(i) * TAU / 8.0 + PI / 8.0)
			var q := d.orthogonal()
			var tip := CENTER + d * (rg + sgn * 9.0)
			var bk := CENTER + d * (rg - sgn * 4.0)
			c.draw_polyline(PackedVector2Array([bk + q * 9.0, tip, bk - q * 9.0]), Color(gold, 0.9 * a), 2.4, true)
	# the player's breath: an ink ring with a soft wash inside
	var wash := Color(0.86, 0.84, 0.76, 0.09) if ok_now else Color(0.6, 0.12, 0.08, 0.14)
	for i in 4:
		D.disc(c, CENTER, rp * (1.0 - float(i) * 0.2), Color(wash, wash.a * a))
	var ring_col := Color(UI.PAPER, 0.97 * a) if ok_now else Color(red, 0.95 * a)
	_circle(c, rp, 15.0 if _held else 10.0, ring_col, 3, 0.0 if ok_now else 2.4)
	# what to do right now (right of the circle)
	var word := "吸" if inhale else "呼"
	var act := "按住" if inhale else "松开"
	if waiting:
		act = "按住开始"
	if playing or waiting:
		var hb := fmod(_gt, HALF)
		var pop := 1.0 - 0.35 * D.seg(hb, 0.0, 0.25) if playing else 0.65 + 0.35 * absf(sin(_t * 3.0))
		_center_text(c, word, Vector2(1010, 268), 88, Color(UI.PAPER, a), "title", Color(0.03, 0.03, 0.03, 0.5 * a))
		_center_text(c, act, Vector2(1010, 350), 32, Color(gold, (0.65 + 0.35 * pop) * a), "body", Color(0, 0, 0, 0.5 * a))
		# the key itself, pressed or not
		var kr := Rect2(1010 - 46, 384 + (4.0 if _held else 0.0), 92, 30)
		c.draw_rect(Rect2(kr.position + Vector2(0, 5 - (4.0 if _held else 0.0)), kr.size), Color(0, 0, 0, 0.5 * a))
		c.draw_rect(kr, Color(gold, 0.9 * a) if _held else Color(0.1, 0.09, 0.08, 0.9 * a))
		c.draw_rect(kr, Color(UI.PAPER, 0.8 * a), false, 1.5)
		_center_text(c, "已按住" if _held else "已松开", kr.get_center(), 16, Color(UI.INK, a) if _held else Color(UI.PAPER, 0.8 * a), "body")
	else:
		_center_text(c, "随他呼吸", CENTER + Vector2(0, -4), 44, Color(UI.PAPER, a), "title", Color(0.03, 0.03, 0.03, 0.5 * a))
	# how it is going (left of the circle)
	var fb := _t - _fb_t
	if fb < 1.5 and _fb_main != "":
		var fa := D.seg(fb, 0.0, 0.12) * (1.0 - D.seg(fb, 1.2, 1.5)) * a
		var fcol := gold if _fb_good else red
		var grow := 1.0 + 0.25 * (1.0 - D.ease_out(fb, 0.0, 0.25))
		_center_text(c, _fb_main, Vector2(270, 280), int((88.0 if _fb_good else 46.0) * grow), Color(fcol, fa), "title", Color(0.03, 0.03, 0.03, 0.5 * fa))
		_center_text(c, _fb_sub, Vector2(270, 352), 22, Color(UI.PAPER, 0.9 * fa), "body", Color(0, 0, 0, 0.5 * fa))
		if _fb_good:
			c.draw_arc(CENTER, R_MAX + 14.0 + 40.0 * D.ease_out(fb, 0.0, 0.6), 0.0, TAU, 96, Color(gold, 0.6 * (1.0 - D.seg(fb, 0.0, 0.6)) * a), 3.0, true)
	elif playing and _off_time > 0.3:
		_center_text(c, "太急了" if _off_sign > 0.0 else "太慢了", Vector2(270, 286), 40, Color(red, 0.9 * a), "title", Color(0.03, 0.03, 0.03, 0.5 * a))
		_center_text(c, "墨圈跑到金环外面了", Vector2(270, 346), 20, Color(UI.PAPER, 0.75 * a), "body", Color(0, 0, 0, 0.5 * a))
	elif playing and _cycle == 0:
		_center_text(c, "第一口气", Vector2(270, 286), 34, Color(UI.PAPER, 0.85 * a), "brush")
		_center_text(c, "慢慢来，先跟着试试", Vector2(270, 340), 20, Color(UI.PAPER, 0.7 * a), "body", Color(0, 0, 0, 0.5 * a))
	elif playing and _in_sync:
		_center_text(c, "贴住了", Vector2(270, 300), 30, Color(gold, 0.75 * a), "brush")
	_paint_lane(c, a)
	_paint_beads(c, a, playing)


## The coming breaths as a lane of bars running into the "now" line: a gold bar
## = keep the key down, a gap = let go.
func _paint_lane(c: CanvasItem, a: float) -> void:
	var gold := UI.GOLD_PALE
	c.draw_rect(Rect2(LANE_X0, LANE_Y, LANE_X1 - LANE_X0, LANE_H), Color(UI.PAPER, 0.05 * a))
	for k in CYCLES * 2:
		var t0 := float(k) * HALF
		var xa := LANE_HEAD + (t0 - _gt) * LANE_PPS
		var xb := xa + HALF * LANE_PPS
		var ca := clampf(xa, LANE_X0, LANE_X1)
		var cb := clampf(xb, LANE_X0, LANE_X1)
		if cb - ca < 2.0:
			continue
		var now := xa <= LANE_HEAD and xb > LANE_HEAD and _started
		var past := xb <= LANE_HEAD
		var fade := (0.3 if past else 1.0) * minf(1.0, (cb - ca) / 40.0) * a
		var mid := Vector2((ca + cb) * 0.5, LANE_Y + LANE_H * 0.5)
		if k % 2 == 0:
			c.draw_rect(Rect2(ca + 1.0, LANE_Y + 2.0, cb - ca - 2.0, LANE_H - 4.0), Color(gold, (0.95 if now else 0.7) * fade))
			if cb - ca > 52.0:
				_center_text(c, "按住", mid, 17, Color(UI.INK, fade), "body")
		elif cb - ca > 52.0:
			_center_text(c, "松开", mid, 17, Color(UI.PAPER, 0.75 * fade), "body")
	c.draw_rect(Rect2(LANE_X0, LANE_Y, LANE_X1 - LANE_X0, LANE_H), Color(UI.PAPER, 0.3 * a), false, 1.0)
	# the "now" line, with the player's key on it
	c.draw_line(Vector2(LANE_HEAD, LANE_Y - 9.0), Vector2(LANE_HEAD, LANE_Y + LANE_H + 9.0), Color(UI.PAPER, 0.95 * a), 2.5, true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(LANE_HEAD - 7.0, LANE_Y - 15.0), Vector2(LANE_HEAD + 7.0, LANE_Y - 15.0),
		Vector2(LANE_HEAD, LANE_Y - 5.0)]), Color(UI.PAPER, 0.95 * a))
	var kc := Vector2(LANE_HEAD, LANE_Y + LANE_H * 0.5)
	D.disc(c, kc, 9.0, Color(0.06, 0.055, 0.05, a))
	if _held:
		D.disc(c, kc, 6.5, Color(UI.PAPER, a))
	c.draw_arc(kc, 9.0, 0.0, TAU, 24, Color(UI.PAPER, a), 2.0, true)


func _paint_beads(c: CanvasItem, a: float, playing: bool) -> void:
	var f := UI.font("brush")
	var y := 572.0
	c.draw_string(f, Vector2(440.0, y + 9.0), "稳住 %d / %d" % [_good, CYCLES], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(UI.GOLD_PALE, 0.95 * a))
	for i in CYCLES:
		var bp := Vector2(610.0 + float(i) * 42.0, y)
		if i < _results.size():
			if _results[i] == 1:
				D.disc(c, bp, 11.0, Color(UI.GOLD_PALE, 0.95 * a))
			else:
				c.draw_arc(bp, 10.0, 0.0, TAU, 20, Color(UI.VERMILION_BRIGHT, 0.9 * a), 2.5, true)
				c.draw_line(bp + Vector2(-6, -6), bp + Vector2(6, 6), Color(UI.VERMILION_BRIGHT, 0.9 * a), 2.5, true)
		else:
			var cur := i == _cycle and playing
			c.draw_arc(bp, 10.0, 0.0, TAU, 20, Color(UI.PAPER, (0.9 if cur else 0.4) * a), 2.5 if cur else 1.5, true)
			if cur:
				var need := HALF * 2.0 * (NEED_FIRST if _cycle == 0 else NEED)
				D.disc(c, bp, 8.0 * clampf(_match_time / need, 0.0, 1.0), Color(UI.GOLD_PALE, 0.8 * a))
	_center_text(c, "稳住三次，他便不抖了", Vector2(905.0, y), 17, Color(UI.PAPER, 0.55 * a), "body")
	# heart
	var hs := 1.0 + 0.35 * _beat_flash
	D.disc(c, Vector2(404.0, y), 5.0 * hs, Color(UI.VERMILION_BRIGHT, (0.5 + 0.5 * _beat_flash) * a))


func _paint_end(c: CanvasItem, a: float) -> void:
	var won := _good >= 3
	var e := D.ease_out(_t, _end_t, _end_t + 0.5)
	var col := UI.GOLD_PALE if won else UI.VERMILION_BRIGHT
	var r := lerpf(R_MIN, R_MAX, _me)
	for i in 4:
		D.disc(c, CENTER, r * (1.0 - float(i) * 0.2), Color(0.86, 0.84, 0.76, 0.08 * a))
	_circle(c, r, 12.0, Color(col, 0.95 * a), 3, 0.0 if won else 2.0)
	_center_text(c, "气息渐稳" if won else "气息未定", CENTER + Vector2(0, -8), 44, Color(col, e * a), "title", Color(0.03, 0.03, 0.03, 0.5 * e * a))
	_center_text(c, "稳住了 %d 口气" % _good, CENTER + Vector2(0, 44), 20, Color(UI.PAPER, 0.8 * e * a), "body")

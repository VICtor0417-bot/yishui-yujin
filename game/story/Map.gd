extends Control
## Journey map — an aged-paper ink map of the Warring States north.
##
##   var m = load("res://game/story/Map.gd").new()
##   layer.add_child(m)
##   await m.play_journey("yishui", "hangu", {"caption": "千里西行"})
##   m.queue_free()
##
## A vermilion brush route travels from `from` to `to` through the nodes in
## between (ji, yishui, zhongshan, handan, taihang, hangu, xianyang). Runs in
## real time (ignores Engine.time_scale). `advance` after the first second
## fast-forwards. opts: caption (String, <= 20 chars), slow (bool).

const UI = preload("res://game/ui/UITheme.gd")
const D = preload("res://game/stage/panels/InkDraw.gd")
const InkSeal = preload("res://game/ui/InkSeal.gd")

const W := 1280.0
const H := 720.0
const ORDER := ["ji", "yishui", "zhongshan", "handan", "taihang", "hangu", "xianyang"]
const POS := {
	"ji": Vector2(1016, 168), "yishui": Vector2(934, 268), "zhongshan": Vector2(826, 346),
	"handan": Vector2(812, 478), "taihang": Vector2(668, 446), "hangu": Vector2(548, 610),
	"xianyang": Vector2(262, 566),
}
const NAMES := {"ji": "蓟", "yishui": "易水", "zhongshan": "中山", "handan": "邯郸", "taihang": "太行",
	"hangu": "函谷关", "xianyang": "咸阳"}
## Label offset from the node (top-left of the text).
const LABEL_OFF := {"ji": Vector2(20, -34), "yishui": Vector2(22, -4), "zhongshan": Vector2(22, -30),
	"handan": Vector2(22, -6), "taihang": Vector2(18, -42), "hangu": Vector2(-44, 22), "xianyang": Vector2(-34, -62)}
const FADE_IN := 0.7
const LEAD := 0.9
const HOLD := 1.4
const FADE_OUT := 0.6

signal _journey_done

## Reserved. The map is display-only in both cases.
var auto_select := true

var _t := 0.0
var _playing := false
var _travel := 5.4
var _caption := ""
var _slow := false
var _ids: Array[String] = []
var _path := PackedVector2Array()
var _cum := PackedFloat32Array()      # arc length fraction at each path point
var _node_frac := PackedFloat32Array() # arc fraction of each node in _ids
var _reached: Array[float] = []       # time each node was reached (-1 = not yet)
var _prog := 0.0
var _end_t := -1.0                    # time the travel finished
var _seg_sfx := -1
var _sealed := false

var _root: Control
var _art: Control
var _seal: Control


func _init() -> void:
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	modulate.a = 0.0
	set_process(false)


func _ready() -> void:
	resized.connect(_fit)


func _fit() -> void:
	if _root == null:
		return
	var s := maxf(size.x / W, size.y / H)
	if s <= 0.0:
		s = 1.0
	_root.scale = Vector2(s, s)
	_root.position = (size - Vector2(W, H) * s) * 0.5


func play_journey(from: String, to: String, opts: Dictionary = {}) -> void:
	if not is_inside_tree():
		await ready
	_caption = str(opts.get("caption", "")).substr(0, 20)
	_slow = bool(opts.get("slow", false))
	_travel = 10.0 if _slow else 5.4
	var a := ORDER.find(from)
	var b := ORDER.find(to)
	if a < 0:
		a = ORDER.find("yishui")
	if b < 0:
		b = a
	_ids.clear()
	var step := 1 if b >= a else -1
	var i := a
	while true:
		_ids.append(ORDER[i])
		if i == b:
			break
		i += step
	_build_path()
	_reached.clear()
	for k in _ids.size():
		_reached.append(-1.0)
	_t = 0.0
	_prog = 0.0
	_end_t = -1.0
	_seg_sfx = -1
	_sealed = false
	_build()
	_playing = true
	set_process(true)
	await _journey_done


func _build_path() -> void:
	_path = PackedVector2Array()
	_cum = PackedFloat32Array()
	_node_frac = PackedFloat32Array()
	var ctrl := PackedVector2Array()
	for id in _ids:
		ctrl.append(POS[id])
	if ctrl.size() < 2:
		_path = ctrl
		_cum.append(0.0)
		_node_frac.append(0.0)
		return
	# A wandering road: add a bend between each pair of nodes.
	var bent := PackedVector2Array()
	var marks: Array[int] = []
	for k in ctrl.size():
		marks.append(bent.size())
		bent.append(ctrl[k])
		if k + 1 < ctrl.size():
			var d := ctrl[k + 1] - ctrl[k]
			var key := (ORDER.find(_ids[k]) + ORDER.find(_ids[k + 1])) * 7
			bent.append(ctrl[k] + d * 0.5 + d.orthogonal().normalized() * (D.h(key) - 0.5) * d.length() * 0.22)
	var per := 10
	_path = D.cr(bent, per)
	var total := 0.0
	var acc := PackedFloat32Array([0.0])
	for k in range(1, _path.size()):
		total += _path[k].distance_to(_path[k - 1])
		acc.append(total)
	for k in acc.size():
		_cum.append(acc[k] / maxf(total, 0.001))
	for m in marks:
		_node_frac.append(_cum[mini(m * per, _cum.size() - 1)])


func _build() -> void:
	for ch in get_children():
		ch.queue_free()
	var paper := UI.paper_rect({"seed": 5.0, "age": 1.0, "paper_color": Color(0.9, 0.85, 0.74), "paper_dark": Color(0.8, 0.73, 0.6)})
	UI.full_rect(paper)
	add_child(paper)
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.size = Vector2(W, H)
	add_child(_root)
	# sea wash on the east edge
	var sea := UI.blot_rect({"color": Color(UI.BLUE_GREY, 0.34), "seed": 3.0, "progress": 1.0, "soft": 0.35, "rim": 0.25})
	sea.position = Vector2(1040, 110)
	sea.size = Vector2(520, 500)
	_root.add_child(sea)
	_art = Control.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.size = Vector2(W, H)
	_art.draw.connect(_paint)
	_root.add_child(_art)
	_seal = InkSeal.new()
	_seal.call("setup", "行" if not _slow else "归", 44.0, false, {"seed": 2.0})
	_seal.modulate.a = 0.0
	_root.add_child(_seal)
	_fit()


func _input(event: InputEvent) -> void:
	if not _playing or _t < 1.0 or _end_t >= 0.0 and _t > _end_t + 0.01:
		return
	if UI.is_advance(event):
		# fast-forward: finish the route now, short hold, fade out
		_prog = 1.0
		for k in _reached.size():
			if _reached[k] < 0.0:
				_reached[k] = _t - 1.0
		_end_t = _t - (HOLD - 0.45)
		UI.sfx("seal_stamp", -4.0)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _playing:
		return
	_t += UI.rdelta(delta)
	if _end_t < 0.0:
		var u := D.seg(_t, FADE_IN + LEAD, FADE_IN + LEAD + _travel)
		# gentle ease at both ends, steady in the middle
		_prog = lerpf(u, u * u * (3.0 - 2.0 * u), 0.6)
		if _ids.size() < 2:
			_prog = 1.0 if _t > FADE_IN + LEAD else 0.0
		for k in _ids.size():
			if _reached[k] < 0.0 and _prog >= _node_frac[k] - 0.002 and _t >= FADE_IN + (0.3 if k == 0 else LEAD):
				_reached[k] = _t
				UI.sfx("seal_stamp", -5.0 if k < _ids.size() - 1 else -1.0, 1.08 if k < _ids.size() - 1 else 0.94)
				if k < _ids.size() - 1 and k != _seg_sfx:
					_seg_sfx = k
					UI.sfx("brush_stroke", -6.0, 0.8 if _slow else 1.0, 0.06)
		if _prog >= 1.0 and _t >= FADE_IN + LEAD + (_travel if _ids.size() > 1 else 0.6):
			_end_t = _t
	var a := D.seg(_t, 0.0, FADE_IN)
	if _end_t >= 0.0:
		a = minf(a, 1.0 - D.ease(_t, _end_t + HOLD, _end_t + HOLD + FADE_OUT))
		if _t >= _end_t + HOLD + FADE_OUT:
			_playing = false
			set_process(false)
			modulate.a = 0.0
			visible = false
			_journey_done.emit()
			return
	modulate.a = a
	if not _sealed and _t > 0.5 and _caption != "":
		_sealed = true
		_seal.call("stamp", 0.0, false)
	_art.queue_redraw()


# ------------------------------------------------------------------ drawing

func _mountain(c: CanvasItem, p: Vector2, s: float, sd: int, a: float) -> void:
	var ink := Color(UI.INK, a)
	var lean := (D.h(sd) - 0.5) * 8.0
	D.stroke(c, PackedVector2Array([p + Vector2(-17 * s, 13 * s), p + Vector2(-5 * s + lean, -6 * s), p + Vector2(lean, -15 * s)]), 3.6 * s, ink, 1.0, 0.1, 0.5, sd, 3)
	D.stroke(c, PackedVector2Array([p + Vector2(lean, -15 * s), p + Vector2(8 * s, -2 * s), p + Vector2(19 * s, 13 * s)]), 2.6 * s, ink, 1.0, 0.1, 0.6, sd + 1, 3)
	D.stroke(c, PackedVector2Array([p + Vector2(lean + 1.0, -8 * s), p + Vector2(3 * s, 2 * s), p + Vector2(1 * s, 11 * s)]), 1.5 * s, Color(ink, a * 0.6), 1.0, 0.1, 0.6, sd + 2, 3)
	D.blob(c, PackedVector2Array([p + Vector2(lean, -14 * s), p + Vector2(15 * s, 12 * s), p + Vector2(2 * s, 12 * s)]), Color(UI.INK, a * 0.13), 1, false)


func _vlabel(c: CanvasItem, text: String, pos: Vector2, px: int, col: Color, kind: String = "brush") -> void:
	var f := UI.font(kind)
	for i in text.length():
		var ch := text.substr(i, 1)
		var gw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		c.draw_string(f, pos + Vector2((float(px) - gw) * 0.5, float(px) * (0.86 + float(i) * 1.04)), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _paint() -> void:
	var c := _art
	var ink := UI.INK
	var f_title := UI.font("title")
	var f_brush := UI.font("brush")
	var sw := D.ease(_t, 0.0, 1.2)
	# --- huge faint state names
	c.draw_string(f_title, Vector2(1064, 150), "燕", HORIZONTAL_ALIGNMENT_LEFT, -1, 150, Color(ink, 0.13))
	c.draw_string(f_title, Vector2(880, 470), "赵", HORIZONTAL_ALIGNMENT_LEFT, -1, 150, Color(ink, 0.12))
	c.draw_string(f_title, Vector2(190, 440), "秦", HORIZONTAL_ALIGNMENT_LEFT, -1, 170, Color(ink, 0.13))
	# --- coast and sea
	D.stroke(c, D.pts([1140, 60, 1120, 150, 1170, 220, 1130, 300, 1150, 380, 1200, 440, 1180, 520, 1240, 600, 1300, 640]), 4.0, Color(ink, 0.62), 1.0, 0.1, 0.3, 4)
	for i in 9:
		var wy := 190.0 + float(i) * 38.0
		var wx := 1196.0 + D.h(i + 2) * 36.0 + sin(_t * 0.6 + float(i)) * 4.0
		D.stroke(c, D.pts([wx, wy, wx + 14, wy - 5, wx + 28, wy, wx + 42, wy - 5, wx + 56, wy]), 1.8, Color(UI.BLUE_GREY, 0.6), 1.0, 0.2, 0.5, i, 4)
	_vlabel(c, "渤海", Vector2(1212, 268), 30, Color(UI.BLUE_GREY.darkened(0.3), 0.85))
	# --- rivers
	var river := Color(0.3, 0.37, 0.43, 0.78)
	D.stroke(c, D.pts([520, 44, 496, 180, 518, 320, 488, 450, 500, 540, 590, 574, 730, 566, 870, 520, 1000, 448, 1090, 386, 1150, 352]), 9.0, river, sw, 0.05, 0.12, 6)
	D.stroke(c, D.pts([70, 600, 180, 586, 300, 592, 410, 572, 500, 548]), 5.0, river, sw, 0.3, 0.1, 9)
	D.stroke(c, D.pts([736, 262, 820, 286, 934, 276, 1040, 298, 1132, 300]), 4.6, river, sw, 0.3, 0.2, 11)
	D.stroke(c, D.pts([690, 60, 800, 120, 930, 110, 1040, 190, 1126, 214]), 3.0, Color(river, 0.5), sw, 0.3, 0.2, 13)
	c.draw_string(f_brush, Vector2(936, 536), "黄河", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(ink, 0.62))
	c.draw_string(f_brush, Vector2(316, 622), "渭水", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(ink, 0.5))
	# --- Taihang ridge (north-south) and other ranges
	for i in 13:
		var fy := float(i) / 12.0
		var mp := Vector2(706.0 - 64.0 * sin(fy * 2.6) + (D.h(i + 70) - 0.5) * 30.0, 120.0 + fy * 410.0)
		if mp.distance_to(POS["taihang"]) < 40.0 or Rect2(672, 392, 96, 56).has_point(mp):
			continue
		_mountain(c, mp, 1.25 + D.h(i + 3) * 0.5, i * 5, 0.78)
		if i % 2 == 0:
			_mountain(c, mp + Vector2(-44, 16), 0.9, i * 5 + 40, 0.5)
	_vlabel(c, "太行山", Vector2(556, 196), 22, Color(ink, 0.55))
	for i in 7:
		_mountain(c, Vector2(760.0 + float(i) * 58.0, 62.0 + D.h(i + 20) * 24.0 + absf(float(i) - 3.0) * 6.0), 1.0 + D.h(i + 9) * 0.4, i + 100, 0.5)
	for i in 8:
		_mountain(c, Vector2(110.0 + float(i) * 62.0, 664.0 + D.h(i + 50) * 18.0), 1.1 + D.h(i + 33) * 0.4, i + 200, 0.55)
	for i in 4:
		_mountain(c, Vector2(380.0 + float(i) * 34.0, 250.0 + float(i) * 42.0), 0.9, i + 300, 0.35)
	# --- compass + scale flourish
	D.line(c, Vector2(96, 232), Vector2(96, 150), 3.0, Color(ink, 0.6), 1.0, 0.1, 0.6, 3)
	D.leaf(c, Vector2(96, 150), -PI * 0.5, 9.0, Color(ink, 0.7))
	c.draw_string(f_brush, Vector2(84, 132), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(ink, 0.65))
	# --- the old road (dotted underdrawing through every node)
	for k in ORDER.size() - 1:
		var p0: Vector2 = POS[ORDER[k]]
		var p1: Vector2 = POS[ORDER[k + 1]]
		var n := int(p0.distance_to(p1) / 13.0)
		for j in range(1, n):
			D.disc(c, p0.lerp(p1, float(j) / float(n)), 1.4, Color(ink, 0.26))
	# --- the route
	if _path.size() >= 2 and _prog > 0.0:
		var cut := PackedVector2Array()
		for k in _path.size():
			if _cum[k] <= _prog:
				cut.append(_path[k])
			else:
				var f := (_prog - _cum[k - 1]) / maxf(_cum[k] - _cum[k - 1], 0.00001)
				cut.append(_path[k - 1].lerp(_path[k], f))
				break
		if cut.size() >= 2:
			var glow := PackedVector2Array(cut)
			c.draw_polyline(glow, Color(UI.VERMILION, 0.16), 15.0, true)
			D.stroke(c, cut, 6.4, Color(UI.VERMILION, 0.95), 1.0, 0.03, 0.0, 3, 1)
	# --- nodes
	for id: String in ORDER:
		var p: Vector2 = POS[id]
		var k := _ids.find(id)
		var rt := -1.0
		if k >= 0:
			rt = _reached[k]
		var lo: Vector2 = LABEL_OFF[id]
		var nm: String = NAMES[id]
		var on := rt >= 0.0
		var pop := D.ease_out(_t, rt, rt + 0.3) if on else 0.0
		c.draw_circle(p, 7.5, Color(UI.PAPER, 0.95), true, -1.0, true)
		c.draw_arc(p, 7.5, 0.0, TAU, 20, Color(ink, 0.8), 2.0, true)
		if on:
			var s := lerpf(2.0, 1.0, pop) * 10.0
			var sq := PackedVector2Array([p + Vector2(-s, -s), p + Vector2(s, -s * 0.94), p + Vector2(s * 0.96, s), p + Vector2(-s * 0.95, s * 0.97)])
			c.draw_colored_polygon(sq, Color(UI.VERMILION, pop))
			c.draw_circle(p, 3.2, Color(UI.PAPER, pop), true, -1.0, true)
			var ring := D.seg(_t, rt, rt + 0.7)
			if ring < 1.0:
				c.draw_arc(p, 10.0 + ring * 30.0, 0.0, TAU, 28, Color(UI.VERMILION, 0.7 * (1.0 - ring)), 2.0, true)
		var col := Color(ink, 0.95) if on else Color(ink, 0.58)
		var px := 30 if on else 25
		if lo.x < 0.0 and nm.length() <= 2 and lo.y < -40.0:
			_vlabel(c, nm, p + lo + Vector2(0, 62.0 - float(nm.length()) * float(px) * 1.04 - 14.0), px, col)
		else:
			c.draw_string(f_brush, p + lo + Vector2(0, float(px) * 0.86), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	# --- traveller at the head of the stroke
	if _path.size() >= 2 and _t > FADE_IN + 0.3:
		var hp := _point_at(_prog)
		var bob := sin(_t * (7.0 if not _slow else 4.0)) * (1.6 if _end_t < 0.0 else 0.0)
		var tp := hp + Vector2(0, -15 + bob)
		# a tiny rider: hat, body, banner
		D.blob(c, PackedVector2Array([tp + Vector2(-6, 8), tp + Vector2(-4, -3), tp + Vector2(4, -3), tp + Vector2(7, 8)]), Color(ink, 0.95), 1, false)
		D.disc(c, tp + Vector2(0, -7), 4.0, Color(ink, 0.95))
		c.draw_line(tp + Vector2(-8, -9), tp + Vector2(8, -9), Color(ink, 0.95), 2.0, true)
		c.draw_line(hp + Vector2(0, -7), hp, Color(ink, 0.8), 2.0, true)
		D.disc(c, hp, 3.4, Color(UI.VERMILION_BRIGHT, 1.0))
	# --- title
	if _caption != "":
		var ca := D.ease(_t, 0.25, 1.0)
		var tw := f_title.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
		var tx := 84.0
		D.stroke(c, D.pts([tx - 22, 110, tx + tw * 0.5, 106, tx + tw + 70, 111]), 7.0, Color(ink, 0.8), ca, 0.05, 0.75, 2)
		c.draw_string(f_title, Vector2(tx, 92), _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 58, Color(ink, 0.96 * ca))
		_seal.position = Vector2(tx + tw + 16.0, 42.0)
	# --- frame
	c.draw_rect(Rect2(22, 22, W - 44, H - 44), Color(ink, 0.6), false, 2.0)
	c.draw_rect(Rect2(30, 30, W - 60, H - 60), Color(ink, 0.28), false, 1.0)


func _point_at(frac: float) -> Vector2:
	if _path.size() == 0:
		return Vector2.ZERO
	for k in range(1, _path.size()):
		if _cum[k] >= frac:
			var f := (frac - _cum[k - 1]) / maxf(_cum[k] - _cum[k - 1], 0.00001)
			return _path[k - 1].lerp(_path[k], clampf(f, 0.0, 1.0))
	return _path[_path.size() - 1]

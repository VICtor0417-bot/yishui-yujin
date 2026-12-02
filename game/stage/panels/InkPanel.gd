extends Control
## InkPanel — full-screen ink illustration cut-ins ("comic panels").
##
##   var p = load("res://game/stage/panels/InkPanel.gd").new()
##   canvas_layer.add_child(p)
##   await p.play("zhu_song", 5.0)
##   p.queue_free()
##
## play() animates in, holds and animates out over `seconds` of REAL time
## (Engine.time_scale is ignored) and then returns. Unknown ids show a generic
## ink panel. Ids: zhu_song map_unroll dagger sleeve pillar wuyang_fall
## moon_sit seasons.

const UI = preload("res://game/ui/UITheme.gd")
const D = preload("res://game/stage/panels/InkDraw.gd")
const VerticalText = preload("res://game/ui/VerticalText.gd")
const InkSeal = preload("res://game/ui/InkSeal.gd")

const W := 1280.0
const H := 720.0
const BAR := 44.0
const MAP_TEX := "res://assets/props/map_scroll_open_nodagger.png"
const SKIN := Color(0.86, 0.79, 0.66)
const WOOD := Color(0.2, 0.14, 0.1)

signal _play_done

var _pid := ""
var _t := 0.0
var _dur := 4.0
var _k := 1.0
var _playing := false
var _paint := Callable()
var _zoom := 0.04

var _root: Control
var _scene: Control
var _wash: Control
var _art: Control
var _over: Control
var _frame: Control
var _texts: Array[Dictionary] = []
var _events: Array[Dictionary] = []
var _blots: Array[Dictionary] = []
var _strips: Array[Control] = []
var _map: Texture2D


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


## Play panel `pid` for `seconds` (real time); returns when it has faded out.
func play(pid: String, seconds: float) -> void:
	if not is_inside_tree():
		await ready
	_pid = pid
	_dur = maxf(seconds, 0.6)
	_k = clampf(_dur / 4.0, 0.45, 1.0)
	_t = 0.0
	_build()
	_playing = true
	set_process(true)
	await _play_done


func _process(delta: float) -> void:
	if not _playing:
		return
	_t += UI.rdelta(delta)
	var out := clampf(_dur * 0.14, 0.22, 0.5)
	modulate.a = minf(D.seg(_t, 0.0, 0.2), 1.0 - D.ease(_t, _dur - out, _dur))
	var z := 1.0 + _zoom * (_t / _dur)
	_scene.scale = Vector2(z, z)
	for e in _texts:
		var v: Control = e["node"]
		v.set("reveal", maxf(0.0, (_t - float(e["at"])) * float(e["cps"])))
	for e in _events:
		if not bool(e["done"]) and _t >= float(e["at"]):
			e["done"] = true
			(e["fn"] as Callable).call()
	for b in _blots:
		var n: ColorRect = b["node"]
		UI.set_param(n, "progress", lerpf(float(b["from"]), float(b["to"]), D.ease_out(_t, float(b["t0"]), float(b["t1"]))))
	_art.queue_redraw()
	_frame.queue_redraw()
	for s in _strips:
		s.queue_redraw()
	if _t >= _dur:
		_playing = false
		set_process(false)
		modulate.a = 0.0
		visible = false
		_play_done.emit()


# ------------------------------------------------------------------ build

func _layer() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(W, H)
	return c


func _build() -> void:
	for ch in get_children():
		ch.queue_free()
	_texts.clear()
	_events.clear()
	_blots.clear()
	_strips.clear()
	var paper := UI.paper_rect({"seed": 2.0 + float(_pid.hash() % 7), "age": 0.7})
	UI.full_rect(paper)
	add_child(paper)
	_root = _layer()
	add_child(_root)
	_scene = _layer()
	_scene.pivot_offset = Vector2(W, H) * 0.5
	_root.add_child(_scene)
	_wash = _layer()
	_scene.add_child(_wash)
	_art = _layer()
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_scene.add_child(_art)
	_over = _layer()
	_scene.add_child(_over)
	_frame = _layer()
	_root.add_child(_frame)
	_frame.draw.connect(_draw_frame)
	_art.draw.connect(_draw_art)
	_zoom = 0.04
	match _pid:
		"zhu_song": _b_zhu_song()
		"map_unroll": _b_map_unroll()
		"dagger": _b_dagger()
		"sleeve": _b_sleeve()
		"pillar": _b_pillar()
		"wuyang_fall": _b_wuyang_fall()
		"moon_sit": _b_moon_sit()
		"seasons": _b_seasons()
		_: _b_generic()
	_fit()


func _draw_art() -> void:
	if _paint.is_valid():
		_paint.call(_art)


func _draw_frame() -> void:
	var s := D.ease_out(_t, 0.0, 0.3)
	D.bar(_frame, W, 0.0, BAR * s, true, UI.INK, 3)
	D.bar(_frame, W, H, BAR * s, false, UI.INK, 8)


func _e(a: float, b: float) -> float:
	return D.ease(_t, a * _k, b * _k)


func _blot(center: Vector2, sz: Vector2, col: Color, sd: float, t0: float, t1: float, from: float = 0.2,
		to: float = 1.0, params: Dictionary = {}) -> ColorRect:
	var p := {"color": col, "seed": sd, "progress": from, "soft": 0.3, "rim": 0.15}
	p.merge(params, true)
	var r := UI.blot_rect(p)
	r.position = center - sz * 0.5
	r.size = sz
	_wash.add_child(r)
	_blots.append({"node": r, "t0": t0 * _k, "t1": t1 * _k, "from": from, "to": to})
	return r


func _vtext(text: String, px: int, pos: Vector2, col: Color, at: float, cps: float = 5.0, kind: String = "title") -> Control:
	var v := VerticalText.new()
	v.setup(text, px, kind, col)
	v.position = pos
	v.reveal = 0.0
	_over.add_child(v)
	_texts.append({"node": v, "at": at * _k, "cps": cps / _k})
	return v


func _seal(ch: String, px: float, pos: Vector2, at: float) -> void:
	var s := InkSeal.new()
	s.setup(ch, px, false, {"seed": 3.0})
	s.position = pos
	s.modulate.a = 0.0
	_over.add_child(s)
	_at(at, func() -> void:
		if is_instance_valid(s):
			s.stamp(0.0, false))


func _at(at: float, fn: Callable) -> void:
	_events.append({"at": at * _k, "fn": fn, "done": false})


func _map_tex() -> Texture2D:
	if _map == null:
		_map = UI.load_texture(MAP_TEX)
	return _map


static func _xf(pos: Vector2, sc: float = 1.0, rot: float = 0.0) -> Transform2D:
	return Transform2D(rot, Vector2(sc, sc), 0.0, pos)


# ------------------------------------------------------------------ zhu_song

func _b_zhu_song() -> void:
	_paint = _p_zhu_song
	_blot(Vector2(420, 400), Vector2(1100, 560), Color(UI.INK, 0.10), 1.0, 0.0, 2.5, 0.3, 1.0)
	_blot(Vector2(250, 250), Vector2(520, 320), Color(UI.BLUE_GREY, 0.14), 4.0, 0.2, 3.0, 0.2, 1.0)
	_vtext("风萧萧兮易水寒", 60, Vector2(1112, 104), UI.INK, 0.9, 4.2)
	_seal("易", 46.0, Vector2(1119, 592), 3.0)
	_at(0.05, func() -> void: UI.sfx("brush_stroke", -6.0))


func _p_zhu_song(c: CanvasItem) -> void:
	var t := _t
	var ink := UI.INK
	D.ridge(c, -20, W + 20, 396, 170, 3, Color(ink, 0.13 * _e(0.0, 0.6)), 0.0, t * 5.0)
	D.ridge(c, -20, W + 20, 402, 86, 11, Color(ink, 0.25 * _e(0.1, 0.8)), 0.15, t * 9.0)
	for i in 12:
		var y := 422.0 + float(i) * 19.0 + D.h(i * 7) * 9.0
		var x0 := -80.0 + D.h(i * 3 + 1) * 560.0 - fmod(t * (9.0 + float(i) * 1.6), 90.0)
		var ln := 360.0 + D.h(i * 5 + 2) * 560.0
		D.stroke(c, D.pts([x0, y, x0 + ln * 0.5, y + 3.0 * sin(t * 0.8 + float(i)), x0 + ln, y + 1.0]),
			2.4 + D.h(i) * 2.6, Color(ink, 0.14 + 0.2 * D.h(i * 11)), _e(0.2 + float(i) * 0.05, 1.0 + float(i) * 0.05), 0.2, 0.6, i)
	# wind
	for i in 5:
		var ph := fmod(t * 0.3 + float(i) * 0.23, 1.0)
		var y0 := 140.0 + float(i) * 58.0 + D.h(i + 40) * 30.0
		var xw := -260.0 + ph * 620.0 + D.h(i + 50) * 200.0
		D.stroke(c, D.pts([xw, y0, xw + 240, y0 - 20, xw + 520, y0 + 8, xw + 820, y0 - 14]), 5.0,
			Color(ink, 0.26 * sin(ph * PI)), D.seg(ph, 0.0, 0.55), 0.25, 0.7, i + 60)
	var ba := _e(0.0, 0.5)
	# bank + reeds
	D.blob(c, D.pts([-40, 760, -40, 566, 120, 548, 330, 556, 520, 580, 700, 612, 860, 650, 950, 705, 970, 760]), Color(ink, 0.94 * ba))
	for i in 9:
		var rx := 20.0 + float(i) * 24.0 + D.h(i + 90) * 12.0
		var sway := 14.0 + 8.0 * sin(t * 1.6 + float(i))
		var rh := 60.0 + D.h(i + 70) * 70.0
		D.stroke(c, D.pts([rx, 562, rx + sway * 0.4, 562 - rh * 0.6, rx + sway * 1.8, 562 - rh]), 3.4, Color(ink, 0.85 * ba), _e(0.2, 0.9), 0.05, 0.8, i)
	# the zhu, struck with a bamboo slip
	var fa := _e(0.15, 0.7)
	var gx := _xf(Vector2(300, 562), 1.95)
	D.seated_side(c, gx, Color(ink, 0.97 * fa))
	D.blob(c, D.pts([338, 498, 520, 526, 522, 544, 336, 522]), Color(ink, fa), 3)
	for i in 3:
		var oy := 4.0 + float(i) * 5.0
		c.draw_line(Vector2(352, 500 + oy), Vector2(512, 525 + oy * 0.8), Color(UI.PAPER, 0.5 * fa), 1.0, true)
	c.draw_line(Vector2(520, 535), Vector2(532, 556), Color(UI.VERMILION, fa), 3.0, true)
	var strike := sin(t * 5.2)
	var hand := gx * Vector2(48, -56 + 5.0 * strike)
	D.stroke(c, PackedVector2Array([gx * Vector2(12, -72), gx * Vector2(32, -62), hand]), 20.0, Color(ink, 0.97 * fa), 1.0, 0.05, 0.3)
	c.draw_line(hand + Vector2(-4, -6), hand + Vector2(52, 20 + 9.0 * strike), Color(ink, fa), 3.0, true)
	# Jing Ke, standing, singing into the wind
	var ja := _e(0.3, 0.9)
	D.standing(c, _xf(Vector2(724, 622), 1.8), Color(ink, 0.97 * ja), 0.55 + 0.2 * sin(t * 1.4))
	c.draw_line(Vector2(712, 510), Vector2(676, 566), Color(ink, ja), 4.0, true)
	# leaves
	for i in 16:
		var hh := D.h(i * 13 + 3)
		var ph := fmod(t * 0.2 * (0.7 + hh) + D.h(i * 29), 1.0)
		var lx := -120.0 + D.h(i * 17) * 1000.0 + 480.0 * ph
		var ly := 70.0 + D.h(i * 19) * 250.0 + 280.0 * ph + 20.0 * sin(ph * 9.0 + float(i))
		if lx > 1080.0:
			continue
		var col := Color(UI.VERMILION, 0.9) if i % 5 == 0 else Color(ink, 0.62)
		col.a *= sin(ph * PI) * ba
		D.leaf(c, Vector2(lx, ly), t * (1.4 + hh * 2.0) + float(i), 7.0 + hh * 6.0, col)


# ------------------------------------------------------------------ map_unroll

func _b_map_unroll() -> void:
	_paint = _p_map_unroll
	_zoom = 0.07
	_blot(Vector2(1010, 190), Vector2(760, 520), Color(UI.INK, 0.22), 2.0, 0.0, 4.0, 0.25, 1.1)
	_blot(Vector2(200, 640), Vector2(700, 300), Color(UI.INK, 0.16), 6.0, 0.0, 3.0, 0.3, 1.0)
	_at(0.05, func() -> void: UI.sfx("page_turn", -4.0, 0.8))


func _p_map_unroll(c: CanvasItem) -> void:
	var t := _t
	var ink := UI.INK
	var a := _e(0.0, 0.4)
	var p := lerpf(0.4, 0.86, D.ease(t, 0.0, _dur * 0.95))
	# the king, waiting
	var kx := _xf(Vector2(1010, 356), 2.0)
	D.seated_back(c, kx, Color(ink, 0.9 * a))
	D.blob(c, kx * D.pts([-70, 0, -58, -40, -30, -66, 30, -66, 58, -40, 72, 0]), Color(ink, 0.9 * a))
	c.draw_line(kx * Vector2(-25, -110), kx * Vector2(25, -106), Color(ink, a), 9.0, true)
	for i in 5:
		var bx := -22.0 + float(i) * 11.0
		c.draw_line(kx * Vector2(bx, -108), kx * Vector2(bx + sin(t * 2.0 + float(i)) * 0.8, -92), Color(ink, 0.8 * a), 1.6, true)
	# table shadow
	D.grad(c, Rect2(0, 500, W, 90), Color(ink, 0.0), Color(ink, 0.3 * a))
	D.grad(c, Rect2(0, 590, W, 130), Color(ink, 0.3 * a), Color(ink, 0.55 * a))
	var xf := Transform2D(deg_to_rad(-2.2), Vector2(640, 404))
	var x0 := -580.0
	var mw := 1024.0
	var mh := 256.0
	var top := -mh * 0.5
	var r := lerpf(31.0, 17.0, p)
	var rx := x0 + p * mw
	c.draw_set_transform_matrix(xf)
	c.draw_rect(Rect2(x0 + 8, top + 12, p * mw + r * 2.0, mh), Color(ink, 0.3 * a))
	var tex := _map_tex()
	if tex != null:
		c.draw_texture_rect_region(tex, Rect2(x0, top, p * mw, mh), Rect2(0, 0, p * tex.get_width(), tex.get_height()), Color(1, 1, 1, a))
	else:
		c.draw_rect(Rect2(x0, top, p * mw, mh), Color(UI.PAPER, a))
	c.draw_rect(Rect2(x0, top, p * mw, mh), Color(ink, 0.8 * a), false, 2.0)
	# left rod
	c.draw_rect(Rect2(x0 - 14, top - 14, 16, mh + 28), Color(WOOD, a))
	# the roll
	_roll(c, rx, top - 5.0, r, mh + 10.0, a)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	# Jing Ke's hands, seen from above (his body is below the frame, both
	# forearms come up from it): the LEFT hand flat on the silk pinning the
	# opened end, the RIGHT hand on top of the roll pushing it open. Backs of
	# the hands up, so the thumbs are on the inner sides, towards each other.
	var body := Vector2(400.0, 1150.0)
	var hs := 1.1
	var cloth := Color(0.075, 0.07, 0.075, 1.0)
	var rim := Color(UI.PAPER, 0.3)
	# left hand (plain transform), fingers up-left
	var lk := xf * Vector2(x0 + 96.0, top + mh * 0.8) + Vector2(0.0, sin(t * 1.3) * 0.8)
	var lrot := (lk - body).angle() - 0.45
	var lxf := Transform2D(lrot, Vector2(hs, hs), 0.0, lk)
	var lw := lxf * Vector2(-104.0, 0.0)
	D.blob(c, (Transform2D(0.0, Vector2(6.0, 9.0)) * lxf) * D.pts([-100, -30, -20, -44, 60, -34, 86, 0, 60, 34, 6, 60, -60, 44, -104, 30]), Color(0, 0, 0, 0.22 * a))
	D.hand_back(c, lxf, SKIN, ink, 0.14 + 0.02 * sin(t * 1.3), 0.3)
	D.han_sleeve(c, lw, (body - lw).normalized(), 57.0, 140.0, 420.0, cloth, rim, 0.55, 4, Color(0.66, 0.125, 0.11, 0.75), true)
	# right hand (mirrored transform), knuckles riding on the roll, fingers
	# hooked over its far side; it rocks a little with every palm-width let out
	var ph := p * mw / 44.0
	var rk := xf * Vector2(rx + 5.0 + sin(ph) * 4.0, top + mh * 0.7 + cos(ph) * 2.0)
	var rrot := (rk - body).angle() + 0.6 + cos(ph) * 0.04
	var rxf := Transform2D(rrot, Vector2(hs, -hs), 0.0, rk)
	var rw := rxf * Vector2(-104.0, 0.0)
	D.blob(c, (Transform2D(0.0, Vector2(7.0, 11.0)) * rxf) * D.pts([-100, -30, -20, -44, 44, -30, 50, 26, 6, 56, -60, 44, -104, 30]), Color(0, 0, 0, 0.26 * a))
	D.hand_back(c, rxf, SKIN, ink, lerpf(0.7, 0.86, p) + 0.03 * sin(ph), 1.0)
	D.han_sleeve(c, rw, (body - rw).normalized(), 57.0, 140.0, 420.0, cloth, rim, 0.55, 2)
	# tightening darkness
	var dark := D.ease(t, _dur * 0.3, _dur)
	D.grad(c, Rect2(0, 0, W, 150), Color(ink, 0.5 * dark), Color(ink, 0.0))
	D.grad(c, Rect2(0, 600, W, 120), Color(ink, 0.0), Color(ink, 0.5 * dark))


func _roll(c: CanvasItem, x: float, y: float, r: float, hgt: float, a: float) -> void:
	var w := r * 2.0
	var base := Color(0.87, 0.81, 0.67, a)
	c.draw_rect(Rect2(x, y, w, hgt), base)
	c.draw_rect(Rect2(x, y, w * 0.16, hgt), Color(UI.INK, 0.4 * a))
	c.draw_rect(Rect2(x + w * 0.16, y, w * 0.14, hgt), Color(UI.INK, 0.14 * a))
	c.draw_rect(Rect2(x + w * 0.42, y, w * 0.16, hgt), Color(1, 1, 1, 0.28 * a))
	c.draw_rect(Rect2(x + w * 0.78, y, w * 0.22, hgt), Color(UI.INK, 0.3 * a))
	c.draw_rect(Rect2(x, y, w, hgt), Color(UI.INK, 0.85 * a), false, 2.0)
	c.draw_rect(Rect2(x + r - 7, y - 16, 14, 16), Color(WOOD, a))
	c.draw_rect(Rect2(x + r - 7, y + hgt, 14, 16), Color(WOOD, a))


# ------------------------------------------------------------------ dagger

func _b_dagger() -> void:
	_paint = _p_dagger
	_zoom = 0.05
	_vtext("图穷匕见", 86, Vector2(1118, 138), UI.PAPER, 0.55, 7.0)
	_seal("刺", 50.0, Vector2(1136, 548), 1.5)


func _p_dagger(c: CanvasItem) -> void:
	var t := _t
	var ink := UI.INK
	c.draw_rect(Rect2(-80, -80, W + 160, H + 160), Color(0.075, 0.068, 0.062, 0.95))
	for i in 9:
		var y := 70.0 + float(i) * 76.0
		D.stroke(c, D.pts([-40, y + 60, 500, y + D.h(i) * 30.0, 1320, y - 70]), 26.0 + D.h(i + 4) * 30.0, Color(UI.PAPER, 0.028), 1.0, 0.2, 0.5, i)
	var xf := Transform2D(deg_to_rad(-5.0), Vector2(600, 352))
	c.draw_set_transform_matrix(xf)
	var tex := _map_tex()
	var mr := Rect2(-860, -160, 1280, 320)
	c.draw_rect(Rect2(mr.position + Vector2(10, 16), mr.size), Color(0, 0, 0, 0.5))
	if tex != null:
		c.draw_texture_rect(tex, mr, false)
	else:
		c.draw_rect(mr, UI.PAPER)
	c.draw_rect(mr, Color(ink, 0.9), false, 2.5)
	c.draw_rect(Rect2(418, -176, 20, 352), WOOD)
	c.draw_rect(Rect2(418, -176, 6, 352), Color(1, 1, 1, 0.08))
	c.draw_rect(Rect2(412, -190, 32, 16), WOOD.darkened(0.3))
	c.draw_rect(Rect2(412, 174, 32, 16), WOOD.darkened(0.3))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	# vermilion sweep under the blade
	D.stroke(c, xf * D.pts([-360, 120, -100, 78, 160, 52, 400, 4]), 30.0, Color(UI.VERMILION, 0.92), D.ease_out(t, 0.05 * _k, 0.4 * _k), 0.1, 0.65, 4)
	D.stroke(c, xf * D.pts([-250, 132, 0, 104, 230, 74]), 7.0, Color(UI.VERMILION_BRIGHT, 0.7), D.ease_out(t, 0.15 * _k, 0.5 * _k), 0.1, 0.8, 9)
	# the dagger
	var pop := lerpf(1.3, 1.0, D.ease_out(t, 0.0, 0.28 * _k))
	var L := 500.0
	var dx := xf * Transform2D(PI + deg_to_rad(7.0), Vector2(pop, pop), 0.0, Vector2(352, 36))
	var sh := Transform2D(0.0, Vector2(9, 13)) * dx
	D.stroke(c, PackedVector2Array([sh * Vector2(0, 0), sh * Vector2(L * 0.5, 0), sh * Vector2(L, 0)]), 30.0, Color(0, 0, 0, 0.28), 1.0, 0.2, 0.5)
	var gl := D.seg(t, 0.3 * _k, 1.0 * _k)
	if gl >= 1.0:
		gl = fmod((t - _k) * 0.7, 1.6)
	D.dagger(c, dx, L, gl)
	var tip := dx * Vector2(L, 0)
	var sa := sin(D.seg(t, 0.75 * _k, 1.7 * _k) * PI)
	if sa > 0.01:
		D.star(c, tip + Vector2(8, 2), 30.0 + 60.0 * sa, Color(1, 1, 1, 0.95 * sa), 0.2)
	var fl := 1.0 - D.seg(t, 0.0, 0.34)
	if fl > 0.0:
		c.draw_rect(Rect2(-80, -80, W + 160, H + 160), Color(1, 1, 1, 0.8 * fl))


# ------------------------------------------------------------------ sleeve

func _b_sleeve() -> void:
	_paint = _p_sleeve
	_zoom = 0.03
	_vtext("袖绝", 104, Vector2(1092, 418), UI.INK, 0.95, 3.2)
	_seal("绝", 44.0, Vector2(1030, 606), 2.0)
	_at(0.45, func() -> void: UI.sfx("cloth_tear", -3.0))


func _p_sleeve(c: CanvasItem) -> void:
	var t := _t
	var ink := UI.INK
	var A := Vector2(1010, 30)
	var B := Vector2(270, 690)
	var sd := (B - A).normalized()
	var sn := Vector2(-sd.y, sd.x)
	if sn.x > 0.0:
		sn = -sn  # sn points to the upper-left half
	# the grab: reach → clench → the cloth goes taut → it tears and comes away
	var g := D.ease_out(t, 0.45 * _k, 1.1 * _k)
	var reach := D.ease_out(t, 0.0, 0.3 * _k)
	var clench := D.ease(t, 0.2 * _k, 0.4 * _k)
	var tug := D.ease(t, 0.33 * _k, 0.45 * _k)
	var rip := D.seg(t, 0.45 * _k, 0.58 * _k)
	var pull := g + 0.2 * sin(g * PI)
	var offa := sn * (4.0 - 6.0 * tug * (1.0 - rip) + 24.0 * g)
	var offb := -sn * (4.0 + 6.0 * tug + 36.0 * pull) + sd * 10.0 * g
	var a := _e(0.0, 0.3)
	# lower-right half ground
	var A2 := A - sd * 140.0
	var B2 := B + sd * 140.0
	c.draw_colored_polygon(PackedVector2Array([A2, Vector2(1400, -80), Vector2(1400, 800), B2]), Color(0.74, 0.67, 0.54, 0.8 * a))
	# speed lines in the upper-left half
	for i in 12:
		var ang := lerpf(0.05, 1.25, float(i) / 11.0)
		var d := Vector2(cos(ang), sin(ang))
		var r0 := 260.0 + D.h(i) * 260.0
		var r1 := r0 + 120.0 + D.h(i + 9) * 220.0
		var p1 := Vector2(-40, -20) + d * r1
		if (p1 - A).dot(sn) < 40.0:
			continue
		D.line(c, Vector2(-40, -20) + d * r0 + offa, p1 + offa, 3.0 + D.h(i + 3) * 4.0, Color(ink, 0.3 * a), _e(0.0, 0.5), 0.1, 0.7, i)
	# sleeve axis and edges
	var C0 := Vector2(-80, 150)
	var C1 := Vector2(940, 552)
	var ax := (C1 - C0).normalized()
	var q := Vector2(-ax.y, ax.x)
	var w0 := 84.0
	var w1 := 150.0
	var u0 := C0 - q * w0
	var u1 := C1 - q * w1
	var l0 := C0 + q * w0
	var l1 := C1 + q * w1
	var su: Vector2 = Geometry2D.line_intersects_line(u0, u1 - u0, A, sd)
	var sl: Vector2 = Geometry2D.line_intersects_line(l0, l1 - l0, A, sd)
	var ja := PackedVector2Array()
	var jb := PackedVector2Array()
	for i in 11:
		var f := float(i) / 10.0
		var base := su.lerp(sl, f)
		var z := 0.0 if i == 0 or i == 10 else (6.0 + 22.0 * D.h(i * 7 + 1)) * (1.0 if i % 2 == 0 else 0.25)
		ja.append(base + sn * z * rip + offa)
		jb.append(base - sn * (26.0 - z) * rip * (0.0 if i == 0 or i == 10 else 1.0) + offb)
	var cloth := Color(0.085, 0.075, 0.07, a)
	# king's side
	var pa := PackedVector2Array([u0 + offa])
	pa.append_array(ja)
	pa.append(l0 + offa)
	D.blob(c, pa, cloth, 1, false)
	for i in 4:
		var f := 0.2 + float(i) * 0.2
		var s0 := u0.lerp(l0, f) + offa
		var s1 := su.lerp(sl, f + (D.h(i + 2) - 0.5) * 0.1) + offa + sn * 30.0
		D.stroke(c, PackedVector2Array([s0, s0.lerp(s1, 0.5) + q * 10.0, s1]), 3.0, Color(UI.PAPER, 0.2 * a), 1.0, 0.2, 0.6, i)
	c.draw_polyline(ja, Color(UI.VERMILION, a * rip), 3.5, true)
	# torn piece
	var pb := PackedVector2Array()
	for i in 11:
		pb.append(jb[i])
	pb.append(l1 + offb)
	pb.append(u1 + offb)
	D.blob(c, pb, cloth, 1, false)
	var cu := su.lerp(u1, 0.84) + offb
	var cl := sl.lerp(l1, 0.84) + offb
	c.draw_colored_polygon(PackedVector2Array([cu, u1 + offb, l1 + offb, cl]), Color(UI.VERMILION, a))
	c.draw_line(su.lerp(u1, 0.78) + offb, sl.lerp(l1, 0.78) + offb, Color(UI.GOLD, 0.7 * a), 3.0, true)
	for i in 4:
		var f := 0.18 + float(i) * 0.21
		var s0 := su.lerp(sl, f) + offb - sn * 34.0
		var s1 := u1.lerp(l1, f) + offb - ax * 70.0
		D.stroke(c, PackedVector2Array([s0, s0.lerp(s1, 0.5) - q * 9.0, s1]), 3.0, Color(UI.PAPER, 0.2 * a), 1.0, 0.2, 0.6, i + 5)
	c.draw_polyline(jb, Color(UI.VERMILION, a * rip), 3.5, true)
	# threads
	for i in range(1, 10):
		var th := (1.0 - D.seg(g, 0.3 + D.h(i) * 0.5, 1.0)) * rip
		if th > 0.0:
			c.draw_line(ja[i], jb[i] + sd * (D.h(i + 20) - 0.5) * 30.0, Color(ink, 0.7 * th * a), 1.3, true)
	# Jing Ke's left hand, seen from the back, coming in from his side (lower
	# right): open as it reaches, fingers digging into a fold as it clenches,
	# then wrenching the cloth towards him
	var arm := Vector2(0.64, 0.77).rotated(0.1 * pull - 0.06 * tug)
	var strain := sin(t * 29.0) * 1.4 * (tug * (1.0 - g) + 0.6 * rip * (1.0 - D.seg(t, 1.2 * _k, 2.4 * _k)))
	var hpos := C0.lerp(C1, 0.79) + q * 12.0 + offb + arm * 330.0 * (1.0 - reach) + sn * strain
	var hrot := (-arm).angle() - 0.08 + 0.3 * (1.0 - reach) - 0.1 * tug + 0.16 * pull
	var hx := _xf(hpos, 1.4, hrot)
	# the cloth drawn taut between the fist and the tear
	var taut := tug * (1.0 - 0.55 * g)
	for i in 6:
		var e0 := hx * Vector2(44.0, -40.0 + 16.0 * float(i))
		var e1 := jb[8 - i].lerp(jb[7 - i], 0.5) - sn * 10.0
		var em := e0.lerp(e1, 0.5) + sd * (D.h(i + 31) - 0.5) * 30.0 * (1.0 - taut)
		D.stroke(c, PackedVector2Array([e0, em, e1]), 3.0 + 3.0 * D.h(i + 12), Color(UI.PAPER, (0.1 + 0.2 * taut) * clench * a), clench, 0.25, 0.6, i + 40)
	D.hand_back(c, hx, SKIN, ink, lerpf(0.12, 0.8, clench) + 0.05 * tug, D.ease(clench, 0.15, 1.0) * (1.0 + 0.8 * tug))
	# the fold of cloth bunched up in the grip, swallowing the finger tips and
	# pinched between the thumb and the side of the forefinger
	if clench > 0.02:
		var lump := Color(0.135, 0.12, 0.11, clench * a)
		D.blob(c, hx * D.pts([27, -46, 42, -54, 56, -36, 50, -12, 60, 12, 54, 38, 44, 58, 22, 63, 6, 56, 15, 45, 30, 40, 36, 30, 31, 19, 38, 10, 33, -1, 37, -10, 29, -20, 33, -30]), lump, 4)
		for i in 5:
			var b0 := hx * Vector2(41.0 + 5.0 * D.h(i + 60), -38.0 + 19.0 * float(i))
			var b1 := hx * Vector2(62.0 + 8.0 * D.h(i + 61), -47.0 + 23.0 * float(i))
			D.line(c, b0, b1, 3.4, Color(UI.PAPER, 0.36 * clench * a), 1.0, 0.3, 0.6, i + 50)
	D.han_sleeve(c, hx * Vector2(-104.0, 0.0), arm, 86.0, 170.0, 420.0, Color(0.07, 0.062, 0.058, 1.0), Color(UI.PAPER, 0.28), 0.4, 5,
		Color(UI.INK_GREY, 0.9))
	# the dagger, raised in his RIGHT hand (mirrored transform): a fist seen
	# from the back, knuckles up; the hilt lies slanted across the palm, the
	# blade leaves on the thumb side, the ring pommel shows past the little
	# finger and the thumb is clamped on the hilt just behind the guard
	var shake := sin(t * 31.0) * 1.5 * (1.0 - D.seg(t, 0.0, 1.2))
	var rise := D.ease_out(t, 0.0, 0.35 * _k)
	var darm := Vector2(0.72, 0.69)
	var hs := 0.95
	var dk := Vector2(1205, 230 + shake) + darm * 140.0 * (1.0 - rise)
	var rhx := Transform2D(deg_to_rad(252.0), Vector2(hs, -hs), 0.0, dk)
	var DL := 400.0
	var slant := deg_to_rad(20.0)
	var bdir := rhx.basis_xform(Vector2(sin(slant), cos(slant))).normalized()
	var guard := rhx * Vector2(8.0 + 60.0 * tan(slant), 60.0)
	var dxf := Transform2D(bdir.angle(), Vector2(1.0, -1.0), 0.0, guard - bdir * 0.265 * DL)
	var gl := D.seg(t, 0.25 * _k, 0.9 * _k)
	D.dagger(c, dxf, DL, gl if gl < 1.0 else -1.0, 1.0, a)
	D.hand_back(c, rhx, SKIN, ink, 1.0, 2.0)
	D.han_sleeve(c, rhx * Vector2(-104.0, 0.0), darm, 54.0, 120.0, 320.0, Color(0.07, 0.062, 0.058, 1.0), Color(UI.PAPER, 0.28), 0.3, 7,
		Color(UI.INK_GREY, 0.9))
	# gutter
	D.line(c, A2, B2, 20.0, Color(ink, 0.97), D.ease_out(t, 0.0, 0.3 * _k), 0.02, 0.06, 2)
	# ink flecks from the tear
	for i in 14:
		var ph := D.seg(t, 0.45 * _k + D.h(i) * 0.1, 0.45 * _k + 0.5 + D.h(i + 5) * 0.6)
		if ph <= 0.0 or ph >= 1.0:
			continue
		var org := su.lerp(sl, D.h(i * 3 + 1))
		var dir := (sn if i % 2 == 0 else -sn).rotated((D.h(i + 11) - 0.5) * 1.6)
		D.disc(c, org + dir * (30.0 + 150.0 * D.h(i + 2)) * ph, (2.0 + 4.0 * D.h(i + 8)) * (1.0 - ph), Color(ink, 0.9 * (1.0 - ph)))


# ------------------------------------------------------------------ pillar

func _b_pillar() -> void:
	_paint = _p_pillar
	_blot(Vector2(330, 380), Vector2(820, 560), Color(UI.INK, 0.11), 3.0, 0.0, 2.5, 0.3, 1.0)
	_blot(Vector2(856, 340), Vector2(520, 520), Color(UI.VERMILION, 0.1), 8.0, 0.1, 2.0, 0.1, 0.9)
	_vtext("不中，中铜柱", 58, Vector2(196, 128), UI.INK, 0.7, 4.5)
	_seal("柱", 44.0, Vector2(203, 540), 2.4)
	_at(0.1, func() -> void: UI.sfx("pillar_hit", -4.0))


func _p_pillar(c: CanvasItem) -> void:
	var t := _t
	var ink := UI.INK
	var a := _e(0.0, 0.3)
	var px0 := 772.0
	var px1 := 1012.0
	var body := PackedVector2Array()
	var y := -40.0
	while y <= H + 40.0:
		body.append(Vector2(px0 + (D.n1(y / 34.0, 2) - 0.5) * 7.0, y))
		y += 20.0
	y = H + 40.0
	while y >= -40.0:
		body.append(Vector2(px1 + (D.n1(y / 34.0, 5) - 0.5) * 7.0, y))
		y -= 20.0
	D.blob(c, body, Color(0.125, 0.1, 0.082, 0.97 * a), 1, false)
	c.draw_rect(Rect2(px0 + 44, -40, 52, H + 80), Color(UI.GOLD, 0.09 * a))
	c.draw_rect(Rect2(px0 + 62, -40, 12, H + 80), Color(UI.GOLD_PALE, 0.08 * a))
	c.draw_rect(Rect2(px1 - 46, -40, 46, H + 80), Color(0, 0, 0, 0.3 * a))
	for ry: float in [118.0, 132.0, 596.0, 610.0]:
		D.line(c, Vector2(px0 - 4, ry), Vector2(px1 + 4, ry + 2), 4.0, Color(UI.GOLD, 0.5 * a), 1.0, 0.05, 0.1, int(ry))
	# coiled motif
	for i in 3:
		var cy := 210.0 + float(i) * 150.0
		var sp := PackedVector2Array()
		for j in 14:
			var th := float(j) * 0.55 + float(i)
			var rr := 34.0 - float(j) * 2.0
			sp.append(Vector2(930 + cos(th) * rr * 1.2, cy + sin(th) * rr + float(j) * 2.0))
		D.stroke(c, sp, 4.0, Color(UI.GOLD, 0.2 * a), 1.0, 0.1, 0.5, i, 3)
	var I := Vector2(852, 342)
	var tq := maxf(t - 0.1, 0.0)
	var quiver := 0.075 * exp(-1.7 * tq) * sin(tq * 36.0)
	var L := 380.0
	var hit := D.seg(t, 0.0, 0.1)
	# flight trails
	var tr := (1.0 - D.ease(t, 0.3, 1.6)) * a
	for i in 4:
		var oy := -30.0 + float(i) * 22.0
		D.stroke(c, D.pts([-60, 470 + oy * 1.5, 250, 420 + oy, I.x - L * 0.9, I.y + 70 + oy * 0.6]), 3.0 + D.h(i) * 4.0, Color(ink, 0.4 * tr), hit, 0.3, 0.5, i)
	# cracks
	var ck := D.ease_out(t, 0.1, 0.55)
	for i in 8:
		var ang := float(i) * TAU / 8.0 + D.h(i + 3) * 0.6
		var ln := 46.0 + D.h(i + 12) * 96.0
		var d := Vector2(cos(ang), sin(ang) * 1.25)
		var p1 := I + d * ln * 0.45 + d.orthogonal() * (D.h(i + 30) - 0.5) * 26.0
		var p2 := I + d * ln
		if p2.x < px0 + 6.0:
			p2.x = px0 + 6.0
		p1.x = maxf(p1.x, px0 + 4.0)
		D.stroke(c, PackedVector2Array([I, p1, p2]), 3.4, Color(UI.GOLD_PALE, 0.9 * a), ck, 0.02, 0.8, i, 1)
		if i % 3 == 0:
			D.stroke(c, PackedVector2Array([p1, p1 + d.rotated(0.9) * ln * 0.4]), 2.0, Color(UI.GOLD_PALE, 0.7 * a), D.seg(ck, 0.5, 1.0), 0.02, 0.8, i, 1)
	D.disc(c, I, 10.0, Color(0, 0, 0, a))
	# the dagger, quivering
	var dxf := Transform2D(deg_to_rad(-13.0) + quiver, I) * Transform2D(0.0, Vector2(-L * 0.84, 0))
	if absf(quiver) > 0.004:
		for gk in 2:
			var gq := quiver * (1.6 + float(gk) * 0.9)
			var gxf := Transform2D(deg_to_rad(-13.0) - gq, I) * Transform2D(0.0, Vector2(-L * 0.84, 0))
			D.dagger(c, gxf, L, -1.0, 0.84, 0.16 * a)
	D.dagger(c, dxf, L, fmod(t * 0.6, 1.8), 0.84, a)
	# impact ring + sparks
	var rp := D.seg(t, 0.08, 0.6)
	if rp > 0.0 and rp < 1.0:
		c.draw_arc(I, 16.0 + 190.0 * rp, 0.0, TAU, 48, Color(UI.PAPER, 0.6 * (1.0 - rp)), 3.0 * (1.0 - rp) + 0.5, true)
	for i in 22:
		var ph := D.seg(t, 0.08 + D.h(i) * 0.08, 0.5 + D.h(i + 7) * 0.9)
		if ph <= 0.0 or ph >= 1.0:
			continue
		var ang := PI + (D.h(i * 3 + 2) - 0.5) * 2.6
		var spd := 120.0 + D.h(i + 40) * 280.0
		var pos := I + Vector2(cos(ang), sin(ang)) * spd * ph + Vector2(0, 150.0) * ph * ph
		var vel := (Vector2(cos(ang), sin(ang)) * spd + Vector2(0, 300.0) * ph).normalized()
		var col := UI.VERMILION_BRIGHT if i % 3 == 0 else UI.GOLD_PALE
		c.draw_line(pos, pos - vel * (10.0 + 14.0 * (1.0 - ph)), Color(col, (1.0 - ph) * a), 2.4, true)


# ------------------------------------------------------------------ wuyang_fall

func _b_wuyang_fall() -> void:
	_paint = _p_wuyang_fall
	_zoom = 0.025
	_blot(Vector2(700, 624), Vector2(620, 110), Color(UI.INK, 0.2), 5.0, 0.2, 5.0, 0.2, 1.0, {"soft": 0.5})
	_vtext("……", 40, Vector2(1066, 286), UI.INK_GREY, _dur * 0.45 / _k, 1.5)


func _p_wuyang_fall(c: CanvasItem) -> void:
	var t := _t
	var ink := UI.INK
	var u := D.ease(t, 0.0, _dur)
	var a := D.ease(t, 0.0, 0.5)
	c.draw_rect(Rect2(-80, -80, W + 160, H + 160), Color(0.975, 0.96, 0.92, 0.74))
	D.stroke(c, D.pts([250, 628, 600, 622, 1080, 630]), 3.0, Color(ink, 0.22 * a), 1.0, 0.3, 0.5)
	var lin := t / _dur
	var fx := _xf(Vector2(704, 372 + 64.0 * lin), 2.5, lerpf(-0.38, -1.0, lin))
	D.falling(c, fx, Color(ink, 0.96 * a))
	# the spear, leaving his hand
	var sc := Vector2(372 - 70.0 * lin, 250 - 26.0 * lin)
	var sa := lerpf(-1.05, -0.5, lin)
	var sdv := Vector2(cos(sa), sin(sa))
	var s0 := sc - sdv * 200.0
	var s1 := sc + sdv * 200.0
	c.draw_line(s0, s1, Color(ink, 0.92 * a), 5.0, true)
	D.leaf(c, s1 + sdv * 18.0, sa, 26.0, Color(ink, 0.95 * a))
	D.stroke(c, PackedVector2Array([s1 - sdv * 6.0, s1 - sdv * 10.0 + Vector2(6, 22), s1 - sdv * 4.0 + Vector2(2, 44 + 4.0 * sin(t * 2.0))]), 6.0, Color(UI.VERMILION, 0.85 * a), 1.0, 0.1, 0.7)
	# a few slow drops
	for i in 6:
		var dp := Vector2(520 + D.h(i) * 300.0, 200 + D.h(i + 4) * 160.0 + 46.0 * lin * (0.5 + D.h(i + 9)))
		D.disc(c, dp, 2.0 + D.h(i + 2) * 3.0, Color(ink, 0.5 * a))
	c.draw_rect(Rect2(-80, -80, W + 160, H + 160), Color(1, 1, 1, 0.5 * (1.0 - D.seg(t, 0.0, 0.5)) + 0.0 * u))


# ------------------------------------------------------------------ moon_sit

func _b_moon_sit() -> void:
	_paint = _p_moon_sit
	_zoom = 0.02


func _p_moon_sit(c: CanvasItem) -> void:
	var t := _t
	var a := D.ease(t, 0.0, 0.6)
	D.grad(c, Rect2(-80, -80, W + 160, 482), Color(0.11, 0.14, 0.19, 0.96), Color(0.31, 0.37, 0.43, 0.7))
	D.grad(c, Rect2(-80, 402, W + 160, 400), Color(0.25, 0.3, 0.36, 0.78), Color(0.08, 0.1, 0.13, 0.95))
	var moon := Vector2(868, 198)
	var mc := Color(0.975, 0.95, 0.86)
	for i in 14:
		D.disc(c, moon, 78.0 + float(i) * 11.0, Color(mc, 0.022 * a))
	D.disc(c, moon, 72.0, Color(mc, a))
	D.disc(c, moon + Vector2(-18, -10), 20.0, Color(0.8, 0.8, 0.74, 0.12 * a))
	D.disc(c, moon + Vector2(22, 24), 13.0, Color(0.8, 0.8, 0.74, 0.1 * a))
	# a wisp of cloud
	var wx := 700.0 + t * 5.0
	D.stroke(c, D.pts([wx - 60, 236, wx + 120, 226, wx + 300, 232, wx + 430, 222]), 16.0, Color(0.13, 0.16, 0.21, 0.5 * a), 1.0, 0.4, 0.6, 3)
	D.ridge(c, -80, W + 80, 404, 58, 5, Color(0.06, 0.075, 0.1, 0.8 * a), 1.0, 40.0)
	c.draw_line(Vector2(-80, 404), Vector2(W + 80, 404), Color(mc, 0.16 * a), 1.0)
	# the long reflection
	for i in 36:
		var f := float(i) / 36.0
		var y := 412.0 + f * 250.0
		var wdt := (10.0 + 70.0 * D.h(i * 3 + 1)) * (0.45 + f * 1.2)
		var x := moon.x + sin(t * 0.7 + float(i) * 1.3) * 3.0 * (1.0 + f * 3.0) + (D.h(i + 60) - 0.5) * 22.0 * f
		var al := 0.6 * (1.0 - f * 0.7) * (0.62 + 0.38 * sin(t * 1.1 + float(i) * 2.1))
		c.draw_line(Vector2(x - wdt, y), Vector2(x + wdt, y), Color(mc, al * a), 1.6 + f * 1.6, true)
	var dark := Color(0.035, 0.036, 0.042, 0.985 * a)
	D.blob(c, D.pts([-80, 800, -80, 566, 140, 570, 330, 586, 520, 602, 700, 642, 810, 700, 840, 800]), dark)
	for i in 8:
		var rx := 40.0 + float(i) * 27.0 + D.h(i + 5) * 14.0
		var sway := 10.0 + 3.0 * sin(t * 0.6 + float(i))
		var rh := 60.0 + D.h(i + 31) * 80.0
		D.stroke(c, D.pts([rx, 574, rx + sway * 0.3, 574 - rh * 0.6, rx + sway * 1.5, 574 - rh]), 3.2, dark, 1.0, 0.05, 0.8, i)
	var fx := _xf(Vector2(404, 596), 1.22)
	D.seated_back(c, fx, dark)
	# rim light from the moon
	D.stroke(c, fx * D.pts([12, -78, 26, -60, 38, -28, 46, -2]), 1.6, Color(mc, 0.4 * a), 1.0, 0.2, 0.4)
	c.draw_arc(fx * Vector2(1, -93), 13.0 * 1.22, -1.1, 0.6, 10, Color(mc, 0.4 * a), 1.4, true)
	# wine jar and the zhu
	var jx := _xf(Vector2(482, 604), 1.25)
	D.blob(c, jx * D.pts([-10, 0, -15, -11, -10, -24, -4, -28, -5, -35, 5, -35, 4, -28, 10, -24, 15, -11, 10, 0]), dark, 4)
	c.draw_arc(jx * Vector2(0, -13), 14.0 * 1.25, -1.2, 0.3, 8, Color(mc, 0.34 * a), 1.4, true)
	D.blob(c, D.pts([236, 574, 240, 562, 334, 566, 340, 574, 336, 582, 238, 580]), dark, 3)
	c.draw_line(Vector2(242, 562), Vector2(334, 566), Color(mc, 0.42 * a), 1.4, true)
	c.draw_line(Vector2(244, 566), Vector2(332, 570), Color(mc, 0.18 * a), 1.0, true)


# ------------------------------------------------------------------ seasons

func _b_seasons() -> void:
	_paint = Callable()
	_zoom = 0.0
	for i in 4:
		var s := Control.new()
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.clip_contents = true
		s.position = Vector2(76.0 + float(i) * 289.0, 86.0)
		s.size = Vector2(261.0, 548.0)
		s.draw.connect(_p_season.bind(s, i))
		_over.add_child(s)
		_strips.append(s)
		_at(0.1 + float(i) * _dur * 0.13 / _k, func() -> void: UI.sfx("page_turn", -9.0, 1.0 + float(i) * 0.06))


func _p_season(c: Control, i: int) -> void:
	var t := _t
	var ink := UI.INK
	var w := c.size.x
	var hh := c.size.y
	var t0 := 0.1 * _k + float(i) * _dur * 0.13
	var a := D.ease(t, t0, t0 + 0.7)
	if a <= 0.0:
		return
	var slide := (1.0 - D.ease_out(t, t0, t0 + 0.9)) * 26.0
	var tints := [Color(0.62, 0.72, 0.5, 0.2), Color(0.42, 0.58, 0.44, 0.24), Color(0.8, 0.55, 0.26, 0.2), Color(0.36, 0.41, 0.49, 0.42)]
	c.draw_rect(Rect2(0, 0, w, hh), Color(0.95, 0.93, 0.86, 0.55 * a))
	c.draw_rect(Rect2(0, 0, w, hh), Color(tints[i], tints[i].a * a))
	var pan := t * 5.0 + slide
	var snow := Color(0.975, 0.97, 0.95, a)
	D.ridge(c, -10, w + 10, 306, 150, 5, Color(ink, 0.17 * a), 0.0, 300.0 + pan * 0.5, 0.6, 8.0)
	D.ridge(c, -10, w + 10, 310, 70, 9, Color(ink, 0.3 * a), 0.1, 100.0 + pan, 0.6, 8.0)
	if i == 3:
		D.ridge(c, -10, w + 10, 306, 150, 5, Color(snow, 0.5 * a), 0.0, 300.0 + pan * 0.5, 0.6, 8.0)
		c.draw_rect(Rect2(0, 310, w, 140), Color(snow, 0.45 * a))
	for j in 7:
		var y := 326.0 + float(j) * 16.0
		var x0 := -40.0 + D.h(j * 5 + i) * 120.0 - fmod(pan * (1.0 + float(j) * 0.2), 40.0)
		D.stroke(c, D.pts([x0, y, x0 + 90, y + 2, x0 + 150 + D.h(j) * 120.0, y]), 2.2, Color(ink, (0.12 if i == 3 else 0.26) * a), 1.0, 0.2, 0.6, j)
	var ox := -slide
	var bank := D.pts([-20, hh + 30, -20, 446, 60, 432, 150, 444, 230, 462, 290, 480, 290, hh + 30])
	for k in bank.size():
		bank[k].x += ox
	if i == 3:
		var cap := PackedVector2Array(bank)
		for k in cap.size():
			cap[k].y -= 9.0
		D.blob(c, cap, snow)
		for k in bank.size():
			bank[k].y += 8.0
	D.blob(c, bank, Color(ink, 0.92 * a))
	# the same willow in every strip
	var tx := 66.0 + ox
	var trunk := D.pts([tx + 6, 452, tx - 4, 340, tx + 16, 236, tx + 2, 150, tx + 14, 96])
	var br := [D.pts([tx + 16, 236, tx + 70, 186, tx + 128, 172, tx + 176, 180]),
		D.pts([tx + 2, 150, tx + 50, 112, tx + 112, 104, tx + 160, 116]),
		D.pts([tx - 2, 330, tx + 44, 300, tx + 84, 296]),
		D.pts([tx + 8, 190, tx - 30, 150, tx - 60, 146])]
	D.stroke(c, trunk, 17.0, Color(ink, 0.93 * a), 1.0, 0.02, 0.75, 1)
	for b: PackedVector2Array in br:
		D.stroke(c, b, 6.0, Color(ink, 0.9 * a), 1.0, 0.02, 0.8, 2)
		if i == 3:
			var sb := PackedVector2Array(b)
			for k in sb.size():
				sb[k].y -= 4.0
			D.stroke(c, sb, 4.0, snow, 1.0, 0.2, 0.5, 3)
	var counts := [18, 34, 10, 0]
	var cols := [Color(0.36, 0.5, 0.3, 0.8), Color(0.17, 0.3, 0.2, 0.88), Color(0.56, 0.38, 0.16, 0.75), ink]
	var n: int = counts[i]
	for j in n:
		var b: PackedVector2Array = br[j % 4]
		var bs := D.cr(b, 4)
		var an: Vector2 = bs[int(D.h(j * 7 + 2) * float(bs.size() - 1))]
		var ln := (70.0 + D.h(j * 3 + 5) * 90.0) * (1.25 if i == 1 else (0.75 if i == 2 else 1.0))
		var sway := sin(t * 1.3 + float(j) * 0.9) * 7.0 + 5.0
		D.stroke(c, PackedVector2Array([an, an + Vector2(sway * 0.3 + 2.0, ln * 0.5), an + Vector2(sway + 6.0, ln)]), 2.2 if i == 1 else 1.7,
			Color(cols[i], cols[i].a * a), 1.0, 0.05, 0.6, j, 4)
		if i == 0 and j % 2 == 0:
			D.leaf(c, an + Vector2(sway * 0.6 + 4.0, ln * 0.7), 1.2, 4.0, Color(0.45, 0.6, 0.32, 0.9 * a))
	if i == 0:
		# swallows
		for j in 2:
			var sp := Vector2(150.0 + float(j) * 44.0 + sin(t * 0.8) * 10.0 - pan * 0.6, 70.0 + float(j) * 26.0)
			D.stroke(c, PackedVector2Array([sp + Vector2(-12, -5), sp, sp + Vector2(12, -7)]), 3.0, Color(ink, 0.85 * a), 1.0, 0.3, 0.5, j, 3)
	elif i == 1:
		for j in 20:
			var rx := 96.0 + float(j) * 9.0 + D.h(j + 3) * 6.0 + ox
			var rh := 50.0 + D.h(j + 13) * 80.0
			var sway := 5.0 + 4.0 * sin(t * 1.5 + float(j))
			D.stroke(c, D.pts([rx, 462, rx + sway * 0.3, 462 - rh * 0.6, rx + sway * 1.4, 462 - rh]), 2.8, Color(0.14, 0.26, 0.17, 0.9 * a), 1.0, 0.05, 0.8, j, 4)
	elif i == 2:
		for j in 30:
			var b: PackedVector2Array = br[j % 4]
			var bs := D.cr(b, 4)
			var an: Vector2 = bs[int(D.h(j * 11 + 1) * float(bs.size() - 1))]
			var off := Vector2((D.h(j * 5) - 0.5) * 44.0, (D.h(j * 9) - 0.3) * 40.0)
			var col := UI.VERMILION if j % 3 != 0 else Color(0.72, 0.42, 0.14)
			D.leaf(c, an + off, D.h(j) * 6.0, 5.0 + D.h(j + 2) * 4.0, Color(col, 0.9 * a))
		for j in 9:
			var ph := fmod(t * 0.16 * (0.7 + D.h(j)) + D.h(j * 7), 1.0)
			var lp := Vector2(40.0 + D.h(j * 3) * 200.0 + 30.0 * sin(ph * 7.0 + float(j)), 120.0 + ph * 340.0)
			D.leaf(c, lp, t * 2.0 + float(j), 5.5, Color(UI.VERMILION, 0.9 * a * sin(ph * PI)))
		for j in 8:
			var rx := 150.0 + float(j) * 14.0 + ox
			var rh := 46.0 + D.h(j + 13) * 50.0
			D.stroke(c, D.pts([rx, 470, rx + 3, 470 - rh * 0.6, rx + 10, 470 - rh]), 2.2, Color(0.4, 0.3, 0.18, 0.85 * a), 1.0, 0.05, 0.8, j, 4)
			D.leaf(c, Vector2(rx + 13, 466 - rh), -1.0, 9.0, Color(0.93, 0.9, 0.8, 0.95 * a))
	else:
		for j in 46:
			var ph := fmod(t * 0.12 * (0.6 + D.h(j)) + D.h(j * 7), 1.0)
			var sp := Vector2(D.h(j * 3) * w + 14.0 * sin(ph * 6.0 + float(j)), ph * hh)
			D.disc(c, sp, 1.6 + D.h(j + 4) * 2.2, Color(snow, 0.95 * a))
	# season character + border
	var names := ["春", "夏", "秋", "冬"]
	var f := UI.font("title")
	c.draw_string(f, Vector2(w - 62.0, 62.0), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(ink, 0.95 * a))
	c.draw_rect(Rect2(w - 30.0, 74.0, 12, 12), Color(UI.VERMILION, 0.9 * a))
	c.draw_rect(Rect2(1.5, 1.5, w - 3.0, hh - 3.0), Color(ink, 0.85 * a), false, 3.0)


# ------------------------------------------------------------------ generic

func _b_generic() -> void:
	_paint = _p_generic
	_blot(Vector2(640, 360), Vector2(900, 620), Color(UI.INK, 0.1), 2.0, 0.0, 3.0, 0.2, 1.0)
	_at(0.05, func() -> void: UI.sfx("brush_stroke", -6.0))


func _p_generic(c: CanvasItem) -> void:
	var t := _t
	var ink := UI.INK
	D.ridge(c, -20, W + 20, 470, 190, 21, Color(ink, 0.14 * _e(0.0, 0.6)), 0.0, t * 6.0)
	D.ridge(c, -20, W + 20, 500, 120, 27, Color(ink, 0.3 * _e(0.1, 0.8)), 0.0, t * 11.0)
	var ring := PackedVector2Array()
	for i in 25:
		var th := -2.0 + float(i) / 24.0 * TAU * 0.96
		var rr := 170.0 + sin(float(i) * 0.5) * 5.0
		ring.append(Vector2(640, 330) + Vector2(cos(th), sin(th)) * rr)
	D.stroke(c, ring, 30.0, Color(ink, 0.92), D.ease(t, 0.1 * _k, 1.3 * _k), 0.08, 0.5, 5, 4)
	D.disc(c, Vector2(760, 250), 12.0, Color(UI.VERMILION, _e(1.2, 1.6)))
	for i in 6:
		var y := 540.0 + float(i) * 18.0
		var x0 := 120.0 + D.h(i) * 500.0 - fmod(t * 8.0, 60.0)
		D.stroke(c, D.pts([x0, y, x0 + 200, y + 2, x0 + 460, y]), 2.6, Color(ink, 0.22), _e(0.3, 1.2), 0.2, 0.6, i)

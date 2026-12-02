extends RefCounted
## InkDraw — procedural ink-brush drawing helpers (static only) shared by the
## ink panels, the journey map and the story minigames.
##
##   const D = preload("res://game/stage/panels/InkDraw.gd")
##   func _draw(): D.stroke(self, PackedVector2Array([a, b, c]), 14.0, UI.INK, t)
##
## Everything draws into the CanvasItem passed as `ci` and must be called from
## its _draw() (or a handler of its `draw` signal).

const UI = preload("res://game/ui/UITheme.gd")

const STEEL := Color(0.86, 0.88, 0.86)
const STEEL_DARK := Color(0.56, 0.60, 0.61)


static func h(i: int) -> float:
	return UI.hash01(i)


## Smooth 1D value noise in 0..1.
static func n1(x: float, sd: int = 0) -> float:
	var i := int(floor(x))
	var f := x - float(i)
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(h(i + sd * 131), h(i + 1 + sd * 131), f)


static func seg(t: float, a: float, b: float) -> float:
	if b <= a:
		return 1.0 if t >= b else 0.0
	return clampf((t - a) / (b - a), 0.0, 1.0)


static func ease(t: float, a: float, b: float) -> float:
	var x := seg(t, a, b)
	return x * x * (3.0 - 2.0 * x)


static func ease_out(t: float, a: float, b: float) -> float:
	var x := 1.0 - seg(t, a, b)
	return 1.0 - x * x * x


static func pts(arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var i := 0
	while i + 1 < arr.size():
		out.append(Vector2(float(arr[i]), float(arr[i + 1])))
		i += 2
	return out


static func tf(xf: Transform2D, p: PackedVector2Array) -> PackedVector2Array:
	return xf * p


## Catmull-Rom resampling.
static func cr(p: PackedVector2Array, per: int = 6, closed: bool = false) -> PackedVector2Array:
	var n := p.size()
	var out := PackedVector2Array()
	if n < 3:
		if n == 2:
			for j in 9:
				out.append(p[0].lerp(p[1], float(j) / 8.0))
			return out
		return p
	var last := n if closed else n - 1
	for i in last:
		var p0: Vector2 = p[(i - 1 + n) % n] if closed else p[maxi(i - 1, 0)]
		var p1: Vector2 = p[i]
		var p2: Vector2 = p[(i + 1) % n] if closed else p[mini(i + 1, n - 1)]
		var p3: Vector2 = p[(i + 2) % n] if closed else p[mini(i + 2, n - 1)]
		for j in per:
			var t := float(j) / float(per)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	if not closed:
		out.append(p[n - 1])
	return out


static func _tri(ci: CanvasItem, idx: PackedInt32Array, p: PackedVector2Array, cols: PackedColorArray) -> void:
	if idx.size() < 3:
		return
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, p, cols)


## A brush stroke along `p` (smoothed), `w` wide at full pressure, drawn up to
## fraction `t` of its length. `head`/`tail` are the fractions over which the
## pressure builds up / lifts off.
static func stroke(ci: CanvasItem, p: PackedVector2Array, w: float, col: Color, t: float = 1.0,
		head: float = 0.12, tail: float = 0.45, sd: int = 0, per: int = 6) -> void:
	if t <= 0.0 or p.size() < 2 or col.a <= 0.003:
		return
	var sp := cr(p, per)
	var n := sp.size()
	var total := 0.0
	for i in range(1, n):
		total += sp[i].distance_to(sp[i - 1])
	if total < 0.01:
		return
	var cut := total * minf(t, 1.0)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var acc := 0.0
	var fsd := float(sd)
	for i in n:
		var pt: Vector2 = sp[i]
		var stop := false
		if i > 0:
			var d := sp[i].distance_to(sp[i - 1])
			if acc + d >= cut and t < 1.0:
				pt = sp[i - 1].lerp(sp[i], (cut - acc) / maxf(d, 0.001))
				acc = cut
				stop = true
			else:
				acc += d
		var s := acc / total
		var dir: Vector2 = (sp[mini(i + 1, n - 1)] - sp[maxi(i - 1, 0)]).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		var pr := lerpf(0.32, 1.0, smoothstep(0.0, maxf(head, 0.001), s))
		pr *= lerpf(1.0, 0.08, smoothstep(1.0 - tail, 1.0, s))
		pr *= 1.0 + 0.1 * sin(s * 23.0 + fsd * 1.7) + 0.05 * sin(s * 61.0 + fsd)
		var hw := maxf(0.5 * w * pr, 0.35)
		left.append(pt + nrm * hw)
		right.append(pt - nrm * hw)
		if stop:
			break
	var m := left.size()
	if m < 2:
		return
	var verts := PackedVector2Array()
	verts.append_array(left)
	verts.append_array(right)
	var idx := PackedInt32Array()
	for i in m - 1:
		idx.append_array(PackedInt32Array([i, i + 1, m + i + 1, i, m + i + 1, m + i]))
	_tri(ci, idx, verts, PackedColorArray([col]))
	var ec := Color(col, col.a * 0.55)
	ci.draw_polyline(left, ec, 1.0, true)
	ci.draw_polyline(right, ec, 1.0, true)
	if col.a > 0.9 and w > 5.0:
		ci.draw_circle(sp[0], (left[0] - right[0]).length() * 0.5, col, true, -1.0, true)


static func line(ci: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color, t: float = 1.0,
		head: float = 0.1, tail: float = 0.5, sd: int = 0) -> void:
	var mid := a.lerp(b, 0.5) + (b - a).orthogonal().normalized() * (h(sd + 5) - 0.5) * (b - a).length() * 0.04
	stroke(ci, PackedVector2Array([a, mid, b]), w, col, t, head, tail, sd, 5)


## Filled soft-cornered shape through the given control points.
static func blob(ci: CanvasItem, p: PackedVector2Array, col: Color, per: int = 5, smooth: bool = true) -> void:
	var sp := cr(p, per, true) if smooth else p
	if sp.size() < 3:
		return
	var idx := Geometry2D.triangulate_polygon(sp)
	if idx.is_empty():
		return
	_tri(ci, idx, sp, PackedColorArray([col]))
	var loop := PackedVector2Array(sp)
	loop.append(sp[0])
	ci.draw_polyline(loop, Color(col, col.a * 0.6), 1.0, true)


static func disc(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c, r, col, true, -1.0, true)


## Vertical gradient rectangle.
static func grad(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	var p := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	_tri(ci, PackedInt32Array([0, 1, 2, 0, 2, 3]), p, PackedColorArray([top, top, bottom, bottom]))


## Mountain ridge silhouette: solid `col` at the crest fading to `base_a` alpha
## at `base_y` (mist at the foot).
static func ridge(ci: CanvasItem, x0: float, x1: float, base_y: float, height: float, sd: int, col: Color,
		base_a: float = 0.0, ox: float = 0.0, scale_x: float = 1.0, step: float = 14.0) -> void:
	var p := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var bc := Color(col, col.a * base_a)
	var x := x0
	var k := 0
	var crest := PackedVector2Array()
	while x <= x1 + step:
		var u := (x + ox) / scale_x
		var e := 0.55 * n1(u / 190.0, sd) + 0.3 * n1(u / 67.0, sd + 3) + 0.15 * n1(u / 21.0, sd + 7)
		e = pow(e, 1.35)
		var top := Vector2(x, base_y - height * e)
		p.append(top)
		p.append(Vector2(x, base_y))
		crest.append(top)
		cols.append(col)
		cols.append(bc)
		if k > 0:
			var b := k * 2
			idx.append_array(PackedInt32Array([b - 2, b, b + 1, b - 2, b + 1, b - 1]))
		k += 1
		x += step
	_tri(ci, idx, p, cols)
	ci.draw_polyline(crest, Color(col, col.a * 0.7), 1.2, true)


static func leaf(ci: CanvasItem, pos: Vector2, rot: float, sz: float, col: Color) -> void:
	var xf := Transform2D(rot, pos)
	var p := PackedVector2Array([Vector2(-sz, 0), Vector2(-sz * 0.2, -sz * 0.42), Vector2(sz, 0), Vector2(-sz * 0.2, sz * 0.42)])
	p = xf * p
	_tri(ci, PackedInt32Array([0, 1, 2, 0, 2, 3]), p, PackedColorArray([col]))


## Ragged letterbox bar (top if `top` else bottom) of thickness `th`.
static func bar(ci: CanvasItem, w: float, y: float, th: float, top: bool, col: Color, sd: int) -> void:
	var p := PackedVector2Array()
	var idx := PackedInt32Array()
	var x := -20.0
	var k := 0
	var sgn := 1.0 if top else -1.0
	while x <= w + 40.0:
		var e := (n1(x / 90.0, sd) - 0.5) * 16.0 + (n1(x / 9.0, sd + 2) - 0.5) * 5.0
		p.append(Vector2(x, y - sgn * 60.0))
		p.append(Vector2(x, y + sgn * (th + e)))
		if k > 0:
			var b := k * 2
			idx.append_array(PackedInt32Array([b - 2, b, b + 1, b - 2, b + 1, b - 1]))
		k += 1
		x += 12.0
	_tri(ci, idx, p, PackedColorArray([col]))


# ------------------------------------------------------------------ props

## A bronze dagger pointing along +x of `xf`, hilt end at the origin, total
## length L. `glint` 0..1 runs a cold highlight along the blade (<0 none).
## `cut` < 1 truncates the blade (buried tip).
static func dagger(ci: CanvasItem, xf: Transform2D, L: float, glint: float = -1.0, cut: float = 1.0,
		a: float = 1.0) -> void:
	var ink := Color(UI.INK, a)
	var bx := 0.3 * L
	var bl := 0.7 * L
	var hw := 0.05 * L
	var prof := [[0.0, 1.0], [0.3, 0.98], [0.6, 0.86], [0.8, 0.6], [0.92, 0.32], [1.0, 0.0]]
	var up := PackedVector2Array()
	var dn := PackedVector2Array()
	var cutx := (cut - 0.3) / 0.7
	for e in prof:
		var u: float = e[0]
		var wv: float = e[1]
		if u > cutx:
			# interpolate the profile at the cut
			var pu: float = up[up.size() - 1].x
			var k := (bx + bl * cutx - pu) / maxf(bx + bl * u - pu, 0.001)
			var pw: float = -up[up.size() - 1].y
			var wc := lerpf(pw, hw * wv, k)
			up.append(Vector2(bx + bl * cutx, -wc))
			dn.append(Vector2(bx + bl * cutx, wc))
			break
		up.append(Vector2(bx + bl * u, -hw * wv))
		dn.append(Vector2(bx + bl * u, hw * wv))
	var m := up.size()
	# upper (lit) and lower (shaded) faces meet on the ridge line y = 0
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in m:
		verts.append(xf * up[i])
		verts.append(xf * Vector2(up[i].x, 0.0))
		verts.append(xf * dn[i])
		cols.append(Color(STEEL, a))
		cols.append(Color(STEEL.lerp(Color.WHITE, 0.35), a))
		cols.append(Color(STEEL_DARK, a))
		if i > 0:
			var b := i * 3
			idx.append_array(PackedInt32Array([b - 3, b, b + 1, b - 3, b + 1, b - 2, b - 2, b + 1, b + 2, b - 2, b + 2, b - 1]))
	# ridge side: darker lower face
	for i in m:
		cols[i * 3 + 1] = Color(STEEL.lerp(Color.WHITE, 0.35), a)
	_tri(ci, idx, verts, cols)
	# second pass: shade the lower face flat
	var lv := PackedVector2Array()
	var lidx := PackedInt32Array()
	for i in m:
		lv.append(xf * Vector2(up[i].x, 0.0))
		lv.append(xf * dn[i])
		if i > 0:
			var b2 := i * 2
			lidx.append_array(PackedInt32Array([b2 - 2, b2, b2 + 1, b2 - 2, b2 + 1, b2 - 1]))
	_tri(ci, lidx, lv, PackedColorArray([Color(STEEL_DARK, a * 0.85)]))
	var sc := xf.get_scale().x
	var outline := PackedVector2Array()
	for i in m:
		outline.append(xf * up[i])
	for i in m:
		outline.append(xf * dn[m - 1 - i])
	outline.append(xf * up[0])
	ci.draw_polyline(outline, ink, maxf(1.6, L * 0.007) * sc, true)
	ci.draw_line(xf * Vector2(bx, 0), xf * Vector2(bx + bl * minf(cutx, 0.93), 0), Color(UI.INK, 0.5 * a), maxf(1.0, L * 0.004) * sc, true)
	# guard
	var g := PackedVector2Array([Vector2(bx - 0.035 * L, -hw * 1.75), Vector2(bx, -hw * 1.55), Vector2(bx, hw * 1.55), Vector2(bx - 0.035 * L, hw * 1.75)])
	ci.draw_colored_polygon(xf * g, ink)
	# hilt + wrapping
	var hl := PackedVector2Array([Vector2(0.05 * L, -hw * 0.55), Vector2(bx - 0.03 * L, -hw * 0.62), Vector2(bx - 0.03 * L, hw * 0.62), Vector2(0.05 * L, hw * 0.55)])
	ci.draw_colored_polygon(xf * hl, Color(0.14, 0.11, 0.09, a))
	for i in 6:
		var x := lerpf(0.07 * L, bx - 0.05 * L, float(i) / 5.0)
		ci.draw_line(xf * Vector2(x, -hw * 0.58), xf * Vector2(x + 0.015 * L, hw * 0.58), Color(UI.GOLD, 0.55 * a), maxf(1.0, L * 0.005) * sc, true)
	# ring pommel
	ci.draw_arc(xf * Vector2(0.02 * L, 0), hw * 0.62 * sc, 0.0, TAU, 20, ink, maxf(2.0, L * 0.014) * sc, true)
	if glint >= 0.0 and glint <= 1.0:
		var gx := bx + bl * minf(glint, cutx)
		var gw := 0.14 * L
		var ga := sin(glint * PI)
		ci.draw_line(xf * Vector2(maxf(gx - gw, bx), -hw * 0.45), xf * Vector2(minf(gx + gw, bx + bl * cutx), -hw * 0.3),
			Color(1, 1, 1, 0.9 * ga * a), maxf(2.0, L * 0.012) * sc, true)


## Four-point cold glint star.
static func star(ci: CanvasItem, c: Vector2, r: float, col: Color, rot: float = 0.0) -> void:
	for k in 2:
		var d := Vector2.RIGHT.rotated(rot + float(k) * PI * 0.5)
		var q := d.orthogonal()
		var rr := r * (1.0 if k == 0 else 0.62)
		var p := PackedVector2Array([c - d * rr, c - q * rr * 0.07, c + d * rr, c + q * rr * 0.07])
		_tri(ci, PackedInt32Array([0, 1, 2, 0, 2, 3]), p, PackedColorArray([col]))
	ci.draw_circle(c, r * 0.12, col, true, -1.0, true)


# ------------------------------------------------------------------ figures
# Figures are loose ink silhouettes (写意): local units, feet at y = 0, about
# 110–150 units tall; `xf` places / scales / rotates them.

static func _head(ci: CanvasItem, xf: Transform2D, c: Vector2, r: float, col: Color, knot: Vector2) -> void:
	var sc := xf.get_scale().x
	disc(ci, xf * c, r * sc, col)
	disc(ci, xf * (c + knot), r * 0.42 * sc, col)
	var k := c + knot
	ci.draw_line(xf * (k + Vector2(-r * 0.75, r * 0.1)), xf * (k + Vector2(r * 0.75, -r * 0.1)), col, maxf(1.2, 1.6 * sc), true)


## Kneeling / seated figure in profile, facing +x.
static func seated_side(ci: CanvasItem, xf: Transform2D, col: Color) -> void:
	blob(ci, xf * pts([-40, 0, -47, -16, -38, -46, -25, -72, -8, -84, 10, -80, 19, -62, 24, -40, 42, -24, 56, -9, 53, 0]), col)
	blob(ci, xf * pts([-44, -2, -62, 2, -70, 0, -52, -10]), col)
	_head(ci, xf, Vector2(4, -98), 13.0, col, Vector2(-5, -15))


## Seated figure seen from behind.
static func seated_back(ci: CanvasItem, xf: Transform2D, col: Color) -> void:
	blob(ci, xf * pts([-44, 0, -40, -28, -27, -60, -11, -78, 10, -78, 25, -60, 37, -28, 46, 0]), col)
	_head(ci, xf, Vector2(1, -93), 13.0, col, Vector2(1, -15))


## Standing figure seen from behind, robe blown towards +x by `wind` (0..1).
static func standing(ci: CanvasItem, xf: Transform2D, col: Color, wind: float = 0.5) -> void:
	var wx := 26.0 * wind
	blob(ci, xf * pts([-19, 0, -23, -42, -20, -92, -13, -120, 12, -120, 20, -92, 26 + wx * 0.4, -44, 30 + wx, -8, 24 + wx * 0.8, 0]), col)
	# sleeve billowing
	blob(ci, xf * pts([10, -112, 24, -100, 34 + wx, -70, 30 + wx * 1.2, -58, 16, -76]), col)
	_head(ci, xf, Vector2(0, -135), 12.5, col, Vector2(0, -15))
	# hair ribbon
	stroke(ci, xf * pts([2, -150, 16 + wx * 0.6, -156, 30 + wx * 1.3, -146, 44 + wx * 1.6, -152]), 3.2 * xf.get_scale().x, col, 1.0, 0.1, 0.7)


## Figure thrown backwards (arms flung, knees buckling). Upright in local space;
## rotate `xf` to make it fall.
static func falling(ci: CanvasItem, xf: Transform2D, col: Color) -> void:
	var sc := xf.get_scale().x
	blob(ci, xf * pts([-17, -4, -20, -40, -17, -74, 14, -76, 20, -42, 22, -2, 6, 6]), col)
	# legs
	stroke(ci, xf * pts([-8, -6, -22, 26, -10, 56]), 16.0 * sc, col, 1.0, 0.05, 0.2)
	stroke(ci, xf * pts([10, -6, 28, 22, 44, 44]), 16.0 * sc, col, 1.0, 0.05, 0.2)
	# robe flap
	blob(ci, xf * pts([-16, -30, -40, 4, -34, 22, -12, 2]), col)
	# arms flung up and out
	stroke(ci, xf * pts([-12, -68, -34, -88, -50, -116]), 11.0 * sc, col, 1.0, 0.05, 0.25)
	stroke(ci, xf * pts([12, -70, 36, -78, 60, -66]), 11.0 * sc, col, 1.0, 0.05, 0.25)
	_head(ci, xf, Vector2(2, -92), 12.5, col, Vector2(-4, -14))


# ------------------------------------------------------------------ jointed hands
# An anatomical hand built from jointed fingers (knuckle → two joints → tip),
# seen from above with the back of the hand up: resting on / gripping what
# lies under the palm (a scroll roller, a fold of cloth, a hilt).
# Local units: the hand is ~80 wide, the wrist is at x = -108; `xf` places it.
# CHIRALITY: with a plain (un-mirrored) `xf` this is a LEFT hand — fingers
# pointing up the screen, the thumb is on the right. A negative y scale
# (Transform2D(rot, Vector2(s, -s), 0, pos)) gives the RIGHT hand. Never draw
# a right hand with the plain transform or the thumb ends up on the wrong side.

const _FK := [Vector2(0, 27), Vector2(6, 8), Vector2(2, -11), Vector2(-8, -28)]
const _FL := [[38.0, 24.0, 19.0], [42.0, 27.0, 21.0], [39.0, 25.0, 20.0], [30.0, 19.0, 17.0]]
const _FW := [20.5, 21.5, 20.0, 17.0]
const _FFAN := [0.1, 0.0, -0.09, -0.21]


static func _chain(ci: CanvasItem, j: PackedVector2Array, w: PackedFloat32Array, col: Color, grow: float = 0.0,
		off: Vector2 = Vector2.ZERO) -> void:
	for i in j.size():
		var r := w[i] * 0.5 + grow
		ci.draw_circle(j[i] + off, r, col, true, -1.0, true)
		if i == 0:
			continue
		var d := j[i] - j[i - 1]
		if d.length() < 0.6:
			continue
		var rp := w[i - 1] * 0.5 + grow
		var n := d.normalized().orthogonal()
		var a0 := j[i - 1] + off + n * rp
		var a1 := j[i] + off + n * r
		var b0 := j[i - 1] + off - n * rp
		var b1 := j[i] + off - n * r
		_tri(ci, PackedInt32Array([0, 1, 2, 0, 2, 3]), PackedVector2Array([a0, a1, b1, b0]), PackedColorArray([col]))
		ci.draw_line(a0, a1, col, 1.0, true)
		ci.draw_line(b0, b1, col, 1.0, true)


## One finger: capsules through the joints `j` with widths `w`, inked outline
## `ew` wide that is heavier towards `heavy` (brush pressure).
static func finger(ci: CanvasItem, j: PackedVector2Array, w: PackedFloat32Array, fill: Color, edge: Color, ew: float,
		heavy: Vector2 = Vector2.ZERO) -> void:
	_chain(ci, j, w, edge, ew, heavy)
	_chain(ci, j, w, fill)


static func _inked(ci: CanvasItem, p: PackedVector2Array, fill: Color, edge: Color, ew: float, heavy: Vector2) -> void:
	var loop := PackedVector2Array()
	for q in p:
		loop.append(q + heavy)
	loop.append(p[0] + heavy)
	ci.draw_polyline(loop, edge, ew * 2.0, true)
	var idx := Geometry2D.triangulate_polygon(p)
	if not idx.is_empty():
		_tri(ci, idx, p, PackedColorArray([fill]))


static func _crease(ci: CanvasItem, at: Vector2, across: Vector2, bow: Vector2, col: Color, w: float) -> void:
	ci.draw_polyline(cr(PackedVector2Array([at - across, at + bow, at + across]), 4), col, w, true)


## Hand seen from above, back of the hand up. Fingers along +x, thumb on the
## +y side, origin on the middle knuckle. `curl` 0 = fingers flat, 1 = hooked
## over something under the palm (the finger tips disappear down its far
## side), 1 = a fist, knuckles forward.
## `thumb` 0 = spread out, 1 = closed in under the forefinger, 1..2 = pinched
## hard against the side of the forefinger (a fist on a hilt, a fold of cloth).
static func hand_back(ci: CanvasItem, xf: Transform2D, fill: Color, edge: Color, curl: float = 0.75,
		thumb: float = 1.0) -> void:
	var sc := sqrt(absf(xf.determinant()))
	var ew := 2.1 * sc
	var hv := Vector2(0.6, 0.9) * sc
	var soft := Color(edge, edge.a * 0.6)
	var shade := Color(fill.darkened(0.3), fill.a)
	# thumb, under the forefinger
	var t0 := [Vector2(-70, 24), Vector2(-44, 49), Vector2(-22, 65), Vector2(-3, 76)]
	var t1 := [Vector2(-70, 24), Vector2(-40, 49), Vector2(-15, 58), Vector2(8, 54)]
	var t2 := [Vector2(-70, 24), Vector2(-40, 46), Vector2(-14, 51), Vector2(10, 44)]
	var tj := PackedVector2Array()
	for i in 4:
		if thumb <= 1.0:
			tj.append(xf * (t0[i] as Vector2).lerp(t1[i], thumb))
		else:
			tj.append(xf * (t1[i] as Vector2).lerp(t2[i], minf(thumb - 1.0, 1.0)))
	finger(ci, tj, PackedFloat32Array([30.0 * sc, 24.0 * sc, 20.0 * sc, 15.0 * sc]), fill, edge, ew, hv)
	_crease(ci, tj[2], (tj[2] - tj[1]).orthogonal().normalized() * 6.0 * sc, (tj[3] - tj[2]).normalized() * 2.0 * sc, soft, 1.3 * sc)
	if thumb < 0.6:
		ci.draw_circle(tj[3] + (tj[3] - tj[2]).normalized() * 1.5 * sc, 4.6 * sc, Color(fill.lightened(0.3), fill.a), true, -1.0, true)
	# fingers, little finger first
	for kk in 4:
		var k := 3 - kk
		var kn: Vector2 = _FK[k]
		var d := Vector2.RIGHT.rotated(float(_FFAN[k]) * lerpf(1.5, 0.45, curl))
		var n := d.orthogonal()
		var wd: float = _FW[k]
		var th1 := curl * 0.6 + maxf(curl - 0.75, 0.0) * 2.1
		var th2 := th1 + curl * 1.3
		var th3 := th2 + curl * 1.0
		var j := PackedVector2Array([kn - d * 4.0, kn + d * float(_FL[k][0]) * cos(th1)])
		var w := PackedFloat32Array([wd, wd * 0.94])
		if cos(th2) > 0.04:
			j.append(j[1] + d * float(_FL[k][1]) * cos(th2))
			w.append(wd * 0.86)
			if cos(th3) > 0.04:
				j.append(j[2] + d * float(_FL[k][2]) * cos(th3))
				w.append(wd * 0.72)
		else:
			j.append(j[1] + d * 2.5)
			w.append(wd * 0.86)
		var wj := xf * j
		for i in w.size():
			w[i] *= sc
		finger(ci, wj, w, fill, edge, ew, hv)
		# the part that turns down and away is in shadow
		var turn := clampf(sin(th2), 0.0, 1.0) * clampf(curl * 1.4, 0.0, 1.0)
		if turn > 0.05:
			var sj := PackedVector2Array()
			var sw := PackedFloat32Array()
			for i in range(1, wj.size()):
				sj.append(wj[i] if i > 1 else wj[1].lerp(wj[2], 0.15))
				sw.append(w[i] * 0.9)
			_chain(ci, sj, sw, Color(shade, shade.a * 0.3 * turn))
		# joint creases
		_crease(ci, wj[1], xf.basis_xform(n) * wd * 0.33, xf.basis_xform(d) * 2.2, soft, 1.3 * sc)
		if j.size() > 3:
			_crease(ci, wj[2], xf.basis_xform(n) * wd * 0.28, xf.basis_xform(d) * 1.6, Color(soft, soft.a * 0.7), 1.1 * sc)
			ci.draw_circle(xf * (j[3] - d * 1.0), wd * 0.25 * sc, Color(fill.lightened(0.3), fill.a), true, -1.0, true)
	# back of the hand over the finger roots: only its two outer edges are inked
	var back := cr(xf * pts([-110, -22, -68, -30, -26, -39, -8, -39, 0, -25, 5, -2, 3, 19, -1, 37, -20, 42, -60, 36, -110, 25]), 4, true)
	var e1 := PackedVector2Array()
	for i in range(0, 15):
		e1.append(back[i] + hv)
	var e2 := PackedVector2Array()
	for i in range(27, 41):
		e2.append(back[i] + hv)
	ci.draw_polyline(e1, edge, ew * 2.0, true)
	ci.draw_polyline(e2, edge, ew * 2.0, true)
	var bidx := Geometry2D.triangulate_polygon(back)
	if not bidx.is_empty():
		_tri(ci, bidx, back, PackedColorArray([fill]))
	ci.draw_polyline(cr(xf * pts([-52, 33, -40, 26, -24, 31]), 4), soft, 1.3 * sc, true)
	ci.draw_arc(xf * Vector2(-88, -17), 7.0 * sc, -2.6, -0.6, 8, Color(edge, edge.a * 0.35), 1.3 * sc, true)
	for k in 4:
		var kn: Vector2 = _FK[k]
		var d := Vector2.RIGHT.rotated(float(_FFAN[k]) * lerpf(1.5, 0.45, curl))
		var n := d.orthogonal()
		var wd: float = _FW[k]
		# knuckle and tendon
		var kc := xf * (kn - d * 1.0)
		ci.draw_polyline(cr(PackedVector2Array([kc + xf.basis_xform(n * wd * 0.36 - d * 5.0), kc + xf.basis_xform(d * 4.0),
			kc + xf.basis_xform(-n * wd * 0.36 - d * 5.0)]), 4), Color(edge, edge.a * (0.3 + 0.3 * curl)), 1.4 * sc, true)
		var back_pt := Vector2(-92, kn.y * 0.42)
		ci.draw_line(xf * (kn - d * 12.0), xf * (kn - d * 12.0).lerp(back_pt, 0.45), Color(edge, edge.a * 0.2), 1.2 * sc, true)


## A wide Han sleeve around a wrist at `w`, running back along `dir` (unit,
## from the wrist up the forearm). `hw0` half-width of the opening, `hw1` at
## `length`; `droop` widens the hanging (-normal) side. The white cuff of the
## inner robe shows at the wrist.
static func han_sleeve(ci: CanvasItem, w: Vector2, dir: Vector2, hw0: float, hw1: float, length: float, cloth: Color,
		rim: Color, droop: float = 0.5, sd: int = 0, band_col: Color = Color(0.66, 0.125, 0.11, 0.75),
		flip: bool = false) -> void:
	# `flip` puts the hanging side on the other edge (the mirrored arm)
	var n := -dir.orthogonal() if flip else dir.orthogonal()
	var a := cloth.a
	# inner cuff
	var ic := Color(0.8, 0.77, 0.7, a)
	var c0 := w - dir * 6.0
	var c1 := w + dir * 34.0
	var cuff := PackedVector2Array([c0 + n * hw0 * 0.5, c0 - dir * 3.0, c0 - n * hw0 * 0.5, c1 - n * hw0 * 0.62, c1 + n * hw0 * 0.62])
	_inked(ci, cuff, ic, Color(UI.INK, a), 1.6, Vector2(0.4, 0.6))
	ci.draw_line(c0 + dir * 9.0 + n * hw0 * 0.5, c0 + dir * 9.0 - n * hw0 * 0.5, Color(UI.INK, 0.3 * a), 1.2, true)
	# outer sleeve
	var o := w + dir * 16.0
	var a0 := o + n * hw0
	var b0 := o - n * hw0 + dir * 8.0
	var a1 := o + dir * length + n * hw1
	var b1 := o + dir * length - n * hw1 * (1.0 + droop)
	var front := cr(PackedVector2Array([a0, o + n * hw0 * 0.45 - dir * 9.0, o - n * hw0 * 0.3 - dir * 8.0, b0]), 5)
	var poly := PackedVector2Array(front)
	var low := cr(PackedVector2Array([b0, b0.lerp(b1, 0.3) - n * hw0 * 0.42 * (0.4 + droop), b0.lerp(b1, 0.68) - n * hw0 * 0.2 * droop, b1]), 5)
	for i in range(1, low.size()):
		poly.append(low[i])
	var up := cr(PackedVector2Array([a1, a0.lerp(a1, 0.5) - n * hw0 * 0.1, a0]), 5)
	for i in range(0, up.size() - 1):
		poly.append(up[i])
	var idx := Geometry2D.triangulate_polygon(poly)
	if not idx.is_empty():
		_tri(ci, idx, poly, PackedColorArray([cloth]))
	# rim light on the opening and the edges, trim band, folds
	ci.draw_polyline(front, rim, 2.4, true)
	ci.draw_polyline(low, Color(rim, rim.a * 0.55), 1.6, true)
	ci.draw_polyline(up, Color(rim, rim.a * 0.55), 1.6, true)
	var band := PackedVector2Array()
	for q in front:
		band.append(q + dir * 13.0)
	ci.draw_polyline(band, Color(band_col, band_col.a * a), 5.0, true)
	for i in 5:
		var f := (float(i) + 0.5) / 5.0
		var s0 := a0.lerp(b0, f) + dir * 26.0
		var s1 := a1.lerp(b1, f + (h(i + sd) - 0.5) * 0.12)
		var mid := s0.lerp(s1, 0.5) + n * (h(i + sd + 4) - 0.5) * 26.0
		stroke(ci, PackedVector2Array([s0, mid, s0.lerp(s1, 0.92)]), 2.2 + 2.6 * h(i + sd + 9), Color(rim, rim.a * 0.5), 1.0, 0.15, 0.7, i + sd)

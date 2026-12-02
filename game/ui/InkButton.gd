extends Control
## InkButton — a menu entry with an ink-brush hover highlight: a dry-brush
## stroke sweeps in behind the text, a small vermilion lozenge marks the
## current entry, the text eases sideways. Works on dark scenes (dark = true,
## paper-coloured text) and on paper panels (dark = false, ink text).
##
##   var b := InkButton.new()
##   b.setup("开始游戏", {"id": "new", "size": 32, "width": 300})
##   b.pressed.connect(...)
## Usually created through InkMenu.add_item().

signal pressed
signal hovered

const UI = preload("res://game/ui/UITheme.gd")

var text := ""
var id := ""
var disabled := false
var dark := true
var align := HORIZONTAL_ALIGNMENT_LEFT
var font_kind := "title"
var font_size := 30
var seed_v := 0.0
var indent := 30.0
var stroke_color := Color(0.035, 0.03, 0.028, 0.82)
var text_color: Color = UI.PAPER
var text_hi: Color = Color(1.0, 0.97, 0.9)
var disabled_color := Color(0.914, 0.875, 0.784, 0.3)
var marker_color: Color = UI.VERMILION_BRIGHT
var sound := true

var selected := false
var _sel := 0.0
var _press := 0.0
var _stroke: ColorRect
var _label: Label
var _built := false
var _text_w := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func setup(t: String, opts: Dictionary = {}) -> Control:
	text = t
	id = str(opts.get("id", id))
	dark = bool(opts.get("dark", dark))
	font_kind = str(opts.get("font", font_kind))
	font_size = int(opts.get("size", font_size))
	seed_v = float(opts.get("seed", randf() * 10.0))
	indent = float(opts.get("indent", indent))
	var a := str(opts.get("align", "left"))
	align = HORIZONTAL_ALIGNMENT_CENTER if a == "center" else HORIZONTAL_ALIGNMENT_LEFT
	if not dark:
		stroke_color = Color(0.16, 0.13, 0.1, 0.2)
		text_color = Color(0.13, 0.115, 0.1, 0.86)
		text_hi = UI.INK
		disabled_color = Color(0.36, 0.32, 0.28, 0.4)
		marker_color = UI.VERMILION
	if opts.has("stroke_color"):
		stroke_color = opts["stroke_color"]
	if opts.has("text_color"):
		text_color = opts["text_color"]
	if opts.has("text_hi"):
		text_hi = opts["text_hi"]
	var w := float(opts.get("width", 260.0))
	var h := float(opts.get("height", font_size * 1.62))
	custom_minimum_size = Vector2(w, h)
	size = custom_minimum_size
	_build()
	return self


func _ready() -> void:
	if not _built:
		_build()
	resized.connect(_layout)
	_layout()


func _build() -> void:
	_built = true
	for c in get_children():
		c.queue_free()
	_stroke = UI.brush_rect({"fill_color": stroke_color, "dry": 0.5, "thickness": 0.36,
		"taper": 0.7, "rough": 1.0, "seed": seed_v, "reveal": 0.0}, true)
	add_child(_stroke)
	_label = UI.label(text, font_kind, font_size, text_color)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.horizontal_alignment = align
	add_child(_label)
	_text_w = UI.font(font_kind).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_apply(0.0)


func set_text(t: String) -> void:
	text = t
	if _label != null:
		_label.text = t
		_text_w = UI.font(font_kind).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_layout()


func set_disabled(v: bool) -> void:
	disabled = v
	mouse_default_cursor_shape = Control.CURSOR_ARROW if v else Control.CURSOR_POINTING_HAND
	_apply(_sel)


func set_selected(v: bool) -> void:
	selected = v


func label_node() -> Label:
	return _label


func _layout() -> void:
	if _label == null:
		return
	var h := size.y
	var stroke_h := minf(h * 1.02, font_size * 1.75)
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		_label.position = Vector2.ZERO
		_label.size = size
		var sw := _text_w + font_size * 3.2
		_stroke.position = Vector2((size.x - sw) * 0.5, (h - stroke_h) * 0.5)
		_stroke.size = Vector2(sw, stroke_h)
	else:
		_label.position = Vector2(indent, 0)
		_label.size = Vector2(maxf(size.x - indent, 10.0), h)
		var sw2 := _text_w + font_size * 2.6
		_stroke.position = Vector2(indent - font_size * 0.75, (h - stroke_h) * 0.5)
		_stroke.size = Vector2(sw2, stroke_h)
	pivot_offset = size * 0.5
	queue_redraw()


func flash() -> void:
	_press = 1.0


func _process(delta: float) -> void:
	var dt := UI.rdelta(delta)
	var target := 1.0 if (selected and not disabled) else 0.0
	var before := _sel
	_sel = UI.approach(_sel, target, 11.0 if target > _sel else 8.0, dt)
	if absf(_sel - target) < 0.002:
		_sel = target
	_press = maxf(0.0, _press - dt * 3.2)
	if before != _sel or _press > 0.0:
		_apply(_sel)


func _apply(s: float) -> void:
	if _label == null:
		return
	var e := 1.0 - pow(1.0 - s, 3.0)
	UI.set_param(_stroke, "reveal", e)
	var sc := stroke_color
	if _press > 0.0:
		sc = sc.lerp(Color(UI.VERMILION, 0.85), _press * 0.8)
	UI.set_param(_stroke, "fill_color", sc)
	var col := disabled_color if disabled else text_color.lerp(text_hi, e)
	_label.add_theme_color_override("font_color", col)
	if align == HORIZONTAL_ALIGNMENT_LEFT:
		_label.position.x = indent + e * 10.0
	var k := 1.0 + _press * 0.05
	_label.scale = Vector2(k, k)
	_label.pivot_offset = Vector2(_text_w * 0.5, size.y * 0.5)
	queue_redraw()


func _draw() -> void:
	if _sel <= 0.01 or disabled:
		return
	var e := 1.0 - pow(1.0 - _sel, 3.0)
	var r := 5.5 * e
	var c: Vector2
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		c = Vector2((size.x - _text_w) * 0.5 - font_size * 0.7, size.y * 0.5)
	else:
		c = Vector2(indent - 12.0 + e * 4.0, size.y * 0.52)
	var pts := PackedVector2Array([c + Vector2(0, -r * 1.25), c + Vector2(r, 0), c + Vector2(0, r * 1.25), c + Vector2(-r, 0)])
	draw_colored_polygon(pts, Color(marker_color, e))
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		var c2 := Vector2((size.x + _text_w) * 0.5 + font_size * 0.7, size.y * 0.5)
		var pts2 := PackedVector2Array([c2 + Vector2(0, -r * 1.25), c2 + Vector2(r, 0), c2 + Vector2(0, r * 1.25), c2 + Vector2(-r, 0)])
		draw_colored_polygon(pts2, Color(marker_color, e))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if not disabled:
				pressed.emit()
	elif event is InputEventMouseMotion:
		if not selected and not disabled:
			hovered.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER and not disabled:
		hovered.emit()

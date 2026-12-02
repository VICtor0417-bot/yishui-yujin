extends Control
## SettingRow — one row of the settings panel on paper: a calligraphy label and
## a slider (dry-brush bar + vermilion knob), a choice list (selected option is
## stamped like a red seal) or a button. Built by SettingsPanel.
##
##   changed(value, final)   slider: 0..1, choice: index (as float)
##   activated               button rows

signal changed(value: float, final: bool)
signal activated
signal hovered

const UI = preload("res://game/ui/UITheme.gd")

const LABEL_X := 70.0
const CTRL_X := 250.0
const CTRL_W := 380.0
const OPT_W := 108.0

var kind := "slider"
var key := ""
var title := ""
var value := 0.0
var options: Array[String] = []
var step := 0.05
var fmt: Callable
var selected := false

var _sel := 0.0
var _hl: ColorRect
var _label: Label
var _bar: ColorRect
var _value_label: Label
var _note_label: Label
var _seal_box: ColorRect
var _opt_labels: Array[Label] = []
var _dragging := false
var _seed := 0.0
var _seal_x := -1.0
var _press := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func setup(row_kind: String, row_key: String, row_title: String, opts: Dictionary = {}) -> Control:
	kind = row_kind
	key = row_key
	title = row_title
	value = float(opts.get("value", 0.0))
	step = float(opts.get("step", 0.05))
	_seed = float(opts.get("seed", randf() * 10.0))
	var opt_list: Array = opts.get("options", [])
	for o in opt_list:
		options.append(str(o))
	if opts.has("fmt"):
		fmt = opts["fmt"]
	size = Vector2(float(opts.get("width", 900.0)), float(opts.get("height", 48.0)))
	custom_minimum_size = size
	_build()
	return self


func _build() -> void:
	var h := size.y
	_hl = UI.brush_rect({"fill_color": Color(0.16, 0.13, 0.1, 0.17), "dry": 0.5, "thickness": 0.4,
		"taper": 0.75, "rough": 1.0, "seed": _seed, "reveal": 0.0})
	if kind == "button":
		_hl.position = Vector2(size.x * 0.5 - 120.0, 2.0)
		_hl.size = Vector2(240.0, h - 4.0)
	else:
		_hl.position = Vector2(LABEL_X - 26.0, 3.0)
		_hl.size = Vector2(170.0, h - 6.0)
	add_child(_hl)
	_label = UI.label(title, "title", 28 if kind == "button" else 27, UI.INK)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if kind == "button":
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.position = Vector2.ZERO
		_label.size = size
	else:
		_label.position = Vector2(LABEL_X, 0.0)
		_label.size = Vector2(170.0, h)
	add_child(_label)
	match kind:
		"slider":
			_bar = UI.brush_rect({"fill_color": Color(0.1, 0.09, 0.08, 0.9), "back_color": Color(0.16, 0.13, 0.1, 0.16),
				"fill": value, "dry": 0.3, "thickness": 0.3, "taper": 0.25, "rough": 0.8, "seed": _seed + 1.0})
			_bar.position = Vector2(CTRL_X, h * 0.5 - 12.0)
			_bar.size = Vector2(CTRL_W, 24.0)
			add_child(_bar)
			_value_label = UI.label("", "body", 20, UI.INK_GREY)
			_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_value_label.position = Vector2(CTRL_X + CTRL_W + 28.0, 0.0)
			_value_label.size = Vector2(150.0, h)
			add_child(_value_label)
		"choice":
			_seal_box = ColorRect.new()
			_seal_box.color = Color.WHITE
			_seal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_seal_box.size = Vector2(OPT_W - 22.0, h - 10.0)
			_seal_box.material = UI.mat("seal", {"color": UI.VERMILION, "seed": _seed + 2.0, "wear": 0.35,
				"rect_size": _seal_box.size})
			add_child(_seal_box)
			for i in options.size():
				var l := UI.label(options[i], "title", 25, UI.INK_GREY)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				l.position = Vector2(CTRL_X + float(i) * OPT_W, 0.0)
				l.size = Vector2(OPT_W, h)
				add_child(l)
				_opt_labels.append(l)
			_note_label = UI.label("", "body", 18, UI.INK_GREY)
			_note_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_note_label.position = Vector2(CTRL_X + float(options.size()) * OPT_W + 14.0, 0.0)
			_note_label.size = Vector2(maxf(size.x - _note_label.position.x - 30.0, 40.0), h)
			add_child(_note_label)
	_refresh()


func set_note(t: String) -> void:
	if _note_label != null:
		_note_label.text = t
		_note_label.modulate.a = 0.0
		var tw := UI.tween(_note_label)
		tw.tween_property(_note_label, "modulate:a", 1.0, 0.25)


func set_value(v: float) -> void:
	value = v
	_refresh()


func _refresh() -> void:
	match kind:
		"slider":
			UI.set_param(_bar, "fill", clampf(value, 0.0, 1.0))
			if _value_label != null:
				_value_label.text = str(fmt.call(value)) if fmt.is_valid() else "%d" % roundi(value * 100.0)
		"choice":
			var idx := roundi(value)
			for i in _opt_labels.size():
				_opt_labels[i].add_theme_color_override("font_color", UI.PAPER if i == idx else Color(UI.INK_GREY, 0.75))
	queue_redraw()


func _seal_target_x() -> float:
	return CTRL_X + float(roundi(value)) * OPT_W + 11.0


func nudge(d: int) -> void:
	match kind:
		"slider":
			var v := clampf(snappedf(value + step * float(d), step), 0.0, 1.0)
			if not is_equal_approx(v, value):
				set_value(v)
				changed.emit(value, true)
				UI.sfx("ui_hover", -7.0, 0.85 + value * 0.35)
		"choice":
			var n := clampi(roundi(value) + d, 0, options.size() - 1)
			if options.size() == 2:
				n = posmod(roundi(value) + d, 2)
			set_choice(n)


func confirm() -> void:
	match kind:
		"button":
			_press = 1.0
			activated.emit()
		"choice":
			set_choice(posmod(roundi(value) + 1, options.size()))


func set_choice(i: int) -> void:
	if i == roundi(value):
		return
	value = float(i)
	_refresh()
	_press = 1.0
	UI.sfx("choice_select", -4.0)
	changed.emit(value, true)


func _set_from_mouse(x: float, final: bool) -> void:
	var v := clampf((x - CTRL_X) / CTRL_W, 0.0, 1.0)
	v = snappedf(v, 0.01)
	if not is_equal_approx(v, value) or final:
		set_value(v)
		changed.emit(value, final)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not selected:
			hovered.emit()
		if _dragging:
			_set_from_mouse((event as InputEventMouseMotion).position.x, false)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if kind == "slider" and mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			nudge(1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			accept_event()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if mb.pressed:
			hovered.emit()
			match kind:
				"slider":
					if mb.position.x >= CTRL_X - 18.0 and mb.position.x <= CTRL_X + CTRL_W + 18.0:
						_dragging = true
						_set_from_mouse(mb.position.x, false)
				"choice":
					for i in options.size():
						var x0 := CTRL_X + float(i) * OPT_W
						if mb.position.x >= x0 and mb.position.x < x0 + OPT_W:
							set_choice(i)
				"button":
					UI.sfx("ui_confirm", -3.0)
					confirm()
		elif _dragging:
			_dragging = false
			_set_from_mouse(mb.position.x, true)
			UI.sfx("ui_click", -4.0)


func _process(delta: float) -> void:
	var dt := UI.rdelta(delta)
	var target := 1.0 if selected else 0.0
	var before := _sel
	_sel = UI.approach(_sel, target, 12.0, dt)
	if absf(_sel - target) < 0.003:
		_sel = target
	_press = maxf(0.0, _press - dt * 3.5)
	if before != _sel:
		var e := 1.0 - pow(1.0 - _sel, 3.0)
		UI.set_param(_hl, "reveal", e)
		_label.position.x = (0.0 if kind == "button" else LABEL_X) + e * (0.0 if kind == "button" else 6.0)
		queue_redraw()
	if _seal_box != null:
		var tx := _seal_target_x()
		_seal_x = tx if _seal_x < 0.0 else UI.approach(_seal_x, tx, 16.0, dt)
		_seal_box.position = Vector2(_seal_x, 5.0)
		var k := 1.0 + _press * 0.08
		_seal_box.scale = Vector2(k, k)
		_seal_box.pivot_offset = _seal_box.size * 0.5
	if _press > 0.0:
		queue_redraw()


func _draw() -> void:
	var e := 1.0 - pow(1.0 - _sel, 3.0)
	var cy := size.y * 0.5
	if e > 0.01:
		var r := 5.0 * e
		var c := Vector2(LABEL_X - 12.0 + e * 3.0, cy) if kind != "button" else Vector2(size.x * 0.5 - 80.0, cy)
		_lozenge(c, r, Color(UI.VERMILION, e))
		if kind == "button":
			_lozenge(Vector2(size.x * 0.5 + 80.0, cy), r, Color(UI.VERMILION, e))
	if kind == "slider":
		var kx := CTRL_X + clampf(value, 0.0, 1.0) * CTRL_W
		var kr := 7.0 + 2.0 * e + _press * 2.0
		draw_circle(Vector2(kx, cy + 1.0), kr + 3.0, Color(UI.PAPER, 0.85))
		_lozenge(Vector2(kx, cy), kr, UI.VERMILION)
		draw_line(Vector2(kx, cy - kr - 6.0), Vector2(kx, cy - kr - 2.0), Color(UI.INK, 0.5 * e), 1.5)


func _lozenge(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r * 1.25), c + Vector2(r, 0), c + Vector2(0, r * 1.25), c + Vector2(-r, 0)])
	draw_colored_polygon(pts, col)

extends Control
## SettingsPanel — paper card overlay with two pages:
##   设置      音乐 / 音效 / 环境音 / 镜头震动 / 文字速度 sliders, 难度 (剧情 / 侠客 / 死士
##             with a one-line description), 全屏, 返回
##   按键说明  every action with its keys (Game.key_hint) and gamepad button,
##             plus the move list.
##
##   const SettingsPanel = preload("res://game/ui/SettingsPanel.gd")
##   var p := SettingsPanel.new()
##   p.setup({"tab": "keys"})          # optional, default "settings"
##   some_canvas_layer.add_child(p)
##   await p.closed                     # the panel frees itself after closing
##
## Keyboard: ↑↓ select, ←→ adjust, Enter toggle, Tab / PgUp / PgDn / LB / RB
## switch page, Esc / B back. Mouse: hover, click, drag sliders, wheel.
## Values are written through Game.set_setting (saved immediately).

signal closed

const UI = preload("res://game/ui/UITheme.gd")
const PaperCard = preload("res://game/ui/PaperCard.gd")
const SettingRow = preload("res://game/ui/SettingRow.gd")
const KeyPrompt = preload("res://game/ui/KeyPrompt.gd")

const CARD := Vector2(900, 620)
const DIFF_NOTES := ["受到伤害大减，专注故事", "标准体验", "敌人更凶狠"]
const SPEED_WORDS := ["徐缓", "从容", "适中", "轻快", "疾速"]

## [name, keyboard prompt, gamepad]
const CONTROLS := [
	["移动", "[A] [D]  [←] [→]", "左摇杆"],
	["跳跃", "[jump]", "A"],
	["攻击", "[attack]", "X"],
	["格挡 / 弹反", "[guard]", "RB"],
	["闪避", "[dodge]", "B"],
	["易水寒", "[skill_1]", "Y"],
	["风萧萧", "[skill_2]", "LB"],
	["图穷匕见", "[skill_3]", "RT"],
	["互动 / 处决", "[interact]", "Back"],
	["推进对话", "[advance]", "A"],
	["快进对话", "按住 [skip]", "—"],
	["暂停", "[pause]", "Start"],
]

## [move, input, description]
const MOVES := [
	["轻击连段", "[J] 连按", "连按出招，至多四段"],
	["长按重击", "按住 [J]", "劈斩，重创架势"],
	["蓄力斩", "按住 [J]", "剑鸣时松开，破阵一击"],
	["空中斩", "空中 [J]", "跃起凌空斩落"],
	["坠剑", "空中 [S]+[J]", "自高处坠剑，震退四周"],
	["穿心", "[L] → [J]", "闪身之后突刺穿心"],
	["格挡", "按住 [K]", "挡下来招，消耗架势"],
	["弹反 · 回风", "临击 [K]", "弹开来招，随即回风反击"],
	["见切", "临击 [L]", "完美闪避，时间放缓"],
	["破势处决", "[F]", "敌人架势崩溃时一击处决"],
	["易水寒", "[skill_1]", "寒霜剑气，迟滞前敌"],
	["风萧萧", "[skill_2]", "风刃回旋，横扫周身"],
	["图穷匕见", "[skill_3]", "时停一瞬，匕首穿心"],
]

var start_tab := 0
var dim := true

var _card: PaperCard
var _dim_rect: ColorRect
var _tabs: Array[Label] = []
var _tab_line: ColorRect
var _pages: Array[Control] = []
var _rows: Array[Control] = []
var _index := 0
var _tab := 0
var _stick := {}
var _closing := false
var _diff_row: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(opts: Dictionary = {}) -> Control:
	start_tab = 1 if str(opts.get("tab", "settings")) == "keys" else 0
	dim = bool(opts.get("dim", true))
	return self


func _ready() -> void:
	UI.full_rect(self)
	size = Vector2(1280, 720)
	_dim_rect = ColorRect.new()
	_dim_rect.color = Color(0.02, 0.018, 0.016, 0.66 if dim else 0.0)
	_dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full_rect(_dim_rect)
	add_child(_dim_rect)
	_card = PaperCard.new()
	_card.setup(CARD, "", "律", {"seed": 6.3})
	add_child(_card)
	var content: Control = _card.content
	_build_tabs(content)
	_pages.append(_build_settings_page())
	_pages.append(_build_keys_page())
	for p in _pages:
		content.add_child(p)
	_tab = start_tab
	for i in _pages.size():
		_pages[i].visible = i == _tab
		_pages[i].modulate.a = 1.0
	_update_tabs(true)
	_select(0, false)
	_dim_rect.modulate.a = 0.0
	var tw := UI.tween(self)
	tw.tween_property(_dim_rect, "modulate:a", 1.0, 0.22)
	_card.appear()


# ------------------------------------------------------------------ building

func _build_tabs(content: Control) -> void:
	var names := ["设  置", "按键说明"]
	for i in names.size():
		var l := UI.label(names[i], "title", 34, UI.INK)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.position = Vector2(CARD.x * 0.5 - 250.0 + float(i) * 300.0, 26.0)
		l.size = Vector2(200, 56)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		l.gui_input.connect(_on_tab_input.bind(i))
		content.add_child(l)
		_tabs.append(l)
	var dot := UI.label("·", "title", 30, Color(UI.VERMILION, 0.8))
	dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dot.position = Vector2(CARD.x * 0.5 - 20.0, 30.0)
	dot.size = Vector2(40, 50)
	content.add_child(dot)
	_tab_line = UI.rule(150.0, Color(UI.VERMILION, 0.85), 8.0, 4.0)
	_tab_line.position = Vector2(0, 80)
	content.add_child(_tab_line)


func _build_settings_page() -> Control:
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size = CARD
	var s: Dictionary = Game.settings
	var y := 108.0
	var pitch := 52.0
	var specs := [
		["slider", "music", "音  乐", float(s.get("music", 0.8))],
		["slider", "sfx", "音  效", float(s.get("sfx", 0.9))],
		["slider", "ambience", "环境音", float(s.get("ambience", 0.7))],
		["slider", "shake", "镜头震动", float(s.get("shake", 1.0))],
		["slider", "text_speed", "文字速度", _speed_to_t(float(s.get("text_speed", 1.0)))],
	]
	for i in specs.size():
		var spec: Array = specs[i]
		var opts := {"value": float(spec[3]), "seed": float(i) * 1.7 + 0.3, "width": CARD.x, "height": 48.0}
		match str(spec[1]):
			"text_speed":
				opts["fmt"] = _fmt_speed
			"shake":
				opts["fmt"] = func(v: float) -> String: return "关" if v <= 0.001 else "%d%%" % roundi(v * 100.0)
			_:
				opts["fmt"] = func(v: float) -> String: return "静音" if v <= 0.001 else "%d" % roundi(v * 100.0)
		var row := _make_row(str(spec[0]), str(spec[1]), str(spec[2]), opts, page, y)
		row.connect("changed", _on_slider.bind(str(spec[1])))
		y += pitch
	var diff := clampi(int(s.get("difficulty", 1)), 0, 2)
	_diff_row = _make_row("choice", "difficulty", "难  度", {"value": float(diff), "options": ["剧情", "侠客", "死士"],
		"seed": 9.1, "width": CARD.x, "height": 48.0}, page, y)
	_diff_row.call("set_note", DIFF_NOTES[diff])
	_diff_row.connect("changed", _on_difficulty)
	y += pitch
	var full := 1 if bool(s.get("fullscreen", false)) else 0
	var fs_row := _make_row("choice", "fullscreen", "显  示", {"value": float(full), "options": ["窗口", "全屏"],
		"seed": 10.4, "width": CARD.x, "height": 48.0}, page, y)
	fs_row.connect("changed", _on_fullscreen)
	y += pitch + 14.0
	var back := _make_row("button", "back", "返  回", {"seed": 12.0, "width": CARD.x, "height": 50.0}, page, y)
	back.connect("activated", close)
	var hint := KeyPrompt.new()
	hint.setup("[↑] [↓] / [W] [S] 移动　[←] [→] / [A] [D] 调整　[Tab] 换页　[Esc] 返回", 15, UI.INK_GREY, false)
	hint.position = Vector2(0, CARD.y - 64.0)
	hint.size = Vector2(CARD.x, 30)
	page.add_child(hint)
	return page


func _make_row(kind: String, key: String, title: String, opts: Dictionary, page: Control, y: float) -> Control:
	var row := SettingRow.new()
	row.setup(kind, key, title, opts)
	row.position = Vector2(0, y)
	page.add_child(row)
	var idx := _rows.size()
	_rows.append(row)
	row.connect("hovered", func() -> void:
		if _tab == 0 and not _closing:
			_select(idx))
	return row


func _build_keys_page() -> Control:
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size = CARD
	var top := 104.0
	var pitch := 31.5
	# left column: controls
	var lx := 44.0
	_col_header(page, "操作", Vector2(lx, top))
	_col_header(page, "键盘", Vector2(lx + 118.0, top))
	_col_header(page, "手柄", Vector2(lx + 318.0, top))
	var visible_controls := CONTROLS.filter(func(row: Array) -> bool: return row[1] != "[skill_3]" or Game.has_skill("tuqiong"))
	for i in visible_controls.size():
		var c: Array = visible_controls[i]
		var y := top + 36.0 + float(i) * pitch
		var n := UI.label(str(c[0]), "body", 18, UI.INK)
		n.position = Vector2(lx, y)
		n.size = Vector2(116, 28)
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		page.add_child(n)
		var kp := KeyPrompt.new()
		kp.setup(str(c[1]), 15, UI.INK, false)
		kp.align_left()
		kp.position = Vector2(lx + 116.0, y)
		kp.size = Vector2(200, 28)
		page.add_child(kp)
		var pad := UI.label(str(c[2]), "body", 16, UI.BLUE_GREY)
		pad.position = Vector2(lx + 318.0, y)
		pad.size = Vector2(70, 28)
		pad.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		page.add_child(pad)
	# divider
	var div := UI.brush_rect({"fill_color": Color(UI.INK, 0.25), "dry": 0.6, "thickness": 0.3, "taper": 0.9, "seed": 3.3})
	div.rotation = PI * 0.5
	div.position = Vector2(446.0, top + 4.0)
	div.size = Vector2(410, 6)
	page.add_child(div)
	# right column: moves
	var rx := 470.0
	_col_header(page, "招式", Vector2(rx, top))
	_col_header(page, "输入", Vector2(rx + 104.0, top))
	_col_header(page, "要义", Vector2(rx + 234.0, top))
	var visible_moves := MOVES.filter(func(row: Array) -> bool: return row[1] != "[skill_3]" or Game.has_skill("tuqiong"))
	for i in visible_moves.size():
		var m: Array = visible_moves[i]
		var y2 := top + 36.0 + float(i) * pitch * 0.94
		var mn := UI.label(str(m[0]), "title", 21, UI.INK)
		mn.position = Vector2(rx, y2)
		mn.size = Vector2(104, 28)
		mn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		page.add_child(mn)
		var kp2 := KeyPrompt.new()
		kp2.setup(str(m[1]), 14, UI.INK, false)
		kp2.align_left()
		kp2.position = Vector2(rx + 102.0, y2)
		kp2.size = Vector2(130, 28)
		page.add_child(kp2)
		var d := UI.label(str(m[2]), "body", 15, UI.INK_GREY)
		d.position = Vector2(rx + 234.0, y2)
		d.size = Vector2(CARD.x - rx - 234.0 - 30.0, 28)
		d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		page.add_child(d)
	var note := UI.label("意气随连斩、弹反与见切积蓄；技艺消耗意气。Q/E/R 与 U/I/O 皆可施展。", "body", 15, UI.INK_GREY)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.position = Vector2(0, CARD.y - 98.0)
	note.size = Vector2(CARD.x, 26)
	page.add_child(note)
	var hint := KeyPrompt.new()
	hint.setup("[Tab] 换页　[Esc] 返回", 15, UI.INK_GREY, false)
	hint.position = Vector2(0, CARD.y - 64.0)
	hint.size = Vector2(CARD.x, 30)
	page.add_child(hint)
	return page


func _col_header(page: Control, t: String, pos: Vector2) -> void:
	var l := UI.label(t, "brush", 22, UI.VERMILION)
	l.position = pos
	l.size = Vector2(100, 30)
	page.add_child(l)


# ------------------------------------------------------------------ values

func _speed_to_t(speed: float) -> float:
	# speed = 0.5 * 4^t  (t 0.5 -> 1.0x)
	return clampf(log(maxf(speed, 0.01) / 0.5) / log(4.0), 0.0, 1.0)


func _t_to_speed(t: float) -> float:
	return snappedf(0.5 * pow(4.0, clampf(t, 0.0, 1.0)), 0.05)


func _fmt_speed(t: float) -> String:
	var w: String = SPEED_WORDS[clampi(int(t * 4.999), 0, 4)]
	return "%s ×%.1f" % [w, _t_to_speed(t)]


func _on_slider(v: float, final: bool, key: String) -> void:
	var value := _t_to_speed(v) if key == "text_speed" else v
	if final:
		Game.set_setting(key, value)
		if key == "sfx":
			UI.sfx("ui_click", 0.0)
	else:
		Game.settings[key] = value
		if key == "music" or key == "sfx" or key == "ambience":
			Audio.apply_volumes()


func _on_difficulty(v: float, _final: bool) -> void:
	var i := clampi(roundi(v), 0, 2)
	Game.set_setting("difficulty", i)
	_diff_row.call("set_note", DIFF_NOTES[i])


func _on_fullscreen(v: float, _final: bool) -> void:
	Game.set_setting("fullscreen", roundi(v) == 1)


# ------------------------------------------------------------------ navigation

func _select(i: int, sound: bool = true) -> void:
	if _rows.is_empty():
		return
	i = clampi(i, 0, _rows.size() - 1)
	if i != _index and sound:
		UI.sfx("ui_hover", -6.0, randf_range(0.96, 1.04))
	_index = i
	for j in _rows.size():
		_rows[j].set("selected", j == _index)


func switch_tab(t: int) -> void:
	t = clampi(t, 0, _pages.size() - 1)
	if t == _tab:
		return
	UI.sfx("page_turn", -6.0)
	var old := _pages[_tab]
	var new_page := _pages[t]
	_tab = t
	var tw := UI.tween(self)
	tw.tween_property(old, "modulate:a", 0.0, 0.12)
	tw.tween_callback(func() -> void:
		old.visible = false
		new_page.visible = true
		new_page.modulate.a = 0.0)
	tw.tween_property(new_page, "modulate:a", 1.0, 0.18)
	_update_tabs(false)


func _update_tabs(instant: bool) -> void:
	for i in _tabs.size():
		_tabs[i].add_theme_color_override("font_color", UI.INK if i == _tab else Color(UI.INK_GREY, 0.55))
	var target := _tabs[_tab].position + Vector2(25.0, 52.0)
	if instant:
		_tab_line.position = target
	else:
		var tw := UI.tween(_tab_line)
		tw.tween_property(_tab_line, "position", target, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_tab_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			switch_tab(i)


func _tab_switch_dir(event: InputEvent) -> int:
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return 0
		if k.keycode == KEY_TAB:
			return -1 if k.shift_pressed else 1
		if k.keycode == KEY_PAGEDOWN:
			return 1
		if k.keycode == KEY_PAGEUP:
			return -1
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			return 1
		if jb.pressed and jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
			return -1
	return 0


func _input(event: InputEvent) -> void:
	if _closing or not is_visible_in_tree():
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()
	if UI.is_cancel(event):
		UI.sfx("ui_back", -4.0)
		close()
		return
	var tab_d := _tab_switch_dir(event)
	if tab_d != 0:
		switch_tab(posmod(_tab + tab_d, _pages.size()))
		return
	if _tab == 0:
		var d := UI.nav_dir(event, false)
		if d == 0:
			d = UI.stick_dir(event, _stick, false)
		if d != 0:
			_select(posmod(_index + d, _rows.size()))
			return
		var h := UI.nav_dir(event, true)
		if h == 0:
			h = UI.stick_dir(event, _stick, true)
		if h != 0:
			_rows[_index].call("nudge", h)
			return
		if UI.is_confirm(event):
			_rows[_index].call("confirm")
	else:
		var h2 := UI.nav_dir(event, true)
		if h2 != 0:
			switch_tab(posmod(_tab + h2, _pages.size()))
		elif UI.is_confirm(event):
			UI.sfx("ui_back", -4.0)
			close()


func close() -> void:
	if _closing:
		return
	_closing = true
	Game.save_settings()
	var tw := UI.tween(self)
	tw.tween_property(_dim_rect, "modulate:a", 0.0, 0.2)
	await _card.vanish()
	closed.emit()
	queue_free()

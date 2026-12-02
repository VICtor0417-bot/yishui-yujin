extends Control
## DialogueBox — the story's voice: modal lines (say / narrate), choices and
## non-blocking "barks" (battle banter, overheard whispers).
##
##   await box.say("荆轲", "早去，早回么。", portrait_tex, "thought")
##   await box.narrate("至易水之上，既祖，取道。")
##   var i: int = await box.choose("看着这个少年……", ["「少年意气，好。」", "「咸阳不是燕市。」"])
##   box.bark("秦舞阳", "荆卿，背后！", 1.6)
##
## Advance: Space / Enter / J / F / left click / pad A. Hold Ctrl to fast-forward.

signal advanced

const SealNames = preload("res://game/story/ui/SealNames.gd")
const UI = preload("res://game/ui/UITheme.gd")
const InkMenu = preload("res://game/ui/InkMenu.gd")

const BOX_POS := Vector2(150, 520)
const BOX_SIZE := Vector2(980, 172)
const CPS := 34.0
const TEXT_DROP := 20.0
const SPEAKER_FONT_PATH := "res://assets/fonts/speaker_wulin.ttf"

static var _speaker_font: FontFile

var busy := false

var _box: Control
var _panel: ColorRect
var _name: Label
var _name_stamp: TextureRect
var _name_rule: ColorRect
var _text: RichTextLabel
var _portrait: TextureRect
var _portrait_back: ColorRect
var _arrow: Label
var _barks: VBoxContainer
var _choice_root: Control
var _choice_menu: InkMenu
var _cinema_choice_t := 0.0
var _typing := false
var _waiting := false
var _shown := 0.0
var _total := 0
var _blip := 0
var _skip_t := 0.0
var _t := 0.0
var _box_tween: Tween


func _ready() -> void:
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(_box, BOX_POS, BOX_SIZE)
	_box.modulate.a = 0.0
	_box.visible = false
	add_child(_box)
	_panel = UI.panel_rect({"color": Color(0.055, 0.05, 0.045, 0.9), "feather": Vector4(70, 34, 70, 30),
		"seed": 3.0, "wash": 0.25})
	UI.place(_panel, Vector2(-40, -14), BOX_SIZE + Vector2(80, 28))
	_box.add_child(_panel)
	_portrait_back = UI.blot_rect({"color": Color(0.9, 0.86, 0.76, 0.16), "seed": 5.0, "progress": 1.0})
	UI.place(_portrait_back, Vector2(8, -19), Vector2(176, 184))
	_box.add_child(_portrait_back)
	_portrait = TextureRect.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.place(_portrait, Vector2(8, -28), Vector2(176, 193))
	_box.add_child(_portrait)
	_name = UI.label("", "brush", 32, UI.GOLD_PALE)
	if _speaker_font == null:
		if FileAccess.file_exists(SPEAKER_FONT_PATH):
			_speaker_font = FontFile.new()
			_speaker_font.data = FileAccess.get_file_as_bytes(SPEAKER_FONT_PATH)
		elif ResourceLoader.exists(SPEAKER_FONT_PATH, "FontFile"):
			_speaker_font = load(SPEAKER_FONT_PATH) as FontFile
		if _speaker_font != null:
			_speaker_font.fallbacks = [UI.font("brush")]
	if _speaker_font != null:
		_name.add_theme_font_override("font", _speaker_font)
	UI.place(_name, Vector2(190, 6), Vector2(500, 44))
	_box.add_child(_name)
	_name_stamp = TextureRect.new()
	_name_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_name_stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_box.add_child(_name_stamp)
	_name_rule = UI.rule(150.0, UI.VERMILION, 5.0, 2.0)
	_name_rule.position = Vector2(188, 48 + TEXT_DROP)
	_box.add_child(_name_rule)
	_text = UI.rich("body", 26, UI.PAPER)
	_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	UI.place(_text, Vector2(190, 62), Vector2(740, 104))
	_box.add_child(_text)
	_arrow = UI.label("▼", "body", 16, UI.GOLD)
	UI.place(_arrow, Vector2(BOX_SIZE.x - 44, BOX_SIZE.y - 34), Vector2(24, 24))
	_box.add_child(_arrow)
	_barks = VBoxContainer.new()
	_barks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barks.alignment = BoxContainer.ALIGNMENT_BEGIN
	_barks.add_theme_constant_override("separation", 6)
	UI.place(_barks, Vector2(240, 96), Vector2(800, 200))
	add_child(_barks)


# ------------------------------------------------------------------ lines

func say(speaker: String, text: String, portrait: Texture2D = null, style: String = "normal") -> void:
	await _line(speaker, text, portrait, style, false)


func narrate(text: String, style: String = "normal") -> void:
	await _line("", text, null, style, true)


func _line(speaker: String, text: String, portrait: Texture2D, style: String, narration: bool) -> void:
	while busy:
		await get_tree().process_frame
	busy = true
	var has_portrait := portrait != null and not narration
	_portrait.texture = portrait if has_portrait else null
	_portrait.visible = has_portrait
	_portrait_back.visible = has_portrait
	var left := 204.0 if has_portrait else 56.0
	_name.visible = not narration and speaker != ""
	_name_rule.visible = _name.visible
	_name.text = "嬴政" if speaker == "秦王" else speaker
	_name.position.x = left
	var stamp := SealNames.stamp_for(speaker, true)
	_name_stamp.texture = stamp
	_name_stamp.visible = _name.visible and stamp != null
	_name.add_theme_font_size_override("font_size", 29 if _name_stamp.visible else 32)
	_name.position.y = 4.0 + TEXT_DROP if _name_stamp.visible else 6.0 + TEXT_DROP
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if _name_stamp.visible:
		var stamp_height := 78.0
		var stamp_width := stamp_height * float(stamp.get_width()) / float(stamp.get_height())
		UI.place(_name_stamp, Vector2(159.0 if has_portrait else left, 15.0), Vector2(stamp_width, stamp_height))
		if not has_portrait:
			_name.position.x += stamp_width + 12.0
	_name_rule.position.x = _name.position.x - 2.0
	var name_width := _name.get_theme_font("font").get_string_size(_name.text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, _name.get_theme_font_size("font_size")).x
	_name_rule.size.x = clampf(name_width + 38.0, 94.0, 260.0)
	var size := 26
	var color: Color = UI.PAPER
	match style:
		"shout":
			size = 31
			color = Color(1.0, 0.95, 0.86)
		"thought":
			color = Color(0.72, 0.78, 0.84)
		"whisper":
			size = 22
			color = Color(0.8, 0.77, 0.7, 0.86)
	if narration:
		color = Color(0.93, 0.87, 0.72)
		UI.place(_text, Vector2(70, 46), Vector2(BOX_SIZE.x - 140, 110))
	else:
		UI.place(_text, Vector2(_name.position.x, (62 if _name.visible else 40) + TEXT_DROP),
			Vector2(BOX_SIZE.x - _name.position.x - 50, 106))
	for key in ["normal_font_size", "italics_font_size", "bold_font_size"]:
		_text.add_theme_font_size_override(key, size)
	_text.add_theme_color_override("default_color", color)
	_text.clear()
	if narration:
		_text.push_paragraph(HORIZONTAL_ALIGNMENT_CENTER)
	elif style == "thought":
		_text.push_italics()
	_text.add_text(text)
	if narration or style == "thought":
		_text.pop()
	_text.visible_characters = 0
	_total = text.length()
	_shown = 0.0
	_typing = true
	_waiting = true
	_arrow.visible = false
	_show_box(true)
	if style == "shout":
		_box.position = BOX_POS + Vector2(0, 8)
		var tw := UI.tween(self)
		tw.tween_property(_box, "position", BOX_POS, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await advanced
	_waiting = false
	busy = false
	# Keep the box up for a moment so consecutive lines do not flicker.
	_hide_soon()


func _hide_soon() -> void:
	await UI.wait(self, 0.12)
	if not busy and is_inside_tree():
		_show_box(false)


func _show_box(on: bool) -> void:
	if _box_tween != null and _box_tween.is_valid():
		_box_tween.kill()
	if on:
		_box.visible = true
	_box_tween = UI.tween(self)
	_box_tween.tween_property(_box, "modulate:a", 1.0 if on else 0.0, 0.16 if on else 0.2)
	if not on:
		_box_tween.tween_callback(func() -> void: _box.visible = false)


func hide_now() -> void:
	if _box_tween != null and _box_tween.is_valid():
		_box_tween.kill()
	_box.modulate.a = 0.0
	_box.visible = false


func _process(delta: float) -> void:
	var dt := UI.rdelta(delta)
	_t += dt
	if is_instance_valid(_choice_menu):
		_cinema_choice_t = _cinema_choice_t + dt if Game.story_cinema else 0.0
		if _cinema_choice_t >= 1.8:
			_choice_menu.activate(0)
	if not _waiting:
		return
	var fast := not Game.story_cinema and (Input.is_action_pressed("skip") or Game.story_speed > 1.0)
	if _typing:
		_shown += dt * CPS * maxf(Game.text_speed(), 0.3) * (8.0 if fast else 1.0)
		var n := int(_shown)
		if n >= _total:
			n = _total
			_typing = false
			_skip_t = 0.0
		if n != _text.visible_characters:
			_text.visible_characters = n
			_blip += 1
			if _blip % 3 == 0:
				Audio.sfx("text_blip", -16.0, 1.0, 0.08)
	else:
		_text.visible_characters = -1
		_arrow.visible = true
		_arrow.modulate.a = 0.45 + 0.55 * absf(sin(_t * 3.4))
		_arrow.position.y = BOX_SIZE.y - 34 + sin(_t * 3.4) * 2.0
		if fast:
			_skip_t += dt
			if _skip_t > (0.48 if Game.story_speed > 1.0 else 0.07):
				_skip_t = 0.0
				advanced.emit()
		elif Game.story_cinema:
			_skip_t += dt
			if _skip_t >= clampf(0.9 + float(_total) * 0.045, 1.2, 4.0):
				advanced.emit()
		else:
			_skip_t = 0.0


func sync_cinema_choice() -> void:
	_cinema_choice_t = 0.0
	if is_instance_valid(_choice_menu):
		_choice_menu.active = not Game.story_cinema
		if Game.story_cinema:
			_choice_menu.select_first(0)


func _input(event: InputEvent) -> void:
	if not _waiting or get_tree().paused:
		return
	if UI.is_advance(event):
		get_viewport().set_input_as_handled()
		if Game.story_cinema:
			return
		if _typing:
			_typing = false
			_text.visible_characters = -1
		else:
			Audio.sfx("ui_click", -12.0, 1.0, 0.05)
			advanced.emit()


# ------------------------------------------------------------------ choices

func choose(prompt: String, labels: Array) -> int:
	while busy:
		await get_tree().process_frame
	busy = true
	hide_now()
	_choice_root = Control.new()
	UI.full_rect(_choice_root)
	_choice_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_choice_root)
	var h := 184.0 + 62.0 * float(labels.size())
	var top := (720.0 - h) * 0.5 - 20.0
	var panel := UI.panel_rect({"color": Color(0.05, 0.045, 0.04, 0.9), "feather": Vector4(90, 50, 90, 50),
		"seed": 7.0, "wash": 0.3})
	UI.place(panel, Vector2(300, top), Vector2(680, h))
	_choice_root.add_child(panel)
	var title := UI.label(prompt, "brush", 32, UI.GOLD_PALE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(title, Vector2(300, top + 34), Vector2(680, 44))
	_choice_root.add_child(title)
	var rule := UI.rule(220.0, UI.VERMILION, 5.0, 4.0)
	rule.position = Vector2(530, top + 84)
	_choice_root.add_child(rule)
	var menu := InkMenu.new()
	menu.allow_cancel = false
	menu.wrap_around = true
	menu.defaults = {"size": 27, "width": 520, "font": "body"}
	menu.add_theme_constant_override("separation", 10)
	menu.position = Vector2(380, top + 106)
	_choice_root.add_child(menu)
	for i in labels.size():
		menu.add_item(str(labels[i]), str(i))
	var keys := preload("res://game/ui/KeyPrompt.gd").new()
	keys.setup("[↑] [↓] / [W] [S] 移动　[Enter] / [J] 确认", 15, Color(UI.PAPER, 0.7))
	UI.place(keys, Vector2(300, top + h - 62.0), Vector2(680, 28))
	_choice_root.add_child(keys)
	menu.active = false
	_choice_root.modulate.a = 0.0
	var tw := UI.tween(self)
	tw.tween_property(_choice_root, "modulate:a", 1.0, 0.3)
	Audio.sfx("page_turn", -8.0)
	# A short guard so the key that closed the previous line cannot pick an option.
	await UI.wait(self, 0.35)
	menu.select_first(0)
	_choice_menu = menu
	sync_cinema_choice()
	var res: Array = await menu.activated
	_choice_menu = null
	var index: int = int(res[0])
	menu.active = false
	Audio.sfx("choice_select", -4.0)
	var out := UI.tween(self)
	out.tween_property(_choice_root, "modulate:a", 0.0, 0.25)
	await out.finished
	_choice_root.queue_free()
	_choice_root = null
	busy = false
	return index


# ------------------------------------------------------------------ barks

## A line that does not take the input: shown near the top for `seconds`.
func bark(speaker: String, text: String, seconds: float = 2.0, style: String = "normal") -> void:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(800, 50)
	var strip := UI.panel_rect({"color": Color(0.05, 0.045, 0.04, 0.78), "feather": Vector4(120, 12, 120, 12),
		"seed": randf() * 9.0, "wash": 0.2})
	row.add_child(strip)
	var line := (speaker + "　" if speaker != "" else "") + text
	var size := 24
	var color: Color = UI.PAPER
	if style == "shout":
		size = 27
		color = Color(1.0, 0.93, 0.82)
	elif style == "whisper":
		size = 21
		color = Color(0.8, 0.77, 0.7, 0.9)
	elif style == "thought":
		color = Color(0.72, 0.78, 0.84)
	var l := UI.rich("body", size, color)
	l.scroll_active = false
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.03, 0.7))
	l.push_paragraph(HORIZONTAL_ALIGNMENT_CENTER)
	l.add_text(line)
	l.pop()
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.place(l, Vector2(0, 0), Vector2(800, 50))
	row.add_child(l)
	var w := clampf(float(line.length()) * float(size) + 190.0, 260.0, 800.0)
	UI.place(strip, Vector2((800.0 - w) * 0.5, 0), Vector2(w, 44))
	_barks.add_child(row)
	row.modulate.a = 0.0
	var tw := row.create_tween()
	tw.tween_property(row, "modulate:a", 1.0, 0.18)
	tw.tween_interval(maxf(seconds - 0.2, 0.3))
	tw.tween_property(row, "modulate:a", 0.0, 0.3)
	tw.tween_callback(row.queue_free)

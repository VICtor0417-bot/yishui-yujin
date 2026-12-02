extends Node2D
## Title — the title screen: 易水 at dawn (the real stage as a living backdrop),
## drifting mist, the calligraphy title 「荆轲」 / 易水余烬, a vermilion seal, the
## vertical couplet and the main menu.
##
## Menu → action
##   继续旅程  (only with a save)        Game.continue_game()
##   新的旅程  (ConfirmDialog if a save)  Game.start_new_game()
##   卷目      ChapterSelect              Game.start_chapter(i)
##   设置      SettingsPanel
##   制作名单  Credits.roll()
##   离去      get_tree().quit()
##
## Test hooks: skip_intro(), open_settings(), open_chapters(), ask_new_game().

const UI = preload("res://game/ui/UITheme.gd")
const InkMenu = preload("res://game/ui/InkMenu.gd")
const InkSeal = preload("res://game/ui/InkSeal.gd")
const VerticalText = preload("res://game/ui/VerticalText.gd")
const ConfirmDialog = preload("res://game/ui/ConfirmDialog.gd")
# Loaded on demand, so a problem in one overlay can never keep the title from
# opening (it is the only way into the game).
const KEY_PROMPT := "res://game/ui/KeyPrompt.gd"
const SETTINGS_PANEL := "res://game/ui/SettingsPanel.gd"
const CHAPTER_SELECT := "res://game/ui/ChapterSelect.gd"
const Credits = preload("res://game/ui/Credits.gd")

const STAGE_PATH := "res://game/stage/Stage.gd"
const SCREEN := Vector2(1280, 720)
const BACKDROP := "s01"
## Camera drift across the backdrop (fractions of the walk range).
const CAM_FROM := 0.29
const CAM_TO := 0.33
const CAM_ZOOM := 1.25
const MENU_W := 380.0

var menu: InkMenu
## The overlay currently open (settings / chapter select / dialog), or null.
var overlay: Node = null

var _stage: Node2D
var _mist_layer: CanvasLayer
var _ui_layer: CanvasLayer
var _overlay_layer: CanvasLayer
var _root: Control
var _title: Label
var _subtitle: Label
var _rule: ColorRect
var _seal: InkSeal
var _couplet: VerticalText
var _footer: Control
var _intro: Tween
var _intro_done := false
var _busy := false
var _leaving := false


func can_pause() -> bool:
	return false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.035, 0.032, 0.03))
	_build_backdrop()
	_build_mist()
	_build_ui()
	Audio.play_music("title")
	Audio.play_ambience("amb_river")
	_play_intro()


# ------------------------------------------------------------------ backdrop

func _build_backdrop() -> void:
	if ResourceLoader.exists(STAGE_PATH):
		var script: Script = load(STAGE_PATH) as Script
		if script != null:
			_stage = script.new() as Node2D
	if _stage == null:
		_build_fallback_backdrop()
		return
	add_child(_stage)
	_stage.call("load_backdrop", BACKDROP, {"weather": "mist", "intensity": 0.5, "grade": "dawn",
		"zoom": CAM_ZOOM, "camera_x": CAM_FROM})
	# A lone figure on the bank, looking out over the water.
	var jk: Node = _stage.call("spawn_actor", "jk", "npc:jingke", 0.415, {"face": 1})
	if jk != null and jk.has_method("set_controllable"):
		jk.call("set_controllable", false)
	var cam: Camera2D = _stage.get("camera") as Camera2D
	if cam != null:
		var x0: float = float(_stage.call("frac_to_x", CAM_FROM))
		var x1: float = float(_stage.call("frac_to_x", CAM_TO))
		cam.set("target", null)
		cam.set("focus_x", x0)
		cam.call("snap")
		var tw := cam.create_tween().set_loops()
		tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cam, "focus_x", x1, 48.0)
		tw.tween_property(cam, "focus_x", x0, 48.0)


func _build_fallback_backdrop() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var paper := UI.paper_rect({"seed": 3.3, "age": 0.7, "paper_color": Color(0.86, 0.78, 0.66),
		"paper_dark": Color(0.72, 0.62, 0.5)})
	paper.size = SCREEN
	layer.add_child(paper)
	var water := UI.panel_rect({"color": Color(0.42, 0.4, 0.38, 0.5), "feather": Vector4(0, 90, 0, 0), "seed": 5.0})
	water.position = Vector2(0, 470)
	water.size = Vector2(1280, 250)
	layer.add_child(water)


func _build_mist() -> void:
	# Above the stage post-process (layers 1-3), below the UI (10).
	_mist_layer = CanvasLayer.new()
	_mist_layer.layer = 5
	add_child(_mist_layer)
	var bands := [
		# [y, height, colour, speed, scale, seed, density]
		[300.0, 250.0, Color(0.97, 0.93, 0.86, 0.5), 5.0, 300.0, 1.7, 1.0],
		[470.0, 230.0, Color(0.95, 0.93, 0.9, 0.42), -8.0, 230.0, 6.1, 1.0],
		[590.0, 190.0, Color(0.93, 0.9, 0.86, 0.5), 11.0, 260.0, 9.4, 1.1],
	]
	for b in bands:
		var spec: Array = b
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = Vector2(0, float(spec[0]))
		r.size = Vector2(1280, float(spec[1]))
		r.material = UI.mat("mist", {"color": spec[2], "rect_size": r.size, "speed": float(spec[3]),
			"scale": float(spec[4]), "seed": float(spec[5]), "density": float(spec[6])})
		_mist_layer.add_child(r)


# ------------------------------------------------------------------ ui

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 10
	add_child(_ui_layer)
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 20
	add_child(_overlay_layer)
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.size = SCREEN
	_ui_layer.add_child(_root)

	# A pale wash of paper light behind the menu column, so the ink reads
	# cleanly whatever drifts behind it.
	var wash := UI.panel_rect({"color": Color(0.955, 0.925, 0.86, 0.42), "feather": Vector4(150, 110, 150, 60),
		"seed": 2.4, "wash": 0.3, "grain": 0.02, "rough": 1.2})
	wash.position = Vector2(370, 340)
	wash.size = Vector2(540, 380)
	_root.add_child(wash)

	# Title 「荆轲」
	_title = UI.label("荆轲", "title", 176, UI.INK)
	_title.add_theme_font_override("font", UI.spaced("title", 6))
	_title.position = Vector2(340, 26)
	_title.size = Vector2(600, 232)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.material = UI.mat("ink_text", {"progress": 0.0, "box_size": _title.size, "direction": 0,
		"seed": 1.6, "soft": 0.2, "bleed": 3.0})
	_root.add_child(_title)

	_rule = UI.brush_rect({"fill_color": Color(UI.INK, 0.8), "dry": 0.6, "thickness": 0.3, "taper": 0.9,
		"rough": 0.8, "seed": 3.1, "reveal": 0.0})
	_rule.position = Vector2(480, 254)
	_rule.size = Vector2(320, 9)
	_root.add_child(_rule)

	_subtitle = UI.label("易水余烬", "brush", 44, Color(UI.INK, 0.9))
	_subtitle.add_theme_font_override("font", UI.spaced("brush", 26))
	_subtitle.position = Vector2(353, 264)
	_subtitle.size = Vector2(600, 60)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.modulate.a = 0.0
	_root.add_child(_subtitle)

	_seal = InkSeal.new()
	_seal.setup("刺秦", 62.0, false, {"seed": 1.3, "wear": 0.45})
	_seal.position = Vector2(836, 184)
	_seal.modulate.a = 0.0
	_root.add_child(_seal)

	# Vertical couplet on the right.
	_couplet = VerticalText.new()
	_couplet.setup("风萧萧兮易水寒\n壮士一去兮不复还", 32, "brush", Color(UI.INK, 0.88))
	_couplet.position = Vector2(SCREEN.x - 86.0 - _couplet.size.x, 56.0)
	_couplet.reveal = 0.0
	_root.add_child(_couplet)

	_build_menu()

	# Footer: key hints + version.
	_footer = Control.new()
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.size = SCREEN
	_footer.modulate.a = 0.0
	_root.add_child(_footer)
	var hint: Control = _kit(KEY_PROMPT)
	if hint != null:
		hint.call("setup", "[↑] [↓] / [W] [S] 移动　[Enter] / [J] 确认", 15, Color(UI.INK, 0.8), false)
		hint.set("alignment", BoxContainer.ALIGNMENT_END)
	else:
		var plain := UI.label("↑ ↓ / W S 移动　Enter / J 确认", "body", 15, Color(UI.INK, 0.8))
		plain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		plain.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hint = plain
	hint.position = Vector2(SCREEN.x - 520.0 - 110.0, 682.0)
	hint.size = Vector2(520, 28)
	_footer.add_child(hint)
	var ver := UI.label("v" + str(Game.VERSION), "body", 15, Color(UI.INK, 0.6))
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ver.position = Vector2(SCREEN.x - 100.0, 682.0)
	ver.size = Vector2(76, 28)
	_footer.add_child(ver)
	_sync_rect_sizes(_root)


func _build_menu() -> void:
	menu = InkMenu.new()
	menu.allow_cancel = false
	menu.active = false
	menu.defaults = {"dark": false, "size": 31, "width": MENU_W, "height": 46, "align": "center",
		"text_color": Color(0.1, 0.09, 0.08, 0.92), "text_hi": Color(0.98, 0.95, 0.87),
		"stroke_color": Color(0.075, 0.066, 0.06, 0.9)}
	menu.add_theme_constant_override("separation", 2)
	var has_save: bool = Game.has_save()
	if has_save:
		var b := menu.add_item("继续旅程", "continue")
		_add_save_note(b)
	menu.add_item("新的旅程", "new")
	menu.add_item("卷目", "chapters")
	# 通关（字幕之后的「演武场」已解锁那一页）才会出现的入口。
	if bool(Game.get_flag("dream_unlocked", false)):
		menu.add_item("演武场", "arena")
	menu.add_item("设置", "settings")
	menu.add_item("制作名单", "credits")
	menu.add_item("离去", "quit")
	var n := menu.items.size()
	var h := float(n) * 46.0 + float(n - 1) * 2.0
	menu.position = Vector2((SCREEN.x - MENU_W) * 0.5, 664.0 - h)
	menu.size = Vector2(MENU_W, h)
	_root.add_child(menu)
	for it in menu.items:
		it.modulate.a = 0.0
	menu.activated.connect(_on_activated)


## Small note beside 继续旅程 with the saved chapter.
func _add_save_note(b: Control) -> void:
	var idx := clampi(int(Game.progress.get("current", 0)), 0, Game.CHAPTERS.size() - 1)
	var ch: Dictionary = Game.CHAPTERS[idx]
	var num := str(ch.get("num", ""))
	var text := str(ch.get("name", ""))
	if num != "":
		text = "%s · %s" % [num, text]
	else:
		text = "尾声 · " + text
	var tw: float = UI.font("title").get_string_size("继续旅程", HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x
	var note := UI.label(text, "body", 17, Color(UI.VERMILION, 0.95))
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.position = Vector2((MENU_W + tw) * 0.5 + 44.0, 2.0)
	note.size = Vector2(240, 46)
	b.add_child(note)


# ------------------------------------------------------------------ intro

func _play_intro() -> void:
	_intro = UI.tween(self)
	_intro.set_parallel(true)
	var tm := _title.material as ShaderMaterial
	_intro.tween_property(tm, "shader_parameter/progress", 1.0, 1.7).set_delay(0.55) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_intro.tween_callback(func() -> void: UI.sfx("brush_stroke", -5.0, 0.9)).set_delay(0.6)
	var rm := _rule.material as ShaderMaterial
	_intro.tween_property(rm, "shader_parameter/reveal", 1.0, 0.7).set_delay(1.7) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro.tween_property(_subtitle, "modulate:a", 1.0, 0.9).set_delay(1.9)
	_intro.tween_callback(_stamp_seal).set_delay(2.3)
	_intro.tween_property(_couplet, "reveal", float(_couplet.total_chars()) + 3.0, 3.4).set_delay(2.0)
	for i in menu.items.size():
		_intro.tween_property(menu.items[i], "modulate:a", 1.0, 0.45).set_delay(2.5 + 0.1 * float(i))
	_intro.tween_property(_footer, "modulate:a", 1.0, 0.6).set_delay(3.1)
	_intro.tween_callback(_enable_menu).set_delay(2.6 + 0.1 * float(menu.items.size()))


func _stamp_seal() -> void:
	_seal.stamp(0.0, true)


func _enable_menu() -> void:
	if _intro_done:
		return
	_intro_done = true
	if not _busy and not _leaving:
		menu.active = true
	menu.select_first(0)


## Jump to the end of the entrance animation.
func skip_intro() -> void:
	if _intro != null and _intro.is_valid():
		_intro.custom_step(30.0)
	_enable_menu()


func _input(event: InputEvent) -> void:
	if _intro_done or _leaving:
		return
	var pressed := false
	if event is InputEventKey:
		pressed = (event as InputEventKey).pressed and not event.is_echo()
	elif event is InputEventJoypadButton:
		pressed = (event as InputEventJoypadButton).pressed
	elif event is InputEventMouseButton:
		pressed = (event as InputEventMouseButton).pressed
	if pressed:
		get_viewport().set_input_as_handled()
		skip_intro()


# ------------------------------------------------------------------ actions

func _on_activated(_i: int, id: String) -> void:
	if _busy or _leaving or Game.transitioning:
		return
	match id:
		"continue":
			_leave()
			Game.continue_game()
		"new":
			ask_new_game()
		"chapters":
			open_chapters()
		"arena":
			_leave()
			Game.goto_scene("res://game/arena/TrainingGround.tscn")
		"settings":
			open_settings()
		"credits":
			open_credits()
		"quit":
			_quit()


func _leave() -> void:
	_leaving = true
	menu.active = false


func _begin_overlay(node: Node) -> void:
	_busy = true
	menu.active = false
	overlay = node


func _end_overlay() -> void:
	overlay = null
	_busy = false
	if not _leaving and is_inside_tree():
		menu.active = true


## The kit keeps its "rect_size" shader uniforms in sync through Control.resized,
## which does not fire for controls sized before they enter the tree (cards,
## dialogs: their paper would stay invisible). Push the sizes once after adding.
func _sync_rect_sizes(n: Node) -> void:
	if n is Control:
		var c := n as Control
		var m := c.material as ShaderMaterial
		if m != null and m.get_shader_parameter("rect_size") != null:
			m.set_shader_parameter("rect_size", c.size)
	for child in n.get_children():
		_sync_rect_sizes(child)


## Instance a kit control by script path (null if unavailable).
func _kit(path: String) -> Control:
	var script: Script = null
	if ResourceLoader.exists(path):
		script = load(path) as Script
	if script == null or not script.can_instantiate():
		push_warning("Title: cannot load %s" % path)
		return null
	return script.new() as Control


func ask_new_game() -> void:
	if not Game.has_save():
		_leave()
		Game.start_new_game()
		return
	var d := ConfirmDialog.new()
	d.setup("开始新的旅程？", "已有的行程与卷目进度将被覆盖。", {"ok": "启程", "cancel": "且慢"})
	_begin_overlay(d)
	_overlay_layer.add_child(d)
	_sync_rect_sizes(d)
	var ok: bool = await d.ask()
	if ok:
		_leave()
	_end_overlay()
	if ok:
		Game.start_new_game()


func open_chapters() -> void:
	var cs: Control = _kit(CHAPTER_SELECT)
	if cs == null:
		return
	_begin_overlay(cs)
	_overlay_layer.add_child(cs)
	_sync_rect_sizes(cs)
	cs.connect("chosen", _on_chapter_chosen)
	await Signal(cs, "closed")
	_end_overlay()


func _on_chapter_chosen(index: int) -> void:
	_leave()
	Game.start_chapter(index)


func open_settings(tab: String = "settings") -> void:
	var p: Control = _kit(SETTINGS_PANEL)
	if p == null:
		return
	p.call("setup", {"tab": tab})
	_begin_overlay(p)
	_overlay_layer.add_child(p)
	_sync_rect_sizes(p)
	await Signal(p, "closed")
	_end_overlay()


func open_credits() -> void:
	var c := Credits.new()
	c.show_speed_hint = true
	_begin_overlay(c)
	add_child(c)
	_sync_rect_sizes(c)
	await c.roll()
	_end_overlay()


func _quit() -> void:
	_leave()
	await Game.ink(true, 0.6)
	get_tree().quit()

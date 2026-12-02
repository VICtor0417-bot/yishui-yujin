extends Node
## Autoload "Game": global state, settings, save data, chapter flow, scene
## transitions, input map, global feedback requests (shake / flash / slow-mo).
##
## Other modules talk to the camera and screen through the signals below so that
## combat code never needs a direct reference to the stage.

signal settings_changed
signal shake_requested(amount: float, direction: float)
signal flash_requested(color: Color, duration: float, tint: Color)
signal chapter_started(index: int)
signal transition_finished

const VERSION := "1.5"
const SETTINGS_PATH := "user://settings.cfg"
const SAVE_PATH := "user://save_v14.cfg"
const LEGACY_SAVE_PATH := "user://save.cfg"
const CHAPTER_SCENE := "res://game/story/Chapter.tscn"
const TITLE_SCENE := "res://game/ui/Title.tscn"
const PAUSE_MENU := "res://game/ui/PauseMenu.gd"

## Chapter table. "scene" chapters load a dedicated scene; the others run their
## "script" inside the generic Chapter.tscn runner.
const CHAPTERS := [
	{"id": "prologue", "num": "序章", "name": "易水寒", "subtitle": "风萧萧兮易水寒，壮士一去兮不复还",
		"script": "res://game/story/chapters/Prologue.gd", "map_node": "yishui"},
	{"id": "ch1", "num": "第一章", "name": "白衣送别", "subtitle": "太子及宾客知其事者，皆白衣冠以送之",
		"script": "res://game/story/chapters/Ch1_Farewell.gd", "map_node": "yishui"},
	{"id": "ch2", "num": "第二章", "name": "月下同舟", "subtitle": "夜渡易水，同舟共语",
		"script": "res://game/story/chapters/Ch2_Boat.gd", "map_node": "yishui"},
	{"id": "ch3", "num": "第三章", "name": "沙岸论剑", "subtitle": "剑者，心之所向也",
		"script": "res://game/story/chapters/Ch3_Spar.gd", "map_node": "zhongshan"},
	{"id": "ch4", "num": "第四章", "name": "西入秦关", "subtitle": "千里西行，青山入关",
		"script": "res://game/story/chapters/Ch4_Pass.gd", "map_node": "hangu"},
	{"id": "ch5", "num": "第五章", "name": "咸阳献图", "subtitle": "秦王大喜，设九宾，见燕使者咸阳宫",
		"script": "res://game/story/chapters/Ch5_Palace.gd", "map_node": "xianyang"},
	{"id": "ch6", "num": "第六章", "name": "殿上惊变", "subtitle": "图穷而匕首见",
		"script": "res://game/story/chapters/Ch6_Assassination.gd", "map_node": "xianyang"},
	{"id": "ch7", "num": "第七章", "name": "血染咸阳", "subtitle": "壮士一去兮",
		"script": "res://game/story/chapters/Ch7_Escape.gd", "map_node": "xianyang"},
	{"id": "ch8", "num": "终章", "name": "故渡归燕", "subtitle": "属于荆轲的故事，还在继续",
		"script": "res://game/story/chapters/Ch8_Return.gd", "map_node": "yishui"},
	{"id": "ending", "num": "", "name": "余烬", "subtitle": "",
		"script": "res://game/story/chapters/Ending.gd", "map_node": "yishui"},
]

const DIFFICULTY_NAMES := ["剧情", "侠客", "死士"]

var settings := {
	"music": 0.8, "sfx": 0.9, "ambience": 0.7, "shake": 1.0,
	"fullscreen": false, "text_speed": 1.0, "difficulty": 1,
}
var progress := {}
var current_index := 0
var transitioning := false
## Tests turn this off so hands-free runs never touch the player's save file.
var save_enabled := true

var _overlay_layer: CanvasLayer
var _overlay: ColorRect
var _overlay_mat: ShaderMaterial
var _fonts := {}
var story_fast_forward_mouse := false
var story_fast_forward_progress := 0.0
var story_fast_forward_wait_for_b_release := false
var story_cinema := false
var story_speed := 1.0
var _slowmo_scale := 1.0
var _slowmo_token := 0
var _pause_menu: Node


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()


func _ready() -> void:
	_reset_progress()
	load_settings()
	load_progress()
	_build_overlay()
	ThemeDB.fallback_font = font("body")
	ThemeDB.fallback_font_size = 20
	apply_settings()


# ---------------------------------------------------------------- input map

func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"jump": [KEY_SPACE],
		"attack": [KEY_J],
		"guard": [KEY_K],
		"dodge": [KEY_L, KEY_SHIFT],
		"skill_1": [KEY_U, KEY_Q],
		"skill_2": [KEY_I, KEY_E],
		"skill_3": [KEY_O, KEY_R],
		"interact": [KEY_F],
		"pause": [KEY_ESCAPE],
		"advance": [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_F],
		"fast_forward": [KEY_B],
		"skip": [KEY_CTRL],
		"ui_debug_next": [KEY_F9],
	}
	var mouse := {"attack": MOUSE_BUTTON_LEFT, "guard": MOUSE_BUTTON_RIGHT, "advance": MOUSE_BUTTON_LEFT}
	var pad := {
		"jump": JOY_BUTTON_A, "dodge": JOY_BUTTON_B, "attack": JOY_BUTTON_X, "skill_1": JOY_BUTTON_Y,
		"guard": JOY_BUTTON_RIGHT_SHOULDER, "skill_2": JOY_BUTTON_LEFT_SHOULDER,
		"pause": JOY_BUTTON_START, "advance": JOY_BUTTON_A, "interact": JOY_BUTTON_BACK,
		"move_left": JOY_BUTTON_DPAD_LEFT, "move_right": JOY_BUTTON_DPAD_RIGHT,
		"move_up": JOY_BUTTON_DPAD_UP, "move_down": JOY_BUTTON_DPAD_DOWN,
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.35)
		InputMap.action_erase_events(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		if mouse.has(action):
			var mb := InputEventMouseButton.new()
			mb.button_index = mouse[action]
			InputMap.action_add_event(action, mb)
		if pad.has(action):
			var jb := InputEventJoypadButton.new()
			jb.button_index = pad[action]
			InputMap.action_add_event(action, jb)
	# Analog stick + right trigger.
	var axes := [["move_left", JOY_AXIS_LEFT_X, -1.0], ["move_right", JOY_AXIS_LEFT_X, 1.0],
		["move_up", JOY_AXIS_LEFT_Y, -1.0], ["move_down", JOY_AXIS_LEFT_Y, 1.0],
		["skill_3", JOY_AXIS_TRIGGER_RIGHT, 1.0]]
	for a in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = a[1]
		jm.axis_value = a[2]
		InputMap.action_add_event(a[0], jm)


## Human readable key name for prompts, e.g. key_hint("skill_1") -> "U / Q".
func key_hint(action: String) -> String:
	var names: Array[String] = []
	if not InputMap.has_action(action):
		return action
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			names.append(OS.get_keycode_string(ev.physical_keycode))
		elif ev is InputEventMouseButton:
			names.append("鼠标左键" if ev.button_index == MOUSE_BUTTON_LEFT else "鼠标右键")
	return " / ".join(names)


# ---------------------------------------------------------------- fonts

## kind: "title" (brush calligraphy, big titles), "brush" (running script for
## names / chapter cards), "body" (readable kai for dialogue and UI).
func font(kind: String = "body") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var files := {
		"title": ["res://assets/fonts/title.ttf", "res://assets/fonts/title.otf"],
		"brush": ["res://assets/fonts/brush.ttf", "res://assets/fonts/brush.otf"],
		"body": ["res://assets/fonts/body.ttf", "res://assets/fonts/body.otf"],
	}
	var fallback := {
		"title": ["STXingkai", "华文行楷", "STKaiti", "KaiTi", "Microsoft YaHei"],
		"brush": ["STXingkai", "华文行楷", "STKaiti", "KaiTi", "Microsoft YaHei"],
		"body": ["STKaiti", "华文楷体", "KaiTi", "楷体", "Microsoft YaHei", "SimHei"],
	}
	var f: Font = null
	for path in files.get(kind, files["body"]):
		if ResourceLoader.exists(path):
			f = load(path)
			break
	if f == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(fallback.get(kind, fallback["body"]))
		f = sf
	# Always fall back to YaHei for glyphs the chosen face is missing.
	var yahei := SystemFont.new()
	yahei.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
	f.fallbacks = [yahei]
	_fonts[kind] = f
	return f


# ---------------------------------------------------------------- settings

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in settings.keys():
			settings[k] = cfg.get_value("settings", k, settings[k])


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings.keys():
		cfg.set_value("settings", k, settings[k])
	cfg.save(SETTINGS_PATH)


func set_setting(key: String, value) -> void:
	settings[key] = value
	apply_settings()
	save_settings()


func apply_settings() -> void:
	if get_node_or_null("/root/Audio") != null:
		get_node("/root/Audio").apply_volumes()
	var want_full: bool = settings.fullscreen
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.window_get_mode()
		var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if want_full and not is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif not want_full and is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	settings_changed.emit()


## Multiplier applied to damage the player side receives.
func damage_taken_mult() -> float:
	return [0.45, 1.0, 1.45][clampi(int(settings.difficulty), 0, 2)]


## Multiplier applied to enemy aggression / attack frequency.
func enemy_aggression() -> float:
	return [0.7, 1.0, 1.3][clampi(int(settings.difficulty), 0, 2)]


func text_speed() -> float:
	return float(settings.text_speed)


# ---------------------------------------------------------------- progress

func _reset_progress() -> void:
	progress = {"unlocked": 1, "current": 0, "bond": 0, "flags": {}, "skills": [], "started": false}


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK or cfg.load(LEGACY_SAVE_PATH) == OK:
		for k in progress.keys():
			progress[k] = cfg.get_value("progress", k, progress[k])
	current_index = int(progress.current)


func save_progress() -> void:
	progress.current = current_index
	if not save_enabled:
		return
	var cfg := ConfigFile.new()
	for k in progress.keys():
		cfg.set_value("progress", k, progress[k])
	cfg.save(SAVE_PATH)


func has_save() -> bool:
	return bool(progress.get("started", false))


func set_flag(key: String, value = true) -> void:
	progress.flags[key] = value


func get_flag(key: String, default = null):
	return progress.flags.get(key, default)


func add_bond(amount: int = 1) -> void:
	progress.bond = int(progress.bond) + amount


func bond() -> int:
	return int(progress.bond)


func unlock_skill(id: String) -> void:
	if not progress.skills.has(id):
		progress.skills.append(id)


func has_skill(id: String) -> bool:
	return progress.skills.has(id)


func chapter(index: int = -1) -> Dictionary:
	if index < 0:
		index = current_index
	return CHAPTERS[clampi(index, 0, CHAPTERS.size() - 1)]


func chapter_index_by_id(id: String) -> int:
	for i in CHAPTERS.size():
		if CHAPTERS[i].id == id:
			return i
	return -1


func start_new_game() -> void:
	var keep := settings.duplicate()
	_reset_progress()
	settings = keep
	progress.started = true
	start_chapter(0)


func continue_game() -> void:
	start_chapter(clampi(int(progress.current), 0, CHAPTERS.size() - 1))


## Start a chapter by index. Skills are granted so that chapter select works
## even when earlier chapters were skipped.
func start_chapter(index: int) -> void:
	current_index = clampi(index, 0, CHAPTERS.size() - 1)
	progress.started = true
	progress.unlocked = maxi(int(progress.unlocked), current_index + 1)
	var id: String = CHAPTERS[current_index].id
	var order := ["prologue", "ch1", "ch2", "ch3", "ch4", "ch5", "ch6", "ch7", "ch8", "ending"]
	var pos := order.find(id)
	if pos >= order.find("ch4"):
		set_flag("hud_vitals", true)
		unlock_skill("yishui_han")
		unlock_skill("feng_xiaoxiao")
	if pos >= order.find("ch8"):
		unlock_skill("tuqiong")
	else:
		# Chapters restart at their opening, before the dagger reveal.
		progress.skills.erase("tuqiong")
	save_progress()
	var entry: Dictionary = CHAPTERS[current_index]
	var path: String = entry.get("scene", CHAPTER_SCENE)
	chapter_started.emit(current_index)
	goto_scene(path)


func complete_chapter() -> void:
	var next := current_index + 1
	progress.unlocked = maxi(int(progress.unlocked), next + 1)
	if next >= CHAPTERS.size():
		goto_title()
		return
	start_chapter(next)


func goto_title() -> void:
	story_cinema = false
	goto_scene(TITLE_SCENE)


# ---------------------------------------------------------------- transitions

func _build_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 120
	_overlay_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay_layer)
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_mat = ShaderMaterial.new()
	_overlay_mat.shader = load("res://game/core/ink_wipe.gdshader")
	_overlay_mat.set_shader_parameter("progress", 0.0)
	_overlay.material = _overlay_mat
	_overlay.visible = false
	_overlay_layer.add_child(_overlay)


## Animate the ink overlay. cover=true inks the screen, false reveals it.
func ink(cover: bool, duration: float = 0.8, style: String = "ink") -> void:
	_overlay.visible = true
	_overlay_mat.set_shader_parameter("mode", 0 if style == "ink" else 1)
	var from := 0.0 if cover else 1.0
	var to := 1.0 if cover else 0.0
	var t := 0.0
	while t < duration:
		await get_tree().process_frame
		t += _real_delta() * story_speed
		_overlay_mat.set_shader_parameter("progress", lerpf(from, to, smoothstep(0.0, 1.0, clampf(t / duration, 0.0, 1.0))))
	_overlay_mat.set_shader_parameter("progress", to)
	if not cover:
		_overlay.visible = false


var _last_tick := 0
func _real_delta() -> float:
	var now := Time.get_ticks_usec()
	if _last_tick == 0:
		_last_tick = now
	var d := float(now - _last_tick) / 1000000.0
	_last_tick = now
	return clampf(d, 0.0, 0.1)


func goto_scene(path: String, style: String = "ink", duration: float = 0.75) -> void:
	if transitioning:
		return
	transitioning = true
	cancel_story_fast_forward()
	_real_delta()
	await ink(true, duration, style)
	close_pause_menu()
	get_tree().paused = false
	cancel_slowmo()
	set_story_speed(1.0)
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("Game.goto_scene: cannot open %s (%d)" % [path, err])
		if path != TITLE_SCENE and ResourceLoader.exists(TITLE_SCENE):
			get_tree().change_scene_to_file(TITLE_SCENE)
	await get_tree().process_frame
	await get_tree().process_frame
	_real_delta()
	await ink(false, duration, style)
	cancel_story_fast_forward()
	transitioning = false
	transition_finished.emit()


# ---------------------------------------------------------------- feedback

## Screen shake request (0..1+). direction: -1/1 horizontal kick, 0 none.
func shake(amount: float, direction: float = 0.0) -> void:
	shake_requested.emit(amount * float(settings.shake), direction)


func flash(color: Color = Color.WHITE, duration: float = 0.12, tint: Color = Color.TRANSPARENT) -> void:
	flash_requested.emit(color, duration, tint)


## Global slow motion for `real_seconds` of wall-clock time. Newer calls win.
func slowmo(scale: float, real_seconds: float) -> void:
	_slowmo_token += 1
	var token := _slowmo_token
	_slowmo_scale = clampf(scale, 0.02, 1.0)
	Engine.time_scale = story_speed * _slowmo_scale
	await get_tree().create_timer(real_seconds, true, false, true).timeout
	if token == _slowmo_token:
		cancel_slowmo()


func cancel_slowmo() -> void:
	_slowmo_token += 1
	_slowmo_scale = 1.0
	Engine.time_scale = story_speed


func cancel_story_fast_forward() -> void:
	story_fast_forward_mouse = false
	story_fast_forward_progress = 0.0
	story_fast_forward_wait_for_b_release = (Input.is_physical_key_pressed(KEY_B) or Input.is_action_pressed("fast_forward"))
	set_story_speed(1.0)


func set_story_speed(speed: float) -> void:
	if story_speed == speed:
		return
	story_speed = speed
	Engine.time_scale = story_speed * _slowmo_scale
	for tw in get_tree().get_processed_tweens():
		if tw.has_meta("story_clock"):
			tw.set_speed_scale(speed)


## Wait for wall-clock seconds regardless of time scale or pause.
func wait_real(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


# ---------------------------------------------------------------- pause

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not event.is_echo():
		if _pause_menu != null and is_instance_valid(_pause_menu):
			return  # the menu handles its own closing
		var scene := get_tree().current_scene
		if scene != null and scene.has_method("can_pause") and scene.can_pause() and not transitioning:
			open_pause_menu()
			get_viewport().set_input_as_handled()


func open_pause_menu() -> void:
	if not ResourceLoader.exists(PAUSE_MENU):
		return
	_pause_menu = load(PAUSE_MENU).new()
	_pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_menu)
	get_tree().paused = true
	if _pause_menu.has_signal("closed"):
		_pause_menu.closed.connect(close_pause_menu)


func close_pause_menu() -> void:
	if _pause_menu != null and is_instance_valid(_pause_menu):
		_pause_menu.queue_free()
	_pause_menu = null
	get_tree().paused = false


func is_paused() -> bool:
	return get_tree().paused

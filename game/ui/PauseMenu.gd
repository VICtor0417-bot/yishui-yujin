extends CanvasLayer
## PauseMenu — created by Game.open_pause_menu() with `.new()`; Game pauses the
## tree and frees this node when `closed` fires. Everything here runs while the
## tree is paused (Game sets process_mode ALWAYS on this node; children
## inherit) and in real time.
##
## Menu → action
##   继续      emit closed
##   重试本段  (only if current_scene.retry_checkpoint exists) ConfirmDialog →
##             emit closed, then current_scene.retry_checkpoint()
##   设置      SettingsPanel
##   按键说明  SettingsPanel on the 按键说明 page
##   返回标题  ConfirmDialog → Game.goto_title()
## Esc / pause / B closes.

signal closed

const UI = preload("res://game/ui/UITheme.gd")
const InkMenu = preload("res://game/ui/InkMenu.gd")
const PaperCard = preload("res://game/ui/PaperCard.gd")
const VerticalText = preload("res://game/ui/VerticalText.gd")
const ConfirmDialog = preload("res://game/ui/ConfirmDialog.gd")
# Loaded on demand so the pause menu itself never depends on them.
const KEY_PROMPT := "res://game/ui/KeyPrompt.gd"
const SETTINGS_PANEL := "res://game/ui/SettingsPanel.gd"

const SCREEN := Vector2(1280, 720)
const ITEM_H := 50.0
## Actions whose pressed state must not leak back into gameplay on resume.
const SWALLOW := ["pause", "advance", "attack", "jump", "guard", "dodge", "interact",
	"skill_1", "skill_2", "skill_3"]

var menu: InkMenu
## The overlay currently open (settings / dialog), or null.
var overlay: Node = null

var _root: Control
var _dim: ColorRect
var _card: PaperCard
var _deco: Control
var _closing := false


func _init() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.size = SCREEN
	add_child(_root)

	_dim = ColorRect.new()
	_dim.color = Color.WHITE
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.size = SCREEN
	_dim.material = UI.mat("screen_dim", {"amount": 0.0, "darken": 0.2, "blur": 3.0})
	_root.add_child(_dim)

	# Faint couplet either side of the card.
	_deco = Control.new()
	_deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deco.size = SCREEN
	_deco.modulate.a = 0.0
	_root.add_child(_deco)
	var right := VerticalText.new()
	right.setup("风萧萧兮易水寒", 34, "brush", Color(UI.PAPER, 0.3))
	right.position = Vector2(SCREEN.x - 150.0 - right.size.x, (SCREEN.y - right.size.y) * 0.5 - 40.0)
	_deco.add_child(right)
	var left := VerticalText.new()
	left.setup("壮士一去兮不复还", 34, "brush", Color(UI.PAPER, 0.3))
	left.position = Vector2(150.0, (SCREEN.y - left.size.y) * 0.5 + 40.0)
	_deco.add_child(left)

	var scene := get_tree().current_scene
	var can_retry := scene != null and scene.has_method("retry_checkpoint")
	var entries := [["继  续", "resume"]]
	if can_retry:
		entries.append(["重试本段", "retry"])
	entries.append(["设  置", "settings"])
	entries.append(["按键说明", "keys"])
	entries.append(["返回标题", "title"])

	var n := entries.size()
	var card_size := Vector2(440.0, 226.0 + float(n) * (ITEM_H + 2.0))
	_card = PaperCard.new()
	_card.setup(card_size, "暂  停", "止", {"seed": 4.6, "heading_size": 42})
	_root.add_child(_card)
	var c: Control = _card.content

	var ch: Dictionary = Game.chapter()
	var num := str(ch.get("num", ""))
	var where := str(ch.get("name", ""))
	where = ("%s · %s" % [num, where]) if num != "" else ("尾声 · " + where)
	var chap := UI.label(where, "brush", 25, UI.VERMILION)
	chap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chap.position = Vector2(0, 92)
	chap.size = Vector2(card_size.x, 36)
	c.add_child(chap)
	var rule := UI.rule(200.0, Color(UI.INK, 0.4), 5.0, 7.3)
	rule.position = Vector2((card_size.x - 200.0) * 0.5, 134)
	c.add_child(rule)

	menu = InkMenu.new()
	menu.active = false
	menu.defaults = {"dark": false, "size": 30, "width": 340, "height": ITEM_H, "align": "center"}
	menu.add_theme_constant_override("separation", 2)
	for e in entries:
		var entry: Array = e
		menu.add_item(str(entry[0]), str(entry[1]))
	menu.position = Vector2((card_size.x - 340.0) * 0.5, 152)
	menu.size = Vector2(340, float(n) * (ITEM_H + 2.0))
	c.add_child(menu)
	menu.select_first(0)
	menu.activated.connect(_on_activated)
	menu.cancelled.connect(close)

	var hint: Control = _kit(KEY_PROMPT)
	if hint != null:
		hint.call("setup", "[↑] [↓] / [W] [S] 移动　[Enter] / [J] 确认　[Esc] 返回", 13, UI.INK_GREY, false)
	else:
		var plain := UI.label("↑ ↓ / W S 移动　Enter / J 确认　Esc 返回", "body", 15, UI.INK_GREY)
		plain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint = plain
	hint.position = Vector2(0, card_size.y - 60.0)
	hint.size = Vector2(card_size.x, 28)
	c.add_child(hint)

	_sync_rect_sizes(_root)
	var tw := UI.tween(self)
	tw.set_parallel(true)
	tw.tween_property(_dim.material, "shader_parameter/amount", 1.0, 0.25)
	tw.tween_property(_deco, "modulate:a", 1.0, 0.6)
	# The press that opened the menu must not close it again.
	tw.tween_callback(_arm).set_delay(0.15)
	_card.appear()


func _arm() -> void:
	if not _closing and overlay == null:
		menu.active = true


func _on_activated(_i: int, id: String) -> void:
	if _closing or overlay != null:
		return
	match id:
		"resume":
			close()
		"retry":
			_retry()
		"settings":
			_open_settings("settings")
		"keys":
			_open_settings("keys")
		"title":
			_to_title()


## The kit syncs its "rect_size" shader uniforms through Control.resized, which
## does not fire for controls sized before they enter the tree (the paper of
## cards and dialogs would stay invisible). Push the sizes once after adding.
func _sync_rect_sizes(n: Node) -> void:
	if n is Control:
		var c := n as Control
		var m := c.material as ShaderMaterial
		if m != null and m.get_shader_parameter("rect_size") != null:
			m.set_shader_parameter("rect_size", c.size)
	for child in n.get_children():
		_sync_rect_sizes(child)


func _kit(path: String) -> Control:
	var script: Script = null
	if ResourceLoader.exists(path):
		script = load(path) as Script
	if script == null or not script.can_instantiate():
		push_warning("PauseMenu: cannot load %s" % path)
		return null
	return script.new() as Control


func _begin_overlay(node: Control) -> void:
	overlay = node
	menu.active = false
	_root.add_child(node)
	_sync_rect_sizes(node)


func _end_overlay() -> void:
	overlay = null
	if not _closing and is_inside_tree():
		menu.active = true


func _open_settings(tab: String) -> void:
	var p: Control = _kit(SETTINGS_PANEL)
	if p == null:
		UI.sfx("ui_back", -6.0, 0.8)
		return
	p.call("setup", {"tab": tab, "dim": false})
	_begin_overlay(p)
	_card.visible = false
	await Signal(p, "closed")
	if is_instance_valid(_card):
		_card.visible = true
	_end_overlay()


func _retry() -> void:
	var d := ConfirmDialog.new()
	d.setup("重试本段？", "将回到最近的一处落脚点。")
	_begin_overlay(d)
	var ok: bool = await d.ask()
	_end_overlay()
	if not ok:
		return
	var scene := get_tree().current_scene
	await close()
	if is_instance_valid(scene) and scene.has_method("retry_checkpoint"):
		scene.call("retry_checkpoint")


func _to_title() -> void:
	var d := ConfirmDialog.new()
	d.setup("返回标题？", "本段未竟的行程不会保留。")
	_begin_overlay(d)
	var ok: bool = await d.ask()
	if not ok:
		_end_overlay()
		return
	# Stay up (inert) until the ink transition covers the screen; goto_scene
	# closes the pause menu and unpauses.
	overlay = null
	_closing = true
	menu.active = false
	Game.goto_title()


## Fade out, swallow the closing press, then emit `closed` (Game frees us).
func close() -> void:
	if _closing:
		return
	_closing = true
	menu.active = false
	var tw := UI.tween(self)
	tw.set_parallel(true)
	tw.tween_property(_dim.material, "shader_parameter/amount", 0.0, 0.16)
	tw.tween_property(_deco, "modulate:a", 0.0, 0.14)
	tw.tween_property(_card, "modulate:a", 0.0, 0.14)
	await tw.finished
	# The key / button / click that closed the menu is usually bound to a
	# gameplay action too (Space = jump, J = attack, LMB = attack ...).
	for a in SWALLOW:
		if InputMap.has_action(a) and Input.is_action_pressed(a):
			Input.action_release(a)
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	# Nothing typed while paused may fall through to the game underneath.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()

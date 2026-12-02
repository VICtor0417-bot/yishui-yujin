extends CanvasLayer
## 通关字幕播完后的一页：「演武场」已解锁。
##   var page := preload("res://game/ui/DreamUnlockPage.gd").new()
##   add_child(page)
##   await page.open()
## 按 J / Enter / 空格 / 鼠标继续。字幕刚滚完的连按不会直接跳过（有起手延迟）。

signal finished

const UI = preload("res://game/ui/UITheme.gd")
const InkSeal = preload("res://game/ui/InkSeal.gd")

var _root: Control
var _confirmed := false
var _armed := false


func _init() -> void:
	layer = 60


func _ready() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.size = Vector2(1280, 720)
	_root.modulate.a = 0.0
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.019, 0.017, 0.84)
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var card := UI.paper_rect({"seed": 6.4, "age": 0.92, "deckle": 26.0,
		"paper_color": Color(0.930, 0.898, 0.812), "paper_dark": Color(0.792, 0.730, 0.618)})
	card.position = Vector2(336, 138)
	card.size = Vector2(608, 452)
	_root.add_child(card)

	var seal := InkSeal.new()
	seal.setup("演武", 56.0, false, {"seed": 2.9, "wear": 0.4})
	seal.position = Vector2(852, 170)
	_root.add_child(seal)

	var title := UI.label("演武场", "title", 92, UI.INK)
	title.add_theme_font_override("font", UI.spaced("title", 12))
	title.position = Vector2(352, 186)
	title.size = Vector2(576, 150)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_root.add_child(title)

	var rule := UI.rule(320.0, Color(UI.INK, 0.55), 7.0, 4.2)
	rule.position = Vector2(480, 344)
	_root.add_child(rule)

	var sub := UI.label("已　解　锁", "brush", 40, UI.VERMILION)
	sub.add_theme_font_override("font", UI.spaced("brush", 16))
	sub.position = Vector2(352, 360)
	sub.size = Vector2(576, 60)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(sub)

	var body := UI.label("这段旅程已经走完。\n梦境深处，为你留下一处试剑之地。\n回到标题画面，即可进入。", "body", 22, UI.INK_GREY)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.position = Vector2(352, 414)
	body.size = Vector2(576, 100)
	_root.add_child(body)

	var hint := UI.label("按 J / Enter 继续", "body", 18, Color(UI.INK, 0.62))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(352, 538)
	hint.size = Vector2(576, 24)
	_root.add_child(hint)


## 淡入 → 等确认 → 淡出。调用方 await 它。
func open() -> void:
	var tw := UI.tween(self)
	tw.tween_property(_root, "modulate:a", 1.0, 0.8)
	await tw.finished
	Audio.sfx("bell_toll", -6.0, 0.9)
	await get_tree().create_timer(0.9).timeout
	_armed = true
	while not _confirmed:
		await get_tree().process_frame
	var out := UI.tween(self)
	out.tween_property(_root, "modulate:a", 0.0, 0.6)
	await out.finished
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _armed or _confirmed:
		return
	var pressed := false
	if event is InputEventKey:
		pressed = (event as InputEventKey).pressed and not (event as InputEventKey).echo
	elif event is InputEventMouseButton:
		pressed = (event as InputEventMouseButton).pressed
	elif event is InputEventJoypadButton:
		pressed = (event as InputEventJoypadButton).pressed
	if pressed and (event.is_action_pressed("advance") or event.is_action_pressed("pause")):
		_confirmed = true
		get_viewport().set_input_as_handled()

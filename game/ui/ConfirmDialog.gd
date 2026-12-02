extends Control
## ConfirmDialog — modal paper card with a question and 确定 / 取消.
##
##   const ConfirmDialog = preload("res://game/ui/ConfirmDialog.gd")
##   var d := ConfirmDialog.new()
##   d.setup("开始新的旅程？", "现有进度将被覆盖。")
##   some_canvas_layer.add_child(d)
##   var ok: bool = await d.ask()     # frees itself afterwards

signal decided(ok: bool)

const UI = preload("res://game/ui/UITheme.gd")
const InkMenu = preload("res://game/ui/InkMenu.gd")

var title_text := ""
var message := ""
var ok_text := "确定"
var cancel_text := "取消"
var default_ok := false

var _menu: InkMenu
var _card: Control
var _dim: ColorRect
var _result := false
var _done := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(t: String, msg: String = "", opts: Dictionary = {}) -> Control:
	title_text = t
	message = msg
	ok_text = str(opts.get("ok", ok_text))
	cancel_text = str(opts.get("cancel", cancel_text))
	default_ok = bool(opts.get("default_ok", false))
	return self


func _ready() -> void:
	UI.full_rect(self)
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.018, 0.016, 0.62)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full_rect(_dim)
	add_child(_dim)
	var cs := Vector2(580, 296)
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.size = cs
	_card.position = (Vector2(1280, 720) - cs) * 0.5
	_card.pivot_offset = cs * 0.5
	add_child(_card)
	var shadow := UI.panel_rect({"color": Color(0, 0, 0, 0.45), "feather": Vector4(26, 26, 26, 26), "seed": 3.0})
	shadow.position = Vector2(-18, -10)
	shadow.size = cs + Vector2(36, 34)
	_card.add_child(shadow)
	var paper := UI.paper_rect({"seed": 4.2, "deckle": 7.0, "age": 0.7})
	paper.size = cs
	_card.add_child(paper)
	var rule_top := UI.rule(cs.x - 120, Color(UI.GOLD, 0.8), 6.0, 2.0)
	rule_top.position = Vector2(60, 26)
	_card.add_child(rule_top)
	var t := UI.label(title_text, "title", 34, UI.INK)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(20, 40)
	t.size = Vector2(cs.x - 40, 50)
	_card.add_child(t)
	var m := UI.label(message, "body", 19, UI.INK_GREY)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	m.position = Vector2(50, 98)
	m.size = Vector2(cs.x - 100, 60)
	_card.add_child(m)
	_menu = InkMenu.new()
	_menu.set_horizontal(true)
	_menu.defaults = {"dark": false, "size": 28, "width": 170, "height": 52, "align": "center"}
	_menu.add_theme_constant_override("separation", 30)
	_menu.add_item(ok_text, "ok")
	_menu.add_item(cancel_text, "cancel")
	_menu.position = Vector2((cs.x - 370) * 0.5, cs.y - 116)
	_menu.size = Vector2(370, 52)
	_card.add_child(_menu)
	_menu.select_first(0 if default_ok else 1)
	_menu.activated.connect(_on_activated)
	_menu.cancelled.connect(func() -> void: _finish(false))
	var seal := preload("res://game/ui/InkSeal.gd").new()
	seal.setup("慎", 40.0, false, {"seed": 2.5})
	seal.position = Vector2(cs.x - 64, cs.y - 100)
	var hint := preload("res://game/ui/KeyPrompt.gd").new()
	hint.setup("[←] [→] / [A] [D] 移动　[Enter] / [J] 确认　[Esc] 取消", 14, UI.INK_GREY, false)
	hint.position = Vector2(0, cs.y - 52)
	hint.size = Vector2(cs.x, 26)
	_card.add_child(hint)
	_card.add_child(seal)
	_card.modulate.a = 0.0
	_card.scale = Vector2.ONE * 0.96
	_dim.modulate.a = 0.0
	var tw := UI.tween(self)
	tw.set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 1.0, 0.2)
	tw.tween_property(_card, "modulate:a", 1.0, 0.22)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	UI.sfx("page_turn", -6.0)


func _on_activated(_i: int, item_id: String) -> void:
	_finish(item_id == "ok")


func _finish(ok: bool) -> void:
	if _done:
		return
	_done = true
	_result = ok
	_menu.active = false
	var tw := UI.tween(self)
	tw.set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 0.0, 0.16)
	tw.tween_property(_card, "modulate:a", 0.0, 0.16)
	tw.tween_property(_card, "scale", Vector2.ONE * 0.97, 0.16)
	await tw.finished
	decided.emit(ok)
	queue_free()


## Await the player's answer. Returns true for 确定.
func ask() -> bool:
	if not _done:
		await decided
	return _result

extends BoxContainer
## InkMenu — a vertical (or horizontal) list of InkButtons with keyboard
## (W/S, arrows, Enter/Space/J, Esc), gamepad (d-pad / stick, A, B) and mouse
## navigation. Set `active = false` while an overlay owns the input.
##
##   var m := InkMenu.new()
##   m.defaults = {"size": 32, "width": 300}
##   m.add_item("开始游戏", "new")
##   m.activated.connect(func(i, id): ...)
##   m.cancelled.connect(...)

signal activated(index: int, id: String)
signal cancelled
signal moved(index: int)

const UI = preload("res://game/ui/UITheme.gd")
const InkButton = preload("res://game/ui/InkButton.gd")

var active := true
var allow_cancel := true
var wrap_around := true
var horizontal := false
var index := -1
var items: Array[Control] = []
## Options merged into every add_item() call (see InkButton.setup).
var defaults := {}
var _stick := {}


func _init() -> void:
	vertical = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)


func set_horizontal(v: bool) -> void:
	horizontal = v
	vertical = not v


func add_item(text: String, item_id: String = "", opts: Dictionary = {}) -> Control:
	var o := defaults.duplicate()
	o.merge(opts, true)
	o["id"] = item_id
	if not o.has("seed"):
		o["seed"] = float(items.size()) * 1.37 + 0.5
	var b := InkButton.new()
	b.setup(text, o)
	return add_button(b)


## Add an already configured InkButton (or subclass).
func add_button(b: Control) -> Control:
	add_child(b)
	items.append(b)
	b.connect("hovered", _on_hover.bind(b))
	b.connect("pressed", _on_press.bind(b))
	if bool(b.get("disabled")):
		b.call("set_disabled", true)
	return b


func clear_items() -> void:
	for b in items:
		b.queue_free()
	items.clear()
	index = -1


func item(i: int) -> Control:
	return items[i] if i >= 0 and i < items.size() else null


func find_id(item_id: String) -> int:
	for i in items.size():
		if str(items[i].get("id")) == item_id:
			return i
	return -1


func set_disabled(i: int, v: bool) -> void:
	var b := item(i)
	if b != null:
		b.call("set_disabled", v)


func is_disabled(i: int) -> bool:
	var b := item(i)
	return b == null or bool(b.get("disabled"))


func select(i: int, sound: bool = true) -> void:
	if i < 0 or i >= items.size():
		return
	if i != index and sound:
		UI.sfx("ui_hover", -6.0, randf_range(0.96, 1.04))
	index = i
	for j in items.size():
		items[j].call("set_selected", j == index)
	moved.emit(index)


## Select the first enabled item (or `preferred` when enabled).
func select_first(preferred: int = 0) -> void:
	if preferred >= 0 and preferred < items.size() and not is_disabled(preferred):
		select(preferred, false)
		return
	for i in items.size():
		if not is_disabled(i):
			select(i, false)
			return


func deselect_all() -> void:
	for b in items:
		b.call("set_selected", false)


func move(d: int) -> void:
	if items.is_empty():
		return
	var i := index
	for _n in items.size():
		i += d
		if i < 0 or i >= items.size():
			if not wrap_around:
				return
			i = posmod(i, items.size())
		if not is_disabled(i):
			select(i)
			return


func activate(i: int) -> void:
	if i < 0 or i >= items.size():
		return
	var b := items[i]
	if is_disabled(i):
		UI.sfx("ui_back", -8.0, 0.8)
		return
	select(i, false)
	b.call("flash")
	UI.sfx("ui_confirm", -3.0)
	activated.emit(i, str(b.get("id")))


func _on_hover(b: Control) -> void:
	if not active:
		return
	var i := items.find(b)
	if i >= 0 and i != index and not is_disabled(i):
		select(i)


func _on_press(b: Control) -> void:
	if not active:
		return
	activate(items.find(b))


func _input(event: InputEvent) -> void:
	if not active or not is_visible_in_tree() or items.is_empty():
		return
	if event is InputEventMouseMotion:
		return
	var d := UI.nav_dir(event, horizontal)
	if d == 0 and horizontal:
		d = UI.nav_dir(event, false)
	if d == 0:
		d = UI.stick_dir(event, _stick, horizontal)
	if d != 0:
		if index < 0:
			select_first()
		else:
			move(d)
		get_viewport().set_input_as_handled()
		return
	if UI.is_confirm(event):
		get_viewport().set_input_as_handled()
		if index < 0:
			select_first()
		else:
			activate(index)
		return
	if allow_cancel and UI.is_cancel(event):
		get_viewport().set_input_as_handled()
		UI.sfx("ui_back", -4.0)
		cancelled.emit()

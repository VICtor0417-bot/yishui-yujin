extends Node
## 手机/平板触屏操作层（第三版）：
##   左下摇杆：左右移动 / 上=跳 / 下=蹲，同时兼容菜单方向键
##   右下：击 居中，Q/E/R/闪/挡 围成一圈
##   顶部：用(F) / 继续 / 快进(B) / 停(Esc)
## 按钮会同时触发多个动作，模拟键盘上"一个键映射多个动作"的行为。

const SHOW_SCENES := ["Chapter.tscn", "TrainingGround.tscn"]
const TAP_MIN_MS := 90.0

var layer: CanvasLayer
var canvas: Node2D
var pads: Array[Dictionary] = []
var touch_map := {}
var forced := false
var _visible := true

var stick_center := Vector2(170, 560)
var stick_radius := 105.0
var stick_touch := -1
var stick_vec := Vector2.ZERO
var stick_active := false
var stick_jump := false
var stick_actions: Array[String] = []

var press_at := {}
var pending_release := {}


func _ready() -> void:
	forced = OS.get_cmdline_user_args().has("--touch-ui") or OS.get_cmdline_args().has("--touch-ui")
	if OS.has_feature("web"):
		var q := str(JavaScriptBridge.eval("window.location.search"))
		if q.contains("touch=1"):
			forced = true
	if not forced and not DisplayServer.is_touchscreen_available():
		set_process(false)
		return
	layer = CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	canvas = PadCanvas.new()
	canvas.owner_node = self
	layer.add_child(canvas)
	_layout()
	_visible = _want_visible()
	get_viewport().size_changed.connect(_on_resize)
	set_process_input(true)
	set_process(true)


func _on_resize() -> void:
	_layout()
	_redraw()


func _layout() -> void:
	var sz := get_viewport().get_visible_rect().size
	var w := maxf(sz.x, 360.0)
	var h := maxf(sz.y, 240.0)
	var base := minf(w, h)
	var m := maxf(16.0, base * 0.028)

	stick_radius = base * 0.150
	stick_center = Vector2(m + stick_radius * 1.02, h - m - stick_radius * 1.04)

	var ra := base * 0.112
	var attack := Vector2(w - m - ra * 2.10, h - m - ra * 1.38)
	var ring := ra * 1.78
	var br := ra * 0.62
	pads.clear()
	_add(["attack", "advance", "ui_accept"], "击", "J", attack, ra * 1.10, Color(1.0, 0.92, 0.82, 0.24))
	var ring_defs := [
		[180.0, ["skill_1"], "Q技", "Q"],
		[140.0, ["skill_2"], "E技", "E"],
		[100.0, ["skill_3"], "R技", "R"],
		[60.0, ["dodge"], "闪", "L"],
		[20.0, ["guard"], "挡", "K"],
	]
	for d in ring_defs:
		var a: float = float(d[0]) * PI / 180.0
		var pos := attack + Vector2(cos(a), -sin(a)) * ring
		_add(d[1], str(d[2]), str(d[3]), pos, br, Color(0.90, 0.94, 1.0, 0.19))

	var ur := base * 0.050
	var uy := m + ur * 1.05
	_add(["pause", "ui_cancel"], "停", "Esc", Vector2(w - m - ur * 1.1, uy), ur * 0.92, Color(0.9, 0.9, 0.9, 0.16))
	_add(["fast_forward"], "快进", "B", Vector2(w - m - ur * 3.6, uy), ur, Color(0.92, 0.90, 0.98, 0.18))
	_add(["advance", "ui_accept"], "继续", "空格", Vector2(w - m - ur * 6.1, uy), ur, Color(0.92, 0.90, 0.98, 0.18))
	_add(["interact", "advance", "ui_accept"], "用", "F", Vector2(w - m - ur * 8.6, uy), ur, Color(0.92, 0.90, 0.98, 0.18))


func _add(actions: Array, label: String, key: String, pos: Vector2, r: float, color: Color) -> void:
	var acts: Array[String] = []
	for a in actions:
		acts.append(str(a))
	pads.append({"actions": acts, "label": label, "key": key, "pos": pos, "r": r,
		"color": color, "pressed": false})


func _draw_pads(target: CanvasItem) -> void:
	if not _visible:
		return
	var font: Font = Game.font("body") if Game != null else ThemeDB.fallback_font
	target.draw_circle(stick_center, stick_radius, Color(0.92, 0.96, 1.0, 0.15 if not stick_active else 0.23))
	target.draw_arc(stick_center, stick_radius, 0.0, TAU, 64, Color(1, 1, 1, 0.20), 2.0, true)
	var knob := stick_center + stick_vec * (stick_radius * 0.55)
	target.draw_circle(knob, stick_radius * 0.38, Color(1, 1, 1, 0.26 if not stick_active else 0.40))
	target.draw_arc(knob, stick_radius * 0.38, 0.0, TAU, 48, Color(1, 1, 1, 0.30), 2.0, true)
	var fs_hint: int = int(maxf(14.0, stick_radius * 0.26))
	var hint := "↑ 跳"
	var wh := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_hint).x
	target.draw_string(font, stick_center + Vector2(-wh * 0.5, -stick_radius - 10.0), hint,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs_hint, Color(1, 1, 1, 0.45))
	for p in pads:
		var c: Color = p["color"]
		if p["pressed"]:
			c.a = minf(0.62, c.a + 0.30)
		target.draw_circle(p["pos"], p["r"], c)
		target.draw_arc(p["pos"], p["r"], 0.0, TAU, 48, Color(1, 1, 1, 0.22), 2.0, true)
		var fs: int = int(maxf(14.0, float(p["r"]) * 0.56))
		var main: String = p["label"]
		var wm := font.get_string_size(main, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		target.draw_string(font, p["pos"] + Vector2(-wm * 0.5, fs * 0.18), main,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.94))
		var key: String = p["key"]
		if key != "":
			var ks: int = int(maxf(11.0, float(p["r"]) * 0.34))
			var wk := font.get_string_size(key, HORIZONTAL_ALIGNMENT_CENTER, -1, ks).x
			target.draw_string(font, p["pos"] + Vector2(-wk * 0.5, fs * 0.18 + float(p["r"]) * 0.52), key,
				HORIZONTAL_ALIGNMENT_LEFT, -1, ks, Color(1, 1, 1, 0.62))


func _input(event: InputEvent) -> void:
	if not _visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif forced and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(-1, event.position)
		else:
			_release(-1)


func _press(id: int, pos: Vector2) -> void:
	if pos.distance_to(stick_center) <= stick_radius + 26.0:
		stick_touch = id
		stick_active = true
		_set_move_from_vec((pos - stick_center) / stick_radius)
		_redraw()
		return
	var i := _hit(pos)
	if i < 0:
		return
	touch_map[id] = i
	var p: Dictionary = pads[i]
	p["pressed"] = true
	for a in p["actions"]:
		_press_action(str(a))
	_redraw()


func _drag(id: int, pos: Vector2) -> void:
	if id == stick_touch:
		var off := (pos - stick_center) / stick_radius
		if off.length() > 1.0:
			off = off.normalized()
		stick_vec = off
		_set_move_from_vec(off)
		_redraw()


func _release(id: int) -> void:
	if id == stick_touch:
		stick_touch = -1
		stick_active = false
		stick_vec = Vector2.ZERO
		_release_stick()
		_redraw()
		return
	if not touch_map.has(id):
		return
	var i: int = touch_map[id]
	var p: Dictionary = pads[i]
	p["pressed"] = false
	for a in p["actions"]:
		_release_action(str(a))
	touch_map.erase(id)
	_redraw()


func _press_action(action: String) -> void:
	pending_release.erase(action)
	Input.action_press(action)
	press_at[action] = Time.get_ticks_msec()


func _release_action(action: String) -> void:
	var held := Time.get_ticks_msec() - int(press_at.get(action, 0))
	if held >= TAP_MIN_MS:
		Input.action_release(action)
		press_at.erase(action)
		return
	var token := Time.get_ticks_msec()
	pending_release[action] = token
	_do_delayed_release(action, token, (TAP_MIN_MS - float(held)) / 1000.0)


func _do_delayed_release(action: String, token: int, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if int(pending_release.get(action, -1)) != token:
		return
	pending_release.erase(action)
	press_at.erase(action)
	Input.action_release(action)


func _set_move_from_vec(v: Vector2) -> void:
	_release_stick()
	stick_actions.clear()
	if v.x < -0.30:
		stick_actions.append_array(["move_left", "ui_left"])
	elif v.x > 0.30:
		stick_actions.append_array(["move_right", "ui_right"])
	if v.y < -0.62:
		stick_actions.append("jump")
		stick_actions.append("ui_up")
		stick_jump = true
	elif v.y > 0.62:
		stick_actions.append_array(["move_down", "ui_down"])
	for a in stick_actions:
		Input.action_press(a)


func _release_stick() -> void:
	for a in stick_actions:
		Input.action_release(a)
	stick_actions.clear()
	for a in ["move_left", "move_right", "move_up", "move_down", "jump", "ui_left", "ui_right", "ui_up", "ui_down"]:
		Input.action_release(a)
	stick_jump = false


func _hit(pos: Vector2) -> int:
	var best := -1
	var best_d := 1e20
	for i in pads.size():
		var p: Dictionary = pads[i]
		var d: float = pos.distance_to(p["pos"])
		if d <= float(p["r"]) + 14.0 and d < best_d:
			best = i
			best_d = d
	return best


func _release_all() -> void:
	for p in pads:
		if p["pressed"]:
			for a in p["actions"]:
				Input.action_release(str(a))
			p["pressed"] = false
	touch_map.clear()
	pending_release.clear()
	press_at.clear()
	stick_touch = -1
	stick_active = false
	stick_vec = Vector2.ZERO
	_release_stick()
	_redraw()


func _redraw() -> void:
	if canvas != null:
		canvas.queue_redraw()


func _process(_dt: float) -> void:
	var want := _want_visible()
	if want != _visible:
		_visible = want
		if not want:
			_release_all()
		_redraw()


func _want_visible() -> bool:
	if forced:
		return true
	var cs := get_tree().current_scene
	if cs == null:
		return false
	var path := str(cs.scene_file_path)
	for n in SHOW_SCENES:
		if path.ends_with(n):
			return true
	return false


class PadCanvas extends Node2D:
	var owner_node: Node

	func _draw() -> void:
		if owner_node != null:
			owner_node.call("_draw_pads", self)

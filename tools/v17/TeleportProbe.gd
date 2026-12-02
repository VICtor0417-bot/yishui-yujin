extends Node
## 位置瞬移探针 v2：实跑章节（自动推进对话 / 移动 / 跳 / 技能），逐帧记录演员 x 跳变、
## 出场与退场，用来找出「游玩转剧情时人物突然换位置」的地方。
##
##   godot --headless --path <proj> res://tools/v17/TeleportProbe.tscn -- ch1 [seconds] [--quick]
##
## 判定阈值按帧长换算（460 px/s 上限），并输出该帧的黑场/白闪透明度。

const MAX_SPEED := 460.0
var _t := 0.0
var _tap := 0.0
var _act := 0.0
var _act_i := 0
var _press := false
var _id := "ch1"
var _dur := 100.0
var _prev := {}
var _chapter: Node = null
var _last_backdrop := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var pos: Array = []
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if not s.begins_with("--"):
			pos.append(s)
	if pos.size() > 0:
		_id = pos[0]
	if pos.size() > 1:
		_dur = float(pos[1])
	Game.save_enabled = false
	Game._reset_progress()
	Game.current_index = maxi(Game.chapter_index_by_id(_id), 0)
	for s in ["yishui_han", "feng_xiaoxiao"]:
		if Game.current_index >= 4:
			Game.unlock_skill(s)
	_chapter = load("res://game/story/Chapter.tscn").instantiate()
	add_child(_chapter)
	print("PROBE start ", _id)


func _process(delta: float) -> void:
	_bot(delta)
	_t += delta
	_probe(delta)
	if _t >= _dur:
		print("PROBE end (duration)")
		get_tree().quit(0)


func _bot(delta: float) -> void:
	_tap += delta
	if _tap > 0.22:
		_tap = 0.0
		_press = not _press
		for a in ["advance", "attack"]:
			if _press:
				Input.action_press(a)
			else:
				Input.action_release(a)
		Input.action_press("move_right")
		if _press:
			var ev := InputEventAction.new()
			ev.action = "advance"
			ev.pressed = true
			Input.parse_input_event(ev)
	# 轮着按一遍战斗/教学按键，免得卡在 jump / skill 教学上
	_act += delta
	if _act > 1.1:
		_act = 0.0
		var keys := ["jump", "dodge", "guard", "skill_1", "skill_2", "skill_3", "interact"]
		var k: String = keys[_act_i % keys.size()]
		_act_i += 1
		var evp := InputEventAction.new()
		evp.action = k
		evp.pressed = true
		Input.parse_input_event(evp)
		var evr := InputEventAction.new()
		evr.action = k
		evr.pressed = false
		Input.parse_input_event(evr)


func _probe(delta: float) -> void:
	if _chapter == null:
		return
	var st = _chapter.get("stage")
	if st == null:
		return
	var bd: String = str(st.get("backdrop_id"))
	if bd != _last_backdrop:
		print("PROBE backdrop %s t=%.2f" % [bd, _t])
		_last_backdrop = bd
		_prev = {}
	var cam = st.get("camera")
	var view := Rect2()
	if cam != null:
		view = cam.call("view_rect")
	var fade = _chapter.get("_fade")
	var fade_a := 0.0
	if fade != null:
		fade_a = float(fade.color.a)
	var fl = st.get("_flash")
	var flash_a := 0.0
	if fl != null and bool(fl.visible):
		flash_a = float(fl.color.a)
	var actors: Dictionary = st.get("actors")
	var limit := MAX_SPEED * delta + 14.0
	var now := {}
	for id in actors.keys():
		var n = actors[id]
		if n == null or not is_instance_valid(n) or not (n is Node2D):
			continue
		var x: float = (n as Node2D).global_position.x
		now[id] = x
		var onscreen: bool = view.position.x - 40.0 <= x and x <= view.end.x + 40.0
		var kind := str(n.get_meta("kind", ""))
		if not _prev.has(id):
			print("PROBE spawn %s x=%.0f onscreen=%s fade=%.2f flash=%.2f t=%.2f bd=%s kind=%s"
				% [id, x, onscreen, fade_a, flash_a, _t, bd, kind])
		else:
			var dx: float = x - float(_prev[id])
			if absf(dx) > limit:
				print("PROBE jump %s dx=%.0f from=%.0f to=%.0f onscreen=%s fade=%.2f flash=%.2f t=%.2f bd=%s kind=%s"
					% [id, dx, float(_prev[id]), x, onscreen, fade_a, flash_a, _t, bd, kind])
	_prev = now

extends Node
## v1.5 截图机器人：实跑章节（--quick 自动赢战斗 / --stage=N 从第 N 个场景起），
## 自动推进对话，按间隔存半尺寸截图到 tools/v15/_view/shots/。
##   godot --path <proj> res://tools/v15/V15Shots.tscn -- ch6 <count> <every> [from_sec] [--quick] [--stage=N] [--speed=K]

var _t := 0.0
var _tap := 0.0
var _n := 0
var _count := 8
var _every := 2.0
var _from := 0.0
var _id := "ch1"
var _press := false
var _dir := ""
var _elapsed := 0.0
var _busy := false


func _ready() -> void:
	var pos: Array = []
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s.begins_with("--speed="):
			Engine.time_scale = float(s.substr(8))
		elif not s.begins_with("--"):
			pos.append(s)
	if pos.size() > 0:
		_id = pos[0]
	if pos.size() > 1:
		_count = int(pos[1])
	if pos.size() > 2:
		_every = float(pos[2])
	if pos.size() > 3:
		_from = float(pos[3])
	_dir = ProjectSettings.globalize_path("res://tools/v15/_view/shots_%s/" % _id)
	DirAccess.make_dir_recursive_absolute(_dir)
	Game.save_enabled = false
	Game._reset_progress()
	Game.current_index = maxi(Game.chapter_index_by_id(_id), 0)
	for s in ["yishui_han", "feng_xiaoxiao"]:
		if Game.current_index >= 4:
			Game.unlock_skill(s)
	add_child(load("res://game/story/Chapter.tscn").instantiate())


func _process(delta: float) -> void:
	_elapsed += delta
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
	if _elapsed < _from:
		return
	_t += delta
	if _t >= _every and not _busy:
		_t = 0.0
		_n += 1
		_shot()


func _shot() -> void:
	_busy = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 3 / 4, img.get_height() * 3 / 4, Image.INTERPOLATE_BILINEAR)
	img.save_jpg(_dir + "%s_%02d.jpg" % [_id, _n], 0.85)
	print("SHOT ", _id, " ", _n, " t=", snappedf(_elapsed, 0.1))
	_busy = false
	if _n >= _count:
		get_tree().quit()

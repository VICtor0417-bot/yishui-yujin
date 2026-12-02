extends Node
## Windowed play-through bot: runs a chapter for real (no autoplay shortcuts),
## mashing advance / attack and walking right, and saves a screenshot every
## few seconds. Never writes the save file.
##   godot --path <proj> res://game/story/tests/PlayShots.tscn -- ch3 8 4.0
##   args: chapter id, number of shots, seconds between shots

const SHOT_DIR := "res://game/story/tests/shots/"

var _t := 0.0
var _tap := 0.0
var _n := 0
var _count := 8
var _every := 4.0
var _id := "ch1"
var _press := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_id = str(args[0])
	if args.size() > 1:
		_count = int(args[1])
	if args.size() > 2:
		_every = float(args[2])
	Game.save_enabled = false
	Game._reset_progress()
	Game.current_index = maxi(Game.chapter_index_by_id(_id), 0)
	for s in ["yishui_han", "feng_xiaoxiao"]:
		if Game.current_index >= 4:
			Game.unlock_skill(s)
	add_child(load("res://game/story/Chapter.tscn").instantiate())


func _process(delta: float) -> void:
	_t += delta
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
		Input.action_press("skip")
	if _t >= _every:
		_t = 0.0
		_n += 1
		_shot()


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR + "play_%s_%02d.png" % [_id, _n]))
	print("SHOT ", _id, " ", _n)
	if _n >= _count:
		get_tree().quit()

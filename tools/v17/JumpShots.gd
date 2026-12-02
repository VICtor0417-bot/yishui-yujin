extends Node2D
## 游戏内跳跃实拍：在演武场里让荆轲跳一次，按时间连续截图。

const DIR := "res://tools/v17/_view/v11/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var arena = load("res://game/arena/TrainingGround.tscn").instantiate()
	add_child(arena)
	await _wait(2.4)
	var player = arena.get("player")
	if player == null:
		print("JUMPIN no player")
		get_tree().quit(1)
		return
	player.call("face_to", 1)
	await _wait(0.3)
	player.call("do_jump")
	var times := [0.10, 0.22, 0.36, 0.50, 0.64, 0.78, 0.92]
	for i in times.size():
		await _wait(float(times[i]) if i == 0 else float(times[i]) - float(times[i - 1]))
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(DIR + "jump_game_%02d.png" % i))
		print("JUMPIN shot", i)
	await _wait(0.5)
	print("JUMPIN done")
	get_tree().quit(0)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

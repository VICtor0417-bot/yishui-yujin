extends Node2D
## 触屏 UI 布局预览（强制显示，配合 --touch-ui 参数）。

const DIR := "res://tools/v17/_view/mobile/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var arena = load("res://game/arena/TrainingGround.tscn").instantiate()
	add_child(arena)
	await get_tree().create_timer(2.8).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(DIR + "touch_ui.png"))
	print("MOBILESHOT saved")
	get_tree().quit(0)

extends Node2D
## 把 14 个背景各拍一张（同一镜头），用于挑选演武场背景。

const StageScript = preload("res://game/stage/Stage.gd")
const IDS := ["s01", "s02", "s03", "s04", "s05", "s06", "s07", "s08",
	"s09", "s10", "s11", "s12", "s13", "s14"]
const DIR := "res://tools/v17/_view/backdrops/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var stage = StageScript.new()
	add_child(stage)
	for id in IDS:
		stage.call("load_backdrop", id, {"weather": "none", "intensity": 0.0, "grade": "normal",
			"camera_x": 0.5, "zoom": 1.0})
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(DIR + id + ".png"))
		print("BACKDROP ", id)
	print("BACKDROPSHEET done")
	get_tree().quit(0)

extends Node2D
## v11 跳跃帧预览：两个角色各取 8 个采样帧。

const UI = preload("res://game/ui/UITheme.gd")
const IDS := ["jingke", "qinwuyang"]
const DIR := "res://tools/v17/_view/v11/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var bg := CanvasLayer.new()
	bg.layer = -5
	add_child(bg)
	var paper := UI.paper_rect({"seed": 5.6, "age": 0.5})
	paper.size = Vector2(1280, 720)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(paper)
	var title := UI.label("v11 · 跳跃（29 帧，视频抽帧）", "brush", 30, Color(UI.INK, 0.92))
	title.position = Vector2(28, 14)
	add_child(title)
	var y0 := 120.0
	for r in IDS.size():
		var id: String = IDS[r]
		var lb := UI.label(id, "body", 15, Color(UI.INK, 0.8))
		lb.position = Vector2(24, y0 + float(r) * 300 - 26)
		add_child(lb)
		var ground := y0 + float(r) * 300 + 190.0
		for k in 8:
			var frame := k * 4
			var spr := SpriteLib.make_sprite(id, 1.0)
			spr.scale = spr.scale * 0.5
			spr.position = Vector2(100.0 + float(k) * 150.0, ground)
			spr.play("jump")
			spr.stop()
			spr.frame = mini(frame, 28)
			add_child(spr)
			var fl := UI.label("%d" % frame, "body", 12, Color(UI.INK, 0.55))
			fl.position = Vector2(100.0 + float(k) * 150.0 - 16.0, ground + 6.0)
			add_child(fl)
		var line := ColorRect.new()
		line.color = Color(0.25, 0.22, 0.18, 0.22)
		line.position = Vector2(30, ground)
		line.size = Vector2(1220, 1)
		add_child(line)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(DIR + "jump_grid.png"))
	print("V11PREVIEW saved jump_grid.png")
	get_tree().quit(0)

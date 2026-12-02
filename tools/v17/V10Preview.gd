extends Node2D
## v10 行走/跑步素材预览：17 个角色各取两帧摆在一张纸上出图。

const UI = preload("res://game/ui/UITheme.gd")
const IDS := [
	"white_guest_a", "white_guest_b", "white_guest_c", "npc_mourner", "npc_mourner_b",
	"bandit_chief", "bandit_spear", "bandit_sword", "qin_captain", "qin_king",
	"qin_spear", "qin_sword", "qin_crossbow", "npc_qin_soldier", "npc_qin_soldier_b",
	"npc_qin_guard", "npc_qin_guard_b",
]
const DIR := "res://tools/v17/_view/v10/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var bg := CanvasLayer.new()
	bg.layer = -5
	add_child(bg)
	var paper := UI.paper_rect({"seed": 4.2, "age": 0.5})
	paper.size = Vector2(1280, 720)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(paper)

	var title := UI.label("v10 · 行走 / 跑步（逐格重绘）", "brush", 30, Color(UI.INK, 0.92))
	title.position = Vector2(28, 14)
	title.size = Vector2(900, 40)
	add_child(title)
	var sub := UI.label("每格：左 = move 第1帧　右 = move 第4帧", "body", 15, Color(UI.INK, 0.6))
	sub.position = Vector2(30, 52)
	add_child(sub)

	var cols := 6
	var cw := 200.0
	var ch := 212.0
	var x0 := 24.0
	var y0 := 82.0
	for i in IDS.size():
		var col := i % cols
		var row := i / cols
		var cx := x0 + float(col) * cw
		var cy := y0 + float(row) * ch
		var ground := cy + 150.0
		var line := ColorRect.new()
		line.color = Color(0.25, 0.22, 0.18, 0.25)
		line.position = Vector2(cx + 6.0, ground)
		line.size = Vector2(cw - 16.0, 1.0)
		add_child(line)
		for k in 2:
			var spr := SpriteLib.make_sprite(str(IDS[i]), 1.0)
			spr.scale = spr.scale * 0.44
			spr.position = Vector2(cx + 52.0 + 66.0 * float(k), ground)
			spr.play("move")
			spr.stop()
			spr.frame = 0 if k == 0 else 3
			add_child(spr)
		var lb := UI.label(str(IDS[i]), "body", 13, Color(UI.INK, 0.75))
		lb.position = Vector2(cx + 4.0, ground + 6.0)
		lb.size = Vector2(cw - 8.0, 18.0)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(lb)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(DIR + "grid.png"))
	print("V10PREVIEW saved grid.png")
	get_tree().quit(0)

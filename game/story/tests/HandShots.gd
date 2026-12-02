extends Node2D
## Pose sheet for the jointed hands of InkDraw (hand_back / hand_side).
## godot --path <proj> res://game/story/tests/HandShots.tscn  ->  shots/mod_hands.png

const UI = preload("res://game/ui/UITheme.gd")
const D = preload("res://game/stage/panels/InkDraw.gd")
const SKIN := Color(0.91, 0.86, 0.75)


func _ready() -> void:
	await get_tree().create_timer(0.6).timeout
	queue_redraw()
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://game/story/tests/shots/mod_hands.png"))
	print("SHOT mod_hands")
	get_tree().quit()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 360), Color(0.3, 0.25, 0.2))
	draw_rect(Rect2(0, 360, 1280, 360), Color(0.74, 0.67, 0.54))
	var curls := [0.0, 0.4, 0.75, 1.0]
	for i in 4:
		var p := Vector2(250 + i * 310, 150)
		var xf := Transform2D(-0.5, Vector2(1.5, -1.5), 0.0, p)
		D.hand_back(self, xf, SKIN, UI.INK, curls[i], curls[i])
		D.han_sleeve(self, xf * Vector2(-104, 0), Vector2(-0.55, 0.83).normalized(), 60.0, 80.0, 90.0, Color(0.1, 0.095, 0.1), Color(UI.PAPER, 0.3), 0.5, i)
	# bottom row: LEFT hands (plain transform); the last one is the pinched fist
	var c2 := [0.2, 0.6, 0.9, 1.0]
	var th2 := [0.2, 0.6, 1.0, 2.0]
	for i in 4:
		var p := Vector2(230 + i * 280, 520)
		var xf := Transform2D(-2.2, Vector2(1.5, 1.5), 0.0, p)
		D.hand_back(self, xf, SKIN, UI.INK, c2[i], th2[i])
		D.han_sleeve(self, xf * Vector2(-104, 0), xf.basis_xform(Vector2(-1, 0.2)).normalized(), 60.0, 80.0, 90.0, Color(0.1, 0.095, 0.1), Color(UI.PAPER, 0.3), 0.5, i)
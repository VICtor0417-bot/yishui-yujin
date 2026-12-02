extends Node2D
## v1.6 调试：故渡归燕月下镜头里，逐层隐藏并截图，找出屋顶上方那块碎片属于哪一层。
const StageScript = preload("res://game/stage/Stage.gd")

func _ready() -> void:
	await get_tree().process_frame
	var st = StageScript.new()
	add_child(st)
	st.call("load_backdrop", "ruined_ferry", {"weather": "embers", "intensity": 0.0, "grade": "night", "camera_x": 0.8})
	st._fog_back.visible = false
	st._fog_front.visible = false
	st.camera.zoom_to(1.7, 0.0)
	st.camera.pan_to(st.frac_to_x(0.80), 0.0)
	await get_tree().create_timer(1.5).timeout
	var dir := ProjectSettings.globalize_path("res://tools/v16/_view/")
	var base := await _grab()
	base.save_png(dir + "dbg_all.png")
	for l in st._layers:
		var n: Sprite2D = l["node"]
		n.visible = false
		await get_tree().create_timer(0.15).timeout
		var img := await _grab()
		var diff := 0.0
		for y in range(166, 178):
			for x in range(536, 554):
				var a := base.get_pixel(x, y); var b := img.get_pixel(x, y)
				diff += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
		print("LAYER ", n.name, " depth=", l["depth"], " diff=", diff)
		n.visible = true
	get_tree().quit()

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


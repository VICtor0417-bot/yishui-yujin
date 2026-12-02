extends SceneTree

func _initialize() -> void:
	call_deferred("_go")


func _shot(n: String) -> void:
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var c := img.get_pixel(640, 300)
	print("DBG ", n, " center=", c)
	img.save_png(ProjectSettings.globalize_path("res://game/story/tests/shots/dbg_" + n + ".png"))


func _go() -> void:
	var st = load("res://game/stage/Stage.gd").new()
	root.add_child(st)
	st.call("load_backdrop", "s01", {})
	await _shot("a_default")
	st._post.visible = false
	await _shot("b_nopost")
	st._post.visible = true
	st._fog_back.visible = false
	st._fog_front.visible = false
	await _shot("c_nofog")
	st.weather.visible = false
	await _shot("d_noweather")
	for l in st._layers:
		(l["node"] as Sprite2D).material = null
	await _shot("e_nomat")
	quit(0)

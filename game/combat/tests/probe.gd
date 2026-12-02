extends SceneTree
## Environment probe: verifies autoload availability and sprite loading.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game: Node = root.get_node_or_null("Game")
	var lib: Node = root.get_node_or_null("SpriteLib")
	print("PROBE game=", game != null, " spritelib=", lib != null, " audio=", root.get_node_or_null("Audio") != null)
	if lib != null:
		var sf: SpriteFrames = lib.call("frames", "jingke")
		print("PROBE jingke anims=", sf.get_animation_names())
		var tex: Texture2D = sf.get_frame_texture("idle", 0)
		print("PROBE idle tex=", tex)
		print("PROBE has qin_king=", lib.call("has", "qin_king"))
	print("PROBE font=", game.call("font", "brush") if game != null else null)
	print("PROBE display=", DisplayServer.get_name())
	quit(0)

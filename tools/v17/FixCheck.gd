extends Node2D
## 修复自检：1) 面板按钮不再抢焦点（按空格不重复召唤）2) 空中攻击用原跳跃动画。

const DIR := "res://tools/v17/_view/v12/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# --- 动画检查
	for id in ["jingke", "qinwuyang"]:
		var sf: SpriteFrames = SpriteLib.frames(id)
		print(id, " jump=", sf.get_frame_count("jump") if sf.has_animation("jump") else -1,
			" jump_air=", sf.get_frame_count("jump_air") if sf.has_animation("jump_air") else -1)
	# --- 演武场
	var arena = load("res://game/arena/TrainingGround.tscn").instantiate()
	add_child(arena)
	await _wait(2.2)
	var btns: Array = []
	_collect(arena, btns)
	var all_none := true
	for b in btns:
		if (b as Control).focus_mode != Control.FOCUS_NONE:
			all_none = false
	print("buttons=", btns.size(), " all_focus_none=", all_none)

	arena.call("_on_button", "enemy_jingke")
	await _wait(0.3)
	var before: int = (arena.get("_summons") as Array).size()
	for i in 6:
		Input.action_press("jump")
		await get_tree().process_frame
		Input.action_release("jump")
		await _wait(0.18)
	var after: int = (arena.get("_summons") as Array).size()
	print("summon before=", before, " after_6_space=", after, " ok=", str(before == after))

	# --- 空中攻击动画
	var player = arena.get("player")
	if player != null:
		player.call("face_to", 1)
		player.call("do_jump")
		await _wait(0.12)
		player.call("start_move", "air")
		await _wait(0.08)
		var sp: AnimatedSprite2D = player.get("sprite")
		var anim := str(sp.animation)
		print("air anim=", anim, " frames=", sp.sprite_frames.get_frame_count(anim))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(DIR + "air_attack.png"))
		await _wait(0.12)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(DIR + "air_attack2.png"))
	print("FIXCHECK done")
	get_tree().quit(0)


func _collect(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is TextureButton:
			out.append(c)
		_collect(c, out)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

extends Node2D
## v1.7 匪首特效预览：把匪首的几招摆出来出图（横扫 / 突进扬尘 / 砸地地刺 / 跃斩）。
##   godot --path <proj> res://tools/v17/BanditView.tscn -- <outname>

const StageScript = preload("res://game/stage/Stage.gd")


func _ready() -> void:
	var out := "bandit"
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if not s.begins_with("--"):
			out = s
	var st = StageScript.new()
	add_child(st)
	st.call("load_backdrop", "s07", {"weather": "leaves", "intensity": 0.35, "grade": "dusk",
		"camera_x": 0.5, "zoom": 1.5})
	await get_tree().process_frame
	var jk = st.call("spawn_actor", "jingke", "player", 0.30, {"face": 1})
	jk.call("set_ai", false)
	var chief = st.call("spawn_actor", "chief", "enemy:bandit_chief", 0.54, {"face": -1})
	chief.call("set_ai", false)
	st.camera.set("target", null)
	st.camera.set("focus_x", st.call("frac_to_x", 0.42))
	st.camera.call("snap")
	var dir := "res://tools/v17/_view/bandit/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var moves := ["bc_sweep1", "bc_charge", "bc_quake", "bc_overhead"]
	for mv in moves:
		if not is_instance_valid(chief):
			break
		chief.call("_force_idle")
		chief.call("face_to", jk)
		var ok: bool = chief.call("start_move", str(mv))
		print("BANDITVIEW move=", mv, " ok=", ok)
		for f in 8:
			await get_tree().create_timer(0.15).timeout
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path(dir + "%s_%02d.png" % [str(mv), f]))
		await get_tree().create_timer(0.35).timeout
	print("BANDITVIEW saved ", out)
	get_tree().quit(0)

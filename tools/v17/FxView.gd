extends Node2D
## v1.7 技能特效对照：把秦王的「地面波」与「剑气」定格摆出来出图，改前/改后对比。
##   godot --path <proj> res://tools/v17/FxView.tscn -- <outname> [--big]

const StageScript = preload("res://game/stage/Stage.gd")
const ProjectileScript = preload("res://game/combat/Projectile.gd")
const FX = preload("res://game/combat/FX.gd")
var _out := "fx"


func _ready() -> void:
	var big := false
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s == "--big":
			big = true
		elif not s.begins_with("--"):
			_out = s
	var st = StageScript.new()
	add_child(st)
	st.call("load_backdrop", "s12", {"weather": "none", "intensity": 0.0, "grade": "palace",
		"camera_x": 0.5, "zoom": 1.4})
	await get_tree().process_frame
	st.call("spawn_actor", "jingke", "player", 0.18, {"face": 1})
	st.camera.set("target", null)
	st.camera.set("focus_x", st.call("frac_to_x", 0.5))
	st.camera.call("snap")
	var gy: float = st.get("ground_y")
	var fx_root = st.get("fx_root")
	# 地面波：三个时间点
	for i in 3:
		var p = ProjectileScript.new()
		p.call("setup", "wave", null, 1.0, gy, fx_root)
		fx_root.add_child(p)
		p.set_physics_process(false)
		p.global_position = Vector2(st.call("frac_to_x", 0.40 + 0.09 * float(i)), gy - 28.0)
		p.set("t", 0.10 + 0.05 * float(i))
		p.call("queue_redraw")
	# 剑气（king_gold）：当前尺寸 / 放大尺寸
	var gm: Vector2 = Vector2(155.0, 90.0) * (2.0 if big else 1.0)
	var sheet = FX.spawn_sheet(fx_root, "king_gold", Vector2(st.call("frac_to_x", 0.60), gy - 90.0), 1.0, gm, 0.32)
	print("FXVIEW sheet=", sheet, " size=", gm)
	if sheet != null:
		print("FXVIEW sheet pos=", sheet.global_position, " scale=", sheet.scale)
	var g2 = FX.spawn_sheet(fx_root, "king_gold", Vector2(st.call("frac_to_x", 0.70), gy - 150.0), -1.0, gm * 1.2, 0.32)
	print("FXVIEW sheet2=", g2)
	var base_pos := Vector2(st.call("frac_to_x", 0.60), gy - 90.0)
	FX.spawn(fx_root, "slash", base_pos,
		{"dir": 1.0, "a0": -128.0, "a1": 48.0, "r": 300.0, "w": 0.34,
		"col": Color(0.07, 0.06, 0.06), "edge": Color(0.92, 0.80, 0.55), "dur": 0.30})
	FX.spawn(fx_root, "slash", base_pos,
		{"dir": 1.0, "a0": -116.0, "a1": 40.0, "r": 248.0, "w": 0.26,
		"col": Color(0.95, 0.68, 0.28), "edge": Color(1.0, 0.95, 0.78), "dur": 0.28})
	FX.spawn(fx_root, "slash", base_pos,
		{"dir": 1.0, "a0": -104.0, "a1": 32.0, "r": 200.0, "w": 0.15,
		"col": Color(1.0, 0.94, 0.72), "edge": Color(1, 1, 0.96), "dur": 0.24})
	FX.spawn(fx_root, "spark", base_pos + Vector2(70.0, -12.0), {"dir": 1.0, "heavy": true, "col": Color(1.0, 0.9, 0.6)})
	await get_tree().create_timer(0.16).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://tools/v17/_view/fx/")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir + _out + ".png")
	print("FXVIEW saved ", dir + _out + ".png")
	get_tree().quit(0)

extends Node2D
## v1.7 图层取证：按指定背景 / 镜头 / 角色位置出图，用来核对前后关系。
##   godot --path <proj> res://tools/v17/LayerView.tscn -- <backdrop> <cam_frac> <zoom> <outname> [<char_fracs>] [--prop=pillar@0.70]

const StageScript = preload("res://game/stage/Stage.gd")
var _stage
var _args: Array = []
var _out := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		_args.append(str(a))
	var backdrop := "s01"
	var cam := 0.5
	var zoom := 1.2
	if _args.size() > 0:
		backdrop = _args[0]
	if _args.size() > 1:
		cam = float(_args[1])
	if _args.size() > 2:
		zoom = float(_args[2])
	if _args.size() > 3:
		_out = _args[3]
	var chars: Array = []
	var props: Array = []
	var others: Array = []
	for av in _args.slice(4):
		var a := str(av)
		if a.begins_with("--prop="):
			var body: String = a.substr(7)
			var at: int = body.find("@")
			if at > 0:
				props.append([body.substr(0, at), float(body.substr(at + 1))])
		elif a.find("@") > 0:
			others.append(a)
		else:
			chars.append(float(a))
	_stage = StageScript.new()
	add_child(_stage)
	_stage.call("load_backdrop", backdrop, {"camera_x": cam, "zoom": zoom, "weather": "none", "intensity": 0.0})
	_stage.camera.zoom_to(zoom, 0.0)
	_stage.camera.pan_to(_stage.call("frac_to_x", cam), 0.0)
	_stage.camera.snap()
	for p in props:
		var prop = _stage.call("spawn_actor", "prop_" + str(p[0]).replace(":", "_"), "prop:" + str(p[0]), float(p[1]), {})
		if prop != null:
			prop.z_index = 0
	var i := 0
	for spec in others:
		var s := str(spec)
		var at := s.find("@")
		var kind := s.substr(0, at)
		var rest := s.substr(at + 1)
		var yo := 0.0
		var zopt = null
		var bang := rest.find("!")
		if bang > 0:
			zopt = float(rest.substr(bang + 1))
			rest = rest.substr(0, bang)
		var caret := rest.find("^")
		var frac := float(rest)
		if caret > 0:
			frac = float(rest.substr(0, caret))
			yo = float(rest.substr(caret + 1))
		var opts := {"face": 1, "y_offset": yo}
		if zopt != null:
			opts["z"] = int(zopt)
		var node = _stage.call("spawn_actor", "o%d" % i, kind, frac, opts)
		i += 1
	for f in chars:
		_stage.call("spawn_actor", "c%d" % i, "npc:npc_elder", float(f), {"face": 1})
		i += 1
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://tools/v17/_view/layers/")
	DirAccess.make_dir_recursive_absolute(dir)
	var name := _out if _out != "" else "_shot"
	img.save_png(dir + name + ".png")
	print("LAYERVIEW saved ", dir + name + ".png")
	get_tree().quit(0)

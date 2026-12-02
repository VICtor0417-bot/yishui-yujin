extends Node2D
## Windowed screenshot harness for backdrops / panels / map.
## Usage: godot --path <proj> res://game/story/tests/Shots.tscn -- s01 s03 panel:zhu_song map
## Shots are written to res://game/story/tests/shots/<name>.png

const StageScript = preload("res://game/stage/Stage.gd")
const SHOT_DIR := "res://game/story/tests/shots/"

var stage: Node2D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		ids = ["s01", "s03", "s07", "s11", "s13", "ruined_ferry", "qin_pass"]
	_run(ids)


func _run(ids: Array) -> void:
	await get_tree().process_frame
	# Warm-up: the first frames after the window opens can be captured black.
	stage = StageScript.new()
	add_child(stage)
	stage.call("load_backdrop", "s01", {})
	await _wait(2.0)
	for raw in ids:
		var id := str(raw)
		if id.begins_with("panel:"):
			await _shot_panel(id.substr(6))
		elif id == "map":
			await _shot_map()
		elif id.begins_with("cam:"):
			# cam:<backdrop>:<frac>  camera at a fraction of the walk range
			var parts := id.split(":")
			await _shot_backdrop(parts[1], float(parts[2]) if parts.size() > 2 else 0.5, "_%s" % (parts[2] if parts.size() > 2 else ""))
		else:
			await _shot_backdrop(id, -1.0, "")
	get_tree().quit()


func _shot_backdrop(id: String, cam_frac: float, suffix: String) -> void:
	if stage != null:
		stage.queue_free()
		await get_tree().process_frame
	stage = StageScript.new()
	add_child(stage)
	var opts := {}
	if id == "s03":
		opts["boat"] = {"x": 0.45, "drift": 12.0}
	stage.call("load_backdrop", id, opts)
	var px := 0.42 if cam_frac < 0.0 else cam_frac
	var p: Node = stage.call("spawn_actor", "jk", "player", px, {"on_boat": id == "s03"})
	stage.call("spawn_actor", "npc", "npc:npc_elder", px + 0.04, {"face": -1, "on_boat": id == "s03"})
	stage.call("spawn_actor", "guest", "npc:white_guest_a", px - 0.06, {"row": "back"})
	if p != null and p.has_method("set_controllable"):
		p.call("set_controllable", false)
	await _wait(1.6)
	await _save(id + suffix)


func _shot_panel(pid: String) -> void:
	var path := "res://game/stage/panels/InkPanel.gd"
	if not ResourceLoader.exists(path):
		return
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var p: Control = load(path).new()
	layer.add_child(p)
	p.call("play", pid, 6.0)
	await _wait(3.6)
	await _save("panel_" + pid)
	layer.queue_free()
	await get_tree().process_frame


func _shot_map() -> void:
	var path := "res://game/story/Map.gd"
	if not ResourceLoader.exists(path):
		return
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var m: Control = load(path).new()
	m.set("auto_select", false)
	layer.add_child(m)
	m.call("play_journey", "yishui", "xianyang", {"caption": "千里入秦"})
	await _wait(5.0)
	await _save("map")
	layer.queue_free()
	await get_tree().process_frame


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _save(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR + n + ".png"))
	print("SHOT ", n)

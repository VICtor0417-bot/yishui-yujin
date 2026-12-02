extends Node2D
## Windowed screenshot harness for the title screen and the pause menu.
##   godot --path <proj> res://game/ui/tests/TitleShots.tscn
## Writes PNGs into res://game/ui/tests/shots/. Never saves progress: the save
## state is only faked in memory and restored before quitting.
## Optional user args pick shots: -- idle save chapters settings keys confirm pause

const SHOT_DIR := "res://game/ui/tests/shots/"
const TITLE := "res://game/ui/Title.tscn"
const STAGE := "res://game/stage/Stage.gd"

var title: Node
var _keep_progress: Dictionary
var _keep_index := 0
var retried := false


## Makes 重试本段 show up in the pause menu (this scene is current_scene).
func retry_checkpoint() -> void:
	retried = true


func can_pause() -> bool:
	return true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	_keep_progress = Game.progress.duplicate(true)
	_keep_index = Game.current_index
	var want: Array = Array(OS.get_cmdline_user_args())
	_run(want)


func _on(want: Array, id: String) -> bool:
	return want.is_empty() or want.has(id)


func _run(want: Array) -> void:
	await _wait(0.5)
	if _on(want, "idle"):
		Game.progress["started"] = false
		await _new_title()
		await _wait(1.6)
		await _save("title_intro")
		title.call("skip_intro")
		await _wait(4.5)
		await _save("title_idle")
	if _on(want, "save") or _on(want, "chapters") or _on(want, "settings") or _on(want, "keys") or _on(want, "confirm"):
		Game.progress["started"] = true
		Game.progress["current"] = 2
		Game.progress["unlocked"] = 5
		await _new_title()
		title.call("skip_intro")
		await _wait(4.5)
		var m: Node = title.get("menu")
		m.call("select", 2, false)
		await _wait(0.8)
		if _on(want, "save"):
			await _save("title_idle_save")
		if _on(want, "chapters"):
			title.call("open_chapters")
			await _wait(1.2)
			await _save("title_chapters")
			await _close_overlay()
		if _on(want, "settings"):
			title.call("open_settings")
			await _wait(1.2)
			await _save("title_settings")
			await _close_overlay()
		if _on(want, "keys"):
			title.call("open_settings", "keys")
			await _wait(1.2)
			await _save("title_keys")
			await _close_overlay()
		if _on(want, "confirm"):
			title.call("ask_new_game")
			await _wait(1.0)
			await _save("title_confirm")
			var d: Node = title.get("overlay")
			if d != null:
				d.call("_finish", false)
			await _wait(0.6)
		print("menu active after overlays: ", m.get("active"))
	if title != null:
		title.queue_free()
		title = null
		await get_tree().process_frame
	if _on(want, "pause"):
		await _pause_shots()
	Game.progress = _keep_progress
	Game.current_index = _keep_index
	get_tree().quit()


func _new_title() -> void:
	if title != null:
		title.queue_free()
		await get_tree().process_frame
	title = (load(TITLE) as PackedScene).instantiate()
	add_child(title)


func _close_overlay() -> void:
	var o: Node = title.get("overlay")
	if o != null and o.has_method("close"):
		o.call("close")
	await _wait(0.7)


func _pause_shots() -> void:
	var stage: Node2D = (load(STAGE) as Script).new()
	add_child(stage)
	stage.call("load_backdrop", "s03", {"boat": {"x": 0.45, "drift": 10.0}})
	stage.call("spawn_actor", "jk", "npc:jingke", 0.45, {"on_boat": true})
	stage.call("spawn_actor", "npc", "npc:npc_elder", 0.49, {"face": -1, "on_boat": true})
	Game.current_index = 2
	await _wait(1.5)
	Game.open_pause_menu()
	await _wait(1.2)
	await _save("pause")
	var pm: Node = Game.get("_pause_menu")
	print("paused: ", get_tree().paused, " menu active: ", pm.get("menu").get("active"))
	if OS.get_cmdline_user_args().has("nodim"):
		(pm.get("_dim") as CanvasItem).visible = false
		await _wait(0.3)
		await _save("pause_nodim")
		(pm.get("_dim") as CanvasItem).visible = true
	pm.call("_open_settings", "keys")
	await _wait(1.2)
	await _save("pause_keys")
	var o: Node = pm.get("overlay")
	if o != null:
		o.call("close")
	await _wait(0.7)
	pm.call("_retry")
	await _wait(0.9)
	await _save("pause_confirm")
	var d: Node = pm.get("overlay")
	if d != null:
		d.call("_finish", true)
	await _wait(0.8)
	print("after retry: paused=", get_tree().paused, " retried=", retried,
		" menu freed=", Game.get("_pause_menu") == null)
	await _save("pause_closed")
	stage.queue_free()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _save(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR + n + ".png"))
	print("SHOT ", n)

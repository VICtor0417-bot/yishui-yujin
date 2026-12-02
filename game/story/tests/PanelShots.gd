extends Node2D
## Windowed screenshot + behaviour harness for InkPanel / Map / Minigame.
## Usage: godot --path <proj> res://game/story/tests/PanelShots.tscn [-- panel:dagger map mg:qte ...]
## Shots are written to res://game/story/tests/shots/mod_<name>.png

const StageScript = preload("res://game/stage/Stage.gd")
const SHOT_DIR := "res://game/story/tests/shots/"
const PANEL := "res://game/stage/panels/InkPanel.gd"
const MAP := "res://game/story/Map.gd"
const MINIGAME := "res://game/story/minigames/Minigame.gd"
const PANELS := ["zhu_song", "map_unroll", "dagger", "sleeve", "pillar", "wuyang_fall", "moon_sit", "seasons", "no_such_panel"]

var _layer: CanvasLayer
var _mg_result := -1


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		for p in PANELS:
			ids.append("panel:" + p)
		ids.append_array(["map", "map_back", "map_skip", "mg:qte", "mg:qte_miss", "mg:calm", "mg:calm_idle", "mg:unroll_map", "mg:unknown"])
	_run(ids)


func _run(ids: Array) -> void:
	await get_tree().process_frame
	var stage: Node2D = StageScript.new()
	add_child(stage)
	stage.call("load_backdrop", "s13", {})
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	await _wait(1.5)
	for raw in ids:
		var id := str(raw)
		if id.begins_with("panel:"):
			await _panel(id.substr(6))
		elif id == "map":
			await _map("yishui", "hangu", {"caption": "千里西行"}, 0.6, "map_west")
		elif id == "map_back":
			await _map("xianyang", "yishui", {"caption": "归燕", "slow": true}, 1.0, "map_return")
		elif id == "map_skip":
			await _map_skip()
		elif id.begins_with("mg:"):
			await _minigame(id.substr(3))
	print("HARNESS DONE")
	get_tree().quit()


func _panel(pid: String) -> void:
	# "panel:sleeve@0.15,0.4,1.2" → shots mod_panel_sleeve_0.15 ... at those seconds
	var times: Array = []
	if pid.contains("@"):
		for s in pid.get_slice("@", 1).split(","):
			times.append(float(s))
		pid = pid.get_slice("@", 0)
	var p: Control = load(PANEL).new()
	_layer.add_child(p)
	var secs := 5.0
	# prove real-time behaviour under slow motion
	Engine.time_scale = 0.3 if pid == "dagger" else 1.0
	var t0 := Time.get_ticks_msec()
	var state := {"done": false}
	var runner := func() -> void:
		await p.call("play", pid, secs)
		state["done"] = true
	runner.call()
	if times.is_empty():
		await _wait(secs * (0.5 if pid == "wuyang_fall" else 0.62))
		await _save("mod_panel_" + pid)
	for tm in times:
		while float(Time.get_ticks_msec() - t0) / 1000.0 < float(tm):
			await get_tree().process_frame
		await _save("mod_panel_%s_%s" % [pid, str(tm)])
	while not bool(state["done"]):
		await get_tree().process_frame
	var el := float(Time.get_ticks_msec() - t0) / 1000.0
	print("PANEL %s returned after %.2fs (asked %.1f) time_scale=%.1f" % [pid, el, secs, Engine.time_scale])
	Engine.time_scale = 1.0
	p.queue_free()
	await get_tree().process_frame


func _map(from: String, to: String, opts: Dictionary, shot_frac: float, shot: String) -> void:
	var m: Control = load(MAP).new()
	m.set("auto_select", false)
	_layer.add_child(m)
	var slow := bool(opts.get("slow", false))
	var travel := 10.0 if slow else 5.4
	var t0 := Time.get_ticks_msec()
	var state := {"done": false}
	var runner := func() -> void:
		await m.call("play_journey", from, to, opts)
		state["done"] = true
	runner.call()
	await _wait(1.6 + travel * shot_frac + (0.9 if shot_frac >= 1.0 else 0.0))
	await _save("mod_" + shot)
	while not bool(state["done"]):
		await get_tree().process_frame
	print("MAP %s->%s returned after %.2fs" % [from, to, float(Time.get_ticks_msec() - t0) / 1000.0])
	m.queue_free()
	await get_tree().process_frame


func _map_skip() -> void:
	var m: Control = load(MAP).new()
	_layer.add_child(m)
	var t0 := Time.get_ticks_msec()
	var state := {"done": false}
	var runner := func() -> void:
		await m.call("play_journey", "ji", "xianyang", {"caption": "一去不复还"})
		state["done"] = true
	runner.call()
	await _wait(1.5)
	_tap("advance")
	await _wait(0.25)
	await _save("mod_map_skip")
	while not bool(state["done"]):
		await get_tree().process_frame
	print("MAP skip returned after %.2fs" % (float(Time.get_ticks_msec() - t0) / 1000.0))
	m.queue_free()
	await get_tree().process_frame


func _tap(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


func _minigame(which: String) -> void:
	var id := which
	var opts := {}
	if which == "qte" or which == "qte_miss":
		id = "qte"
		opts = {"action": "attack", "text": "抓住衣袖！", "window": 0.8}
		Engine.time_scale = 0.35
	elif which == "calm_idle" or which == "calm_fast" or which.begins_with("calm_late"):
		id = "calm"
	var mg: Control = load(MINIGAME).call("create", id, opts)
	_mg_result = -1
	mg.connect("finished", func(ok: bool) -> void: _mg_result = 1 if ok else 0)
	var t0 := Time.get_ticks_msec()
	_layer.add_child(mg)
	var cshots := 0
	match which:
		"qte":
			await _wait(0.42)
			await _save("mod_mg_qte")
			# a real keyboard event (J = attack)
			var k := InputEventKey.new()
			k.physical_keycode = KEY_J
			k.keycode = KEY_J
			k.pressed = true
			Input.parse_input_event(k)
			await _wait(0.12)
			await _save("mod_mg_qte_hit")
			var k2 := InputEventKey.new()
			k2.physical_keycode = KEY_J
			k2.keycode = KEY_J
			k2.pressed = false
			Input.parse_input_event(k2)
		"qte_miss":
			pass
		"calm":
			var holding := false
			while _mg_result < 0:
				await get_tree().process_frame
				var want := bool(mg.get("inhale"))
				if want != holding:
					holding = want
					if holding:
						Input.action_press("advance")
					else:
						Input.action_release("advance")
				var el := float(Time.get_ticks_msec() - t0) / 1000.0
				if cshots == 0 and el > 2.0:
					cshots = 1
					await _save("mod_mg_calm_first")
				elif cshots == 1 and el > 4.05:
					cshots = 2
					await _save("mod_mg_calm_good")
				elif cshots == 2 and el > 6.4:
					cshots = 3
					await _save("mod_mg_calm")
				elif cshots == 3 and el > 7.9:
					cshots = 4
					await _save("mod_mg_calm_exhale")
				elif cshots == 4 and el > 16.6:
					cshots = 5
					await _save("mod_mg_calm_end")
			Input.action_release("advance")
		"calm_idle":
			await _wait(3.0)
			await _save("mod_mg_calm_wait")
			await _wait(7.2)
			await _save("mod_mg_calm_miss")
			await _wait(13.0)
			await _save("mod_mg_calm_fail")
		"calm_late", "calm_late2":
			# a player who reacts 0.3 s (0.45 s) late to every change; no shots
			var lag := 0.3 if which == "calm_late" else 0.45
			Input.action_press("advance")
			while _mg_result < 0:
				await get_tree().process_frame
				var gl := float(mg.get("_gt"))
				if gl < lag or fmod(gl - lag + 28.0, 2.8) < 1.4:
					Input.action_press("advance")
				else:
					Input.action_release("advance")
			Input.action_release("advance")
			print("CALM %s good=%s results=%s" % [which, str(mg.get("_good")), str(mg.get("_results"))])
		"calm_fast":
			# a player who is always 0.7 s early
			while _mg_result < 0:
				await get_tree().process_frame
				var gt := float(mg.get("_gt"))
				var early := fmod(gt + 0.7, 2.8) < 1.4
				if early:
					Input.action_press("advance")
				else:
					Input.action_release("advance")
				var el3 := float(Time.get_ticks_msec() - t0) / 1000.0
				if cshots == 0 and el3 > 5.2:
					cshots = 1
					await _save("mod_mg_calm_fast")
				elif cshots == 1 and el3 > 6.95:
					cshots = 2
					await _save("mod_mg_calm_fast_hint")
			Input.action_release("advance")
		"unroll_map":
			var shots := 0
			var pre := 0
			var greedy := false
			while _mg_result < 0:
				await get_tree().process_frame
				var p := float(mg.get("progress"))
				var s := float(mg.get("suspicion"))
				# play carefully until 55 %, then greedily (to show the "caught" beat)
				greedy = p > 0.55
				if greedy or s < 0.35:
					Input.action_press("move_right")
				elif s > 0.7:
					Input.action_release("move_right")
				var el2 := float(Time.get_ticks_msec() - t0) / 1000.0
				if pre == 0 and el2 > 0.4:
					pre = 1
					await _save("mod_mg_unroll_reach")
				elif pre == 1 and p > 0.2:
					pre = 2
					await _save("mod_mg_unroll_early")
				elif pre == 2 and p > 0.215:
					pre = 3
					await _save("mod_mg_unroll_early2")
				if shots == 0 and p > 0.5:
					shots = 1
					await _save("mod_mg_unroll")
				elif shots == 1 and p > 0.7 and s > 0.8:
					shots = 2
					await _save("mod_mg_unroll_suspicious")
				elif shots <= 2 and p > 0.975:
					shots = 3
					await _save("mod_mg_unroll_end")
			Input.action_release("move_right")
		_:
			pass
	while _mg_result < 0:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 90000:
			print("MINIGAME %s TIMED OUT (soft-lock!)" % which)
			break
	print("MINIGAME %s finished(%s) after %.2fs" % [which, str(_mg_result == 1), float(Time.get_ticks_msec() - t0) / 1000.0])
	Engine.time_scale = 1.0
	mg.queue_free()
	await get_tree().process_frame


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _save(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR + n + ".png"))
	print("SHOT ", n)

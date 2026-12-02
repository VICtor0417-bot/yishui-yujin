extends SceneTree
## Loads every .gd under res://game (or the paths given after "--") and reports
## the ones that fail to compile. Exit code 1 when any fails.
##   godot --headless --path <proj> -s res://game/story/tests/parse_check.gd


func _initialize() -> void:
	call_deferred("_run")


func _collect(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		if sub.begins_with("_stub") or sub == "tests":
			continue
		_collect(dir + "/" + sub, out)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)


func _run() -> void:
	var paths: Array = []
	for a in OS.get_cmdline_user_args():
		paths.append(str(a))
	if paths.is_empty():
		_collect("res://game", paths)
	var bad := 0
	for p in paths:
		var s = ResourceLoader.load(str(p), "", ResourceLoader.CACHE_MODE_IGNORE)
		var ok: bool = s is GDScript and (s as GDScript).can_instantiate()
		if not ok:
			bad += 1
			print("PARSE FAIL ", p)
	print("PARSE CHECK: %d file(s), %d failed" % [paths.size(), bad])
	quit(1 if bad > 0 else 0)

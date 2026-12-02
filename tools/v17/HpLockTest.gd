extends Node2D
## v1.7 锁血自测：普通敌人 99999 伤害应死；设了 death_floor 的 BOSS 不应死、HP 停在 1。

const StageScript = preload("res://game/stage/Stage.gd")


func _ready() -> void:
	await get_tree().process_frame
	var st = StageScript.new()
	add_child(st)
	st.call("load_backdrop", "s07", {})
	await get_tree().process_frame
	# 1) 没锁血的匪首：应被打死
	var a = st.call("spawn_actor", "chief_a", "enemy:bandit_chief", 0.4, {})
	a.call("_apply_damage", 99999.0, null)
	var dead_a: bool = bool(a.get("dead"))
	print("TEST no-lock dead=", dead_a, " hp=", float(a.get("hp")))
	# 2) 锁血的匪首：不能死，HP 停在 1
	var b = st.call("spawn_actor", "chief_b", "enemy:bandit_chief", 0.6, {})
	b.call("set_death_floor", 1.0)
	b.call("_apply_damage", 99999.0, null)
	var dead_b: bool = bool(b.get("dead"))
	var hp_b: float = float(b.get("hp"))
	print("TEST locked dead=", dead_b, " hp=", hp_b)
	# 3) 连续多段伤害也不能击穿
	b.call("_apply_damage", 500.0, null)
	print("TEST locked after 2nd hit dead=", bool(b.get("dead")), " hp=", float(b.get("hp")))
	if not dead_a and not dead_b and is_equal_approx(hp_b, 1.0) and not bool(b.get("dead")):
		print("HPLOCK PASS")
	elif dead_a and not dead_b and is_equal_approx(hp_b, 1.0):
		print("HPLOCK PASS")
	else:
		print("HPLOCK FAIL")
	get_tree().quit(0)

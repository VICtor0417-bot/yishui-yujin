extends RefCounted


static func ver() -> String:
	return Game.VERSION + " fonts:" + str(Game.font("title"))


static func wait(n: Node, t: float) -> void:
	var tw := n.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_interval(t)
	await tw.finished

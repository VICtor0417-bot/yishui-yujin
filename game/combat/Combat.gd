extends RefCounted
## Combat entry point.
##
##   const Combat = preload("res://game/combat/Combat.gd")
##   var f := Combat.spawn("qin_sword", {"face": -1}, actors_root, Vector2(x, ground_y))
##
## Kinds: every key of Moves.KINDS. opts (all optional): face, hp, hp_mult,
## posture_mult, damage_mult, aggression, no_ai, boss, invincible, name, level,
## mode (spar training mode), wounded, phase, pillars (world x), tint, scale,
## alpha, ground_y, stage. Fighters spawn with controllable / ai_enabled off.

const Moves = preload("res://game/combat/Moves.gd")
const CombatState = preload("res://game/combat/CombatState.gd")
const FighterScript = preload("res://game/combat/Fighter.gd")


static func spawn(kind: String, opts: Dictionary, parent: Node, pos: Vector2) -> Node2D:
	var f: Node2D = FighterScript.new()
	var o := opts.duplicate()
	if not o.has("ground_y"):
		o["ground_y"] = pos.y
	f.call("setup", kind, o)
	f.position = pos
	if parent != null:
		parent.add_child(f)
		f.global_position = pos
	return f


## All living fighters of a team inside `tree` (0 = player side, 1 = enemies).
static func living(tree: SceneTree, team: int) -> Array:
	var out: Array = []
	for n in tree.get_nodes_in_group("fighters"):
		if int(n.get("team")) == team and not bool(n.get("dead")):
			out.append(n)
	return out


## Reset shared state (time stop, attack tokens) between battles / scenes.
static func reset() -> void:
	CombatState.clear_time_stop()
	CombatState.reset_tokens()

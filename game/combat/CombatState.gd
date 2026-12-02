extends RefCounted
## Shared runtime state of the combat system.
##
## - time stop (图穷匕见 freezes every combatant except the owner)
## - attack tokens: at most N enemies may run an attack at the same time so
##   that crowds stay readable and fair (bosses ignore tokens)
##
## Everything is static so every script that preloads this file shares it.
## The clock is based on physics frames (game time, unaffected by pauses).

static var time_stop_owner: Node = null
static var _hit_stop_owner: Node = null
static var _hit_stop_until := -1
static var max_melee_tokens: int = 2
static var max_ranged_tokens: int = 1
static var _tokens: Dictionary = {}  # pool name -> {instance_id: expire_time}


static func now() -> float:
	return float(Engine.get_physics_frames()) / float(maxi(1, Engine.physics_ticks_per_second))


static func hit_stop(owner: Node, frames: int) -> void:
	_hit_stop_owner = owner
	_hit_stop_until = Engine.get_physics_frames() + frames


static func is_hit_stopped_for(n: Object) -> bool:
	return Engine.get_physics_frames() <= _hit_stop_until and is_instance_valid(_hit_stop_owner) 		and _hit_stop_owner.is_inside_tree() and _hit_stop_owner != n


static func is_time_stopped_for(n: Object) -> bool:
	if is_hit_stopped_for(n):
		return true
	if time_stop_owner == null:
		return false
	if not is_instance_valid(time_stop_owner) or not time_stop_owner.is_inside_tree():
		time_stop_owner = null
		return false
	return time_stop_owner != n


static func set_time_stop(owner: Node) -> void:
	time_stop_owner = owner


static func clear_time_stop(owner: Node = null) -> void:
	if owner == null or time_stop_owner == owner:
		time_stop_owner = null


static func _pool(pool: String) -> Dictionary:
	if not _tokens.has(pool):
		_tokens[pool] = {}
	var d: Dictionary = _tokens[pool]
	var t := now()
	for id in d.keys():
		var expire: float = d[id]
		if expire < t or not is_instance_id_valid(id):
			d.erase(id)
	return d


static func _limit(pool: String) -> int:
	return max_ranged_tokens if pool == "ranged" else max_melee_tokens


## Try to take an attack token. Returns true when the caller may attack.
static func acquire(n: Object, pool: String = "melee", hold_seconds: float = 3.0) -> bool:
	var d := _pool(pool)
	var id := n.get_instance_id()
	if d.has(id):
		d[id] = now() + hold_seconds
		return true
	if d.size() >= _limit(pool):
		return false
	d[id] = now() + hold_seconds
	return true


static func can_acquire(n: Object, pool: String = "melee") -> bool:
	var d := _pool(pool)
	return d.has(n.get_instance_id()) or d.size() < _limit(pool)


static func holds(n: Object, pool: String = "melee") -> bool:
	return _pool(pool).has(n.get_instance_id())


static func release(n: Object, pool: String = "") -> void:
	var id := n.get_instance_id()
	for key in _tokens.keys():
		if pool != "" and key != pool:
			continue
		var d: Dictionary = _tokens[key]
		d.erase(id)


static func reset_tokens() -> void:
	_tokens.clear()


static func token_count(pool: String = "melee") -> int:
	return _pool(pool).size()

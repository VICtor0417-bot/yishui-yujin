extends RefCounted
## Enemy / ally brain: spacing, attack selection, tokens, combo chaining,
## training modes (Qin Wuyang sparring), fleeing king (phase 1), ally follow.
##
## Move entries: [move name, weight, min distance, max distance] (unscaled px).

const CombatState = preload("res://game/combat/CombatState.gd")

const TURN_RECOVERY := 0.25

const PROFILES := {
	"jingke": {"keep": 120.0, "cd": [0.28, 0.48],
		"moves": [["light1", 3.0, 0.0, 145.0], ["light3", 1.0, 0.0, 165.0],
			["heavy", 3.0, 0.0, 205.0], ["charge", 2.0, 0.0, 235.0],
			["dash_attack", 4.0, 190.0, 310.0]]},
	"bandit_sword": {"keep": 125.0, "cd": [1.1, 2.0], "guard": 0.0,
		"moves": [["bs_slash1", 3.0, 0.0, 128.0], ["bs_leap", 1.5, 110.0, 250.0], ["bs_dart", 1.5, 200.0, 430.0]]},
	"bandit_spear": {"keep": 168.0, "cd": [1.4, 2.4], "guard": 0.0,
		"moves": [["bp_thrust", 3.0, 50.0, 178.0], ["bp_whirl", 1.2, 0.0, 150.0], ["bp_charge", 1.5, 220.0, 460.0]]},
	"bandit_chief": {"keep": 150.0, "cd": [0.9, 1.7], "guard": 0.0,
		"moves": [["bc_sweep1", 3.0, 0.0, 150.0], ["bc_overhead", 2.0, 0.0, 148.0], ["bc_charge", 2.0, 220.0, 560.0],
			["bc_spin1", 2.0, 0.0, 150.0], ["bc_quake", 1.5, 90.0, 300.0]]},
	"qin_sword": {"keep": 128.0, "cd": [0.8, 1.6], "guard": 0.25,
		"moves": [["qs_cut1", 2.5, 0.0, 132.0], ["qs_single", 2.0, 0.0, 132.0], ["qs_cleave", 1.5, 0.0, 140.0],
			["qs_rush", 3.0, 190.0, 470.0], ["qs_leap", 2.0, 130.0, 260.0]]},
	"qin_spear": {"keep": 172.0, "cd": [1.0, 1.9], "guard": 0.12,
		"moves": [["qp_thrust", 2.0, 50.0, 182.0], ["qp_jab1", 2.5, 50.0, 182.0], ["qp_sweep", 1.5, 0.0, 165.0],
			["qp_charge", 2.5, 230.0, 520.0]]},
	"qin_crossbow": {"keep": 420.0, "cd": [1.5, 2.4], "guard": 0.0,
		"moves": [["qc_shoot", 2.0, 160.0, 780.0], ["qc_volley1", 1.5, 220.0, 780.0], ["qc_bash", 3.0, 0.0, 100.0]]},
	"qin_captain": {"keep": 185.0, "cd": [0.8, 1.5], "guard": 0.12,
		"moves": [["cap_sweep", 3.0, 0.0, 205.0], ["cap_slam", 2.0, 0.0, 165.0], ["cap_charge", 1.5, 280.0, 760.0],
			["cap_spin1", 1.5, 0.0, 185.0], ["cap_ram", 1.5, 200.0, 520.0], ["cap_stomp", 1.5, 0.0, 240.0],
			["cap_whirl", 1.5, 0.0, 200.0]]},
	"qin_king": {"keep": 180.0, "cd": [0.6, 1.2], "guard": 0.2,
		"moves": [["king_slash", 2.0, 0.0, 205.0], ["king_combo1", 3.0, 0.0, 200.0], ["king_lunge", 2.0, 240.0, 640.0],
			["king_wave", 1.5, 200.0, 900.0], ["king_tri1", 2.5, 0.0, 205.0], ["king_pierce", 2.0, 200.0, 420.0],
			["king_rise", 1.5, 0.0, 195.0]]},
	"qinwuyang_spar": {"keep": 165.0, "cd": [1.0, 1.8], "guard": 0.25,
		"moves": [["qw_thrust", 3.0, 40.0, 178.0], ["qw_heavy", 1.5, 40.0, 190.0], ["qw_sweep", 1.5, 0.0, 178.0]]},
	"qinwuyang_ally": {"keep": 160.0, "cd": [0.7, 1.4], "guard": 0.2,
		"moves": [["qw_thrust", 3.0, 40.0, 178.0], ["qw_heavy", 1.5, 40.0, 190.0], ["qw_sweep", 1.5, 0.0, 178.0]]},
}

var f = null
var prof: Dictionary = {}
var turn_recovery := 0.0
var cd := 0.6
var sway := 0.0
var sway_t := 0.0
var drill_t := 1.2
var slip_cd := 0.0
var last_pillar := -1
var riposte := false
var think_t := 0.0
var target = null


func setup(fighter) -> void:
	f = fighter
	prof = PROFILES.get(f.kind, PROFILES["bandit_sword"])
	cd = randf_range(0.4, 1.2)
	sway_t = randf() * 6.0


func _aggr() -> float:
	return maxf(0.2, float(f.aggression) * Game.enemy_aggression())


func on_interrupted() -> void:
	cd = maxf(cd, randf_range(0.35, 0.8) / _aggr())
	riposte = false


func on_phase(_p: int) -> void:
	cd = 0.5
	CombatState.release(f)


func on_mode(_m: String) -> void:
	drill_t = 1.2
	cd = 0.8
	CombatState.release(f)


func on_guard_end() -> void:
	if riposte and target != null and is_instance_valid(target) and not target.dead \
			and (f.team == 0 or _target_in_front()) and absf(target.global_position.x - f.global_position.x) < 150.0:
		riposte = false
		_face(target)
		f.start_move("qs_riposte")
	riposte = false


func wants_block(_attacker, _mv: Dictionary) -> bool:
	if f.kind == "qinwuyang_spar" and f.training_mode != "spar":
		return f.training_mode == "guard"
	if f.kind == "qin_king" and f.king_phase <= 1:
		return false
	var g := float(prof.get("guard", 0.0))
	if g <= 0.0 or f.posture_ratio() > 0.85:
		return false
	if randf() < g:
		riposte = f.kind == "qin_sword" and randf() < 0.6
		return true
	return false


func on_move_end(n: String, _hit: bool) -> void:
	var mv: Dictionary = f.move
	if f.ai_enabled and mv.has("next") and _special() == "" and randf() <= float(mv.get("next_chance", 1.0)):
		_pick_target()
		if target != null and (f.team == 0 or _target_in_front()) and absf(target.global_position.x - f.global_position.x) < (float(mv.get("reach", 120.0)) + 170.0) * f.extra_scale:
			_face(target)
			if f.start_move(str(mv["next"])):
				return
	if f.team != 0:
		turn_recovery = TURN_RECOVERY
	CombatState.release(f)
	var r: Array = prof.get("cd", [1.0, 2.0])
	var k := 1.0
	if f.kind == "qin_king" and f.king_phase >= 3:
		k = 0.7
	cd = randf_range(float(r[0]), float(r[1])) * k / _aggr()
	if n == "qc_shoot" or n == "qc_volley2":
		cd += 0.4


func _target_in_front() -> bool:
	return (target.global_position.x - f.global_position.x) * f.facing >= 0.0


func _face(t) -> void:
	f.facing = 1 if t.global_position.x >= f.global_position.x else -1


func _special() -> String:
	if f.kind == "qinwuyang_spar" and f.training_mode != "spar":
		return "train"
	if f.kind == "qin_king" and f.king_phase <= 1:
		return "flee"
	return ""


func _player():
	for o in f.get_tree().get_nodes_in_group("fighters"):
		if o.is_player and not o.dead:
			return o
	return null


func _pick_target() -> void:
	target = null
	var best := 1.0e9
	var ally: bool = f.team == 0
	var p = _player() if ally else null
	for o in f.get_tree().get_nodes_in_group("fighters"):
		if o == f or o.team == f.team or o.dead or o.state == "yield" or o.kind == "dummy":
			continue
		var d: float = absf(o.global_position.x - f.global_position.x)
		if ally:
			# Only engage hostile, active enemies close to the player.
			if not o.ai_enabled:
				continue
			if p != null and not f.is_player and absf(o.global_position.x - p.global_position.x) > 460.0 and d > 260.0:
				continue
		elif not o.is_player:
			d *= 1.6
		if d < best:
			best = d
			target = o


func tick(dt: float) -> void:
	cd -= dt
	slip_cd -= dt
	sway_t += dt
	drill_t -= dt
	if f.state != "idle" or not f.grounded:
		f.move_dir = 0.0
		return
	_pick_target()
	turn_recovery = maxf(0.0, turn_recovery - dt)
	if turn_recovery > 0.0 and target != null and not _target_in_front():
		f.move_dir = 0.0
		return
	match _special():
		"train":
			_train(dt)
			return
		"flee":
			_flee()
			return
	if target == null:
		if f.team == 0 and not f.is_player:
			_follow()
		else:
			f.move_dir = 0.0
		return
	var s: float = f.extra_scale
	var dx: float = target.global_position.x - f.global_position.x
	var dist := absf(dx)
	var dir := 1.0 if dx >= 0.0 else -1.0
	f.facing = int(dir)
	var free: bool = f.is_boss or f.team == 0
	var ranged: bool = f.kind == "qin_crossbow"
	var keep: float = float(prof.get("keep", 140.0)) * s
	if cd <= 0.0:
		if f.is_player and (f.try_execute() or (dist > 235.0 * s and f.try_skill(1))):
			f.move_dir = 0.0
			return
		var name := _choose(dist / s)
		if name != "":
			var pool := "ranged" if name.begins_with("qc_shoot") or name.begins_with("qc_volley") else "melee"
			if free or CombatState.acquire(f, pool, 3.5):
				f.move_dir = 0.0
				f.start_move(name)
				return
			cd = 0.3
		elif not ranged and dist > keep:
			if free or CombatState.can_acquire(f, "melee"):
				f.want_run = dist > keep + 150.0
				f.move_dir = dir
				return
	# Spacing: hover at a standoff distance, sway a little, back off when crowded.
	var want := keep + sin(sway_t * 1.7) * 14.0
	if not free and not ranged and not CombatState.holds(f, "melee") and not CombatState.can_acquire(f, "melee"):
		want += 95.0
	if cd > 0.6 and not ranged:
		want += 30.0
	f.want_run = dist > want + 240.0
	if dist > want + 26.0:
		f.move_dir = dir
	elif dist < want - 40.0:
		f.move_dir = -dir * (1.0 if ranged else 0.75)
		if ranged:
			f.want_run = dist < 150.0
		var lim: Vector2 = f.limits()
		if (dir > 0.0 and f.global_position.x - lim.x < 30.0) or (dir < 0.0 and lim.y - f.global_position.x < 30.0):
			f.move_dir = 0.0
	else:
		f.move_dir = 0.0


func _choose(dist: float) -> String:
	var moves: Array = prof.get("moves", [])
	var total := 0.0
	var ok: Array = []
	for m in moves:
		var e: Array = m
		if dist < float(e[2]) or dist > float(e[3]):
			continue
		var w := float(e[1])
		if f.kind == "qin_king" and f.king_phase >= 3 and str(e[0]) == "king_wave":
			w *= 2.6
		ok.append([e[0], w])
		total += w
	if ok.is_empty():
		return ""
	var r := randf() * total
	for e2 in ok:
		r -= float(e2[1])
		if r <= 0.0:
			return str(e2[0])
	return str(ok[0][0])


# ------------------------------------------------------------------ ally

func _follow() -> void:
	var p = _player()
	if p == null:
		f.move_dir = 0.0
		return
	var goal: float = p.global_position.x - float(p.facing) * 120.0
	var dx: float = goal - f.global_position.x
	if absf(dx) > 46.0:
		f.move_dir = signf(dx)
		f.facing = int(signf(dx))
		f.want_run = absf(dx) > 230.0
	else:
		f.move_dir = 0.0
		if absf(f.velocity.x) < 10.0:
			f.facing = p.facing


# ------------------------------------------------------------------ sparring drills

func _train(dt: float) -> void:
	var mode: String = f.training_mode
	f.move_dir = 0.0
	if target != null:
		_face(target)
	match mode:
		"guard":
			f.enter_guard()
			f._guard_hold = 0.0
		"slow_attack", "thrust_only":
			if target == null:
				return
			var dist: float = absf(target.global_position.x - f.global_position.x)
			var dir := float(f.facing)
			f.want_run = false
			if dist > 168.0:
				f.move_dir = dir
			elif dist < 100.0:
				f.move_dir = -dir * 0.7
			if drill_t <= 0.0 and dist <= 190.0:
				drill_t = 2.5
				f.move_dir = 0.0
				f.start_move("qw_slow_overhead" if mode == "slow_attack" else "qw_drill_thrust")
		_:
			pass


# ------------------------------------------------------------------ king, phase 1 (秦王环柱而走)

func _flee() -> void:
	var p = target
	if p == null:
		f.move_dir = 0.0
		return
	var dx: float = f.global_position.x - p.global_position.x
	var dist := absf(dx)
	var away := 1.0 if dx >= 0.0 else -1.0
	if dist > 430.0:
		f.move_dir = 0.0
		f.facing = int(-away)
		return
	var lim: Vector2 = f.limits()
	var room: float = (lim.y - f.global_position.x) if away > 0.0 else (f.global_position.x - lim.x)
	if room < 80.0:
		# Cornered: slip past the pursuer, or cower until the legs obey again.
		if slip_cd <= 0.0 and dist < 270.0:
			_slip(-away)
		else:
			f.move_dir = 0.0
			f.facing = int(-away)
		return
	# Hook around a pillar when the pursuer is close behind.
	if slip_cd <= 0.0 and dist < 210.0:
		for i in f.pillars.size():
			var px: float = float(f.pillars[i])
			var back_room: float = (f.global_position.x - lim.x) if away > 0.0 else (lim.y - f.global_position.x)
			if absf(f.global_position.x - px) < 34.0 and i != last_pillar and back_room > 320.0:
				last_pillar = i
				_slip(-away)
				return
	f.facing = int(away)
	f.want_run = true
	f.move_dir = away * 0.9


func _slip(dir: float) -> void:
	slip_cd = randf_range(1.7, 2.6)
	f.facing = int(dir)
	f.start_dodge(dir, 0.42, 760.0, 0.36)

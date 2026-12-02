extends SceneTree
## Headless combat test.
##   godot --headless --path <project> -s res://game/combat/tests/combat_test.gd
## Exit code 0 = all checks passed.

const Moves = preload("res://game/combat/Moves.gd")
const CombatState = preload("res://game/combat/CombatState.gd")

var stage = null
var player = null
var fails := 0
var checks := 0
var actions: Array = []
var landed: Array = []
var deaths: Array = []
var yields: Array = []
var saved_skills: Array = []


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", label)
	else:
		fails += 1
		print("  FAIL ", label)


func step(n: int = 1) -> void:
	for i in n:
		await physics_frame


func wait(sec: float) -> void:
	await step(int(ceil(sec * 60.0)))


func tap(act: String, hold_frames: int = 2) -> void:
	Input.action_press(act)
	await step(hold_frames)
	Input.action_release(act)
	await step(1)


func spawn(id: String, kind: String, x: float, opts: Dictionary = {}):
	var n = stage.spawn_actor(id, kind, stage.x_to_frac(x), opts)
	n.hit_landed.connect(func(a, v, m): landed.append([a, v, m]))
	n.died.connect(func(f): deaths.append(f))
	n.yielded.connect(func(f): yields.append(f))
	return n


func place(a, x: float, face: int) -> void:
	a.teleport(x)
	a.face_to(face)


func reset_player(x: float) -> void:
	player.revive()
	place(player, x, 1)
	actions.clear()
	landed.clear()
	for a in ["attack", "guard", "dodge", "jump", "move_left", "move_right", "skill_1", "skill_2", "skill_3", "interact"]:
		Input.action_release(a)


func _run() -> void:
	var game = root.get_node("Game")
	saved_skills = (game.progress.skills as Array).duplicate()
	stage = load("res://game/stage/Stage.gd").new()
	root.add_child(stage)
	stage.load_backdrop("s06", {})
	player = spawn("jingke", "player", stage.frac_to_x(0.4), {})
	player.action.connect(func(n): actions.append(n))
	await step(5)
	var px: float = player.global_position.x
	print("stage bounds=", stage.bounds, " player x=", px, " ground=", stage.ground_y)

	print("[spawn] every kind")
	check(player.is_in_group("fighters") and not player.controllable and not player.ai_enabled, "player spawns passive")
	for kind in Moves.KINDS.keys():
		var n = spawn("k_" + str(kind), "enemy:" + str(kind), px + 400.0, {"face": -1})
		await step(3)
		var good: bool = n != null and is_instance_valid(n) and not n.has_meta("combat_fallback") and n.kind == kind \
			and n.is_in_group("fighters") and not n.controllable and not n.ai_enabled and n.head_height() > 20.0
		check(good, "spawn " + str(kind))
		n.set_ai(true)
		await step(4)
		stage.remove_actor("k_" + str(kind))
		await step(2)

	print("[light chain]")
	var e1 = spawn("e1", "enemy:qin_sword", px + 110.0, {"hp": 600.0, "face": -1})
	reset_player(px)
	player.set_controllable(true)
	await step(3)
	for i in 3:
		await tap("attack")
		await step(15)
	await step(30)
	check(e1.hp < e1.max_hp, "light chain damaged enemy (hp %.0f/%.0f)" % [e1.hp, e1.max_hp])
	check(actions.has("light"), "action light")
	check(actions.has("combo"), "action combo")
	check(landed.size() >= 3, "hit_landed emitted x%d" % landed.size())

	print("[heavy]")
	reset_player(px)
	place(e1, px + 125.0, -1)
	await step(20)
	Input.action_press("attack")
	await step(22)
	Input.action_release("attack")
	await step(50)
	check(actions.has("heavy"), "action heavy")

	print("[charge]")
	reset_player(px)
	place(e1, px + 150.0, -1)
	await step(30)
	Input.action_press("attack")
	await step(62)
	Input.action_release("attack")
	await step(50)
	check(actions.has("charge"), "action charge")

	print("[guard]")
	reset_player(px)
	e1.revive()
	place(e1, px + 100.0, -1)
	await step(30)
	Input.action_press("guard")
	await step(20)
	var hp0: float = player.hp
	e1.start_move("qs_single")
	await step(45)
	check(actions.has("guard"), "action guard (blocked)")
	check(player.hp >= hp0 - 4.0 and player.state == "guard", "block: chip only (%.1f -> %.1f)" % [hp0, player.hp])
	Input.action_release("guard")
	await step(30)

	print("[parry + counter]")
	reset_player(px)
	e1.revive()
	place(e1, px + 100.0, -1)
	await step(20)
	hp0 = player.hp
	e1.start_move("qs_single")
	await step(20)
	Input.action_press("guard")
	await step(10)
	check(actions.has("parry"), "action parry")
	check(player.hp == hp0, "parry: no damage")
	check(e1.posture > 0.0 and e1.state != "attack", "parry: attacker posture %.0f, interrupted" % e1.posture)
	Input.action_release("guard")
	landed.clear()
	await tap("attack")
	await step(30)
	var countered := false
	for l in landed:
		if l[2] == "counter":
			countered = true
	check(countered, "counter after parry")

	print("[dodge / perfect dodge]")
	reset_player(px)
	e1.revive()
	place(e1, px + 100.0, -1)
	await step(20)
	hp0 = player.hp
	e1.start_move("qs_single")
	await step(22)
	await tap("dodge")
	await step(30)
	check(actions.has("dodge"), "action dodge")
	check(actions.has("perfect_dodge"), "action perfect_dodge")
	check(player.hp == hp0, "dodge i-frames: no damage")
	game.cancel_slowmo()
	await step(20)

	print("[jump / move]")
	reset_player(px)
	place(e1, px + 600.0, -1)
	await tap("jump", 12)
	await step(5)
	var went_up: bool = player.global_position.y < stage.ground_y - 30.0
	await step(60)
	check(went_up and player.grounded and actions.has("jump"), "jump")
	Input.action_press("move_right")
	await step(40)
	Input.action_release("move_right")
	await step(10)
	check(player.global_position.x > px + 100.0 and actions.has("move"), "run right + action move")

	print("[enemy AI attacks an idle player]")
	player.set_controllable(false)
	reset_player(px)
	place(e1, px + 260.0, -1)
	e1.revive()
	e1.set_ai(true)
	var waited := 0
	while player.hp >= player.max_hp and waited < 600:
		await step(1)
		waited += 1
	check(player.hp < player.max_hp, "AI damaged idle player after %.1fs" % (float(waited) / 60.0))
	e1.set_ai(false)
	await step(60)
	stage.remove_actor("e1")
	await step(2)

	print("[enemy death]")
	reset_player(px)
	deaths.clear()
	var e2 = spawn("e2", "enemy:bandit_sword", px + 105.0, {"hp": 18.0, "face": -1})
	player.set_controllable(true)
	await step(3)
	for i in 3:
		if not e2.dead:
			await tap("attack")
			await step(15)
	check(e2.dead and deaths.has(e2), "died emitted")
	await wait(2.4)
	check(not is_instance_valid(e2), "dead enemy freed")
	stage.remove_actor("e2")

	print("[posture break + execution]")
	reset_player(px)
	var e3 = spawn("e3", "enemy:qin_spear", px + 130.0, {"hp": 300.0, "face": -1})
	await step(3)
	e3.add_posture(9999.0)
	check(e3.posture_broken and e3.state == "broken" and e3.posture_ratio() == 1.0, "posture broken")
	await step(10)
	await tap("interact")
	await step(70)
	check(actions.has("execute") and e3.dead, "execution kills a broken soldier")
	await wait(2.2)
	stage.remove_actor("e3")

	print("[skills]")
	reset_player(px)
	game.unlock_skill("yishui_han")
	game.unlock_skill("feng_xiaoxiao")
	game.unlock_skill("tuqiong")
	var e4 = spawn("e4", "enemy:qin_sword", px + 320.0, {"hp": 400.0, "face": -1})
	player.qi = player.max_qi
	await step(3)
	await tap("skill_1")
	await step(50)
	check(actions.has("skill_1") and e4.hp < e4.max_hp and e4._chill_t > 0.0, "skill_1 frost hits + chills")
	place(e4, px + 150.0, -1)
	await step(20)
	var hp4: float = e4.hp
	await tap("skill_2")
	await step(40)
	check(actions.has("skill_2") and e4.hp < hp4, "skill_2 wind slash hits")
	e4.heal("full")
	e4.hp = 90.0
	place(e4, px + 200.0, -1)
	var e5 = spawn("e5", "enemy:bandit_spear", px - 180.0, {"face": 1})
	player.qi = player.max_qi
	await step(30)
	await tap("skill_3")
	await step(4)
	check(CombatState.time_stop_owner == player and player.state == "ult", "skill_3 stops time")
	await wait(2.8)
	check(CombatState.time_stop_owner == null and player.state == "idle", "time resumes")
	check(e4.dead and e5.dead, "ultimate killed both soldiers")
	await wait(2.2)
	stage.remove_actor("e4")
	stage.remove_actor("e5")

	print("[crossbow + projectile]")
	player.set_controllable(false)
	reset_player(px)
	var xb = spawn("xb", "enemy:qin_crossbow", px + 420.0, {"face": -1})
	xb.set_ai(true)
	waited = 0
	var saw_arrow := false
	while player.hp >= player.max_hp and waited < 480:
		await step(1)
		waited += 1
		if not get_nodes_in_group("projectiles").is_empty():
			saw_arrow = true
	check(saw_arrow and player.hp < player.max_hp, "crossbow arrow hit the player")
	stage.remove_actor("xb")
	await step(30)

	print("[spar: training modes + yield]")
	reset_player(px)
	yields.clear()
	var spar = spawn("spar", "spar:qinwuyang", px + 130.0, {"face": -1, "mode": "idle"})
	await step(3)
	check(spar.kind == "qinwuyang_spar" and spar.training_mode == "idle", "spar spawned in idle mode")
	spar.set_ai(true)
	for i in 14:
		spar.receive_hit(player, Moves.move("charge"), "charge", 1.0)
		await step(2)
	check(spar.hp >= spar.max_hp * 0.6 - 0.01 and yields.is_empty(), "idle mode: hp floor 60%% (%.0f)" % spar.hp)
	spar.revive()
	place(spar, px + 130.0, -1)
	spar.set_training_mode("guard")
	await step(10)
	var r: String = spar.receive_hit(player, Moves.move("light1"), "light1", 1.0)
	check(r == "block", "guard mode blocks (%s)" % r)
	spar.set_training_mode("slow_attack")
	waited = 0
	var saw := ""
	while saw == "" and waited < 400:
		await step(1)
		waited += 1
		if spar.state == "attack":
			saw = spar.move_name
	check(saw == "qw_slow_overhead", "slow_attack mode attacks (%s)" % saw)
	spar.set_training_mode("thrust_only")
	await wait(2.0)
	waited = 0
	saw = ""
	while saw == "" and waited < 400:
		await step(1)
		waited += 1
		if spar.state == "attack":
			saw = spar.move_name
	check(saw == "qw_drill_thrust", "thrust_only mode attacks (%s)" % saw)
	spar.set_ai(false)
	await wait(1.6)
	spar.revive()
	spar.set_training_mode("spar")
	for i in 30:
		if yields.is_empty():
			spar.receive_hit(player, Moves.move("heavy"), "heavy", 1.0)
			await step(3)
	check(yields.size() == 1 and yields[0] == spar and not spar.dead and spar.hp >= 1.0, "spar yields below 30%% (hp %.0f)" % spar.hp)
	for i in 5:
		spar.receive_hit(player, Moves.move("heavy"), "heavy", 1.0)
		await step(2)
	check(yields.size() == 1 and not spar.dead, "yield emitted once, never dies")
	stage.remove_actor("spar")
	await step(3)

	print("[king phase 1 flees]")
	reset_player(px)
	yields.clear()
	var king = spawn("king", "enemy:qin_king", px + 160.0, {"face": -1, "phase": 1, "pillars": [0.55, 0.7]})
	king.arena = Vector2(px - 300.0, px + 900.0)
	player.arena = king.arena
	king.set_ai(true)
	var kx: float = king.global_position.x
	var attacked := false
	var max_d := 0.0
	for i in 240:
		await step(1)
		if king.state == "attack":
			attacked = true
		max_d = maxf(max_d, absf(king.global_position.x - kx))
	check(not attacked and max_d > 120.0, "king phase 1 flees, never attacks (moved %.0f)" % max_d)
	var khp: float = king.hp
	place(player, king.global_position.x - 80.0, 1)
	landed.clear()
	king.receive_hit(player, Moves.move("light1"), "light1", 1.0)
	check(king.hp < khp, "king can be hit in phase 1")
	king.set_phase(2)
	waited = 0
	while not attacked and waited < 480:
		await step(1)
		waited += 1
		if king.state == "attack":
			attacked = true
	check(attacked, "king phase 2 attacks")
	king.set_ai(false)
	await wait(1.5)
	king.hp = 5.0
	king.receive_hit(player, Moves.move("charge"), "charge", 1.0)
	check(yields.has(king) and not king.dead and king.hp >= 1.0, "king yields at min hp")
	stage.remove_actor("king")
	player.arena = Vector2(-1.0e7, 1.0e7)
	await step(3)

	print("[ally]")
	reset_player(px)
	var ally = spawn("ally", "ally:qinwuyang", px - 400.0, {})
	ally.set_ai(true)
	await wait(2.5)
	check(ally.team == 0 and absf(ally.global_position.x - (px - 120.0)) < 70.0, "ally follows behind the player (dx %.0f)" % (ally.global_position.x - px))
	var e6 = spawn("e6", "enemy:bandit_sword", px + 200.0, {"face": -1, "hp": 40.0})
	e6.set_ai(true)
	waited = 0
	while not e6.dead and waited < 900:
		await step(1)
		waited += 1
		player.hp = player.max_hp
	check(e6.dead, "ally kills a bandit (%.1fs)" % (float(waited) / 60.0))
	stage.remove_actor("ally")
	await wait(2.0)

	print("[dummy]")
	reset_player(px)
	var dm = spawn("dm", "enemy:dummy", px + 110.0, {})
	player.set_controllable(true)
	await step(3)
	landed.clear()
	await tap("attack")
	await step(30)
	check(landed.size() >= 1 and dm.hp == dm.max_hp and not dm.dead, "dummy takes hits, indestructible")
	stage.remove_actor("dm")
	player.set_controllable(false)

	print("[cutscene API]")
	reset_player(px)
	await player.walk_to(px + 90.0, 220.0)
	check(absf(player.global_position.x - (px + 90.0)) < 1.5 and player.state == "idle", "walk_to arrives")
	await player.run_to(px, 320.0)
	check(absf(player.global_position.x - px) < 1.5 and player.facing == -1, "run_to back")
	player.play_anim("guard", true)
	await step(20)
	check(player.sprite.animation == "guard" and player.is_busy(), "play_anim hold")
	player.play_anim("idle")
	await step(3)
	check(player.sprite.animation == "idle" and not player.is_busy(), "play_anim idle")
	player.face_to(1)
	check(player.facing == 1, "face_to")
	await player.jump()
	check(player.grounded, "jump() awaitable")
	player.knock_down()
	await step(20)
	check(player.state == "down", "knock_down")
	player.revive()
	await step(3)
	check(player.state == "idle" and player.hp == player.max_hp and not player.dead, "revive")
	await player.fade_to(0.5, 0.1)
	check(absf(player.modulate.a - 0.5) < 0.01, "fade_to")
	player.modulate.a = 1.0
	player.set_rage(true)
	player.set_wounded(true)
	player.set_invincible(true)
	hp0 = player.hp
	player.receive_hit(null, Moves.move("charge"), "charge", 1.0)
	check(player.hp == hp0, "invincible takes no damage")
	player.set_invincible(false)
	player.set_wounded(false)
	player.set_rage(false)
	player.receive_hit(null, Moves.move("charge"), "charge", 1.0)
	player.hp = 1.0
	deaths.clear()
	player.receive_hit(null, Moves.move("charge"), "charge", 1.0)
	check(player.dead and deaths.has(player), "player death emits died")
	player.revive()
	check(not player.dead and player.hp == player.max_hp, "player revive restores")
	await step(5)

	game.progress.skills = saved_skills
	game.cancel_slowmo()
	stage.queue_free()
	player = null
	stage = null
	actions.clear()
	landed.clear()
	deaths.clear()
	yields.clear()
	await step(3)
	print("RESULT: %d checks, %d failed" % [checks, fails])
	quit(0 if fails == 0 else 1)

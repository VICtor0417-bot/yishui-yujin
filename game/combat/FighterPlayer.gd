extends RefCounted
## Player brain: turns input into fighter intents with buffering (~0.2 s),
## cancel windows, hold-to-charge, coyote time and variable jump height.

const BUFFER := 0.2
## v1.7: 跳跃手感——土狼时间 / 跳跃缓冲，单独计时，不会被攻击输入顶掉。
const COYOTE := 0.15
const JUMP_BUFFER := 0.24
const HEAVY_HOLD := 0.28
const CHARGE_HOLD := 0.9
const POSE_HOLD := 0.14
const LIGHTS := ["light1", "light2", "light3"]

var f = null
var buf := ""
var buf_t := 0.0
var atk_down := false
var atk_hold := 0.0
var atk_fired := true
var combo_i := 0
var combo_t := 0.0
var coyote := 0.0
var jump_buf := 0.0
var dodge_cd := 0.0
var jump_cut := true
var walked := 0.0
var move_hold := 0.0
var _full_cue := false


func on_interrupted() -> void:
	atk_fired = true
	buf = ""
	f.charging = false
	f.charge_k = 0.0


func _buf(n: String) -> void:
	buf = n
	buf_t = BUFFER


## Input sampling only; also called (dt = 0) during hitstop so presses made
## while the screen is frozen are never lost.
func poll(dt: float) -> void:
	if f.walk_only:
		return
	buf_t -= dt
	jump_buf -= dt
	if Input.is_action_just_pressed("jump"):
		jump_buf = JUMP_BUFFER
	if Input.is_action_just_pressed("dodge"):
		_buf("dodge")
	if Input.is_action_just_pressed("skill_1"):
		_buf("skill_1")
	if Input.is_action_just_pressed("skill_2"):
		_buf("skill_2")
	if Input.is_action_just_pressed("skill_3"):
		_buf("skill_3")
	if Input.is_action_just_pressed("interact"):
		_buf("interact")
	if Input.is_action_just_pressed("guard"):
		f.guard_age = 0.0
	# Attack: tap = light, hold then release = heavy / charge.
	if Input.is_action_just_pressed("attack"):
		atk_down = true
		atk_hold = 0.0
		atk_fired = false
		_full_cue = false
		if f.state != "idle" or not f.grounded or f.counter_t > 0.0:
			_buf("attack")
			atk_fired = true
	if atk_down:
		if Input.is_action_pressed("attack"):
			atk_hold += dt
		else:
			atk_down = false
			if not atk_fired:
				atk_fired = true
				if atk_hold >= CHARGE_HOLD:
					_buf("charge")
				elif atk_hold >= HEAVY_HOLD:
					_buf("heavy")
				else:
					_buf("attack")


func tick(dt: float) -> void:
	poll(dt)
	combo_t -= dt
	dodge_cd -= dt
	if f.grounded:
		coyote = COYOTE
	else:
		coyote -= dt
	var dir := Input.get_axis("move_left", "move_right")
	dir = 0.0 if absf(dir) < 0.25 else signf(dir)
	var down := Input.is_action_pressed("move_down")
	var posing: bool = atk_down and not atk_fired and atk_hold >= POSE_HOLD and f.state == "idle" and f.grounded
	f.charging = posing
	f.charge_k = clampf((atk_hold - POSE_HOLD) / (CHARGE_HOLD - POSE_HOLD), 0.0, 1.0) if posing else 0.0
	if posing and f.charge_k >= 1.0 and not _full_cue:
		_full_cue = true
		Audio.sfx("qi_ready", -6.0, 1.3)
	# Variable jump height.
	if not f.grounded and not jump_cut and f.velocity.y < -140.0 and not Input.is_action_pressed("jump"):
		f.velocity.y *= 0.45
		jump_cut = true
	var want_guard: bool = not f.walk_only and (f.cinema_lesson_guard or Input.is_action_pressed("guard"))
	# Weapon put away / hands full (story scenes): walking and jumping only.
	if str(f.stance) != "":
		want_guard = false
		atk_down = false
		atk_fired = true
		posing = false
		f.charging = false
		buf = ""
	if f.state == "guard" and not want_guard:
		f.exit_guard()
	match f.state:
		"idle":
			move_hold = move_hold + dt if dir != 0.0 else 0.0
			f.want_run = str(f.stance) == "" or move_hold >= 0.5
			f.move_dir = 0.0 if posing else dir
			if dir != 0.0:
				f.facing = int(dir)
			if f.grounded and absf(f.velocity.x) > 60.0:
				walked += absf(f.velocity.x) * dt
				if walked > 90.0:
					walked = 0.0
					f.action.emit("move")
			if want_guard and f.grounded and not posing and buf == "":
				f.enter_guard()
				return
			_consume(dir, down)
		"attack":
			f.move_dir = 0.0
			if f.phase == 2 and buf == "dodge" and buf_t > 0.0:
				_consume(dir, down)
			elif f.can_cancel():
				if want_guard and f.grounded and buf == "":
					f.enter_guard()
					return
				_consume(dir, down)
		"guard":
			f.move_dir = 0.0
			if dir != 0.0:
				f.facing = int(dir)
			_consume(dir, down)
		"dodge":
			if buf == "attack" and buf_t > 0.0 and f.state_t >= 0.07 and f.grounded:
				buf = ""
				f.start_move("dash_attack")
				combo_t = 0.0
		_:
			f.move_dir = 0.0


func _consume(dir: float, down: bool) -> void:
	# 跳跃：土狼时间 + 独立的跳跃缓冲（0.24s 内按下的跳跃，落地/离地瞬间仍然生效）。
	if jump_buf > 0.0 and not f.wounded and (f.grounded or coyote > 0.0) and f.state != "dodge":
		jump_buf = 0.0
		coyote = 0.0
		jump_cut = false
		f.do_jump()
		return
	if buf == "" or buf_t <= 0.0:
		buf = ""
		return
	var done := true
	match buf:
		"attack":
			if dir != 0.0:
				f.facing = int(dir)
			if not f.grounded:
				if f._air_attacked:
					done = false
				else:
					f._air_attacked = true
					f.start_move("plunge" if down else "air")
			elif f.counter_t > 0.0:
				f.counter_t = 0.0
				combo_t = 0.0
				f.start_move("counter")
			else:
				var i := combo_i if combo_t > 0.0 else 0
				var n: String = LIGHTS[i]
				f.start_move(n)
				combo_i = (i + 1) % 3
				var m: Dictionary = f.move
				combo_t = float(m.get("windup", 0.1)) + float(m.get("active", 0.1)) + float(m.get("recovery", 0.2)) + 0.42
		"heavy", "charge":
			if not f.grounded:
				done = false
			else:
				if dir != 0.0:
					f.facing = int(dir)
				combo_t = 0.0
				f.start_move(buf)
				if buf == "charge":
					f.action.emit("charge")
		"dodge":
			var dodge_dir := dir if dir != 0.0 else float(f.facing)
			if dodge_cd > 0.0 or not f.grounded:
				done = false
			elif f.wounded:
				# one good leg: a shorter, lurching sidestep, but it still slips blows
				dodge_cd = 0.55
				f.start_dodge(dodge_dir, 0.26, 500.0, 0.3)
			else:
				dodge_cd = 0.45
				f.start_dodge(dodge_dir)
		"skill_1":
			f.try_skill(1)
		"skill_2":
			f.try_skill(2)
		"skill_3":
			f.try_skill(3)
		"interact":
			f.try_execute()
	if done:
		buf = ""

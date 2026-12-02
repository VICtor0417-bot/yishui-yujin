extends Node2D
## Combatant: player (jingke), enemies, bosses, sparring partner, ally, dummy.
## Feet at the node origin, manual gravity on `ground_y`, in group "fighters".
## Created through Combat.spawn(kind, opts, parent, pos).
##
## Brains live in FighterPlayer.gd (input) and FighterAI.gd (enemies / ally);
## both only run when `controllable` / `ai_enabled` is on and no cutscene
## walk / held animation is active.

signal camera_punch(amount: float)
signal died(fighter)
signal damaged(fighter, amount, attacker)
signal hit_landed(attacker, victim, move_name)
signal posture_break(fighter)
signal yielded(fighter)
signal action(action_name: String)

const Moves = preload("res://game/combat/Moves.gd")
const CombatState = preload("res://game/combat/CombatState.gd")
const FX = preload("res://game/combat/FX.gd")
const ProjectileScript = preload("res://game/combat/Projectile.gd")
const PlayerBrain = preload("res://game/combat/FighterPlayer.gd")
const AIBrain = preload("res://game/combat/FighterAI.gd")
const SHADER = preload("res://game/combat/fighter.gdshader")

const GRAVITY := 1900.0
const JUMP_V := -650.0
const PARRY_WINDOW := 0.30
const DODGE_TIME := 0.30
const DODGE_IFRAMES := 0.34
const DODGE_SPEED := 640.0
const QI_COST := 35.0
const BROKEN_TIME := 3.0
const ANIM_FALLBACK := {"run": "move", "light2": "light", "skill": "heavy", "heavy": "light", "dash": "move",
	"guard": "idle", "jump": "idle", "hurt": "idle", "move": "idle", "light": "idle"}
const CINE_ALIAS := {"walk": "move", "attack": "light", "hit": "hurt", "kneel": "guard", "bow": "guard",
	"sit": "guard", "cheer": "skill", "sing": "skill", "talk": "idle", "dead": "hurt"}

# ------------------------------------------------------------------ public
var kind := ""
var sprite_id := ""
var display_name := ""
var team := 1
var facing := 1
var velocity := Vector2.ZERO
var ground_y := 580.0
var stage = null
var hp := 100.0
var max_hp := 100.0
var posture_enabled := true
var posture := 0.0
var max_posture := 100.0
var qi := 0.0
var max_qi := 100.0
var is_boss := false
var dead := false
var controllable := false
var ai_enabled := false
var invincible := false
var _cinema_combat := false
var cinema_lesson_guard := false
var arena := Vector2(-10000000.0, 10000000.0)
var posture_broken := false

# ------------------------------------------------------------------ semi-public (brains / tests)
var data: Dictionary = {}
var state := "idle"
var state_t := 0.0
var grounded := true
var move: Dictionary = {}
var move_name := ""
var phase := 0            # attack phase: 0 windup, 1 active, 2 recovery
var phase_t := 0.0
var move_dir := 0.0       # locomotion intent set by the brains (-1..1)
var walk_only := false
var want_run := false
var guard_age := 99.0     # seconds since guard was pressed (parry window)
var counter_t := 0.0      # window after a parry in which attack = counter
var charging := false
var charge_k := 0.0
var rage := false
var wounded := false
var king_phase := 2
var training_mode := "spar"
var pillars: Array = []
var aggression := 1.0
var damage_mult := 1.0
var level := 1
var armor := 0
var weight := 1.0
var min_hp := 0.0
## v1.7: 锁血（剧情 BOSS 不能被打死）。>0 时伤害不会把 hp 打到这个值以下，也不会进 _die。
var death_floor := 0.0
var walk_speed := 140.0
var run_speed := 280.0
var extra_scale := 1.0
var is_player := false
var has_yielded := false
var sprite: AnimatedSprite2D = null
var brain = null
var ai = null

var _mat: ShaderMaterial = null
var _base_id := "jingke"
var _body: Node2D = null
var _cues: Node2D = null
var _no_ai := false
var _anim_cache: Dictionary = {}
var _loop_name := ""
var _loop_t := 0.0
var _mf: Array = [0, 0, 0]
var _hit_ids: Dictionary = {}
var _move_hit := false
var _freeze := 0.0
var _flash := 0.0
var _clock := 0.0
var _iframes := 0.0
var _pd_done := false
var _dodge_dir := 1.0
var _dodge_time := DODGE_TIME
var _dodge_speed := DODGE_SPEED
var _stun := 0.0
var _broken_t := 0.0
var _exec_lock := false
var _posture_idle := 0.0
var _chill_t := 0.0
var _dissolve := 0.0
var _death_t := 0.0
var _down_recover := -1.0
var _guard_hold := 0.0
var _guard_jolt := 0.0
var _last_dir := 1.0
var _step_acc := 0.0
var _ghost_t := 0.0
var _cine_lift := 0.0
var _cine_tilt := 0.0
var _wob := 0.0
var _wob_v := 0.0
var _air_attacked := false
var _cue_text := ""
var _cue_t := 0.0
var _cue_col := Color(1, 1, 1)
# cutscene
var _walking := false
var _walk_x := 0.0
var _walk_speed := 140.0
var _walk_token := 0
var _cine_anim := ""
var _cine_hold := false
var _cine_t := 0.0
var _cine_freeze := -1
# execution / ultimate
var _exec_target = null
var _exec_done := false
var _ult_targets: Array = []
var _ult_i := 0
var _ult_n := 3
var _ult_next := 0.0
var _ult_gap := 0.2
var _ult_dmg := 30.0
var _ult_hits: Dictionary = {}


# ------------------------------------------------------------------ setup

func setup(p_kind: String, opts: Dictionary = {}) -> void:
	kind = p_kind if Moves.KINDS.has(p_kind) else "bandit_sword"
	if kind != p_kind:
		push_warning("Fighter: unknown kind '%s'" % p_kind)
	data = Moves.kind_data(kind)
	is_player = kind == "jingke"
	display_name = str(opts.get("name", data.get("name", kind)))
	team = int(data.get("team", 1))
	level = int(opts.get("level", 1))
	var lv := float(maxi(level, 1) - 1)
	max_hp = float(opts.get("hp", data.get("hp", 100.0))) * float(opts.get("hp_mult", 1.0)) * (1.0 + 0.15 * lv)
	hp = max_hp
	posture_enabled = bool(opts.get("posture_enabled", true))
	max_posture = float(data.get("posture", 100.0)) * float(opts.get("posture_mult", 1.0))
	damage_mult = float(opts.get("damage_mult", 1.0)) * (1.0 + 0.1 * lv)
	aggression = float(opts.get("aggression", 1.0))
	is_boss = bool(opts.get("boss", data.get("boss", false)))
	invincible = bool(opts.get("invincible", false))
	armor = int(data.get("armor", 0))
	weight = float(data.get("weight", 1.0))
	min_hp = float(data.get("min_hp", 0.0))
	walk_only = bool(opts.get("walk_only", false))
	walk_speed = float(data.get("walk", 140.0))
	run_speed = float(data.get("run", 280.0))
	extra_scale = float(data.get("extra_scale", 1.0)) * float(opts.get("scale", 1.0))
	ground_y = float(opts.get("ground_y", ground_y))
	stage = opts.get("stage", null)
	_no_ai = bool(opts.get("no_ai", false))
	wounded = bool(opts.get("wounded", false))
	king_phase = int(opts.get("phase", 2))
	training_mode = str(opts.get("mode", "spar"))
	weapon = str(opts.get("weapon", ""))
	if opts.get("pillars", null) is Array:
		pillars = (opts["pillars"] as Array).duplicate()
	var f = opts.get("face", 1)
	if f is int or f is float:
		facing = -1 if float(f) < 0.0 else 1
	add_to_group("fighters")
	_build_visual()
	if opts.has("alpha"):
		modulate.a = float(opts["alpha"])
	if opts.has("tint"):
		var c := Color(str(opts["tint"]))
		modulate = Color(c.r, c.g, c.b, modulate.a)
	if is_player:
		brain = PlayerBrain.new()
		brain.f = self
		qi = 40.0
		z_index = 1
	elif kind != "dummy":
		ai = AIBrain.new()
		ai.call("setup", self)
	controllable = false
	ai_enabled = false
	_animate(0.0)
	_apply_shader()


func _sheet_ok(id: String) -> bool:
	if id == "" or not SpriteLib.has(id):
		return false
	var sf: SpriteFrames = SpriteLib.frames(id)
	return sf.has_animation("idle") and sf.get_frame_count("idle") > 0


func _build_visual() -> void:
	if kind == "dummy":
		_body = Node2D.new()
		_body.name = "Body"
		_body.draw.connect(_draw_dummy)
		add_child(_body)
		sprite_id = ""
	else:
		var use := str(data.get("sprite", ""))
		var tinted := false
		if not _sheet_ok(use):
			use = str(data.get("base", "jingke"))
			tinted = true
		sprite = SpriteLib.make_sprite(use, extra_scale)
		sprite.name = "Sprite"
		sprite.stop()
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		sprite.material = _mat
		if tinted and data.has("tint"):
			_mat.set_shader_parameter("tint", data["tint"])
		add_child(sprite)
		sprite_id = use
		_base_id = str(SpriteLib.info(use).get("base", data.get("base", use)))
	_cues = Node2D.new()
	_cues.name = "Cues"
	_cues.z_index = 6
	_cues.draw.connect(_draw_cues)
	add_child(_cues)


func _exit_tree() -> void:
	CombatState.release(self)
	CombatState.clear_time_stop(self)


# ------------------------------------------------------------------ helpers

func _fx() -> Node:
	if stage != null and is_instance_valid(stage):
		var r = stage.get("fx_root")
		if r is Node and is_instance_valid(r) and (r as Node).is_inside_tree():
			return r
	return get_parent()


func _sfx(id: String, db: float = 0.0, pitch: float = 1.0, jitter: float = 0.06) -> void:
	if id != "":
		Audio.sfx(id, db, pitch, jitter)


func limits() -> Vector2:
	var lo := arena.x
	var hi := arena.y
	if stage != null and is_instance_valid(stage):
		var r = stage.get("art_rect")
		if r is Rect2:
			lo = maxf(lo, (r as Rect2).position.x + 16.0)
			hi = minf(hi, (r as Rect2).end.x - 16.0)
	return Vector2(lo, hi)


func chest() -> Vector2:
	return global_position + Vector2(0.0, -72.0 * extra_scale)


func hurt_rect() -> Rect2:
	var hw := 22.0 * extra_scale
	var h := 116.0 * extra_scale
	if state == "down":
		h = 40.0 * extra_scale
	var lift := 0.0 if grounded else 14.0
	return Rect2(global_position.x - hw, global_position.y - h, hw * 2.0, h - lift)


func posture_ratio() -> float:
	if posture_broken:
		return 1.0
	return clampf(posture / maxf(max_posture, 1.0), 0.0, 1.0)


func damage_out() -> float:
	return damage_mult * (1.35 if rage else 1.0)


func gain_qi(amount: float) -> void:
	if not is_player:
		return
	var before := qi
	# a wounded man fights on fury: every exchange feeds the ultimate faster
	qi = clampf(qi + amount * (1.6 if rage else 1.0) * (1.6 if wounded else 1.0), 0.0, max_qi)
	if before < max_qi and qi >= max_qi:
		_sfx("qi_ready", -4.0)


func add_freeze(t: float) -> void:
	_freeze = maxf(_freeze, t)


func apply_chill(seconds: float) -> void:
	_chill_t = maxf(_chill_t, seconds)


func is_busy() -> bool:
	return state != "idle" or _walking or (_cine_anim != "" and _cine_hold)


func _speed_scale() -> float:
	var s := 1.0
	if _chill_t > 0.0:
		s *= 0.55
	if kind == "qin_king" and king_phase >= 3:
		s *= 1.15
	return s


func _untouchable() -> bool:
	return state == "execute" or state == "ult" or state == "yield" or (state == "down" and not _is_ally_down()) \
		or _exec_lock


func _is_ally_down() -> bool:
	return false


# ------------------------------------------------------------------ animation

## Out-of-combat look: "" = combat stance (weapon drawn), "calm" = weapon put
## away, "carry" = both hands holding a box. Only swaps idle / move / run.
const STANCE_ANIMS := {
	"calm": {"idle": "idle_calm"},
	"unarmed": {"idle": "idle_unarmed", "move": "move_unarmed", "run": "move_unarmed"},
	"carry": {"idle": "idle_carry", "move": "move_carry", "run": "move_carry"},
}
var stance := ""
const KING_SWORDLESS := {"dash": "move_unarmed", "move": "move_unarmed", "run": "move_unarmed",
	"hurt": "story_draw_blocked", "guard": "idle_calm", "idle": "idle_calm",
	"light": "idle_calm", "light2": "idle_calm", "heavy": "idle_calm", "skill": "idle_calm", "jump": "idle_calm"}
## v1.5: "dagger" swaps every sword frame for its short-blade twin (<anim>_dagger).
var weapon := ""


func set_weapon(w: String) -> void:
	if w == weapon:
		return
	weapon = w
	_anim_cache.clear()
	_loop_name = ""


func set_stance(s: String) -> void:
	if s == stance:
		return
	stance = s
	_anim_cache.clear()
	_loop_name = ""


func _anim(n: String) -> String:
	if sprite == null:
		return ""
	var sf := sprite.sprite_frames
	if wounded and state == "idle" and stance != "carry":
		# hunched, limping set; the dagger only shows once it is back in his hand
		var w := ""
		if n == "idle":
			w = "idle_wounded"
		elif n == "move" or n == "run":
			w = "move_wounded"
		if w != "":
			if stance != "" and sf.has_animation(w + "_unarmed"):
				w += "_unarmed"
			if sf.has_animation(w) and sf.get_frame_count(w) > 0:
				return w
	if stance != "" and state == "idle" and _cine_anim == "":
		var alt := str((STANCE_ANIMS.get(stance, {}) as Dictionary).get(n, ""))
		if alt != "" and sf.has_animation(alt) and sf.get_frame_count(alt) > 0:
			return alt
	if kind == "qin_king" and king_phase <= 1 and KING_SWORDLESS.has(n):
		# v1.5: 剑还拔不出来——环柱而走的整段都不出现持剑帧。
		var kn: String = KING_SWORDLESS[n]
		if sf.has_animation(kn) and sf.get_frame_count(kn) > 0:
			return kn
	if _anim_cache.has(n):
		return _anim_cache[n]
	if weapon != "":
		var wn := n + "_" + weapon
		if sf.has_animation(wn) and sf.get_frame_count(wn) > 0:
			_anim_cache[n] = wn
			return wn
	var cur := n
	var guard := 0
	while not (sf.has_animation(cur) and sf.get_frame_count(cur) > 0) and guard < 6:
		cur = str(ANIM_FALLBACK.get(cur, "idle"))
		guard += 1
	if not sf.has_animation(cur):
		cur = ""
	_anim_cache[n] = cur
	return cur


func _count(n: String) -> int:
	var a := _anim(n)
	if a == "":
		return 1
	return maxi(1, sprite.sprite_frames.get_frame_count(a))


func _show(n: String, frame: int) -> void:
	var a := _anim(n)
	if a == "":
		return
	if sprite.animation != a:
		sprite.animation = a
	var c := sprite.sprite_frames.get_frame_count(a)
	var fr := clampi(frame, 0, c - 1)
	if sprite.frame != fr:
		sprite.frame = fr


func _loop(n: String, dt: float, rate: float = 1.0) -> void:
	var a := _anim(n)
	if a == "":
		return
	if _loop_name != a:
		_loop_name = a
		_loop_t = 0.0
	_loop_t += dt * rate
	var fps := sprite.sprite_frames.get_animation_speed(a)
	var c := sprite.sprite_frames.get_frame_count(a)
	_show(n, int(_loop_t * fps) % maxi(c, 1))


func _contact(a: String, count: int) -> int:
	var info: Dictionary = SpriteLib.info(sprite_id)
	var own = info.get("contact", null)
	if own is Dictionary and (own as Dictionary).has(a):
		return clampi(int((own as Dictionary)[a]), 0, count - 1)
	var table: Dictionary = Moves.CONTACT.get(_base_id, {})
	if table.has(a):
		return clampi(int(table[a]), 0, count - 1)
	return clampi(int(round(float(count - 1) * float(Moves.CONTACT_RATIO.get(a, 0.45)))), 0, count - 1)


func _animate(dt: float) -> void:
	if sprite == null:
		_animate_dummy(dt)
		return
	sprite.flip_h = facing < 0
	var want_rot := 0.0
	match state:
		"attack":
			var first: int = _mf[0]
			var contact: int = _mf[1]
			var last: int = _mf[2]
			var fr := contact
			if phase == 0:
				var k := clampf(phase_t / maxf(float(move.get("windup", 0.1)), 0.001), 0.0, 1.0)
				fr = mini(first + int(k * float(contact - first)), maxi(first, contact - 1))
			elif phase == 2:
				var k2 := clampf(phase_t / maxf(float(move.get("recovery", 0.1)), 0.001), 0.0, 1.0)
				fr = mini(contact + 1 + int(k2 * float(last - contact)), last)
			_show(str(move.get("anim", "light")), fr)
		"guard":
			var gc := _count("guard")
			var gf := mini(int(state_t * 24.0), gc - 1)
			if _guard_jolt > 0.0:
				gf = maxi(0, gc - 3)
			_show("guard", gf)
		"dodge":
			var dc := _count("dash")
			_show("dash", int(clampf(state_t / maxf(_dodge_time, 0.01), 0.0, 1.0) * float(dc - 1)))
		"hurt":
			var hc := _count("hurt")
			_show("hurt", mini(int(state_t * 16.0), hc - 2 if grounded else hc - 3))
		"broken":
			var bc := _count("hurt")
			_show("hurt", maxi(0, bc - 3 + (int(_clock * 3.0) % 2)))
		"down":
			if sprite.sprite_frames.has_animation("story_fall"):
				_show("story_fall", SpriteLib.clip_frame(sprite.sprite_frames, &"story_fall", state_t))
			elif stance == "unarmed" and sprite.sprite_frames.has_animation("idle_unarmed"):
				sprite.animation = "idle_unarmed"
				sprite.frame = 0
			else:
				_show("hurt", _count("hurt") - 1)
			if not sprite.sprite_frames.has_animation("story_fall"):
				want_rot = -1.35 * float(facing)
		"yield":
			_show("guard", _count("guard") - 1)
		"execute":
			if state_t < 0.3:
				_show("heavy", int(state_t / 0.3 * 6.0))
			else:
				_show("heavy", 7 + int(clampf((state_t - 0.3) / 0.45, 0.0, 1.0) * 5.0))
		"ult":
			if _ult_i == 0:
				_show("skill", mini(int(state_t * 8.0), 2))
			elif _ult_i >= _ult_n:
				_show("skill", mini(4 + int((state_t - _ult_next) * 20.0), _count("skill") - 1))
			else:
				_show("dash", 1 + (_ult_i % 2))
		_:
			_animate_idle(dt)
	if state == "down":
		sprite.rotation = lerp_angle(sprite.rotation, want_rot, minf(1.0, dt * 9.0))
	else:
		sprite.rotation = -_cine_tilt * float(facing) if _cine_freeze >= 0 else 0.0
	sprite.position.y = -_cine_lift if _cine_freeze >= 0 else 0.0


func _animate_idle(dt: float) -> void:
	if _cine_anim != "":
		var a := _anim(_cine_anim)
		if a == "":
			_cine_anim = ""
			return
		if _cine_freeze >= 0:
			_show(_cine_anim, _cine_freeze)
			return
		_cine_t += dt
		var sf := sprite.sprite_frames
		var c := sf.get_frame_count(a)
		var looping := sf.get_animation_loop(a) and (not _cine_hold or a in ["idle", "move", "run"])
		var fr := SpriteLib.clip_frame(sf, a, _cine_t, looping)
		if fr >= c:
			_show(_cine_anim, c - 1)
			if not _cine_hold:
				_cine_anim = ""
		else:
			_show(_cine_anim, fr)
		return
	if not grounded:
		var jc := _count("jump")
		var k := clampf((velocity.y - JUMP_V) / (-2.0 * JUMP_V), 0.0, 1.0)
		_show("jump", 1 + int(k * float(maxi(jc - 4, 1))))
		return
	if charging:
		_show("heavy", mini(int(charge_k * 3.99), 3))
		return
	var spd := absf(velocity.x)
	if spd > 24.0:
		var backward := signf(velocity.x) != float(facing)
		if spd > 215.0 and not backward and _anim("run") != _anim("move"):
			_loop("run", dt, clampf(spd / 320.0, 0.7, 1.5))
		elif wounded:
			_loop("move", dt, clampf(spd / 75.0, 0.7, 1.7))
		else:
			_loop("move", dt, clampf(spd / 150.0, 0.5, 1.9))
	else:
		_loop("idle", dt)


func _animate_dummy(dt: float) -> void:
	_wob_v += (-190.0 * _wob - 9.0 * _wob_v) * dt
	_wob += _wob_v * dt
	if _body != null:
		_body.rotation = _wob
		var b := 1.0 + _flash * 0.9
		_body.modulate = Color(b, b, b, 1.0)
		_body.queue_redraw()


func _apply_shader() -> void:
	if _mat == null:
		return
	var rim := 0.0
	var rc := Color(1, 1, 1, 1)
	if data.has("rim"):
		rc = data["rim"]
		rim = 0.85
	if rage:
		rc = Color(1.0, 0.16, 0.1, 1.0)
		rim = 0.95 + 0.3 * sin(_clock * 7.0)
	if posture_broken:
		rc = Color(1.0, 0.86, 0.4, 1.0)
		rim = 0.9 + 0.7 * absf(sin(_clock * 7.0))
	if state == "attack" and not is_player and phase == 0:
		var left := float(move.get("windup", 0.0)) - phase_t
		if bool(move.get("unblockable", false)):
			rc = Color(1.0, 0.12, 0.08, 1.0)
			rim = 1.25 + 0.45 * sin(_clock * 26.0)
		elif left < 0.2:
			rc = Color(1, 1, 1, 1)
			rim = 1.9 * (1.0 - left / 0.2)
	if charging:
		rc = Color(1.0, 0.95, 0.8, 1.0).lerp(Color(1.0, 0.78, 0.3, 1.0), charge_k)
		rim = 0.3 + charge_k * 1.6 + (0.25 * sin(_clock * 30.0) if charge_k >= 1.0 else 0.0)
	if state == "ult":
		rc = Color(1, 1, 1, 1)
		rim = 1.6
	_mat.set_shader_parameter("rim", clampf(rim, 0.0, 2.0))
	_mat.set_shader_parameter("rim_color", rc)
	_mat.set_shader_parameter("flash", clampf(_flash, 0.0, 1.0))
	_mat.set_shader_parameter("chill", clampf(_chill_t / 0.5, 0.0, 1.0))
	_mat.set_shader_parameter("dissolve", clampf(_dissolve, 0.0, 1.0))
	_mat.set_shader_parameter("ink", 0.3 if CombatState.is_time_stopped_for(self) else 0.0)


# ------------------------------------------------------------------ frame

func _physics_process(delta: float) -> void:
	_clock += delta
	_flash = maxf(0.0, _flash - delta * 8.0)
	if CombatState.is_time_stopped_for(self):
		_apply_shader()
		return
	if _freeze > 0.0:
		_freeze -= delta
		if controllable and brain != null and not dead:
			brain.call("poll", 0.0)
		if sprite != null:
			sprite.position.x = randf_range(-2.0, 2.0) if state == "hurt" or state == "broken" else 0.0
		_apply_shader()
		_redraw()
		return
	if sprite != null:
		sprite.position.x = 0.0
	var dt := delta * _speed_scale()
	_chill_t = maxf(0.0, _chill_t - delta)
	_iframes = maxf(0.0, _iframes - dt)
	counter_t = maxf(0.0, counter_t - dt)
	guard_age += dt
	_guard_jolt = maxf(0.0, _guard_jolt - dt)
	_cue_t = maxf(0.0, _cue_t - delta)
	_posture_idle += dt
	if not posture_broken and posture > 0.0 and _posture_idle > 1.6:
		posture = maxf(0.0, posture - max_posture * (0.07 if state == "guard" else 0.14) * dt)
	# brains
	if _walking and state == "idle":
		_walk_tick(dt)
	elif _cine_anim != "":
		move_dir = 0.0
	elif controllable and brain != null and not dead:
		brain.call("tick", dt)
	elif ai_enabled and ai != null and not dead:
		ai.call("tick", dt)
	else:
		move_dir = 0.0
		if charging:
			charging = false
		if state == "guard" and is_player:
			exit_guard()
	_state_tick(dt)
	_move_body(dt)
	_separate(dt)
	_animate(dt)
	_apply_shader()
	_redraw()


func _redraw() -> void:
	queue_redraw()
	if _cues != null:
		_cues.queue_redraw()


func _state_tick(dt: float) -> void:
	state_t += dt
	match state:
		"idle":
			if not _walking:
				var spd := (run_speed if want_run and not walk_only else walk_speed) * (0.55 if wounded else 1.0)
				var tv := move_dir * spd
				velocity.x = move_toward(velocity.x, tv, (2800.0 if grounded else 1500.0) * dt)
				if grounded and absf(velocity.x) > 40.0:
					_step_acc += absf(velocity.x) * dt
					if _step_acc > (82.0 if absf(velocity.x) > 215.0 else 58.0):
						_step_acc = 0.0
						_footstep()
		"attack":
			_tick_attack(dt)
		"guard":
			velocity.x = move_toward(velocity.x, 0.0, 1800.0 * dt)
			if _guard_hold > 0.0:
				_guard_hold -= dt
				if _guard_hold <= 0.0:
					exit_guard()
					if ai != null:
						ai.call("on_guard_end")
		"dodge":
			var k := clampf(state_t / maxf(_dodge_time, 0.01), 0.0, 1.0)
			velocity.x = _dodge_dir * _dodge_speed * (1.0 - 0.6 * k * k)
			_ghost_t -= dt
			if _ghost_t <= 0.0:
				_ghost_t = 0.05
				FX.ghost(_fx(), sprite, global_position, Color(0.1, 0.1, 0.14, 0.4), 0.22)
			if state_t >= _dodge_time:
				state = "idle"
				state_t = 0.0
				velocity.x *= 0.35
		"hurt":
			velocity.x = move_toward(velocity.x, 0.0, (1300.0 if grounded else 120.0) * dt)
			if grounded:
				_stun -= dt
				if _stun <= 0.0:
					state = "idle"
					state_t = 0.0
		"broken":
			velocity.x = move_toward(velocity.x, 0.0, 1500.0 * dt)
			if not _exec_lock:
				_broken_t -= dt
				if _broken_t <= 0.0:
					posture = 0.0
					posture_broken = false
					state = "idle"
					state_t = 0.0
		"down":
			velocity.x = move_toward(velocity.x, 0.0, 1200.0 * dt)
			if dead and not is_player and _death_t >= 0.0:
				_death_t += dt
				_dissolve = clampf((_death_t - 0.45) / 1.0, 0.0, 1.0)
				if _death_t >= 1.7:
					queue_free()
			elif _down_recover > 0.0:
				_down_recover -= dt
				if _down_recover <= 0.0:
					hp = maxf(hp, max_hp * 0.5)
					_force_idle()
		"yield":
			velocity.x = move_toward(velocity.x, 0.0, 1500.0 * dt)
		"execute":
			_tick_execute()
		"ult":
			_tick_ult()


func _move_body(dt: float) -> void:
	if state == "ult" or state == "execute":
		velocity = Vector2.ZERO
		position.y = ground_y
		grounded = true
		return
	if grounded:
		position.y = ground_y
		if velocity.y < 0.0:
			grounded = false
	if not grounded:
		velocity.y += GRAVITY * dt
		if state == "attack" and move_name == "plunge" and phase == 1:
			velocity.y = maxf(velocity.y, 1050.0)
	position += velocity * dt
	if not grounded and position.y >= ground_y and velocity.y >= 0.0:
		position.y = ground_y
		velocity.y = 0.0
		grounded = true
		_land()
	if not _walking:
		var lim := limits()
		if position.x < lim.x or position.x > lim.y:
			position.x = clampf(position.x, lim.x, lim.y)
			if state == "attack" and bool(move.get("stop_at_wall", false)) and phase == 1:
				phase = 2
				phase_t = 0.0
				velocity.x = 0.0


func _separate(dt: float) -> void:
	if kind == "dummy" or dead or not grounded or _walking or not (controllable or ai_enabled):
		return
	if state == "dodge" or state == "ult" or state == "execute":
		return
	if state == "attack" and (bool(move.get("pierce", false)) or float(move.get("lunge", 0.0)) > 500.0):
		return
	for o in get_tree().get_nodes_in_group("fighters"):
		if o == self or o.dead or not o.grounded or o.state == "dodge" or o.state == "down":
			continue
		var dx: float = global_position.x - o.global_position.x
		var min_d: float = 30.0 * (extra_scale + o.extra_scale) * 0.5
		if absf(dx) >= min_d:
			continue
		var dirv := signf(dx)
		if dirv == 0.0:
			dirv = 1.0 if get_instance_id() > o.get_instance_id() else -1.0
		var share: float = o.weight / (weight + o.weight)
		position.x += dirv * minf(min_d - absf(dx), 260.0 * dt) * share
	var lim := limits()
	position.x = clampf(position.x, lim.x, lim.y)


func _land() -> void:
	_air_attacked = false
	FX.spawn(_fx(), "dust", global_position, {"dir": float(facing)})
	if state == "attack" and bool(move.get("air", false)):
		if move_name == "plunge":
			start_move("plunge_land")
			return
		_finish_move()
	if state == "hurt":
		_sfx("body_fall", -6.0)
		_stun = maxf(_stun, 0.22)
	else:
		_sfx("land", -8.0)


func _footstep() -> void:
	var m := "dirt"
	if stage != null and is_instance_valid(stage):
		var sm = stage.get("step_material")
		if sm is String and (sm == "stone" or sm == "wood" or sm == "dirt"):
			m = sm
	_sfx("footstep_" + m, -13.0 if not is_player else -9.0, 1.0, 0.12)


# ------------------------------------------------------------------ moves

func start_move(n: String) -> bool:
	if dead or sprite == null and kind != "dummy":
		return false
	if not Moves.MOVES.has(n):
		push_warning("Fighter: unknown move '%s'" % n)
		return false
	_clear_cine()
	move = Moves.MOVES[n]
	move_name = n
	state = "attack"
	state_t = 0.0
	phase = 0
	phase_t = 0.0
	charging = false
	_hit_ids.clear()
	_move_hit = false
	var a := _anim(str(move.get("anim", "light")))
	var c := _count(str(move.get("anim", "light")))
	var first := 0
	var last := c - 1
	var contact := _contact(a.trim_suffix("_" + weapon) if weapon != "" else a, c)
	if move.has("frames"):
		var fr: Array = move["frames"]
		first = clampi(int(fr[0]), 0, c - 1)
		contact = clampi(int(fr[1]), 0, c - 1)
		last = clampi(int(fr[2]), 0, c - 1)
	_mf = [first, clampi(contact, first, maxi(first, last)), maxi(first, last)]
	if float(move.get("windup", 0.0)) <= 0.0:
		_enter_active()
	return true


func can_cancel() -> bool:
	if state != "attack" or phase != 2:
		return false
	return phase_t >= float(move.get("recovery", 0.2)) * (0.2 if _move_hit else 0.45)


func _enter_active() -> void:
	phase = 1
	phase_t = 0.0
	_sfx(str(move.get("swing", "")), -4.0)
	_spawn_swing_fx()
	if move_name == "skill1_cast":
		CombatState.hit_stop(self, 7)
		Game.flash(Color(0.96, 0.99, 1.0, 0.94), 0.14, Color(0.16, 0.53, 0.93, 0.48))
	if move.has("projectile"):
		_spawn_projectile(str(move["projectile"]))
	if bool(move.get("ground_crack", false)):
		FX.spawn(_fx(), "crack", Vector2(global_position.x + float(facing) * 90.0 * extra_scale, ground_y),
			{"size": extra_scale * 1.2, "z": -2})
		FX.spawn(_fx(), "dust", Vector2(global_position.x + float(facing) * 90.0 * extra_scale, ground_y), {"dir": float(-facing)})
	if move_name == "plunge_land":
		FX.spawn(_fx(), "crack", Vector2(global_position.x, ground_y), {"size": 1.1, "z": -2})
		FX.spawn(_fx(), "ring", Vector2(global_position.x, ground_y - 8.0), {"r": 120.0})
		_sfx("land", 0.0, 0.8)
		Game.shake(0.3)
	if move_name == "skill2_wind":
		FX.spawn(_fx(), "wind", chest() + Vector2(0.0, 20.0), {"dir": float(facing), "r": 235.0})
		Game.shake(0.3)


func _spawn_swing_fx() -> void:
	var fx := str(move.get("fx", "none"))
	var s := extra_scale
	var red := bool(move.get("unblockable", false))
	var col := Color(0.45, 0.04, 0.03) if red else Color(0.07, 0.06, 0.06)
	var d := float(facing)
	var qk := kind == "qin_king"
	# v1.7: 土匪头子的招式原来几乎没特效，给他补一点朴素的（扬尘 / 剑路灰尘），不抢戏。
	if kind == "bandit_chief":
		_bandit_extra_fx(d, s)
	if fx != "none":
		var art := str(FX.MOVE_ART.get(move_name, ""))
		# v1.7: 秦王的剑气（金色弧光）放大 2 倍，另叠三层弧（墨 / 金 / 亮金芯）+ 剑尖火花。
		var sheet_size := Vector2(155.0, 90.0) * s * (2.0 if qk else 1.0)
		if not art.is_empty() and FX.spawn_sheet(_fx(), art, chest() + Vector2(36.0 * d * s, 4.0 * s),
				d, sheet_size, 0.30 if qk else 0.26) != null:
			if qk:
				var base_pos := chest() + Vector2(0.0, 8.0)
				FX.spawn(_fx(), "slash", base_pos,
					{"dir": d, "a0": -128.0, "a1": 48.0, "r": 300.0 * s, "w": 0.34,
					"col": col, "edge": Color(0.92, 0.80, 0.55), "dur": 0.30})
				FX.spawn(_fx(), "slash", base_pos,
					{"dir": d, "a0": -116.0, "a1": 40.0, "r": 248.0 * s, "w": 0.26,
					"col": Color(0.95, 0.68, 0.28), "edge": Color(1.0, 0.95, 0.78), "dur": 0.28})
				FX.spawn(_fx(), "slash", base_pos,
					{"dir": d, "a0": -104.0, "a1": 32.0, "r": 200.0 * s, "w": 0.15,
					"col": Color(1.0, 0.94, 0.72), "edge": Color(1, 1, 0.96), "dur": 0.24})
				FX.spawn(_fx(), "spark", base_pos + Vector2(70.0 * d * s, -12.0 * s),
					{"dir": d, "heavy": true, "col": Color(1.0, 0.9, 0.6)})
			return
	match fx:
		"thrust":
			var reach := float(move.get("reach", 130.0)) * s
			FX.spawn(_fx(), "thrust", chest() + Vector2(d * 30.0 * s, 4.0 * s), {"dir": d, "len": maxf(reach - 20.0 * s, 40.0), "col": col})
		"slash", "overhead", "sweep", "spin":
			var arc: Array = move.get("arc", [-110.0, 30.0, 120.0])
			var squash := 1.0
			if fx == "sweep":
				squash = 0.5
			elif fx == "spin":
				squash = 0.34
			var rmul := 1.3 if qk else 1.0
			var wmul := 0.34 if kind == "bandit_chief" else 0.3
			var edge_col := Color(0.82, 0.70, 0.50) if kind == "bandit_chief" else Color(1, 1, 1)
			FX.spawn(_fx(), "slash", chest() + Vector2(0.0, 10.0 * s if fx != "overhead" else 0.0),
				{"dir": d, "a0": float(arc[0]), "a1": float(arc[1]), "r": float(arc[2]) * s * rmul,
				"squash": squash, "col": col, "w": wmul, "edge": edge_col, "dur": 0.24 if fx == "spin" else 0.2})
		_:
			pass


## v1.7: 匪首的朴素攻击特效：突进扬尘、横扫剑路补灰、砸地/跃斩起尘。
func _bandit_extra_fx(d: float, s: float) -> void:
	var feet := global_position + Vector2(0.0, -6.0 * s)
	var chest_pos := chest()
	match move_name:
		"bc_charge":
			FX.spawn_sheet(_fx(), "bandit_dust", feet - Vector2(d * 40.0 * s, 0.0), d,
				Vector2(170.0, 90.0) * s, 0.32)
			for i in 3:
				FX.spawn(_fx(), "dust", feet - Vector2(d * (36.0 + 40.0 * float(i)) * s, 0.0),
					{"dir": -d})
		"bc_quake", "bc_overhead":
			FX.spawn_sheet(_fx(), "bandit_dust", feet + Vector2(0.0, -4.0 * s), d,
				Vector2(150.0, 80.0) * s, 0.34)
			FX.spawn(_fx(), "dust", feet, {"dir": d})
		_:
			# 横扫 / 旋身：只在剑路上补一点土
			FX.spawn(_fx(), "dust", chest_pos + Vector2(28.0 * d * s, 10.0 * s), {"dir": -d})


func _spawn_projectile(pname: String) -> void:
	var pd := Moves.projectile(pname)
	var dirs: Array = [float(facing)]
	if bool(pd.get("both", false)):
		dirs = [1.0, -1.0]
	var parent := get_parent()
	if parent == null:
		return
	for d in dirs:
		var pr: Node2D = ProjectileScript.new()
		pr.call("setup", pname, self, float(d), ground_y, _fx())
		var s := extra_scale if bool(pd.get("ground", false)) else 1.0
		pr.set("scale_k", s)
		parent.add_child(pr)
		var base_y := ground_y if bool(pd.get("ground", false)) else global_position.y
		pr.global_position = Vector2(global_position.x + float(d) * 44.0 * extra_scale, base_y + float(pd.get("y", -70.0)) * s)
	match pname:
		"arrow":
			FX.spawn_sheet(_fx(), "crossbow_flash", chest() + Vector2(46.0 * facing, 0.0),
				float(facing), Vector2(105.0, 42.0) * extra_scale, 0.24)
			_sfx("arrow_shot", -2.0)
		"wave":
			_sfx("skill_wind", -4.0, 0.8)
		"shock2":
			_sfx("pillar_hit", -4.0)
			Game.shake(0.45)


func _tick_attack(dt: float) -> void:
	phase_t += dt
	var s := extra_scale
	if phase == 0:
		var lw := float(move.get("lunge_windup", 0.0))
		if lw > 0.0 and grounded:
			var k := clampf(phase_t / maxf(float(move.get("windup", 0.1)), 0.001), 0.0, 1.0)
			velocity.x = float(facing) * lw * (1.0 - k) * (0.0 if _enemy_ahead(64.0 * s) else 1.0)
		elif grounded:
			velocity.x = move_toward(velocity.x, 0.0, 2400.0 * dt)
		if phase_t >= float(move.get("windup", 0.0)):
			_enter_active()
	elif phase == 1:
		var lunge := float(move.get("lunge", 0.0))
		if bool(move.get("air", false)):
			if move_name == "plunge":
				velocity.x = move_toward(velocity.x, 0.0, 2000.0 * dt)
		elif lunge > 0.0:
			var through := bool(move.get("pierce", false)) or bool(move.get("body_hit", false)) or lunge > 500.0
			velocity.x = float(facing) * lunge * (0.0 if (not through and _enemy_ahead(60.0 * s)) else 1.0)
			if lunge > 500.0:
				_ghost_t -= dt
				if _ghost_t <= 0.0:
					_ghost_t = 0.05
					FX.ghost(_fx(), sprite, global_position, Color(0.1, 0.1, 0.14, 0.35), 0.2)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 2400.0 * dt)
		if bool(move.get("deflect", false)):
			for pr in get_tree().get_nodes_in_group("projectiles"):
				if int(pr.get("team")) != team and absf(pr.global_position.x - global_position.x) < 250.0 * s:
					pr.call("deflect", self)
		_hit_scan()
		if state != "attack":
			return
		if phase_t >= float(move.get("active", 0.05)) and not (move_name == "plunge" and not grounded):
			phase = 2
			phase_t = 0.0
	else:
		if grounded:
			velocity.x = move_toward(velocity.x, 0.0, 2600.0 * dt)
		if phase_t >= float(move.get("recovery", 0.0)):
			_finish_move()


func _enemy_ahead(dist: float) -> bool:
	for o in get_tree().get_nodes_in_group("fighters"):
		if o == self or o.team == team or o.dead:
			continue
		var dx: float = (o.global_position.x - global_position.x) * float(facing)
		if dx > -4.0 and dx < dist and absf(o.global_position.y - global_position.y) < 80.0:
			return true
	return false


func _finish_move() -> void:
	var n := move_name
	var was_hit := _move_hit
	state = "idle"
	state_t = 0.0
	if ai != null and not is_player:
		ai.call("on_move_end", n, was_hit)


func _hit_scan() -> void:
	var s := extra_scale
	var reach := float(move.get("reach", 0.0)) * s
	var back := float(move.get("back", 0.0)) * s
	if reach <= 0.0 and back <= 0.0:
		return
	var top := float(move.get("top", -140.0)) * s
	var bottom := float(move.get("bottom", 14.0))
	var gx := global_position.x
	var gy := global_position.y
	var x0 := gx - back if facing > 0 else gx - reach
	var x1 := gx + reach if facing > 0 else gx + back
	for v in get_tree().get_nodes_in_group("fighters"):
		if v == self or v.team == team or v.dead or _hit_ids.has(v.get_instance_id()):
			continue
		var box: Rect2 = v.hurt_rect()
		if box.end.x < x0 or box.position.x > x1 or box.end.y < gy + top or box.position.y > gy + bottom:
			continue
		var dir := signf(v.global_position.x - gx)
		if dir == 0.0:
			dir = float(facing)
		var res: String = v.receive_hit(self, move, move_name, dir, null)
		if res == "miss":
			continue
		_hit_ids[v.get_instance_id()] = true
		if state != "attack":
			return  # parried: the move was interrupted
		match res:
			"hit":
				_move_hit = true
				var hs := float(move.get("hitstop", 0.04))
				add_freeze(hs)
				if is_instance_valid(v):
					v.add_freeze(hs)
				Game.shake(float(move.get("shake", 0.1)), float(facing))
				if float(move.get("punch", 0.0)) > 0.0:
					camera_punch.emit(float(move["punch"]))
				hit_landed.emit(self, v, move_name)
				_on_landed(move_name)
			"block":
				add_freeze(0.04)
				_move_hit = true


func _on_landed(n: String) -> void:
	if not is_player:
		return
	match n:
		"light1", "light2":
			gain_qi(4.0)
			action.emit("light")
		"light3":
			gain_qi(6.0)
			action.emit("light")
			action.emit("combo")
		"heavy":
			gain_qi(8.0)
			action.emit("heavy")
		"charge":
			gain_qi(10.0)
		"counter":
			gain_qi(9.0)
		"skill2_wind":
			pass
		_:
			gain_qi(5.0)


func on_projectile_hit(v, mv: Dictionary, _pname: String) -> void:
	Game.shake(float(mv.get("shake", 0.1)))
	hit_landed.emit(self, v, str(mv.get("name", "projectile")))
	gain_qi(3.0)


# ------------------------------------------------------------------ player actions (also usable by scripts)

func do_jump() -> void:
	if state != "idle":
		state = "idle"
		state_t = 0.0
	velocity.y = JUMP_V
	grounded = false
	_sfx("jump", -6.0)
	FX.spawn(_fx(), "dust", global_position, {"dir": float(facing)})
	if is_player:
		action.emit("jump")


func enter_guard() -> void:
	if dead:
		return
	_clear_cine()
	state = "guard"
	state_t = 0.0
	move_dir = 0.0
	charging = false
	_guard_hold = 0.0


func exit_guard() -> void:
	if state == "guard":
		state = "idle"
		state_t = 0.0


func start_dodge(dir: float, time: float = DODGE_TIME, speed: float = DODGE_SPEED, iframes: float = DODGE_IFRAMES) -> void:
	if dead:
		return
	_clear_cine()
	state = "dodge"
	state_t = 0.0
	charging = false
	_dodge_dir = 1.0 if dir >= 0.0 else -1.0
	_dodge_time = time
	_dodge_speed = speed
	_iframes = iframes
	_pd_done = false
	_ghost_t = 0.0
	_sfx("dodge", -5.0)
	FX.spawn(_fx(), "dust", global_position, {"dir": _dodge_dir})
	if is_player:
		action.emit("dodge")
		# generous timing: slipping away just before a blow lands already counts
		var threat = _incoming_threat()
		if threat != null:
			_perfect_dodge(threat)


func _incoming_threat():
	for o in get_tree().get_nodes_in_group("fighters"):
		if o == self or o.team == team or o.dead or o.state != "attack":
			continue
		var mv: Dictionary = o.move
		var reach: float = (float(mv.get("reach", 0.0)) + float(mv.get("lunge", 0.0)) * 0.22 + 70.0) * o.extra_scale
		if float(mv.get("reach", 0.0)) <= 0.0 or absf(o.global_position.x - global_position.x) > reach:
			continue
		if signf(global_position.x - o.global_position.x) * float(o.facing) < 0.0:
			continue
		if o.phase == 1 or (o.phase == 0 and float(mv.get("windup", 0.0)) - o.phase_t <= 0.2):
			return o
	return null


func _cue(text: String, col: Color) -> void:
	_cue_text = text
	_cue_col = col
	_cue_t = 0.8


func _perfect_dodge(_attacker) -> void:
	_pd_done = true
	_iframes = maxf(_iframes, _dodge_time - state_t + 0.12)
	Game.slowmo(0.3, 0.6)
	Game.flash(Color(0.8, 0.92, 1.0, 0.28), 0.1)
	_cue("见切", Color(0.78, 0.92, 1.0))
	camera_punch.emit(0.05)
	_sfx("perfect_dodge", 0.0)
	FX.ghost(_fx(), sprite, global_position, Color(0.75, 0.9, 1.0, 0.8), 0.55)
	FX.spawn(_fx(), "ring", chest(), {"r": 90.0, "col": Color(0.8, 0.93, 1.0)})
	gain_qi(15.0)
	counter_t = 0.0
	action.emit("perfect_dodge")


func try_skill(n: int) -> bool:
	if dead or not grounded:
		return false
	match n:
		1:
			if not Game.has_skill("yishui_han") or qi < QI_COST:
				return false
			qi -= QI_COST
			_sfx("skill_frost", 0.0)
			start_move("skill1_cast")
			var gather_at := chest() + Vector2(float(facing) * 36.0 * extra_scale, 0)
			FX.spawn(_fx(), "frost_gather", gather_at, {"dur": float(move["windup"])})
			action.emit("skill_1")
			return true
		2:
			if not Game.has_skill("feng_xiaoxiao") or qi < QI_COST:
				return false
			qi -= QI_COST
			_sfx("skill_wind", 0.0)
			start_move("skill2_wind")
			action.emit("skill_2")
			return true
		3:
			if not Game.has_skill("tuqiong") or qi < max_qi:
				return false
			start_ult()
			return true
	return false


func try_execute() -> bool:
	if not controllable and not _cinema_combat and is_player:
		return false  # v1.6: 过场、对话里不能斩
	var best = null
	var best_d := 190.0
	for v in get_tree().get_nodes_in_group("fighters"):
		if v == self or v.team == team or v.dead or not v.posture_broken:
			continue
		var d: float = absf(v.global_position.x - global_position.x)
		if d < best_d:
			best_d = d
			best = v
	if best == null:
		return false
	return start_execute(best)


func start_execute(target) -> bool:
	if target == null or not is_instance_valid(target) or target.dead or not target.posture_broken:
		return false
	_interrupt()
	state = "execute"
	state_t = 0.0
	_exec_target = target
	_exec_done = false
	target._exec_lock = true
	var side := signf(global_position.x - target.global_position.x)
	if side == 0.0:
		side = -float(facing)
	FX.ghost(_fx(), sprite, global_position, Color(0.1, 0.1, 0.14, 0.5), 0.3)
	var lim := limits()
	global_position.x = clampf(target.global_position.x + side * 96.0 * maxf(target.extra_scale, 1.0), lim.x, lim.y)
	position.y = ground_y
	grounded = true
	facing = -1 if target.global_position.x < global_position.x else 1
	velocity = Vector2.ZERO
	_sfx("swing_whoosh", -2.0, 0.8)
	camera_punch.emit(0.1)
	return true


func _tick_execute() -> void:
	if not _exec_done and state_t >= 0.3:
		_exec_done = true
		_sfx("execution", 0.0)
		Game.shake(0.8, float(facing))
		Game.flash(Color(1, 1, 1, 0.4), 0.1)
		camera_punch.emit(0.14)
		add_freeze(0.16)
		var d := float(facing)
		FX.spawn(_fx(), "slash", chest(), {"dir": d, "a0": -150.0, "a1": 45.0, "r": 175.0, "dur": 0.3, "w": 0.36})
		FX.spawn(_fx(), "inkline", chest() + Vector2(-d * 60.0, -50.0), {"to": Vector2(d * 300.0, 110.0), "w": 12.0})
		var t = _exec_target
		if t != null and is_instance_valid(t) and not t.dead:
			t.receive_execution(self)
			hit_landed.emit(self, t, "execute")
		gain_qi(15.0)
		action.emit("execute")
	if state_t >= 0.78:
		if _exec_target != null and is_instance_valid(_exec_target):
			_exec_target._exec_lock = false
		_exec_target = null
		state = "idle"
		state_t = 0.0


func receive_execution(att) -> void:
	_exec_lock = false
	_flash = 1.0
	var dir := signf(global_position.x - att.global_position.x)
	if dir == 0.0:
		dir = 1.0
	_last_dir = dir
	FX.spawn(_fx(), "spark", chest(), {"dir": dir, "heavy": true})
	add_freeze(0.16)
	posture = 0.0
	posture_broken = false
	if kind == "qinwuyang_spar":
		state = "idle"
		state_t = 0.0
		damaged.emit(self, 0.0, att)
		if not has_yielded:
			_yield()
		return
	if is_boss or min_hp > 0.0:
		state = "hurt"
		state_t = 0.0
		_stun = 0.9
		velocity.x = dir * 320.0 / weight
		_apply_damage(maxf(max_hp * 0.22, 110.0) * att.damage_out(), att)
	else:
		_apply_damage(hp + 1.0, att)


func start_ult() -> void:
	_interrupt()
	state = "ult"
	state_t = 0.0
	qi = 0.0
	_ult_i = 0
	_ult_next = 0.34
	Game.slowmo(0.2, 0.42)
	velocity = Vector2.ZERO
	position.y = ground_y
	grounded = true
	CombatState.set_time_stop(self)
	Game.flash(Color(1, 1, 1, 1.0), 0.38)
	_cue("图穷匕见", Color(1.0, 0.86, 0.5))
	_sfx("skill_ultimate", 0.0)
	camera_punch.emit(0.12)
	action.emit("skill_3")
	var lo := global_position.x - 720.0
	var hi := global_position.x + 720.0
	if stage != null and is_instance_valid(stage) and stage.get("camera") != null:
		var vr: Rect2 = stage.camera.view_rect()
		lo = vr.position.x - 40.0
		hi = vr.end.x + 40.0
	_ult_targets.clear()
	for v in get_tree().get_nodes_in_group("fighters"):
		if v == self or v.team == team or v.dead or v.state == "yield":
			continue
		if v.global_position.x >= lo and v.global_position.x <= hi:
			_ult_targets.append(v)
	var gx := global_position.x
	_ult_targets.sort_custom(func(a, b): return absf(a.global_position.x - gx) < absf(b.global_position.x - gx))
	_ult_n = clampi(_ult_targets.size(), 3, 8)
	_ult_gap = minf(0.26, 1.6 / float(_ult_n))
	# Every target receives the same total; the last pass on it carries the rest.
	_ult_dmg = 110.0 * damage_out()
	_ult_hits.clear()
	for i in _ult_n:
		if not _ult_targets.is_empty():
			var id: int = _ult_targets[i % _ult_targets.size()].get_instance_id()
			_ult_hits[id] = int(_ult_hits.get(id, 0)) + 1


func _tick_ult() -> void:
	if _ult_i < _ult_n:
		if state_t >= _ult_next:
			_ult_slash()
			_ult_i += 1
			if _ult_i < _ult_n:
				_ult_next += _ult_gap
	elif state_t >= _ult_next + 0.36:
		_end_ult()


func _ult_slash() -> void:
	var from := global_position
	var tgt = null
	var live: Array = []
	for v in _ult_targets:
		if is_instance_valid(v) and not v.dead:
			live.append(v)
	var tx := from.x + float(facing) * 240.0
	if not live.is_empty():
		tgt = _ult_targets[_ult_i % _ult_targets.size()]
		if not is_instance_valid(tgt) or tgt.dead:
			tgt = live[_ult_i % live.size()]
		var side := 1.0 if from.x <= tgt.global_position.x else -1.0
		tx = tgt.global_position.x + side * 125.0
	var lim := limits()
	tx = clampf(tx, lim.x, lim.y)
	if absf(tx - from.x) > 1.0:
		facing = 1 if tx > from.x else -1
	for i in 3:
		FX.ghost(_fx(), sprite, Vector2(lerpf(from.x, tx, float(i) / 3.0), from.y), Color(0.05, 0.05, 0.08, 0.55), 0.4)
	global_position.x = tx
	var cy := -72.0 * extra_scale
	FX.spawn(_fx(), "inkline", from + Vector2(0.0, cy + randf_range(-26.0, 26.0)),
		{"to": Vector2(tx - from.x, randf_range(-30.0, 30.0)), "w": 11.0, "dur": 0.6})
	FX.spawn_sheet(_fx(), "dagger_ult", from.lerp(Vector2(tx, from.y), 0.5) + Vector2(0, cy), float(facing), Vector2(220, 90) * extra_scale, 0.3)
	_sfx("ultimate_slash", -2.0, 1.0 + 0.05 * float(_ult_i))
	Game.shake(0.35, float(facing))
	camera_punch.emit(0.04)
	if tgt != null:
		tgt.take_ult_hit(self, _ult_dmg / float(maxi(int(_ult_hits.get(tgt.get_instance_id(), 1)), 1)), float(facing))


func take_ult_hit(att, dmg: float, dir: float) -> void:
	_flash = 1.0
	_last_dir = dir
	FX.spawn(_fx(), "spark", chest(), {"dir": dir, "heavy": true})
	att.hit_landed.emit(att, self, "skill_3")
	if invincible or _cinema_combat:
		return
	_apply_damage(dmg, att)


func _end_ult() -> void:
	CombatState.clear_time_stop(self)
	Game.shake(0.9)
	Game.flash(Color(1, 1, 1, 0.5), 0.12)
	camera_punch.emit(0.1)
	_sfx("shatter", -2.0)
	for v in _ult_targets:
		if is_instance_valid(v) and not v.dead and v.state != "yield" and v.kind != "dummy":
			var d := signf(v.global_position.x - global_position.x)
			v._stagger({"hitstun": 0.7, "knockback": 380.0, "launch": -360.0}, d if d != 0.0 else 1.0)
	_ult_targets.clear()
	state = "idle"
	state_t = 0.0


# ------------------------------------------------------------------ taking hits

## Called by attackers / projectiles. Returns "hit" | "block" | "parry" |
## "dodge" | "miss". `attacker` may be null (orphaned projectile).
func receive_hit(attacker, mv: Dictionary, mv_name: String, dir: float, proj = null) -> String:
	if dead or _untouchable():
		return "miss"
	if _iframes > 0.0:
		if is_player and state == "dodge" and not _pd_done:
			_perfect_dodge(attacker)
		return "dodge"
	var unblock := bool(mv.get("unblockable", false))
	var gbreak := bool(mv.get("guard_break", false))
	var guarding := state == "guard"
	if not guarding and not unblock and ai_enabled and ai != null and state == "idle" and grounded \
			and bool(ai.call("wants_block", attacker, mv)):
		enter_guard()
		_guard_hold = 0.5
		guarding = true
	if guarding and not unblock:
		if dir != 0.0:
			facing = -1 if dir > 0.0 else 1
		if not gbreak and is_player and bool(mv.get("parryable", true)) and guard_age <= PARRY_WINDOW:
			_parry(attacker, mv, dir, proj)
			return "parry"
		if gbreak:
			_sfx("posture_break", -2.0)
			FX.spawn(_fx(), "ring", chest(), {"r": 80.0})
			state = "idle"
		else:
			_block(attacker, mv, dir)
			return "block"
	return _take_hit(attacker, mv, mv_name, dir)


func _att_mult(attacker) -> float:
	if attacker != null and is_instance_valid(attacker):
		return float(attacker.damage_out())
	return 1.0


func _parry(attacker, mv: Dictionary, dir: float, proj) -> void:
	_sfx("parry_perfect", 0.0)
	_cue("弹反", Color(1.0, 0.9, 0.55))
	Game.flash(Color(1.0, 0.96, 0.82, 0.32), 0.09)
	Game.slowmo(0.35, 0.16)
	FX.spawn(_fx(), "ring", chest() + Vector2(-dir * 34.0, -4.0), {"r": 70.0})
	FX.spawn(_fx(), "ring", chest() + Vector2(-dir * 34.0, -4.0), {"r": 120.0, "col": Color(1.0, 0.9, 0.55)})
	FX.spawn(_fx(), "spark", chest() + Vector2(-dir * 34.0, -4.0), {"dir": dir, "heavy": true, "col": Color(1.0, 0.95, 0.75)})
	Game.shake(0.3, -dir)
	camera_punch.emit(0.05)
	add_freeze(0.1)
	_guard_jolt = 0.1
	guard_age = 99.0
	posture = maxf(0.0, posture - 12.0)
	gain_qi(12.0)
	counter_t = 1.1
	action.emit("parry")
	if proj == null and attacker != null and is_instance_valid(attacker):
		attacker.on_parried(self, mv)


func on_parried(by, mv: Dictionary) -> void:
	add_freeze(0.1)
	_flash = 0.6
	var d := signf(global_position.x - by.global_position.x)
	if d == 0.0:
		d = -float(facing)
	add_posture(26.0 + float(mv.get("posture", 10.0)) * 0.8)
	if posture_broken or dead:
		return
	_stagger({"hitstun": 0.42 if armor >= 2 else 0.6, "knockback": 150.0}, d)


func _block(attacker, mv: Dictionary, dir: float) -> void:
	var chip := float(mv.get("damage", 0.0)) * 0.15 * _att_mult(attacker)
	if team == 0:
		chip *= Game.damage_taken_mult()
	_sfx("block", -3.0)
	FX.spawn(_fx(), "spark", chest() + Vector2(-dir * 30.0, 0.0), {"dir": dir, "col": Color(1.0, 0.92, 0.7)})
	velocity.x = dir * float(mv.get("knockback", 150.0)) * 0.4 / weight
	_guard_jolt = 0.12
	add_freeze(0.05)
	if is_player:
		action.emit("guard")
	if invincible or _cinema_combat:
		return
	if chip > 0.0 and hp - chip > maxf(1.0, min_hp):
		_apply_damage(chip, attacker)
	add_posture(float(mv.get("posture", 5.0)) * (0.85 if is_player else 1.0))


func _take_hit(attacker, mv: Dictionary, _mv_name: String, dir: float) -> String:
	var dmg := float(mv.get("damage", 0.0)) * _att_mult(attacker)
	if posture_broken:
		dmg *= 1.5
	if team == 0:
		dmg *= Game.damage_taken_mult()
	var heavy := float(mv.get("damage", 0.0)) >= 16.0
	_flash = 1.0
	_last_dir = dir
	var hp_pos := chest() + Vector2(-dir * 12.0, randf_range(-14.0, 10.0))
	if kind == "dummy":
		_sfx("hit_wood", -2.0 if heavy else -5.0)
		FX.spawn(_fx(), "chips", hp_pos, {"dir": dir})
		FX.spawn(_fx(), "spark", hp_pos, {"dir": dir, "heavy": heavy})
		_wob_v += dir * (5.5 if heavy else 3.0)
		damaged.emit(self, dmg, attacker)
		return "hit"
	FX.spawn(_fx(), "spark", hp_pos, {"dir": dir, "heavy": heavy})
	_sfx("hit_flesh_heavy" if heavy else "hit_flesh_light", -2.0)
	if is_player:
		_sfx("player_hurt", -5.0)
	if invincible or _cinema_combat:
		return "hit"
	_apply_damage(dmg, attacker)
	if dead or state == "yield" or state == "down":
		return "hit"
	if not posture_broken and not (kind == "qin_king" and king_phase <= 1):
		add_posture(float(mv.get("posture", 0.0)))
	if posture_broken:
		return "hit"
	if _staggers(mv):
		_stagger(mv, dir)
	return "hit"


func _staggers(mv: Dictionary) -> bool:
	if state == "execute" or state == "ult":
		return false
	var pw := float(mv.get("posture", 0.0))
	var force := bool(mv.get("force_stagger", false)) or bool(mv.get("guard_break", false))
	match armor:
		0:
			return true
		1:
			return pw >= 20.0 or force
		2:
			return pw >= 30.0 or force
	return false


func _stagger(mv: Dictionary, dir: float) -> void:
	_interrupt()
	state = "hurt"
	state_t = 0.0
	_stun = float(mv.get("hitstun", 0.3))
	velocity.x = dir * float(mv.get("knockback", 150.0)) / weight
	var launch := float(mv.get("launch", 0.0))
	if launch < 0.0 and weight < 1.5:
		velocity.y = launch / weight
		grounded = false
	if dir != 0.0:
		facing = -1 if dir > 0.0 else 1


func _interrupt() -> void:
	move_dir = 0.0
	charging = false
	_walk_token += 1
	_walking = false
	_clear_cine()
	CombatState.release(self)
	if brain != null:
		brain.call("on_interrupted")
	if ai != null:
		ai.call("on_interrupted")
	if state == "ult":
		CombatState.clear_time_stop(self)


func add_posture(amount: float) -> void:
	if not posture_enabled or amount <= 0.0 or posture_broken or kind == "dummy" or dead:
		return
	posture = minf(max_posture, posture + amount)
	_posture_idle = 0.0
	if posture >= max_posture:
		_break_posture()


func _break_posture() -> void:
	_interrupt()
	_sfx("posture_break", 0.0)
	FX.spawn(_fx(), "ring", chest(), {"r": 96.0, "col": Color(1.0, 0.85, 0.45)})
	Game.shake(0.35)
	velocity.x = 0.0
	state_t = 0.0
	if is_player or team == 0:
		# v1.6: 己方（秦舞阳）破势只是踉跄，不进「可斩」状态，头上不出「斩 F」。
		posture = 0.0
		state = "hurt"
		_stun = 1.0
	else:
		posture_broken = true
		state = "broken"
		_broken_t = BROKEN_TIME
	posture_break.emit(self)


func _apply_damage(dmg: float, attacker) -> void:
	var floor_hp := maxf(min_hp, death_floor)
	if kind == "qinwuyang_spar" and training_mode != "spar":
		floor_hp = max_hp * 0.6
	hp = maxf(floor_hp, hp - dmg)
	damaged.emit(self, dmg, attacker)
	if min_hp > 0.0:
		if has_yielded:
			return
		if kind == "qinwuyang_spar":
			if training_mode == "spar" and hp < max_hp * 0.3:
				_yield()
		elif hp <= min_hp:
			_yield()
	elif hp <= 0.0:
		_die()


func _yield() -> void:
	has_yielded = true
	_interrupt()
	posture = 0.0
	posture_broken = false
	_exec_lock = false
	state_t = 0.0
	if kind == "qinwuyang_ally":
		state = "down"
		_down_recover = 4.0
		_sfx("body_fall", -4.0)
	else:
		state = "yield"
	yielded.emit(self)


func _die() -> void:
	if dead:
		return
	dead = true
	hp = 0.0
	_interrupt()
	posture_broken = false
	_exec_lock = false
	state = "down"
	state_t = 0.0
	_death_t = 0.0
	_down_recover = -1.0
	velocity.x = _last_dir * 260.0 / weight
	if grounded:
		velocity.y = -220.0 / weight
		grounded = false
	_sfx("player_hurt" if is_player else "enemy_death", 0.0)
	_sfx("body_fall", -6.0)
	died.emit(self)


# ------------------------------------------------------------------ cutscene API

func face_to(target) -> void:
	if target is int or target is float:
		facing = 1 if float(target) >= 0.0 else -1
	elif target is Node2D:
		facing = 1 if (target as Node2D).global_position.x >= global_position.x else -1
	if sprite != null:
		sprite.flip_h = facing < 0


func _clear_cine() -> void:
	_cine_lift = 0.0
	_cine_tilt = 0.0
	_cine_anim = ""
	_cine_hold = false
	_cine_freeze = -1


## v1.5: 定格在某个动作的某一帧（过场用），直到下一次 play_anim / 行动。
func hold_frame(anim_name: String, frame: int, lift: float = 0.0, tilt: float = 0.0) -> void:
	play_anim(anim_name, true)
	if _cine_anim != "":
		_cine_freeze = maxi(frame, 0)
		# v1.6: 定格时可以把人整体抬高 / 向上仰一点（抵喉那一下，匕首要够到咽喉）。
		_cine_lift = lift
		_cine_tilt = tilt


## v1.7: 锁血——剧情 BOSS 不能被打死，伤害最低只到 v 点（默认 1）。
func set_death_floor(v: float = 1.0) -> void:
	death_floor = maxf(v, 0.0)


## v1.6: 战斗收场——清掉破势和「斩」的标记，过场里不再能被处决。
func stand_down() -> void:
	posture = 0.0
	posture_broken = false
	_exec_lock = false
	if state == "broken":
		state = "idle"
		state_t = 0.0


func _force_idle() -> void:
	_interrupt()
	state = "idle"
	state_t = 0.0
	_down_recover = -1.0
	velocity = Vector2.ZERO
	if sprite != null:
		sprite.rotation = 0.0


func play_anim(anim_name: String, hold: bool = false) -> void:
	_walk_token += 1
	_walking = false
	if sprite == null:
		return
	if not dead and state != "idle" and state != "execute" and state != "ult":
		_force_idle()
	var n := anim_name
	if not sprite.sprite_frames.has_animation(n):
		n = str(CINE_ALIAS.get(n, n))
	if stance == "unarmed" and sprite.sprite_frames.has_animation(n + "_unarmed"):
		n = n + "_unarmed"
	if _anim(n) == "" or (not sprite.sprite_frames.has_animation(n) and not ANIM_FALLBACK.has(n)):
		n = "idle"
	if n == "idle" and not hold:
		_clear_cine()
		return
	_cine_anim = n
	_cine_hold = hold
	_cine_freeze = -1
	_cine_lift = 0.0
	_cine_tilt = 0.0
	_cine_t = 0.0
	velocity.x = 0.0


func walk_to(x: float, speed: float = 140.0) -> void:
	_walk_token += 1
	var token := _walk_token
	if dead:
		return
	if state != "idle":
		_force_idle()
		token = _walk_token
	_clear_cine()
	if wounded:
		speed = minf(speed, 70.0)
	if absf(x - position.x) < 1.0:
		_walking = false
		return
	_walk_x = x
	_walk_speed = maxf(speed, 1.0)
	_walking = true
	facing = 1 if x >= position.x else -1
	while _walking and token == _walk_token and is_inside_tree():
		await get_tree().process_frame


func run_to(x: float, speed: float = 320.0) -> void:
	await walk_to(x, speed)


func _walk_tick(dt: float) -> void:
	var dx := _walk_x - position.x
	var step := _walk_speed * dt
	if absf(dx) <= step:
		position.x = _walk_x
		velocity.x = 0.0
		_walking = false
	else:
		velocity.x = signf(dx) * _walk_speed
		_step_acc += step
		if _step_acc > 60.0:
			_step_acc = 0.0
			_footstep()


func stop_moving() -> void:
	_walk_token += 1
	_walking = false
	move_dir = 0.0
	velocity.x = 0.0


func teleport(x: float) -> void:
	stop_moving()
	position.x = x
	position.y = ground_y
	velocity = Vector2.ZERO
	grounded = true


func fade_to(alpha: float, time: float = 0.8) -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", alpha, maxf(time, 0.01))
	await tw.finished


func jump() -> void:
	if not grounded or dead:
		return
	if state != "idle":
		_force_idle()
	do_jump()
	while not grounded and is_inside_tree():
		await get_tree().process_frame


func head_height() -> float:
	if sprite_id == "":
		return 132.0 * extra_scale
	return SpriteLib.head_height(sprite_id, extra_scale) + 8.0


func set_controllable(on: bool) -> void:
	controllable = on
	if on:
		_clear_cine()
	else:
		move_dir = 0.0
		charging = false
		if brain != null:
			brain.call("on_interrupted")
		if state == "guard":
			exit_guard()


func set_ai(on: bool) -> void:
	ai_enabled = on and not _no_ai
	if ai_enabled:
		_clear_cine()
	else:
		move_dir = 0.0
		CombatState.release(self)
		if state == "guard":
			exit_guard()


func set_cinema_combat(on: bool) -> void:
	if not is_player or _cinema_combat == on:
		return
	_cinema_combat = on
	if on:
		if ai == null:
			ai = AIBrain.new()
			ai.call("setup", self)
		set_controllable(false)
		set_ai(true)
	else:
		set_ai(false)
		set_controllable(true)


func knock_down() -> void:
	_interrupt()
	state = "down"
	state_t = 0.0
	_death_t = -1.0
	_down_recover = -1.0
	velocity.x = 0.0
	_sfx("body_fall", -4.0)


func revive() -> void:
	dead = false
	hp = max_hp
	posture = 0.0
	posture_broken = false
	has_yielded = false
	_exec_lock = false
	_dissolve = 0.0
	_death_t = 0.0
	_chill_t = 0.0
	_iframes = 0.0
	if is_player:
		qi = maxf(qi, 40.0)
	modulate.a = 1.0
	_force_idle()
	position.y = ground_y
	grounded = true


func heal(amount = "full") -> void:
	if amount is String:
		hp = max_hp
	else:
		hp = minf(max_hp, hp + float(amount))
	if has_yielded and not dead and hp > max_hp * 0.3:
		has_yielded = false
		if state == "yield":
			state = "idle"
			state_t = 0.0


## Cutscene death: falls and fades, marks the fighter dead without emitting
## `died` (battle bookkeeping stays with the story runner).
func scripted_death() -> void:
	if state != "down":
		knock_down()
	dead = true
	await get_tree().create_timer(0.8).timeout
	await fade_to(0.35, 1.2)


func set_rage(on: bool) -> void:
	rage = on
	if on:
		_sfx("rage", -2.0)


func set_phase(p) -> void:
	king_phase = int(p)
	if ai != null:
		ai.call("on_phase", king_phase)


func set_training_mode(mode) -> void:
	training_mode = str(mode)
	if has_yielded and not dead:
		has_yielded = false
	if state == "guard" or state == "yield":
		state = "idle"
		state_t = 0.0
	if ai != null:
		ai.call("on_mode", training_mode)


func set_wounded(on: bool) -> void:
	wounded = on


func set_invincible(on: bool) -> void:
	invincible = on


# ------------------------------------------------------------------ drawing

func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	if rx < 1.0 or ry < 0.6:
		return
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * float(i) / 18.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)


func _draw() -> void:
	# Soft ink shadow on the ground line, shrinking with height.
	var air := maxf(0.0, ground_y - position.y)
	var k := clampf(1.0 - air / 190.0, 0.35, 1.0) * (1.0 - _dissolve)
	var w := 34.0 * extra_scale * k * (0.6 if kind == "dummy" else 1.0)
	for i in 3:
		var f := 1.0 - float(i) * 0.28
		_ellipse(self, Vector2(0.0, air + 1.0), w * f, w * 0.16 * f + 1.0, Color(0.05, 0.04, 0.04, 0.17 * k * (0.5 + 0.25 * float(i))))


func _draw_cues() -> void:
	if dead:
		return
	var head := -head_height()
	var font: Font = Game.font("brush")
	if _cue_t > 0.0 and _cue_text != "":
		var ck := 1.0 - _cue_t / 0.8
		var csize := int(30.0 + 10.0 * clampf(1.0 - ck * 5.0, 0.0, 1.0))
		var cw := float(csize) * float(_cue_text.length())
		var cpos := Vector2(-cw * 0.5, head - 34.0 - 26.0 * ck)
		var ca := clampf(_cue_t / 0.25, 0.0, 1.0)
		_cues.draw_string_outline(font, cpos, _cue_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, csize, 6, Color(0.05, 0.03, 0.03, 0.85 * ca))
		_cues.draw_string(font, cpos, _cue_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, csize, Color(_cue_col.r, _cue_col.g, _cue_col.b, ca))
	# Unblockable warning.
	if state == "attack" and phase == 0 and not is_player and bool(move.get("unblockable", false)):
		var pulse := 1.0 + 0.14 * sin(_clock * 22.0)
		var size := int(34.0 * pulse)
		var pos := Vector2(-float(size) * 0.5, head - 14.0)
		_cues.draw_circle(Vector2(0.0, head - 26.0), 23.0 * pulse, Color(0.05, 0.02, 0.02, 0.55))
		_cues.draw_arc(Vector2(0.0, head - 26.0), 23.0 * pulse, 0.0, TAU, 24, Color(0.95, 0.12, 0.08, 0.9), 2.0)
		_cues.draw_string(font, pos, "危", HORIZONTAL_ALIGNMENT_CENTER, float(size), size, Color(1.0, 0.16, 0.1))
	# Execution mark.
	if posture_broken and team != 0:
		var b := 0.5 + 0.5 * sin(_clock * 9.0)
		var c := Vector2(0.0, head - 22.0 - 3.0 * b)
		var r := 13.0 + 2.5 * b
		var col := Color(0.92, 0.1, 0.07, 0.95)
		_cues.draw_primitive(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]),
			PackedColorArray([col, col, col, col]), PackedVector2Array())
		_cues.draw_arc(c, r + 6.0 + 4.0 * b, 0.0, TAU, 24, Color(1.0, 0.88, 0.5, 0.75 * (1.0 - b * 0.5)), 1.6)
		_cues.draw_string(font, c + Vector2(-9.0, 6.0), "斩", HORIZONTAL_ALIGNMENT_CENTER, 18.0, 16, Color(1.0, 0.96, 0.88))
		if not is_player:
			# blinking key cap: press F now
			var on := fmod(_clock, 0.24) < 0.14
			var kc := c + Vector2(r + 22.0, 0.0)
			var kr := Rect2(kc - Vector2(15, 15), Vector2(30, 30))
			_cues.draw_rect(Rect2(kr.position + Vector2(0, 3), kr.size), Color(0.1, 0.07, 0.05, 0.85))
			_cues.draw_rect(kr, Color(1.0, 0.97, 0.86, 1.0) if on else Color(0.62, 0.56, 0.46, 0.9))
			_cues.draw_rect(kr, Color(0.1, 0.07, 0.05, 1.0), false, 2.0)
			# a block-letter F built from rectangles: stays sharp at any zoom
			var ink := Color(0.1, 0.04, 0.03, 1.0) if on else Color(0.1, 0.04, 0.03, 0.6)
			_cues.draw_rect(Rect2(kc + Vector2(-6, -9), Vector2(4, 18)), ink)
			_cues.draw_rect(Rect2(kc + Vector2(-6, -9), Vector2(13, 4)), ink)
			_cues.draw_rect(Rect2(kc + Vector2(-6, -2), Vector2(10, 4)), ink)
	elif not is_player and kind != "dummy" and posture > 0.5 and state != "yield":
		var c2 := Vector2(0.0, head + 12.0)
		var a0 := PI * 1.2
		var a1 := PI * 1.8
		var ratio := posture_ratio()
		_cues.draw_arc(c2, 26.0, a0, a1, 16, Color(0.05, 0.04, 0.04, 0.4), 3.4)
		var col2 := Color(1.0, 0.9, 0.6).lerp(Color(1.0, 0.25, 0.12), ratio)
		var mid := (a0 + a1) * 0.5
		var half := (a1 - a0) * 0.5 * ratio
		if half > 0.01:
			_cues.draw_arc(c2, 26.0, mid - half, mid + half, 16, col2, 2.2)


func _draw_dummy() -> void:
	var b := _body
	var wood := Color(0.47, 0.33, 0.2)
	var dark := Color(0.2, 0.13, 0.08)
	var straw := Color(0.74, 0.62, 0.38)
	b.draw_rect(Rect2(-22, -6, 44, 6), dark)
	b.draw_rect(Rect2(-9, -124, 18, 120), wood)
	b.draw_rect(Rect2(-9, -124, 5, 120), wood.darkened(0.25))
	b.draw_rect(Rect2(-13, -138, 26, 22), wood.lightened(0.08))
	b.draw_rect(Rect2(-13, -138, 26, 22), dark, false, 1.5)
	b.draw_rect(Rect2(9, -100, 34, 7), wood.darkened(0.1))
	b.draw_rect(Rect2(-40, -84, 31, 7), wood.darkened(0.1))
	b.draw_rect(Rect2(9, -58, 26, 7), wood.darkened(0.1))
	for y in [-112.0, -72.0, -40.0]:
		b.draw_rect(Rect2(-11, y, 22, 8), straw)
		b.draw_line(Vector2(-11, y + 4.0), Vector2(11, y + 4.0), straw.darkened(0.3), 1.0)
	b.draw_rect(Rect2(-9, -124, 18, 120), dark, false, 1.5)

extends Node2D
## Stage actor for NPCs, props and (as a fallback) combatants when the combat
## module is unavailable. Feet are at the node origin.
##
##   await actor.walk_to(x, 140)     await actor.run_to(x)
##   actor.face_to(-1) / face_to(other_node)
##   actor.play_anim("idle")         await actor.fade_to(0.0, 1.0)
##   actor.emote("!")                await actor.jump()

signal arrived

const BubbleScript = preload("res://game/stage/Bubble.gd")
const StageData = preload("res://game/stage/StageData.gd")

## Target heights (world px) for prop textures of unknown resolution.
const PROP_HEIGHT := {
	"zhu": 22.0, "map_box": 30.0, "head_box": 34.0, "map_scroll_rolled": 12.0, "map_scroll_open": 34.0,
	"map_scroll_open_nodagger": 34.0, "dagger": 18.0, "medicine_bag": 18.0, "crossbow": 18.0,
	"bronze_pillar": 620.0, "图匣脱落木盖": 15.0, "willow_branch": 46.0, "wine_jar": 34.0, "seal_red": 12.0,
}

var sprite_id := ""
var prop_id := ""
var is_prop := false
var sprite: AnimatedSprite2D = null
var prop_sprite: Sprite2D = null
var facing := 1
var velocity := Vector2.ZERO
var extra_scale := 1.0
var row := "front"
var controllable := false
var wounded := false
var hp := 100.0
var max_hp := 100.0
var ground_y := 580.0

var _fallback := false
var _target_x := 0.0
var _speed := 140.0
var _moving := false
var _move_token := 0
var _hold_anim := false
var _bob_t := 0.0
var _bob := false
var _shadow_w := 40.0
var _jump_y := 0.0
var _vy := 0.0
var _airborne := false
var _placeholder := false
var _fallen := false


func _ready() -> void:
	_bob_t = randf() * 10.0
	ground_y = position.y


## Build the sprite for a character id. opts: face, anim, scale, alpha, tint,
## row ("back" smaller / hazier), wounded.
func setup(id: String, opts: Dictionary = {}) -> void:
	sprite_id = id
	row = str(opts.get("row", "front"))
	extra_scale = float(opts.get("scale", 1.0)) * (0.85 if row == "back" else 1.0)
	wounded = bool(opts.get("wounded", false))
	var use_id := id
	var ok := false
	if SpriteLib.has(id):
		var sf: SpriteFrames = SpriteLib.frames(id)
		ok = sf.has_animation("idle") and sf.get_frame_count("idle") > 0
	if not ok:
		use_id = "jingke"
		_fallback = true
	sprite = SpriteLib.make_sprite(use_id, extra_scale)
	sprite.name = "Sprite"
	add_child(sprite)
	if _fallback:
		var tint: Color = StageData.fallback_tint(id)
		sprite.modulate = tint
		sprite_id = id
	if sprite.sprite_frames.has_animation("idle"):
		_bob = sprite.sprite_frames.get_frame_count("idle") <= 2
	_shadow_w = 34.0 * extra_scale * (SpriteLib.default_scale(use_id) / 1.55)
	if row == "back":
		position.y -= 16.0
		var m := sprite.modulate
		sprite.modulate = Color(lerpf(m.r, 0.86, 0.22), lerpf(m.g, 0.87, 0.22), lerpf(m.b, 0.9, 0.22), 0.92)
	if opts.has("tint"):
		var c := Color(str(opts["tint"]))
		sprite.modulate = Color(c.r, c.g, c.b, sprite.modulate.a)
	if opts.has("alpha"):
		modulate.a = float(opts["alpha"])
	if opts.has("face"):
		var f = opts["face"]
		if f is int or f is float:
			face_to(int(signf(float(f))) if float(f) != 0.0 else 1)
	if opts.has("anim"):
		play_anim(str(opts["anim"]), true)
	queue_redraw()


func setup_prop(id: String, tex: Texture2D, opts: Dictionary = {}) -> void:
	is_prop = true
	prop_id = id
	sprite_id = ""
	prop_sprite = Sprite2D.new()
	prop_sprite.name = "Prop"
	prop_sprite.centered = false
	var s := float(opts.get("scale", 1.0))
	if tex != null:
		prop_sprite.texture = tex
		var h: float = float(PROP_HEIGHT.get(id, 40.0))
		var k := h / maxf(float(tex.get_height()), 1.0)
		if id == "boat":
			k = 0.2
		prop_sprite.scale = Vector2.ONE * k * s
		if id == "bronze_pillar":
			# a palace column: thick, and tall enough to leave the top of the screen
			prop_sprite.scale.x *= 1.3  # v1.5: 换回原版铜柱贴图
		prop_sprite.offset = Vector2(-tex.get_width() * 0.5, -float(tex.get_height()))
		var anchor: Array = SpriteLib.prop_art(id).get("anchor", [])
		if id == "dagger" and anchor.size() == 2:
			prop_sprite.offset = -Vector2(float(anchor[0]), float(anchor[1]))
		elif id == "boat":
			prop_sprite.offset = Vector2(-tex.get_width() * 0.5, -128.0)
		prop_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if id == "bronze_pillar" else CanvasItem.TEXTURE_FILTER_LINEAR
		_shadow_w = tex.get_width() * prop_sprite.scale.x * 0.45
	else:
		_placeholder = true
		_shadow_w = 18.0 * s
		prop_sprite.visible = false
	add_child(prop_sprite)
	if opts.has("alpha"):
		modulate.a = float(opts["alpha"])
	if opts.has("tint"):
		prop_sprite.modulate = Color(str(opts["tint"]))
	if opts.has("face"):
		var f = opts["face"]
		if f is int or f is float:
			face_to(int(signf(float(f))) if float(f) != 0.0 else 1)
	queue_redraw()


func head_height() -> float:
	if is_prop:
		if prop_sprite != null and prop_sprite.texture != null:
			return prop_sprite.texture.get_height() * prop_sprite.scale.y + 10.0
		return 30.0
	var id := "jingke" if _fallback else sprite_id
	return SpriteLib.head_height(id, extra_scale) + 8.0


# ------------------------------------------------------------------ control

func face_to(target) -> void:
	var dir := facing
	if target is int or target is float:
		dir = 1 if float(target) >= 0.0 else -1
	elif target is Node2D:
		dir = 1 if (target as Node2D).global_position.x >= global_position.x else -1
	facing = dir
	if sprite != null:
		sprite.flip_h = facing < 0
	if prop_sprite != null:
		prop_sprite.flip_h = facing < 0


func play_anim(anim_name: String, hold: bool = false) -> void:
	_hold_anim = hold
	if sprite == null:
		return
	var n := _resolve_anim(anim_name)
	if n != "":
		sprite.speed_scale = 1.0
		if sprite.animation == n and not sprite.sprite_frames.get_animation_loop(n):
			sprite.stop()
		sprite.play(n)


## "" = combat stance, "calm" = weapon put away, "carry" = holding a box.
var stance := ""


func set_stance(s: String) -> void:
	if s == stance:
		return
	stance = s
	if sprite == null:
		return
	var cur := str(sprite.animation)
	if cur.begins_with("idle"):
		sprite.play(_resolve_anim("idle"))
	elif cur.begins_with("move") or cur == "run":
		sprite.play(_resolve_anim("move"))


func _resolve_anim(anim_name: String) -> String:
	var sf := sprite.sprite_frames
	if stance != "":
		var alt := ""
		if anim_name == "idle" or anim_name == "talk":
			alt = "idle_" + stance
		elif (stance == "carry" or stance == "unarmed") and (anim_name == "move" or anim_name == "walk" or anim_name == "run"):
			alt = "move_" + stance
		if alt != "" and sf.has_animation(alt):
			return alt
	if sf.has_animation(anim_name):
		return anim_name
	var alias := {"walk": "move", "run": "move", "attack": "light", "hit": "hurt", "kneel": "guard",
		"bow": "guard", "sit": "guard", "cheer": "skill", "sing": "skill", "talk": "idle", "dead": "hurt"}
	var a: String = str(alias.get(anim_name, "idle"))
	if sf.has_animation(a):
		return a
	return "idle" if sf.has_animation("idle") else ""


func _play_move(speed: float) -> void:
	if sprite == null:
		return
	var running := speed > 230.0
	var n := "run" if running and stance != "carry" and stance != "unarmed" and sprite.sprite_frames.has_animation("run") else _resolve_anim("move")
	if n == "":
		return
	if sprite.animation != n or not sprite.is_playing():
		sprite.play(n)
	sprite.speed_scale = clampf(speed / (300.0 if n == "run" else 140.0), 0.6, 1.8) * (0.7 if wounded else 1.0)


func _play_idle() -> void:
	if sprite == null or _hold_anim:
		return
	var n := _resolve_anim("idle")
	if n != "" and sprite.animation != n:
		sprite.speed_scale = 1.0
		sprite.play(n)


func walk_to(x: float, speed: float = 140.0) -> void:
	_move_token += 1
	var token := _move_token
	if wounded:
		speed = minf(speed, 70.0)
	_target_x = x
	_speed = maxf(speed, 1.0)
	_hold_anim = false
	if absf(x - position.x) < 1.0:
		_moving = false
		return
	_moving = true
	face_to(1 if x >= position.x else -1)
	_play_move(_speed)
	while _moving and token == _move_token and is_inside_tree():
		await get_tree().process_frame


func run_to(x: float, speed: float = 320.0) -> void:
	await walk_to(x, speed)


func stop_moving() -> void:
	_move_token += 1
	_moving = false
	velocity = Vector2.ZERO
	_play_idle()


func teleport(x: float) -> void:
	stop_moving()
	position.x = x


func fade_to(alpha: float, time: float = 0.8) -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", alpha, maxf(time, 0.01))
	await tw.finished


func jump() -> void:
	if _airborne:
		return
	_airborne = true
	_vy = -430.0
	Audio.sfx("jump", -6.0, 1.0, 0.05)
	while _airborne and is_inside_tree():
		await get_tree().process_frame


func emote(kind: String) -> void:
	var b: Node2D = BubbleScript.new()
	var host: Node = get_parent()
	if host == null:
		return
	host.add_child(b)
	b.z_index = 300
	b.call("setup_emote", self, kind, head_height())


# --- stubs so cutscene actor_call / tutorials never crash on fallbacks ---

func set_controllable(on: bool) -> void:
	controllable = on and not wounded


func set_ai(_on: bool) -> void:
	pass


## v1.6: 已经倒下的人直接躺着出场（不再重演一遍倒地、也不响倒地声）。
func lie_down() -> void:
	_fallen = true
	velocity = Vector2.ZERO
	if sprite != null and sprite.sprite_frames.has_animation("story_fall"):
		rotation = 0.0
		_hold_anim = true
		sprite.speed_scale = 1.0
		sprite.play("story_fall")
		sprite.frame = sprite.sprite_frames.get_frame_count("story_fall") - 1
		sprite.pause()
	else:
		if stance != "unarmed":
			play_anim("hurt", true)
		rotation = -1.35 * float(facing)


func knock_down() -> void:
	_fallen = true
	if sprite != null and sprite.sprite_frames.has_animation("story_fall"):
		velocity = Vector2.ZERO
		rotation = 0.0
		if sprite.animation != &"story_fall" or not _hold_anim:
			play_anim("story_fall", true)
			Audio.sfx("body_fall", -4.0)
		return
	if stance != "unarmed":
		play_anim("hurt", true)
	var tw := create_tween()
	tw.tween_property(self, "rotation", -1.35 * float(facing), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	Audio.sfx("body_fall", -4.0)


func revive() -> void:
	# v1.6: 剧情里倒下的人（秦舞阳）不会因为战斗重来而站起来。
	if _fallen:
		return
	rotation = 0.0
	hp = max_hp
	modulate.a = 1.0
	_hold_anim = false
	_play_idle()


func heal(amount = "full") -> void:
	if amount is String:
		hp = max_hp
	else:
		hp = minf(max_hp, hp + float(amount))


func scripted_death() -> void:
	knock_down()
	await get_tree().create_timer(0.8).timeout
	# v1.6: 有倒地帧的角色留下完整的尸体，不再褪成半透明。
	if sprite != null and sprite.sprite_frames.has_animation("story_fall"):
		return
	await fade_to(0.35, 1.2)


func set_rage(_on: bool) -> void:
	pass


func set_phase(_p) -> void:
	pass


func set_training_mode(_m) -> void:
	pass


func set_wounded(on: bool) -> void:
	wounded = on


# ------------------------------------------------------------------ frame

func _physics_process(delta: float) -> void:
	if controllable and not is_prop:
		var dir := Input.get_axis("move_left", "move_right")
		if absf(dir) > 0.2:
			_move_token += 1
			_moving = false
			var spd := 210.0
			position.x += dir * spd * delta
			velocity.x = dir * spd
			face_to(1 if dir > 0.0 else -1)
			_play_move(spd)
		else:
			velocity.x = 0.0
			if not _moving:
				_play_idle()
		if Input.is_action_just_pressed("jump") and not _airborne:
			jump()


func _process(delta: float) -> void:
	if preload("res://game/combat/CombatState.gd").is_hit_stopped_for(self):
		return
	if _moving:
		var dx := _target_x - position.x
		var step := _speed * delta
		if absf(dx) <= step:
			position.x = _target_x
			_moving = false
			velocity = Vector2.ZERO
			_play_idle()
			arrived.emit()
		else:
			position.x += signf(dx) * step
			velocity = Vector2(signf(dx) * _speed, 0.0)
	if _airborne:
		_vy += 1400.0 * delta
		_jump_y += _vy * delta
		if _jump_y >= 0.0:
			_jump_y = 0.0
			_airborne = false
			Audio.sfx("land", -8.0, 1.0, 0.05)
	_bob_t += delta
	var bob := 0.0
	if _bob and not _moving:
		bob = roundf(sin(_bob_t * 2.0) * 0.9)
	if sprite != null:
		sprite.position.y = _jump_y + bob
	if prop_sprite != null:
		prop_sprite.position.y = _jump_y
	queue_redraw()


func _draw() -> void:
	# Soft ink-wash shadow that shrinks while airborne.
	var k := clampf(1.0 + _jump_y / 160.0, 0.35, 1.0)
	var w := _shadow_w * k
	var a := (0.16 if row == "front" else 0.1) * k
	for i in 3:
		var f := 1.0 - float(i) * 0.28
		_draw_ellipse(Vector2(0, 1), w * f, w * 0.16 * f + 1.0, Color(0.05, 0.04, 0.04, a * (0.5 + 0.25 * float(i))))
	if _placeholder:
		# Missing prop art: a cloth-wrapped bundle in ink so scenes stay readable.
		var r := Rect2(-14, -16, 28, 16)
		draw_rect(r, Color(0.32, 0.26, 0.2, 0.95))
		draw_rect(Rect2(-14, -16, 28, 4), Color(0.6, 0.15, 0.1, 0.95))
		draw_rect(r, Color(0.08, 0.06, 0.05, 0.9), false, 1.0)


func _draw_ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var t := TAU * float(i) / 20.0
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	draw_colored_polygon(pts, col)

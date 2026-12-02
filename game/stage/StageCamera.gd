extends Camera2D
## Stage camera: smooth follow with velocity lead, cinematic pan / zoom,
## trauma shake (Game.shake_requested), zoom punches (combatants'
## camera_punch), all clamped to the backdrop art so no empty edges show.
##
##   camera.focus(actor)              follow a node
##   await camera.pan_to(x, 1.2)      cinematic pan (stops following)
##   await camera.zoom_to(1.2, 1.0)   cinematic zoom
##   camera.punch(0.08)               brief zoom-in kick

signal pan_finished

var art_rect := Rect2(0, 0, 1280, 720)
var ground_y := 580.0
## Where the ground line sits on screen (0 = top, 1 = bottom) before clamping.
var ground_screen := 0.79
## Height (screen px) of the cinematic bar currently covering the bottom edge.
var bar_px := 0.0
var base_zoom := 1.5
var zoom_level := 1.5
var min_zoom := 0.5
var max_zoom := 3.0
var target: Node2D = null
var focus_x := 640.0
var follow_offset := 0.0
var lead_amount := 90.0
var follow_speed := 5.0
## Battle framing: a node the camera keeps in view together with the target.
var frame_node: Node2D = null
var shake_scale := 1.0

var _cur := Vector2(640, 360)
var _lead := 0.0
var _trauma := 0.0
var _kick := 0.0
var _punch := 0.0
var _lift := 0.0
var _pan_tween: Tween
var _zoom_tween: Tween
var _last_usec := 0
var _seed := 0.0


func _ready() -> void:
	process_priority = -20
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	position_smoothing_enabled = false
	_seed = randf() * 100.0
	if not Game.shake_requested.is_connected(_on_shake):
		Game.shake_requested.connect(_on_shake)
	make_current()


func _exit_tree() -> void:
	if Game.shake_requested.is_connected(_on_shake):
		Game.shake_requested.disconnect(_on_shake)


## World size visible at zoom z.
func view_size(z: float = -1.0) -> Vector2:
	if z <= 0.0:
		z = zoom.x
	var vp := Vector2(1280, 720)
	if is_inside_tree():
		vp = get_viewport_rect().size
	return vp / maxf(z, 0.01)


func half_view() -> Vector2:
	return view_size() * 0.5


## Visible world rectangle (without shake).
func view_rect() -> Rect2:
	var vs := view_size()
	return Rect2(_cur - vs * 0.5, vs)


func center() -> Vector2:
	return _cur


func setup(rect: Rect2, ground: float, zoom_default: float) -> void:
	art_rect = rect
	ground_y = ground
	var vp := Vector2(1280, 720)
	if is_inside_tree():
		vp = get_viewport_rect().size
	min_zoom = maxf(vp.x / maxf(rect.size.x, 1.0), vp.y / maxf(rect.size.y, 1.0)) * 1.001
	base_zoom = maxf(zoom_default, min_zoom)
	_kill_tweens()
	zoom_level = base_zoom
	_punch = 0.0
	_trauma = 0.0
	_kick = 0.0


func _kill_tweens() -> void:
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()


func focus(node: Node2D, snap_now: bool = false) -> void:
	target = node
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	if snap_now:
		snap()


func unfollow() -> void:
	focus_x = _cur.x
	target = null


## Jump straight to the desired framing (no smoothing).
func snap() -> void:
	var z := clampf(zoom_level, min_zoom, max_zoom)
	zoom = Vector2(z, z)
	var want := _desired_center(z)
	_cur = _clamp_center(want, z)
	position = _cur
	offset = Vector2.ZERO


func set_center_x(x: float) -> void:
	target = null
	focus_x = x
	snap()


func pan_to(x: float, time: float = 1.0) -> void:
	target = null
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	if time <= 0.0:
		focus_x = x
		snap()
		return
	focus_x = _cur.x
	_pan_tween = create_tween()
	_pan_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pan_tween.tween_property(self, "focus_x", x, time)
	await _pan_tween.finished
	pan_finished.emit()


func zoom_to(z: float, time: float = 1.0) -> void:
	z = clampf(z, min_zoom, max_zoom)
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	if time <= 0.0:
		zoom_level = z
		return
	_zoom_tween = create_tween()
	_zoom_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_zoom_tween.tween_property(self, "zoom_level", z, time)
	await _zoom_tween.finished


func punch(amount: float = 0.06) -> void:
	_punch = clampf(_punch + amount, 0.0, 0.35)


func add_trauma(amount: float, direction: float = 0.0) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.2)
	if direction != 0.0:
		_kick = clampf(_kick + direction * amount * 14.0, -22.0, 22.0)


func _on_shake(amount: float, direction: float) -> void:
	add_trauma(amount, direction)


func _real_dt() -> float:
	var now := Time.get_ticks_usec()
	var d := 0.016 if _last_usec == 0 else float(now - _last_usec) / 1000000.0
	_last_usec = now
	return clampf(d, 0.0, 0.1)


func _desired_center(z: float) -> Vector2:
	var vs := view_size(z)
	var x := focus_x
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		var tx := target.global_position.x
		var lead_goal := 0.0
		var vel = target.get("velocity")
		if vel is Vector2 and absf((vel as Vector2).x) > 20.0:
			lead_goal = clampf((vel as Vector2).x * 0.35, -lead_amount, lead_amount)
		else:
			var f = target.get("facing")
			if f is int or f is float:
				lead_goal = float(f) * lead_amount * 0.35
		_lead = lerpf(_lead, lead_goal, 0.04)
		x = tx + _lead + follow_offset
		if frame_node != null and is_instance_valid(frame_node) and frame_node.is_inside_tree():
			var gap := frame_node.global_position.x - tx
			x = tx + clampf(gap * 0.45, -vs.x * 0.3, vs.x * 0.3)
		var air := ground_y - target.global_position.y
		_lift = lerpf(_lift, clampf(air * 0.35, 0.0, 60.0), 0.08)
	else:
		_lift = lerpf(_lift, 0.0, 0.08)
	var y := ground_y - (ground_screen - 0.5) * vs.y - _lift
	return Vector2(x, y)


func _clamp_center(c: Vector2, z: float) -> Vector2:
	var hv := view_size(z) * 0.5
	var out := c
	if art_rect.size.x <= hv.x * 2.0:
		out.x = art_rect.get_center().x
	else:
		out.x = clampf(c.x, art_rect.position.x + hv.x, art_rect.end.x - hv.x)
	if art_rect.size.y <= hv.y * 2.0:
		out.y = art_rect.get_center().y
	else:
		out.y = clampf(c.y, art_rect.position.y + hv.y, maxf(art_rect.position.y + hv.y, art_rect.end.y - hv.y + bar_px / maxf(z, 0.01)))
	return out


func _process(delta: float) -> void:
	if preload("res://game/combat/CombatState.gd").is_hit_stopped_for(self):
		return
	var rdt := _real_dt()
	_punch = move_toward(_punch, 0.0, rdt * 0.55)
	var z := clampf(zoom_level + _punch, min_zoom, max_zoom)
	zoom = Vector2(z, z)
	var want := _desired_center(z)
	var k := 1.0 - exp(-follow_speed * maxf(delta, 0.0))
	if target == null:
		k = 1.0  # pans are already smoothed by their tween
	_cur.x = lerpf(_cur.x, want.x, k)
	_cur.y = lerpf(_cur.y, want.y, 1.0 - exp(-6.0 * maxf(delta, 0.0)))
	if target == null:
		_cur.y = want.y
	_cur = _clamp_center(_cur, z)
	position = _cur
	# Shake (real time so it decays during slow motion too).
	_trauma = move_toward(_trauma, 0.0, rdt * 1.6)
	_kick = move_toward(_kick, 0.0, rdt * 90.0)
	var amp := _trauma * _trauma * shake_scale
	var t := Time.get_ticks_msec() * 0.001 + _seed
	var shake := Vector2(sin(t * 83.0) * 0.6 + sin(t * 131.0) * 0.4, cos(t * 97.0) * 0.6 + sin(t * 151.0) * 0.4)
	offset = Vector2(shake.x * 16.0 * amp + _kick, shake.y * 9.0 * amp) / maxf(z / 1.5, 0.5)

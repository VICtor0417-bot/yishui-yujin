extends Node2D
## Stage: backdrop (parallax layers), camera, atmosphere (weather, fog, grade,
## post-process, letterbox, flash), boat mode, physics floor / walls and the
## actor registry used by the cutscene runner.
##
##   stage.load_backdrop("s03", {"boat": {"x": 0.4, "drift": 18}})
##   var a := stage.spawn_actor("dan", "npc:prince_dan", 0.3, {"face": -1})
##   stage.frac_to_x(0.5) / stage.x_to_frac(x)
##
## World conventions: the walk line (feet) is always at ground_y = 580. X is in
## world pixels; `bounds` is the walkable world x range of the backdrop.

signal backdrop_loaded(id: String)

const StageData = preload("res://game/stage/StageData.gd")
const StageCamera = preload("res://game/stage/StageCamera.gd")
const WeatherScript = preload("res://game/stage/Weather.gd")
const ActorScript = preload("res://game/stage/Actor.gd")
const BubbleScript = preload("res://game/stage/Bubble.gd")
const LAYER_SHADER = preload("res://game/stage/shaders/layer.gdshader")
const FOG_SHADER = preload("res://game/stage/shaders/fog.gdshader")
const POST_SHADER = preload("res://game/stage/shaders/post.gdshader")
const COMBAT_PATH := "res://game/combat/Combat.gd"
const PROP_DIR := "res://assets/props/"

const Z_BACK := -200
const Z_FOG_BACK := -20
const Z_BOAT := -6
const Z_ACTOR_BACK := -4
const Z_ACTOR := 0
const Z_FOG_FRONT := 40
const Z_WEATHER := 60
const Z_FG := 80
const Z_BUBBLE := 200

var backdrop_id := ""
var entry: Dictionary = {}
var ground_y := StageData.GROUND_Y
## Walkable world x range [min, max].
var bounds := Vector2(80.0, 1200.0)
var default_bounds := Vector2(80.0, 1200.0)
var art_rect := Rect2(0, 0, 1280, 720)
var art_scale := 1.0
var step_material := "dirt"

var camera: Camera2D
var weather: Node2D
var backdrop: Node2D
var actors_root: Node2D
var fx_root: Node2D
var world_tint: CanvasModulate

var actors := {}          # id -> Node
var player: Node = null
var player_id := ""
var boat: Sprite2D = null
var boat_drift := 0.0
var boat_actors: Array = []

var _layers: Array = []   # [{node, origin: Vector2, depth: float}]
var _ref_x := 640.0
var _fog_back: ColorRect
var _fog_front: ColorRect
var _fog_density := 0.0
var _fog_target := 0.0
var _floor: StaticBody2D
var _wall_l: StaticBody2D
var _wall_r: StaticBody2D
var _post_layer: CanvasLayer
var _post: ColorRect
var _post_mat: ShaderMaterial
var _fx_layer: CanvasLayer
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _flash: ColorRect
var _flash_tween: Tween
var _bars_tween: Tween
var _grade_from: Dictionary = {}
var _grade_to: Dictionary = {}
var _grade_t := 1.0
var _grade_dur := 1.0
var _grade_name := "normal"
var _boat_t := 0.0
var _boat_base_y := 0.0
var _boat_prev_x := 0.0
var _prompt: Node2D = null
var _prompt_target: Node = null
var _bubbles: Array = []
var _letterbox_on := false
var weather_kind := "none"


func _ready() -> void:
	_build()


func _build() -> void:
	if camera != null:
		return
	backdrop = Node2D.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	_fog_back = _make_fog("FogBack", Z_FOG_BACK, 0.0)
	actors_root = Node2D.new()
	actors_root.name = "Actors"
	actors_root.z_index = Z_ACTOR
	add_child(actors_root)
	_fog_front = _make_fog("FogFront", Z_FOG_FRONT, 7.0)
	weather = WeatherScript.new()
	weather.name = "Weather"
	weather.z_index = Z_WEATHER
	add_child(weather)
	fx_root = Node2D.new()
	fx_root.name = "FX"
	fx_root.z_index = Z_BUBBLE
	add_child(fx_root)
	_build_physics()
	camera = StageCamera.new()
	camera.name = "Camera"
	add_child(camera)
	world_tint = CanvasModulate.new()
	world_tint.name = "Tint"
	add_child(world_tint)
	# Post-process sees only the world (layer 0). UI lives on layers >= 10.
	_post_layer = CanvasLayer.new()
	_post_layer.name = "Post"
	_post_layer.layer = 1
	add_child(_post_layer)
	_post = ColorRect.new()
	_post.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = POST_SHADER
	_post.material = _post_mat
	_post_layer.add_child(_post)
	_fx_layer = CanvasLayer.new()
	_fx_layer.name = "ScreenFX"
	_fx_layer.layer = 3
	add_child(_fx_layer)
	_bar_top = _make_bar(true)
	_bar_bottom = _make_bar(false)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 1, 0)
	_flash.visible = false
	_fx_layer.add_child(_flash)
	if not Game.flash_requested.is_connected(_on_flash):
		Game.flash_requested.connect(_on_flash)
	_apply_grade_now(StageData.grade("normal"))


func _exit_tree() -> void:
	if Game.flash_requested.is_connected(_on_flash):
		Game.flash_requested.disconnect(_on_flash)


func _make_fog(n: String, z: int, seed_v: float) -> ColorRect:
	var r := ColorRect.new()
	r.name = n
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_index = z
	var m := ShaderMaterial.new()
	m.shader = FOG_SHADER
	m.set_shader_parameter("seed", seed_v)
	m.set_shader_parameter("density", 0.0)
	r.material = m
	r.visible = false
	add_child(r)
	return r


func _make_bar(top: bool) -> ColorRect:
	var b := ColorRect.new()
	b.color = Color(0.02, 0.018, 0.016, 1.0)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.anchor_left = 0.0
	b.anchor_right = 1.0
	if top:
		b.anchor_top = 0.0
		b.anchor_bottom = 0.0
		b.offset_top = -90.0
		b.offset_bottom = 0.0
	else:
		b.anchor_top = 1.0
		b.anchor_bottom = 1.0
		b.offset_top = 0.0
		b.offset_bottom = 90.0
	_fx_layer.add_child(b)
	return b


func _build_physics() -> void:
	_floor = StaticBody2D.new()
	_floor.name = "Floor"
	var cs := CollisionShape2D.new()
	var wb := WorldBoundaryShape2D.new()
	wb.normal = Vector2.UP
	cs.shape = wb
	_floor.add_child(cs)
	_floor.position = Vector2(0, ground_y)
	add_child(_floor)
	_wall_l = _make_wall("WallL")
	_wall_r = _make_wall("WallR")


func _make_wall(n: String) -> StaticBody2D:
	var w := StaticBody2D.new()
	w.name = n
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(60, 4000)
	cs.shape = rs
	w.add_child(cs)
	add_child(w)
	return w


# ------------------------------------------------------------------ backdrop

## Load a backdrop by id (s01..s14 or a layered scene id). opts: weather,
## intensity, grade, music, ambience, camera_x, zoom, bounds, boat.
func load_backdrop(id: String, opts: Dictionary = {}) -> void:
	_build()
	if not StageData.has_backdrop(id):
		push_warning("Stage: unknown backdrop '%s', using s01" % id)
		id = "s01"
	_clear_backdrop()
	backdrop_id = id
	entry = StageData.entry(id)
	if StageData.is_ink(id):
		_build_ink(entry)
	else:
		_build_layered(entry)
	# Walkable range.
	var rng: Array = entry.get("range", [0.0, art_rect.size.x / maxf(art_scale, 0.001)])
	var x0: float = art_rect.position.x + float(rng[0]) * art_scale
	var x1: float = art_rect.position.x + float(rng[1]) * art_scale
	default_bounds = Vector2(x0, x1)
	bounds = default_bounds
	if opts.has("bounds") and opts["bounds"] is Array and (opts["bounds"] as Array).size() >= 2:
		var b: Array = opts["bounds"]
		bounds = Vector2(frac_to_x(float(b[0])), frac_to_x(float(b[1])))
	step_material = str(entry.get("step", "dirt"))
	_floor.position = Vector2(0, ground_y)
	release_walls()
	# Fog strips span the whole art along the walk line.
	for f in [_fog_back, _fog_front]:
		var fr: ColorRect = f
		fr.position = Vector2(art_rect.position.x - 200.0, ground_y - 230.0)
		fr.size = Vector2(art_rect.size.x + 400.0, 300.0)
		(fr.material as ShaderMaterial).set_shader_parameter("width_px", fr.size.x)
	_fog_target = float(entry.get("fog", 0.0))
	_fog_density = _fog_target
	_apply_fog()
	# Camera.
	var z: float = float(opts.get("zoom", entry.get("zoom", 1.5)))
	camera.setup(art_rect, ground_y, z)
	camera.focus_x = frac_to_x(float(opts.get("camera_x", 0.5)))
	camera.target = null
	_ref_x = art_rect.get_center().x
	# Atmosphere defaults.
	var wk: String = str(opts.get("weather", entry.get("weather", "none")))
	var wi: float = float(opts.get("intensity", entry.get("intensity", 1.0)))
	set_weather(wk, wi)
	var g: String = str(opts.get("grade", entry.get("grade", "normal")))
	set_grade(g, 0.0)
	if opts.has("music"):
		Audio.play_music(str(opts["music"]))
	var amb: String = str(opts.get("ambience", entry.get("ambience", "")))
	if amb != "":
		Audio.play_ambience(amb)
	if opts.has("boat") and opts["boat"] is Dictionary:
		var bo: Dictionary = opts["boat"]
		place_boat(float(bo.get("x", 0.5)), float(bo.get("drift", 0.0)))
	camera.snap()
	_update_parallax()
	backdrop_loaded.emit(id)


func _clear_backdrop() -> void:
	for c in backdrop.get_children():
		backdrop.remove_child(c)
		c.queue_free()
	_layers.clear()
	if boat != null and is_instance_valid(boat):
		boat.queue_free()
	boat = null
	boat_drift = 0.0
	boat_actors.clear()


func _texture(path: String) -> Texture2D:
	return SpriteLib.texture(path)


func _add_layer(tex: Texture2D, art_pos: Vector2, depth: float, fg: float, water_from: float, pixel: bool, label: String, order: int) -> void:
	var s := Sprite2D.new()
	s.name = "L%02d_%s" % [order, label]
	s.texture = tex
	s.centered = false
	s.scale = Vector2.ONE * art_scale
	var origin := art_rect.position + art_pos * art_scale
	s.position = origin
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_LINEAR
	var d := depth
	if fg > 0.0:
		s.z_index = Z_FG + order
		d = fg
	else:
		s.z_index = Z_BACK + order
		d = minf(depth, 1.0)
	var needs_mat := water_from >= 0.0 or (not pixel and d < 0.7)
	# A full-width layer that scrolls at its own depth slides out from under the
	# screen edge at the ends of the walk range: widen it just enough to cover.
	var world_w: float = tex.get_width() * art_scale
	if world_w >= art_rect.size.x - 4.0 and absf(1.0 - d) > 0.001:
		var slide: float = absf(1.0 - d) * maxf(art_rect.size.x - 560.0, 0.0) * 0.5 + 8.0
		var k: float = (world_w + slide * 2.0) / world_w
		if d >= 0.8:
			s.scale.x = art_scale * k
			origin.x -= slide
			s.position = origin
	if needs_mat:
		var m := ShaderMaterial.new()
		m.shader = LAYER_SHADER
		m.set_shader_parameter("pixel_art", 1.0 if pixel else 0.0)
		if water_from >= 0.0:
			m.set_shader_parameter("water", 1.0)
			m.set_shader_parameter("water_from", water_from)
		if not pixel and d < 0.7:
			m.set_shader_parameter("softness", clampf((0.7 - d) * 1.6, 0.0, 0.9))
		s.material = m
	backdrop.add_child(s)
	_layers.append({"node": s, "origin": origin, "depth": d})


func _build_ink(e: Dictionary) -> void:
	art_scale = float(e.get("scale", StageData.INK_SCALE))
	var catalog = JSON.parse_string(FileAccess.get_file_as_string(StageData.CATALOG))
	var scene: Dictionary = {}
	if catalog is Array and int(e.get("index", 0)) < (catalog as Array).size():
		scene = (catalog as Array)[int(e.get("index", 0))]
	var width: float = float(scene.get("width", 3040))
	var foot: float = float(e.get("foot", 560.0))
	art_rect = Rect2(Vector2(0.0, ground_y - foot * art_scale), Vector2(width, 640.0) * art_scale)
	var walk_depth: float = maxf(float(e.get("walk_depth", 1.0)), 0.05)
	var fg: Dictionary = e.get("fg", {})
	var water: Dictionary = e.get("water", {})
	var overrides: Dictionary = e.get("depth_override", {})
	var layers: Array = scene.get("layers", [])
	for i in layers.size():
		var spec: Array = layers[i]
		var tex := _texture("res://" + str(spec[0]))
		if tex == null:
			continue
		var depth: float = float(spec[3]) / walk_depth
		if overrides.has(i):
			depth = float(overrides[i])
		var fgd: float = float(fg[i]) if fg.has(i) else 0.0
		var wf: float = float(water[i]) if water.has(i) else -1.0
		var lpos := Vector2(float(spec[1]), float(spec[2]))
		# Full-canvas layers already contain their own offset: placing them at
		# the catalogued position again pushed the art down / sideways.
		if tex.get_width() >= int(width) and lpos.x > 0.0:
			lpos.x = 0.0
		if tex.get_height() >= 640 and lpos.y > 0.0:
			lpos.y = 0.0
		_add_layer(tex, lpos, depth, fgd, wf, false, str(spec[4]), i)


func _build_layered(e: Dictionary) -> void:
	var mult: float = float(e.get("src_mult", 1.0))
	art_scale = float(e.get("scale", StageData.PIXEL_SCALE)) * mult
	var folder: String = StageData.LAYERED_DIR + str(e.get("folder", "")) + "/"
	var scene_path: String = folder + str(e.get("folder", "")) + ".tscn"
	var foot: float = float(e.get("foot", 560.0)) / mult
	var canvas := Vector2(2160.0, 720.0) / mult
	var entries: Array = []
	if ResourceLoader.exists(scene_path):
		var ps = load(scene_path)
		if ps is PackedScene:
			var inst: Node = (ps as PackedScene).instantiate()
			for c in inst.get_children():
				if c is Sprite2D:
					var sp := c as Sprite2D
					entries.append({"name": str(sp.name), "tex": sp.texture, "pos": sp.position,
						"visible": sp.visible, "centered": sp.centered})
			inst.free()
	if entries.is_empty():
		push_warning("Stage: layered scene missing %s" % scene_path)
	art_rect = Rect2(Vector2(0.0, ground_y - foot * art_scale), canvas * art_scale)
	var order := 0
	for en in entries:
		var nm: String = StageData.clean_layer_name(str(en["name"]))
		var tex: Texture2D = en["tex"]
		if tex == null or not bool(en["visible"]):
			continue
		if nm.find("角色") >= 0 or nm.find("参考") >= 0 or nm.find("摆位") >= 0:
			continue
		var pos: Vector2 = en["pos"]
		if bool(en["centered"]):
			pos -= tex.get_size() * 0.5
		var depth := StageData.layer_depth(e, nm)
		var fgd := StageData.layer_fg(e, nm)
		var wf := StageData.layer_water(e, nm)
		_add_layer(tex, pos, depth, fgd, wf, true, nm, order)
		order += 1


## World x for a fraction of the walkable range.
func frac_to_x(f: float) -> float:
	return lerpf(bounds.x, bounds.y, f) if bounds.y > bounds.x else f


func x_to_frac(x: float) -> float:
	if bounds.y - bounds.x < 1.0:
		return 0.0
	return (x - bounds.x) / (bounds.y - bounds.x)


## Restrict free movement to [min_x, max_x] (world px) with invisible walls.
func set_bounds(min_x: float, max_x: float) -> void:
	_wall_l.position = Vector2(min_x - 30.0, ground_y)
	_wall_r.position = Vector2(max_x + 30.0, ground_y)


## Walls back at the art edges (cutscene mode: actors may walk off-screen).
func release_walls() -> void:
	set_bounds(art_rect.position.x + 8.0, art_rect.end.x - 8.0)


func lock_walls_to_bounds() -> void:
	set_bounds(bounds.x, bounds.y)


# ------------------------------------------------------------------ atmosphere

func set_weather(kind: String, intensity: float = 1.0) -> void:
	_build()
	weather_kind = kind
	if kind == "mist":
		_fog_target = clampf(0.55 + 0.35 * intensity, 0.0, 1.2)
		weather.call("set_weather", "none", 0.0)
	else:
		_fog_target = float(entry.get("fog", 0.0))
		weather.call("set_weather", kind, intensity)
	weather.set("ground_y", ground_y)


func set_fog(density: float) -> void:
	_fog_target = density


func _apply_fog() -> void:
	var col: Color = Color(0.86, 0.87, 0.9, 1.0)
	match _grade_name:
		"night":
			col = Color(0.55, 0.62, 0.78, 1.0)
		"dusk", "palace":
			col = Color(0.95, 0.84, 0.74, 1.0)
		"blood":
			col = Color(0.5, 0.12, 0.1, 1.0)
		"rain":
			col = Color(0.7, 0.76, 0.84, 1.0)
		"memory":
			col = Color(0.92, 0.88, 0.8, 1.0)
	for f in [_fog_back, _fog_front]:
		var fr: ColorRect = f
		var m := fr.material as ShaderMaterial
		var dens := _fog_density * (1.0 if fr == _fog_back else 0.45)
		m.set_shader_parameter("density", dens)
		m.set_shader_parameter("fog_color", col)
		m.set_shader_parameter("band", 0.6 if fr == _fog_back else 0.86)
		fr.visible = dens > 0.01


## Colour grade preset (see StageData.GRADES) or "#rrggbb" tint, tweened.
func set_grade(preset: String, time: float = 1.0) -> void:
	_build()
	_grade_name = preset
	_grade_from = _current_grade()
	_grade_to = StageData.grade(preset)
	_grade_dur = maxf(time, 0.0)
	_grade_t = 0.0
	if time <= 0.0:
		_apply_grade_now(_grade_to)
		_grade_t = 1.0
	_apply_fog()


func _current_grade() -> Dictionary:
	var g := {}
	g["tint"] = world_tint.color
	for k in ["desat", "contrast", "bright", "vignette", "grain", "sepia", "keep_red"]:
		g[k] = float(_post_mat.get_shader_parameter(k)) if _post_mat.get_shader_parameter(k) != null else 0.0
	var sh = _post_mat.get_shader_parameter("shade")
	g["shade"] = sh if sh is Color else Color(1, 1, 1)
	var vc = _post_mat.get_shader_parameter("vcolor")
	g["vcolor"] = vc if vc is Color else Color(0.04, 0.035, 0.03)
	return g


func _apply_grade_now(g: Dictionary) -> void:
	world_tint.color = g.get("tint", Color(1, 1, 1))
	for k in ["desat", "contrast", "bright", "vignette", "grain", "sepia", "keep_red"]:
		_post_mat.set_shader_parameter(k, float(g.get(k, 0.0)))
	_post_mat.set_shader_parameter("shade", g.get("shade", Color(1, 1, 1)))
	_post_mat.set_shader_parameter("vcolor", g.get("vcolor", Color(0.04, 0.035, 0.03)))


func _lerp_grade(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key in b.keys():
		var va = a.get(key, b[key])
		var vb = b[key]
		if vb is Color:
			out[key] = (va as Color).lerp(vb, k) if va is Color else vb
		else:
			out[key] = lerpf(float(va), float(vb), k)
	return out


## Heartbeat red edge (0..1) and chromatic split for tense moments.
func set_pulse(amount: float) -> void:
	_post_mat.set_shader_parameter("pulse", clampf(amount, 0.0, 1.0))


func set_aberration(amount: float) -> void:
	_post_mat.set_shader_parameter("aberration", amount)


func letterbox(on: bool, time: float = 0.6) -> void:
	_build()
	_letterbox_on = on
	if _bars_tween != null and _bars_tween.is_valid():
		_bars_tween.kill()
	var h := 74.0 if on else 0.0
	var t := maxf(time, 0.01)
	_bars_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bars_tween.tween_property(_bar_top, "offset_bottom", h, t)
	_bars_tween.tween_property(_bar_top, "offset_top", h - 90.0, t)
	_bars_tween.tween_property(_bar_bottom, "offset_top", -h, t)
	_bars_tween.tween_property(_bar_bottom, "offset_bottom", 90.0 - h, t)


func is_letterboxed() -> bool:
	return _letterbox_on


func flash(color: Color = Color.WHITE, time: float = 0.15) -> void:
	_on_flash(color, time)


func _on_flash(color: Color, duration: float, tint: Color = Color.TRANSPARENT) -> void:
	if _flash == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.visible = true
	var c := color
	c.a = clampf(color.a, 0.0, 1.0) * 0.85
	_flash.color = c
	_flash_tween = create_tween()
	if tint.a > 0.0:
		_flash_tween.tween_interval(0.025)
		_flash_tween.tween_property(_flash, "color", tint, 0.085).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_flash_tween.tween_property(_flash, "color:a", 0.0, maxf(duration, 0.04) * 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_flash_tween.tween_callback(func(): _flash.visible = false)


# ------------------------------------------------------------------ boat

func place_boat(x_frac: float, drift: float = 0.0) -> void:
	var tex := _texture(StageData.BOAT_TEXTURE)
	if tex == null:
		return
	if boat == null or not is_instance_valid(boat):
		boat = Sprite2D.new()
		boat.name = "Boat"
		boat.texture = tex
		boat.centered = false
		boat.z_index = Z_BOAT
		add_child(boat)
		_setup_boat_art()
	var s := 0.2
	boat.scale = Vector2(s, s)
	# Deck line of the hull sits at y=128 of the 307 px tall image.
	boat.offset = Vector2(-tex.get_width() * 0.5, -128.0)
	boat.position = Vector2(frac_to_x(x_frac), ground_y)
	boat.modulate = Color(0.62, 0.66, 0.8) if _grade_name == "night" else Color(0.92, 0.9, 0.88)
	_boat_base_y = ground_y
	_boat_prev_x = boat.position.x
	boat_drift = drift
	camera.focus(boat)


func boat_deck_y() -> float:
	if boat == null:
		return ground_y
	return boat.position.y


func _update_boat(delta: float) -> void:
	if boat == null or not is_instance_valid(boat):
		return
	_boat_t += delta
	var x := boat.position.x + boat_drift * delta
	var half := boat.texture.get_width() * boat.scale.x * 0.5
	x = clampf(x, art_rect.position.x + half * 0.3, art_rect.end.x - half * 0.3)
	var y := _boat_base_y + sin(_boat_t * 1.25) * 2.2 + sin(_boat_t * 0.53) * 1.2
	boat.position = Vector2(x, y)
	boat.rotation = sin(_boat_t * 0.9) * 0.008
	var dx := x - _boat_prev_x
	_boat_prev_x = x
	for i in range(boat_actors.size() - 1, -1, -1):
		var a = boat_actors[i]
		if not is_instance_valid(a):
			boat_actors.remove_at(i)
			continue
		var n := a as Node2D
		n.position.x += dx
		n.position.y = y
		if "ground_y" in n:
			n.set("ground_y", y)


func put_on_boat(actor: Node) -> void:
	if actor is Node2D and not boat_actors.has(actor):
		boat_actors.append(actor)


func take_off_boat(actor: Node) -> void:
	boat_actors.erase(actor)
	if actor is Node2D:
		(actor as Node2D).position.y = ground_y
		if "ground_y" in actor:
			actor.set("ground_y", ground_y)


# ------------------------------------------------------------------ actors

## Spawn an actor. kind: player | ally:qinwuyang | spar:qinwuyang |
## enemy:<combat kind> | npc:<sprite id> | prop:<prop id>.
func spawn_actor(id: String, kind: String, x_frac: float, opts: Dictionary = {}) -> Node:
	_build()
	if actors.has(id):
		remove_actor(id)
	var x := frac_to_x(x_frac)
	var node: Node = null
	var combat_kind := ""
	var sprite_id := ""
	if kind == "player":
		combat_kind = "jingke"
		sprite_id = "jingke"
	elif kind.begins_with("ally:"):
		combat_kind = kind.substr(5) + "_ally"
		sprite_id = kind.substr(5)
	elif kind.begins_with("spar:"):
		combat_kind = kind.substr(5) + "_spar"
		sprite_id = kind.substr(5)
	elif kind.begins_with("enemy:"):
		combat_kind = kind.substr(6)
		sprite_id = combat_kind
	if combat_kind != "":
		var copts := convert_combat_opts(opts)
		node = combat_spawn(combat_kind, copts, Vector2(x, ground_y))
		if node == null:
			node = _make_npc(_sprite_for_kind(sprite_id), x, opts)
			node.set_meta("combat_fallback", true)
		node.set_meta("combat_kind", combat_kind)
	elif kind.begins_with("npc:"):
		node = _make_npc(kind.substr(4), x, opts)
	elif kind.begins_with("prop:"):
		node = _make_prop(kind.substr(5), x, opts)
	else:
		push_warning("Stage: unknown actor kind '%s'" % kind)
		node = _make_npc(kind, x, opts)
	node.name = "A_" + id.validate_node_name()
	node.set_meta("actor_id", id)
	node.set_meta("kind", kind)
	actors[id] = node
	if kind == "player":
		player = node
		player_id = id
		if camera.target == null and boat == null:
			camera.focus(node as Node2D, true)
	# v1.7 图层：场景道具默认压在人物下面（背景之上），避免刀/柱子/箱匣盖住从前面走过的人。
	# 需要压在人前面的道具可以在 spawn opts 里写 {"z": 值}。
	if kind.begins_with("prop:") and not opts.has("z"):
		node.z_index = -1
	_apply_common_opts(node, opts)
	return node


func _sprite_for_kind(k: String) -> String:
	var map := {"qin_sword": "qin_sword", "qin_spear": "qin_spear", "qin_crossbow": "qin_crossbow",
		"qin_captain": "qin_captain", "qin_king": "qin_king", "bandit_sword": "bandit_sword",
		"bandit_spear": "bandit_spear", "bandit_chief": "bandit_chief", "dummy": "jingke"}
	return str(map.get(k, k))


func _apply_common_opts(node: Node, opts: Dictionary) -> void:
	if not (node is Node2D):
		return
	var n := node as Node2D
	if opts.has("z"):
		n.z_index = int(opts["z"])
	if opts.has("y_offset"):
		n.position.y += float(opts["y_offset"])
	if opts.has("face"):
		face_actor(node, opts["face"])
	if node.get_script() != ActorScript:
		if opts.has("alpha"):
			n.modulate.a = float(opts["alpha"])
		if opts.has("tint"):
			var c := Color(str(opts["tint"]))
			n.modulate = Color(c.r, c.g, c.b, n.modulate.a)
		if opts.has("anim"):
			play_actor_anim(node, str(opts["anim"]), true)
	if bool(opts.get("on_boat", false)):
		n.position.y = boat_deck_y()
		put_on_boat(node)


func _make_npc(sprite_id: String, x: float, opts: Dictionary) -> Node:
	var a: Node2D = ActorScript.new()
	a.position = Vector2(x, ground_y)
	actors_root.add_child(a)
	a.call("setup", sprite_id, opts)
	if str(opts.get("row", "front")) == "back":
		a.z_index = Z_ACTOR_BACK
	return a


func _make_prop(prop_id: String, x: float, opts: Dictionary) -> Node:
	var a: Node2D = ActorScript.new()
	a.position = Vector2(x, ground_y)
	actors_root.add_child(a)
	var path := StageData.BOAT_TEXTURE if prop_id == "boat" else PROP_DIR + prop_id + ".png"
	a.call("setup_prop", prop_id, _texture(path), opts)
	return a


## Convert story combat opts (fractions) to world units.
func convert_combat_opts(opts: Dictionary) -> Dictionary:
	var o := opts.duplicate(true)
	if o.has("pillars") and o["pillars"] is Array:
		var px: Array = []
		for p in o["pillars"]:
			px.append(frac_to_x(float(p)))
		o["pillars"] = px
	o["ground_y"] = ground_y
	o["stage"] = self
	return o


## Spawn a combatant through res://game/combat/Combat.gd (loaded at runtime).
func combat_spawn(kind: String, opts: Dictionary, pos: Vector2) -> Node:
	if not ResourceLoader.exists(COMBAT_PATH):
		return null
	var script = load(COMBAT_PATH)
	if script == null or not (script is Script):
		return null
	var info := _method_info(script as Script, "spawn")
	if info.is_empty():
		push_warning("Stage: Combat.gd has no spawn()")
		return null
	var args: Array = []
	for a in info.get("args", []):
		var an: String = str((a as Dictionary).get("name", "")).to_lower()
		if an in ["kind", "id", "combat_kind", "type", "name"]:
			args.append(kind)
		elif an in ["opts", "options", "config", "cfg", "params", "extra"]:
			args.append(opts)
		elif an in ["parent", "root", "container"]:
			args.append(actors_root)
		elif an in ["pos", "position", "at", "where"]:
			args.append(pos)
		elif an in ["x", "pos_x"]:
			args.append(pos.x)
		elif an in ["stage"]:
			args.append(self)
		else:
			break
	if args.is_empty():
		args = [kind, opts]
	var node = null
	var is_static := (int(info.get("flags", 0)) & METHOD_FLAG_STATIC) != 0
	if is_static:
		node = (script as Script).callv("spawn", args)
	else:
		var inst = (script as Script).new()
		node = inst.callv("spawn", args)
		if inst is Node and (inst as Node).get_parent() == null and inst != node:
			(inst as Node).queue_free()
	if not (node is Node):
		return null
	var n := node as Node
	if n.get_parent() == null:
		actors_root.add_child(n)
	if n is Node2D:
		(n as Node2D).global_position = pos
	if "ground_y" in n:
		n.set("ground_y", ground_y)
	if "stage" in n:
		n.set("stage", self)
	if n.has_signal("camera_punch"):
		n.connect("camera_punch", _on_camera_punch)
	return n


func _on_camera_punch(a = 0.06, _b = null, _c = null) -> void:
	var amount := 0.06
	if a is float or a is int:
		amount = float(a)
	camera.punch(amount)


func _method_info(script: Script, method: String) -> Dictionary:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method:
			return m
	return {}


func get_actor(id: String) -> Node:
	if id == "player" and player != null and is_instance_valid(player):
		return player
	var n = actors.get(id, null)
	if n != null and is_instance_valid(n):
		return n
	return null


func remove_actor(id: String) -> void:
	var n = actors.get(id, null)
	actors.erase(id)
	if n != null and is_instance_valid(n):
		boat_actors.erase(n)
		if n == player:
			player = null
			player_id = ""
		if camera.target == n:
			camera.unfollow()
		(n as Node).queue_free()


func clear_actors() -> void:
	for id in actors.keys():
		remove_actor(str(id))


func actor_x(n: Node) -> float:
	if n is Node2D:
		return (n as Node2D).global_position.x
	return 0.0


## Face 1 / -1, another actor (node or id) or a world x.
func face_actor(n: Node, target) -> void:
	if n == null:
		return
	var dir := 1
	if target is int or target is float:
		dir = 1 if float(target) >= 0.0 else -1
	elif target is String:
		var other := get_actor(str(target))
		if other == null:
			return
		dir = 1 if actor_x(other) >= actor_x(n) else -1
	elif target is Node2D:
		dir = 1 if (target as Node2D).global_position.x >= actor_x(n) else -1
	if n.has_method("face_to"):
		n.call("face_to", dir)
	elif n.has_method("set_facing"):
		n.call("set_facing", dir)
	elif "facing" in n:
		n.set("facing", dir)


func play_actor_anim(n: Node, anim_name: String, hold: bool = false) -> void:
	if n == null:
		return
	if n.has_method("play_anim"):
		var info := {}
		var s = n.get_script()
		if s is Script:
			info = _method_info(s as Script, "play_anim")
		if (info.get("args", []) as Array).size() >= 2:
			n.call("play_anim", anim_name, hold)
		else:
			n.call("play_anim", anim_name)


func head_offset(n: Node) -> float:
	if n == null:
		return 120.0
	if n.has_method("head_height"):
		return float(n.call("head_height"))
	var sid = n.get("sprite_id")
	if sid is String and (sid as String) != "":
		return SpriteLib.head_height(sid as String) + 6.0
	return 126.0


# ------------------------------------------------------------------ bubbles

func emote(n: Node, kind: String) -> void:
	if n == null or not (n is Node2D):
		return
	var b: Node2D = BubbleScript.new()
	fx_root.add_child(b)
	b.call("setup_emote", n, kind, head_offset(n))
	Audio.sfx("ui_hover", -10.0, 1.3, 0.1)


func show_prompt(n: Node, text: String) -> void:
	if _prompt_target == n and _prompt != null and is_instance_valid(_prompt):
		return
	hide_prompt()
	if n == null:
		return
	_prompt = BubbleScript.new()
	fx_root.add_child(_prompt)
	_prompt.call("setup_prompt", n, text, head_offset(n))
	_prompt_target = n


func hide_prompt() -> void:
	if _prompt != null and is_instance_valid(_prompt):
		_prompt.call("dismiss")
	_prompt = null
	_prompt_target = null


# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
	if preload("res://game/combat/CombatState.gd").is_hit_stopped_for(self):
		return
	if camera == null:
		return
	_update_boat(delta)
	if _bar_bottom != null:
		camera.set("bar_px", maxf(0.0, -_bar_bottom.offset_top))
	# Grade interpolation.
	if _grade_t < 1.0:
		_grade_t = minf(1.0, _grade_t + delta / maxf(_grade_dur, 0.001))
		_apply_grade_now(_lerp_grade(_grade_from, _grade_to, smoothstep(0.0, 1.0, _grade_t)))
	if absf(_fog_density - _fog_target) > 0.001:
		_fog_density = move_toward(_fog_density, _fog_target, delta * 0.35)
		_apply_fog()
	_update_parallax()
	var vr: Rect2 = camera.call("view_rect")
	weather.set("view", vr)
	weather.set("ground_y", ground_y)


func _update_parallax() -> void:
	if camera == null:
		return
	var cx: float = (camera.call("center") as Vector2).x
	var dx := cx - _ref_x
	for l in _layers:
		var s: Sprite2D = l["node"]
		var o: Vector2 = l["origin"]
		var d: float = l["depth"]
		s.position = Vector2(o.x + dx * (1.0 - d), o.y)


## Screen position (canvas coords) of a world point, for UI anchoring.
func world_to_screen(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p


func _setup_boat_art() -> void:
	var hull := _texture(PROP_DIR + "boat_hull.png")
	if hull == null:
		return
	# Keep the previous deck width and waterline while replacing the art.
	var previous_width := float(boat.texture.get_width())
	var factor := previous_width / float(hull.get_width())
	var pieces := [
		["boat_hull", Vector2(0, 0)],  # v1.5: 去掉船篷
		# v1.6: 桨、横放的篙和跳板都不要（船夫手里已有篙）；缆绳盘在船尾甲板上。
		["boat_rope", Vector2(-52, -8)]
	]
	boat.self_modulate.a = 0.0
	for piece in pieces:
		var id: String = piece[0]
		var tex := _texture(PROP_DIR + id + ".png")
		if tex == null:
			continue
		var node := Sprite2D.new()
		node.texture = tex
		node.centered = false
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		node.scale = Vector2.ONE * factor
		var anchor: Array = SpriteLib.prop_art(id).get("anchor", [0, 0])
		node.offset = -Vector2(anchor[0], anchor[1])
		node.position = (piece[1] as Vector2) * factor
		boat.add_child(node)

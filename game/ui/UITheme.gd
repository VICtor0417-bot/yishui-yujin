extends RefCounted
## UITheme — shared look & feel for the ink-wash UI (static helpers only).
##
##   const UI = preload("res://game/ui/UITheme.gd")
##   var l := UI.label("荆轲", "title", 64, UI.PAPER)
##
## * Palette constants (paper, ink, vermilion seal, muted gold, cold blue-grey).
## * Fonts always come from Game.font(kind).
## * Optional textures from res://assets/ui/<id>.png: imported resource first,
##   then the raw PNG (dev runs before the lead imports), else null so callers
##   fall back to procedural shaders / _draw.
## * Shader materials for brush strokes, ink panels, paper, seals, blots.
## * Real-time helpers: tweens and waits that ignore Engine.time_scale.
## * Input classification shared by every menu (keyboard, gamepad, mouse).

const PAPER := Color("e9dfc8")
const PAPER_DARK := Color("d8cbb0")
const INK := Color("1a1714")
const VERMILION := Color("a8201c")
const VERMILION_BRIGHT := Color("cf3b2e")
const GOLD := Color("c9a45c")
const GOLD_PALE := Color("e6cf98")
const BLUE_GREY := Color("5b6b7a")
const INK_GREY := Color("5c5247")
const PAPER_DIM := Color(0.914, 0.875, 0.784, 0.64)
const INK_WASH := Color(0.066, 0.06, 0.054, 0.86)
const SHADOW := Color(0.04, 0.035, 0.03, 0.55)

const TEX_DIR := "res://assets/ui/"
const SHADER_DIR := "res://game/ui/shaders/"

## Tests flip this to preview the procedural fallbacks.
static var use_textures := true
static var _tex := {}
static var _shaders := {}


# ------------------------------------------------------------------ fonts

static func font(kind: String = "body") -> Font:
	var f := Game.font(kind)
	# Before the lead imports res://assets/fonts/*.ttf, Game.font() falls back to
	# system faces. Load the raw TTF in that case so dev runs already show the
	# real calligraphy; once imported, Game.font() returns it directly.
	if f is SystemFont:
		var raw := _raw_font(kind)
		if raw != null:
			return raw
	return f


static var _raw_fonts := {}


static func _raw_font(kind: String) -> Font:
	if _raw_fonts.has(kind):
		return _raw_fonts[kind]
	var ff: FontFile = null
	var path := "res://assets/fonts/%s.ttf" % kind
	if FileAccess.file_exists(path):
		ff = FontFile.new()
		if ff.load_dynamic_font(path) != OK:
			ff = null
	if ff != null:
		var yahei := SystemFont.new()
		yahei.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
		ff.fallbacks = [yahei]
	_raw_fonts[kind] = ff
	return ff


## A slanted variation of a font (for "thought" lines and accents).
static func slanted(kind: String = "body", slant: float = 0.2, spacing: int = 0) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = font(kind)
	fv.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-slant, 1.0), Vector2.ZERO)
	if spacing != 0:
		fv.spacing_glyph = spacing
	return fv


static func spaced(kind: String, spacing: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = font(kind)
	fv.spacing_glyph = spacing
	return fv


# ------------------------------------------------------------------ textures

## UI texture by id (res://assets/ui/<id>.png) or null if unavailable.
static func tex(id: String) -> Texture2D:
	if not use_textures:
		return null
	if _tex.has(id):
		return _tex[id]
	var t := load_texture(TEX_DIR + id + ".png")
	_tex[id] = t
	return t


## Load any PNG: imported resource if available, else the raw file (dev runs
## before import). Returns null when the file does not exist.
static func load_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(path) and path.get_extension().to_lower() == "png":
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.size() > 0:
			var img := Image.new()
			if img.load_png_from_buffer(bytes) == OK:
				return ImageTexture.create_from_image(img)
	return null


static func has_texture_file(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


# ------------------------------------------------------------------ shaders

static func shader(shader_name: String) -> Shader:
	if _shaders.has(shader_name):
		return _shaders[shader_name]
	var path := SHADER_DIR + shader_name + ".gdshader"
	var s: Shader = null
	if ResourceLoader.exists(path):
		s = load(path) as Shader
	_shaders[shader_name] = s
	return s


static func mat(shader_name: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(shader_name)
	for k in params.keys():
		m.set_shader_parameter(str(k), params[k])
	return m


## Keep a "rect_size" shader uniform in sync with a Control's size.
static func bind_rect_size(c: Control, uniform_name: String = "rect_size") -> void:
	var sync := func() -> void:
		var m := c.material as ShaderMaterial
		if m != null:
			m.set_shader_parameter(uniform_name, c.size)
	c.resized.connect(sync)
	# Controls sized before they enter the tree never emit `resized`.
	c.ready.connect(sync)
	sync.call()


static func set_param(c: CanvasItem, key: String, value: Variant) -> void:
	var m := c.material as ShaderMaterial
	if m != null:
		m.set_shader_parameter(key, value)


static func get_param(c: CanvasItem, key: String) -> Variant:
	var m := c.material as ShaderMaterial
	if m != null:
		return m.get_shader_parameter(key)
	return null


# ------------------------------------------------------------------ factories

static func label(text: String, kind: String = "body", size: int = 20, color: Color = PAPER,
		outline: int = 0, outline_color: Color = Color(0, 0, 0, 0)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", outline_color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func rich(kind: String = "body", size: int = 22, color: Color = PAPER) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = false
	r.fit_content = false
	r.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", font(kind))
	r.add_theme_font_override("bold_font", font(kind))
	r.add_theme_font_override("italics_font", slanted(kind))
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_font_size_override("italics_font_size", size)
	r.add_theme_color_override("default_color", color)
	r.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	return r


## A ColorRect carrying the dry-brush stroke shader. Uses brush_bar.png as the
## stroke mask when available and `masked` is true.
static func brush_rect(params: Dictionary = {}, masked: bool = false) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = Color.WHITE
	var m := mat("brush", params)
	if masked:
		var t := tex("brush_bar")
		if t != null:
			m.set_shader_parameter("mask_tex", t)
			m.set_shader_parameter("use_mask", 1.0)
	r.material = m
	bind_rect_size(r)
	return r


static func panel_rect(params: Dictionary = {}) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = Color.WHITE
	r.material = mat("ink_panel", params)
	bind_rect_size(r)
	return r


static func paper_rect(params: Dictionary = {}) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = Color.WHITE
	var m := mat("paper", params)
	var t := tex("paper")
	if t != null:
		m.set_shader_parameter("paper_tex", t)
		m.set_shader_parameter("use_tex", 1.0)
	r.material = m
	bind_rect_size(r)
	return r


static func blot_rect(params: Dictionary = {}) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = Color.WHITE
	r.material = mat("blot", params)
	return r


## Thin gold (or any colour) brush rule.
static func rule(width: float, color: Color = GOLD, height: float = 6.0, seed_v: float = 0.0) -> ColorRect:
	var r := brush_rect({"fill_color": color, "dry": 0.55, "thickness": 0.3, "taper": 0.85,
		"rough": 0.6, "seed": seed_v})
	r.custom_minimum_size = Vector2(width, height)
	r.size = Vector2(width, height)
	return r


static func full_rect(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0


static func place(c: Control, pos: Vector2, size: Vector2) -> void:
	c.position = pos
	c.size = size


# ------------------------------------------------------------------ time

## Tween bound to `n` that ignores Engine.time_scale (UI runs in real time).
static func tween(n: Node) -> Tween:
	var tw := n.create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_meta("story_clock", true)
	tw.set_speed_scale(Game.story_speed)
	return tw


## Real-time wait that pauses with `n` (and dies with it).
static func wait(n: Node, seconds: float) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	var tw := tween(n)
	tw.tween_interval(maxf(seconds, 0.0))
	await tw.finished


## Real (unscaled) frame delta from a _process delta.
static func rdelta(delta: float) -> float:
	return clampf(delta / maxf(Engine.time_scale, 0.0001), 0.0, 0.1) * Game.story_speed


static func approach(current: float, target: float, rate: float, dt: float) -> float:
	return lerpf(current, target, 1.0 - exp(-rate * dt))


# ------------------------------------------------------------------ audio

static func sfx(id: String, db: float = 0.0, pitch: float = 1.0, jitter: float = 0.0) -> void:
	Audio.sfx(id, db, pitch, jitter)


# ------------------------------------------------------------------ input

static func _is_mouse(e: InputEvent) -> bool:
	return e is InputEventMouse


## -1 / +1 for previous / next (up/down, or left/right when horizontal), with
## key repeat. Joypad sticks are handled by stick_dir().
static func nav_dir(e: InputEvent, horizontal: bool = false) -> int:
	if _is_mouse(e) or e is InputEventJoypadMotion:
		return 0
	if horizontal:
		if e.is_action_pressed("ui_left", true) or e.is_action_pressed("move_left", true):
			return -1
		if e.is_action_pressed("ui_right", true) or e.is_action_pressed("move_right", true):
			return 1
	else:
		if e.is_action_pressed("ui_up", true) or e.is_action_pressed("move_up", true):
			return -1
		if e.is_action_pressed("ui_down", true) or e.is_action_pressed("move_down", true):
			return 1
	return 0


## Left stick as discrete steps. `state` is a Dictionary owned by the caller.
static func stick_dir(e: InputEvent, state: Dictionary, horizontal: bool = false) -> int:
	if not (e is InputEventJoypadMotion):
		return 0
	var jm := e as InputEventJoypadMotion
	var axis := JOY_AXIS_LEFT_X if horizontal else JOY_AXIS_LEFT_Y
	if jm.axis != axis:
		return 0
	var d := 0
	if jm.axis_value > 0.55:
		d = 1
	elif jm.axis_value < -0.55:
		d = -1
	var key := "h" if horizontal else "v"
	var last: int = int(state.get(key, 0))
	state[key] = d
	return d if d != last else 0


static func is_confirm(e: InputEvent) -> bool:
	if _is_mouse(e) or e.is_echo():
		return false
	return e.is_action_pressed("ui_accept") or e.is_action_pressed("advance")


static func is_cancel(e: InputEvent) -> bool:
	if _is_mouse(e) or e.is_echo():
		return false
	if e is InputEventJoypadButton:
		var jb := e as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_B:
			return true
	return e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause")


## Keyboard / gamepad / mouse "advance" press (dialogue, cards, credits).
static func is_advance(e: InputEvent) -> bool:
	if e.is_echo():
		return false
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		return mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	return e.is_action_pressed("advance") or e.is_action_pressed("ui_accept")


# ------------------------------------------------------------------ misc

static func hash01(i: int) -> float:
	var x := (i * 374761393 + 668265263) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float(x % 100000) / 100000.0


## Chinese numerals for seals (1..10).
static func cn_num(n: int) -> String:
	var digits := ["零", "壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖", "拾"]
	if n >= 0 and n < digits.size():
		return digits[n]
	return str(n)


## Seal character for a chapter number label: "序章" -> 序, "第三章" -> 叁,
## "终章" -> 终, "" -> 烬.
static func seal_char_for_num(num: String) -> String:
	if num.strip_edges() == "":
		return "烬"
	for lead in ["序", "终", "尾", "楔"]:
		if num.begins_with(lead):
			return lead
	var map := {"十": "拾", "一": "壹", "二": "贰", "三": "叁", "四": "肆", "五": "伍",
		"六": "陆", "七": "柒", "八": "捌", "九": "玖"}
	for k in map.keys():
		if num.contains(str(k)):
			return str(map[k])
	return num.substr(0, 1)


## Display name of a map node id (shared with chapter select / captions).
static func place_name(node_id: String) -> String:
	var names := {"ji": "蓟 · 燕都", "yishui": "易水", "zhongshan": "中山", "handan": "邯郸 · 故赵",
		"taihang": "太行", "hangu": "函谷关", "xianyang": "咸阳"}
	return str(names.get(node_id, node_id))

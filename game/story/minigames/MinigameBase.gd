extends Control
## Shared base of the story minigames: full-screen Control with a 1280x720
## design-space root, a real-time clock and a one-shot `finished` signal.
## On its own (unknown minigame id) it simply reports success.

signal finished(success: bool)

const UI = preload("res://game/ui/UITheme.gd")
const D = preload("res://game/stage/panels/InkDraw.gd")
const KEY_PROMPT := "res://game/ui/KeyPrompt.gd"
const KEY_NAMES := {"Space": "空格", "Escape": "Esc", "Kp Enter": "Enter", "Left": "←", "Right": "→", "Up": "↑",
	"Down": "↓", "鼠标左键": "左键", "鼠标右键": "右键"}

const W := 1280.0
const H := 720.0

var opts: Dictionary = {}

static var _kp_checked := false
static var _kp_cached: GDScript = null

var _t := 0.0
var _root: Control
var _art: Control
var _done := false
var _closing := -1.0
var _result := false
var _close_time := 0.4


func _init() -> void:
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func _ready() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.size = Vector2(W, H)
	add_child(_root)
	_art = Control.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.size = Vector2(W, H)
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_art.draw.connect(_paint_art)
	_root.add_child(_art)
	resized.connect(_fit)
	_fit()
	_start()


func _fit() -> void:
	var s := maxf(size.x / W, size.y / H)
	if s <= 0.0:
		s = 1.0
	_root.scale = Vector2(s, s)
	_root.position = (size - Vector2(W, H) * s) * 0.5


func _process(delta: float) -> void:
	var dt := UI.rdelta(delta)
	_t += dt
	if _closing >= 0.0:
		_closing += dt
		modulate.a = 1.0 - D.ease(_closing, 0.0, _close_time)
		if _closing >= _close_time and not _done:
			_done = true
			set_process(false)
			finished.emit(_result)
			return
	else:
		_tick(dt)
	_art.queue_redraw()


func _paint_art() -> void:
	_paint(_art)


## Fade out, then emit finished(ok) exactly once.
func _finish(ok: bool, fade: float = 0.4) -> void:
	if _closing >= 0.0 or _done:
		return
	_result = ok
	_close_time = maxf(fade, 0.01)
	_closing = 0.0


func _is_over() -> bool:
	return _closing >= 0.0 or _done


## The shared KeyPrompt script, or null when it cannot be used (then the
## built-in fallback below draws the same kind of keycaps).
static func _kp_script() -> GDScript:
	if _kp_checked:
		return _kp_cached
	_kp_checked = true
	if ResourceLoader.exists(KEY_PROMPT):
		var s := load(KEY_PROMPT) as GDScript
		if s != null and s.can_instantiate():
			_kp_cached = s
	return _kp_cached


## Key names of an action ("J", "左键", ...), at most `max_count`.
static func _keys_for(action: String, max_count: int = 2) -> Array[String]:
	var out: Array[String] = []
	var hint := Game.key_hint(action) if InputMap.has_action(action) else action
	for part: String in hint.split("/"):
		var k := part.strip_edges()
		if k == "":
			continue
		k = str(KEY_NAMES.get(k, k))
		if not out.has(k):
			out.append(k)
		if out.size() >= max_count:
			break
	return out


## A single keycap control.
static func _make_cap(key_text: String, px: int) -> Control:
	var ks := _kp_script()
	if ks != null:
		var cap: Control = ks.call("make_cap", key_text, px, true)
		if cap != null:
			return cap
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fs := int(float(px) * 0.82)
	var f := UI.font("body")
	var w := f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.custom_minimum_size = Vector2(maxf(w + float(fs) * 0.95, float(fs) * 1.75), float(fs) * 1.7)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.062, 0.9)
	sb.border_color = Color(0.91, 0.87, 0.78, 0.8)
	sb.set_border_width_all(maxi(1, fs / 16))
	sb.border_width_bottom = maxi(3, fs / 6)
	sb.set_corner_radius_all(maxi(5, fs / 4))
	sb.anti_aliasing = true
	c.draw.connect(func() -> void:
		c.draw_style_box(sb, Rect2(Vector2.ZERO, c.size))
		var asc := f.get_ascent(fs)
		var desc := f.get_descent(fs)
		var y := (c.size.y - float(sb.border_width_bottom) - (asc + desc)) * 0.5 + asc
		c.draw_string(f, Vector2((c.size.x - w) * 0.5, y), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.PAPER))
	return c


## A centred prompt line; "[action]" tokens become keycaps.
func _prompt(text: String, y: float, px: int = 20) -> Control:
	var kp: Control = null
	var ks := _kp_script()
	if ks != null:
		kp = ks.new()
		kp.call("setup", text, px)
	else:
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 3)
		var rest := text
		while rest != "":
			var o := rest.find("[")
			var cl := rest.find("]", o + 1) if o >= 0 else -1
			var plain := rest if cl < 0 else rest.substr(0, o)
			if plain != "":
				var l := UI.label(plain, "body", px, UI.PAPER, 4, Color(0, 0, 0, 0.45))
				l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				hb.add_child(l)
			if cl < 0:
				break
			var keys := _keys_for(rest.substr(o + 1, cl - o - 1), 2)
			for k in keys.size():
				if k > 0:
					var sep := UI.label("/", "body", int(float(px) * 0.8), Color(UI.PAPER, 0.6))
					sep.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					hb.add_child(sep)
				hb.add_child(_make_cap(keys[k], px))
			rest = rest.substr(cl + 1)
		kp = hb
	kp.position = Vector2(0, y)
	kp.size = Vector2(W, float(px) * 2.0)
	_root.add_child(kp)
	return kp


func _center_text(c: CanvasItem, text: String, center: Vector2, px: int, col: Color, kind: String = "title",
		outline: Color = Color(0, 0, 0, 0)) -> void:
	var f := UI.font(kind)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var base := Vector2(center.x - w * 0.5, center.y + (f.get_ascent(px) - f.get_descent(px)) * 0.5)
	if outline.a > 0.0:
		c.draw_string_outline(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(4, px / 7), outline)
	c.draw_string(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


# ---- overridables

func _start() -> void:
	_finish(true, 0.05)


func _tick(_dt: float) -> void:
	pass


func _paint(_c: CanvasItem) -> void:
	pass

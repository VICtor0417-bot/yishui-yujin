extends HBoxContainer
## KeyPrompt — a line of text with inline keycaps.
##
##   const KeyPrompt = preload("res://game/ui/KeyPrompt.gd")
##   var kp := KeyPrompt.new()
##   kp.setup("按 [J] 轻击，按住 [attack] 重击", 18)
##   add_child(kp)
##
## Bracketed tokens become keycaps. When the token names an InputMap action
## ("[attack]", "[skill_1]", "[dodge]"), its keys come from Game.key_hint()
## ("U / Q" -> two caps). Other tokens are shown literally ("[J]", "[Esc]").
## Use "[[" to print a literal "[".

const UI = preload("res://game/ui/UITheme.gd")

const KEY_NAMES := {
	"Space": "空格", "Escape": "Esc", "Kp Enter": "Enter", "Enter": "Enter", "Shift": "Shift",
	"Ctrl": "Ctrl", "Left": "←", "Right": "→", "Up": "↑", "Down": "↓", "Tab": "Tab",
	"鼠标左键": "左键", "鼠标右键": "右键", "BackSpace": "退格",
}

var text := ""
var font_size := 18
var color: Color = UI.PAPER
var dark := true
var max_caps_per_action := 2


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 3)


func setup(t: String, size_px: int = 18, col: Color = UI.PAPER, on_dark: bool = true) -> Control:
	text = t
	font_size = size_px
	color = col
	dark = on_dark
	_build()
	return self


func set_text(t: String) -> void:
	text = t
	_build()


## Key names for an action, normalised and de-duplicated ("U / Q" -> ["U", "Q"]).
static func keys_for(action: String, max_count: int = 2) -> Array[String]:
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


## Split "按 [J] 轻击" into [{"t":"text","v":"按 "}, {"t":"key","v":"J"}, ...].
static func parse(t: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var buf := ""
	var i := 0
	while i < t.length():
		var ch := t.substr(i, 1)
		if ch == "[" and t.substr(i, 2) == "[[":
			buf += "["
			i += 2
			continue
		if ch == "[":
			var close := t.find("]", i + 1)
			if close > i:
				if buf != "":
					out.append({"t": "text", "v": buf})
					buf = ""
				out.append({"t": "key", "v": t.substr(i + 1, close - i - 1)})
				i = close + 1
				continue
		buf += ch
		i += 1
	if buf != "":
		out.append({"t": "text", "v": buf})
	return out


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for seg in parse(text):
		var v := str(seg["v"])
		if str(seg["t"]) == "text":
			var l := UI.label(v, "body", font_size, color, 4 if dark else 0, Color(0, 0, 0, 0.45))
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			add_child(l)
		else:
			var keys: Array[String] = []
			if InputMap.has_action(v):
				keys = keys_for(v, max_caps_per_action)
			else:
				keys.append(str(KEY_NAMES.get(v, v)))
			for j in keys.size():
				if j > 0:
					var sep := UI.label("/", "body", int(font_size * 0.8), Color(color, 0.6))
					sep.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					add_child(sep)
				add_child(make_cap(keys[j], font_size, dark))


## Left-align the prompt instead of centring it inside its box.
func align_left() -> Control:
	alignment = BoxContainer.ALIGNMENT_BEGIN
	return self


## Natural width of the prompt (sum of the parts) — valid right after setup().
func prompt_width() -> float:
	var w := 0.0
	var n := 0
	for c in get_children():
		if c is Control:
			w += (c as Control).get_combined_minimum_size().x
			n += 1
	return w + float(maxi(n - 1, 0)) * 3.0


## A single keycap control.
static func make_cap(key_text: String, size_px: int = 18, on_dark: bool = true) -> Control:
	var cap := KeyCap.new()
	cap.setup(key_text, size_px, on_dark)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return cap


class KeyCap extends Control:
	const UIK = preload("res://game/ui/UITheme.gd")
	var key_text := ""
	var fs := 18
	var on_dark := true
	var _style: StyleBox

	func setup(t: String, size_px: int, dark_bg: bool) -> void:
		key_text = t
		fs = int(size_px * 0.82)
		on_dark = dark_bg
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var f := UIK.font("body")
		var w := f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		custom_minimum_size = Vector2(maxf(w + fs * 0.95, fs * 1.75), fs * 1.7)
		var cap_tex := UIK.tex("keycap")
		if cap_tex != null:
			var st := StyleBoxTexture.new()
			st.texture = cap_tex
			st.texture_margin_left = 12
			st.texture_margin_right = 12
			st.texture_margin_top = 10
			st.texture_margin_bottom = 14
			st.modulate_color = Color(1, 1, 1, 0.95) if on_dark else Color(0.35, 0.3, 0.26, 0.95)
			_style = st
		else:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.08, 0.07, 0.062, 0.88) if on_dark else Color(0.97, 0.94, 0.86, 0.95)
			sb.border_color = Color(0.91, 0.87, 0.78, 0.75) if on_dark else Color(0.1, 0.09, 0.08, 0.8)
			sb.set_border_width_all(1)
			sb.border_width_bottom = 3
			sb.set_corner_radius_all(5)
			sb.shadow_color = Color(0, 0, 0, 0.25)
			sb.shadow_size = 2
			sb.anti_aliasing = true
			_style = sb

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if _style != null:
			draw_style_box(_style, r)
		var f := UIK.font("body")
		var col := UIK.PAPER if on_dark else UIK.INK
		var w := f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var asc := f.get_ascent(fs)
		var desc := f.get_descent(fs)
		var y := (size.y - 3.0 - (asc + desc)) * 0.5 + asc
		draw_string(f, Vector2((size.x - w) * 0.5, y), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

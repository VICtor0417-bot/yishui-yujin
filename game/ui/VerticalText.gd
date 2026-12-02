extends Control
## VerticalText — classical vertical typesetting: characters run top to bottom,
## columns run right to left. Punctuation sits in the upper right of its cell,
## brackets / dashes are turned 90°. `reveal` fades characters in one by one
## (like ink soaking into paper); -1 shows everything.
##
##   const VerticalText = preload("res://game/ui/VerticalText.gd")
##   var v := VerticalText.new()
##   v.setup("风萧萧兮易水寒\n壮士一去兮不复还", 30, "brush", UI.PAPER)
##   add_child(v)          # size is computed by setup(); position it yourself
##   v.reveal = 0.0        # then animate reveal up to v.total_chars()

const UI = preload("res://game/ui/UITheme.gd")

const PUNCT := "，。、；：！？,.;:!?"
const ROTATE := "《》「」『』（）()—…〈〉-~～"

var columns: Array[String] = []
var font_kind := "brush"
var font_size := 30
var color: Color = UI.PAPER
var shadow_color := Color(0, 0, 0, 0.0)
## Vertical advance per character as a multiple of font size.
var advance := 1.12
## Column pitch as a multiple of font size.
var col_pitch := 1.55
## Characters visible (fractional). Negative = all visible.
var reveal := -1.0:
	set(v):
		reveal = v
		queue_redraw()
var softness := 2.2

var _total := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(text: String, size_px: int = 30, kind: String = "brush", col: Color = UI.PAPER) -> Control:
	font_size = size_px
	font_kind = kind
	color = col
	set_text(text)
	return self


func set_text(text: String) -> void:
	columns.clear()
	for part in text.split("\n"):
		columns.append(part)
	_total = 0
	var longest := 0
	for c in columns:
		_total += c.length()
		longest = maxi(longest, c.length())
	var w := float(columns.size()) * font_size * col_pitch - font_size * (col_pitch - 1.0)
	var h := float(longest) * font_size * advance
	custom_minimum_size = Vector2(w, h)
	size = custom_minimum_size
	queue_redraw()


func total_chars() -> int:
	return _total


func _draw() -> void:
	var f := UI.font(font_kind)
	var asc := f.get_ascent(font_size)
	var desc := f.get_descent(font_size)
	var em := float(font_size)
	var idx := 0
	for ci in columns.size():
		var col_text := columns[ci]
		var cx := size.x - em * 0.5 - float(ci) * em * col_pitch
		for i in col_text.length():
			var ch := col_text.substr(i, 1)
			var a := 1.0
			if reveal >= 0.0:
				a = clampf((reveal - float(idx)) / softness, 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a)
			idx += 1
			if a <= 0.0 or ch == " " or ch == "　":
				continue
			var cy := float(i) * em * advance + em * 0.5
			var col := Color(color, color.a * a)
			if PUNCT.contains(ch):
				var ps := int(em * 0.8)
				var pw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, ps).x
				var base := Vector2(cx + em * 0.42 - pw, cy - em * 0.1)
				draw_string(f, base, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, ps, col)
				continue
			var gw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var baseline := cy - (asc + desc) * 0.5 + asc
			var drift := (1.0 - a) * 4.0
			if ROTATE.contains(ch):
				draw_set_transform(Vector2(cx, cy), PI * 0.5, Vector2.ONE)
				var p := Vector2(-gw * 0.5, -(asc + desc) * 0.5 + asc)
				if shadow_color.a > 0.0:
					draw_string(f, p + Vector2(1.5, 1.5), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(shadow_color, shadow_color.a * a))
				draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				continue
			var pos := Vector2(cx - gw * 0.5, baseline - drift)
			if shadow_color.a > 0.0:
				draw_string(f, pos + Vector2(1.5, 1.5), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(shadow_color, shadow_color.a * a))
			draw_string(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)

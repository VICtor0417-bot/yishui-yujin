extends RichTextEffect
## [ink]...[/ink] — characters fade in one by one like ink soaking into paper.
## The owner advances `reveal` (in characters, fractional); characters before
## reveal-1 are fully visible, the current one fades in, later ones are hidden.

var bbcode := "ink"
## Number of characters revealed (fractional). Set very high to show all.
var reveal := 0.0
## How many characters the fade spans.
var softness := 1.6
## Small upward drift of fresh characters (pixels).
var rise := 3.0


func _process_custom_fx(char_fx: CharFXTransform) -> bool:
	var idx := float(char_fx.relative_index)
	var a := clampf((reveal - idx) / softness, 0.0, 1.0)
	if a <= 0.0:
		char_fx.visible = false
		return true
	char_fx.visible = true
	# Fresh ink is darker / denser first, then settles: emulate with alpha ramp
	# and a tiny vertical settle.
	char_fx.color.a *= a * a * (3.0 - 2.0 * a)
	char_fx.offset.y += (1.0 - a) * rise
	return true

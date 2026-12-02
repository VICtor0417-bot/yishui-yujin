extends Control
## PaperCard — a sheet of aged rice paper with a soft ink shadow, deckled
## edges, thin gold rules and an optional calligraphy heading + seal.
## Put your own controls into `content` (same size as the card).
##
##   const PaperCard = preload("res://game/ui/PaperCard.gd")
##   var card := PaperCard.new()
##   card.setup(Vector2(860, 560), "设置", "律")
##   overlay.add_child(card)            # centred on the 1280x720 screen
##   card.content.add_child(my_control)
##   await card.appear()  /  await card.vanish()

const UI = preload("res://game/ui/UITheme.gd")
const InkSeal = preload("res://game/ui/InkSeal.gd")

var card_size := Vector2(800, 520)
var heading := ""
var seal_text := ""
var heading_size := 40
var content: Control
var heading_label: Label
var seal: Control

var _paper: ColorRect


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(sz: Vector2, heading_text: String = "", seal_chars: String = "", opts: Dictionary = {}) -> Control:
	card_size = sz
	heading = heading_text
	seal_text = seal_chars
	heading_size = int(opts.get("heading_size", heading_size))
	var center: bool = bool(opts.get("center", true))
	size = sz
	if center:
		position = ((Vector2(1280, 720) - sz) * 0.5).round()
	pivot_offset = sz * 0.5
	_build(float(opts.get("seed", randf() * 10.0)))
	return self


func _build(seed_v: float) -> void:
	for c in get_children():
		c.queue_free()
	var shadow := UI.panel_rect({"color": Color(0.0, 0.0, 0.0, 0.5), "feather": Vector4(30, 30, 30, 30),
		"seed": seed_v + 1.0, "wash": 0.3})
	shadow.position = Vector2(-22, -10)
	shadow.size = card_size + Vector2(44, 42)
	add_child(shadow)
	_paper = UI.paper_rect({"seed": seed_v, "deckle": 8.0, "age": 0.75})
	_paper.size = card_size
	add_child(_paper)
	# faint ink wash in a corner, like an old stain
	var stain := UI.blot_rect({"color": Color(0.35, 0.3, 0.24, 0.07), "seed": seed_v + 4.0, "soft": 0.4, "rim": 0.2})
	stain.size = Vector2(card_size.y, card_size.y) * 0.9
	stain.position = Vector2(card_size.x - stain.size.x * 0.62, card_size.y - stain.size.y * 0.7)
	add_child(stain)
	var top := UI.rule(card_size.x - 90.0, Color(UI.GOLD, 0.85), 6.0, seed_v + 2.0)
	top.position = Vector2(45, 18)
	add_child(top)
	var bottom := UI.rule(card_size.x - 90.0, Color(UI.GOLD, 0.7), 5.0, seed_v + 3.0)
	bottom.position = Vector2(45, card_size.y - 22)
	add_child(bottom)
	if heading != "":
		heading_label = UI.label(heading, "title", heading_size, UI.INK)
		heading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading_label.position = Vector2(0, 26)
		heading_label.size = Vector2(card_size.x, heading_size * 1.4)
		heading_label.add_theme_font_override("font", UI.spaced("title", 10))
		add_child(heading_label)
	if seal_text != "":
		seal = InkSeal.new()
		seal.setup(seal_text, 46.0, false, {"seed": seed_v + 5.0})
		seal.position = Vector2(card_size.x - 84, 30)
		seal.rotation = deg_to_rad(-3.0)
		add_child(seal)
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.size = card_size
	add_child(content)


func appear(duration: float = 0.28) -> void:
	modulate.a = 0.0
	scale = Vector2(0.965, 0.965)
	position.y += 10.0
	var tw := UI.tween(self)
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, duration)
	tw.tween_property(self, "scale", Vector2.ONE, duration + 0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", position.y - 10.0, duration + 0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	UI.sfx("page_turn", -5.0, randf_range(0.95, 1.05))
	await tw.finished


func vanish(duration: float = 0.18) -> void:
	var tw := UI.tween(self)
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, duration)
	tw.tween_property(self, "scale", Vector2(0.975, 0.975), duration)
	await tw.finished

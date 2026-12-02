extends Control
## InkSeal — a vermilion seal stamp with 1–4 characters cut out in paper colour
## (白文印). Uses res://assets/ui/seal_square.png / seal_round.png when
## available (vermilion only), otherwise the procedural seal shader.
##
##   const InkSeal = preload("res://game/ui/InkSeal.gd")
##   var s := InkSeal.new()
##   s.setup("刺秦", 72.0)
##   add_child(s)
##   s.stamp()          # animated stamp + seal_stamp sfx

const UI = preload("res://game/ui/UITheme.gd")

var text := "印"
var seal_size := 64.0
var round_shape := false
var color: Color = UI.VERMILION
var text_color: Color = UI.PAPER
var font_kind := "title"
var seal_seed := 0.0
var wear := 0.5

var _base: Control
var _labels: Array[Label] = []
var _built := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(seal_text: String, size_px: float = 64.0, round_seal: bool = false, opts: Dictionary = {}) -> Control:
	text = seal_text
	seal_size = size_px
	round_shape = round_seal
	if opts.has("color"):
		color = opts["color"]
	if opts.has("text_color"):
		text_color = opts["text_color"]
	if opts.has("font"):
		font_kind = str(opts["font"])
	seal_seed = float(opts.get("seed", randf() * 10.0))
	wear = float(opts.get("wear", 0.5))
	_build()
	return self


func _ready() -> void:
	if not _built:
		_build()


func _build() -> void:
	_built = true
	for c in get_children():
		c.queue_free()
	_labels.clear()
	custom_minimum_size = Vector2(seal_size, seal_size)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	var t: Texture2D = null
	if color.is_equal_approx(UI.VERMILION):
		t = UI.tex("seal_round" if round_shape else "seal_square")
	if t != null:
		var tr := TextureRect.new()
		tr.texture = t
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.size = size
		tr.flip_h = seal_seed > 5.0
		_base = tr
	else:
		var cr := ColorRect.new()
		cr.color = Color.WHITE
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.size = size
		cr.material = UI.mat("seal", {"color": color, "round_shape": 1.0 if round_shape else 0.0,
			"seed": seal_seed, "wear": wear, "rect_size": size})
		_base = cr
	add_child(_base)
	_layout_text()


func _layout_text() -> void:
	var chars: Array[String] = []
	for i in text.length():
		var ch := text.substr(i, 1)
		if ch.strip_edges() != "":
			chars.append(ch)
	var n := chars.size()
	if n == 0:
		return
	var inset := seal_size * (0.16 if round_shape else 0.12)
	var area := Rect2(Vector2(inset, inset), Vector2(seal_size - inset * 2.0, seal_size - inset * 2.0))
	var cells: Array[Rect2] = []
	if n == 1:
		cells.append(area)
	elif n == 2:
		var h := area.size.y * 0.5
		cells.append(Rect2(area.position, Vector2(area.size.x, h)))
		cells.append(Rect2(area.position + Vector2(0, h), Vector2(area.size.x, h)))
	elif n == 3:
		var h3 := area.size.y / 3.0
		for i in 3:
			cells.append(Rect2(area.position + Vector2(0, h3 * i), Vector2(area.size.x, h3)))
	else:
		# 2x2, read in columns from the right: TR, BR, TL, BL
		var hw := area.size.x * 0.5
		var hh := area.size.y * 0.5
		cells.append(Rect2(area.position + Vector2(hw, 0), Vector2(hw, hh)))
		cells.append(Rect2(area.position + Vector2(hw, hh), Vector2(hw, hh)))
		cells.append(Rect2(area.position, Vector2(hw, hh)))
		cells.append(Rect2(area.position + Vector2(0, hh), Vector2(hw, hh)))
	for i in mini(n, cells.size()):
		var cell := cells[i]
		var fs := int(minf(cell.size.x, cell.size.y) * (0.98 if n > 1 else 0.86))
		var l := UI.label(chars[i], font_kind, fs, text_color)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.position = cell.position - Vector2(0, fs * 0.06)
		l.size = cell.size
		l.material = UI.mat("worn_text", {"wear": wear * 0.9, "seed": seal_seed})
		add_child(l)
		_labels.append(l)


## Animated stamp: drops in large and settles with a small jolt.
func stamp(delay: float = 0.0, sound: bool = true) -> void:
	modulate.a = 0.0
	scale = Vector2.ONE * 1.7
	rotation = deg_to_rad(randf_range(-5.0, 5.0))
	if delay > 0.0:
		await UI.wait(self, delay)
	if not is_inside_tree():
		return
	var tw := UI.tween(self)
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.12)
	tw.tween_property(self, "scale", Vector2.ONE * 0.94, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_property(self, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await UI.wait(self, 0.15)
	if sound:
		UI.sfx("seal_stamp", -2.0, randf_range(0.95, 1.05))

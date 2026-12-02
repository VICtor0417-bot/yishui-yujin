extends Control
## ChapterSelect — 卷目: a paper card listing Game.CHAPTERS. Unlocked chapters
## (index < progress.unlocked) can be chosen; locked ones show as ？？？.
## The right side shows the selected chapter's number, title, subtitle, place
## and a seal, with a looping gameplay preview for unlocked chapters.
## Hidden dev shortcut: F9 unlocks every chapter.
##
##   var cs := ChapterSelect.new()
##   layer.add_child(cs)
##   cs.chosen.connect(func(i): Game.start_chapter(i))
##   await cs.closed            # emitted after chosen too; frees itself

signal chosen(index: int)
signal closed

const UI = preload("res://game/ui/UITheme.gd")
const PaperCard = preload("res://game/ui/PaperCard.gd")
const InkMenu = preload("res://game/ui/InkMenu.gd")
const InkSeal = preload("res://game/ui/InkSeal.gd")
const KeyPrompt = preload("res://game/ui/KeyPrompt.gd")

const CARD := Vector2(1000, 616)
const PREVIEW_SIZE := Vector2(320, 180)
const PREVIEW_COLUMNS := 9
const PREVIEW_FRAMES := 72
const PREVIEW_FPS := 12.0

var _card: PaperCard
var _dim: ColorRect
var _menu: InkMenu
var _detail: Control
var _num: Label
var _name: Label
var _sub: Label
var _place: Label
var _seal: InkSeal
var _preview_frame: Panel
var _preview: TextureRect
var _preview_atlas: AtlasTexture
var _preview_elapsed := 0.0
var _preview_index := -1
var _closing := false
var _shown := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	set_process(false)
	UI.full_rect(self)
	size = Vector2(1280, 720)
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.018, 0.016, 0.66)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full_rect(_dim)
	add_child(_dim)
	_card = PaperCard.new()
	_card.setup(CARD, "卷  目", "", {"seed": 2.2, "heading_size": 40})
	add_child(_card)
	var c := _card.content
	_menu = InkMenu.new()
	_menu.defaults = {"dark": false, "size": 25, "width": 420, "height": 41, "indent": 40, "font": "title"}
	_menu.add_theme_constant_override("separation", 1)
	_menu.position = Vector2(40, 98)
	c.add_child(_menu)
	var div := UI.brush_rect({"fill_color": Color(UI.INK, 0.22), "dry": 0.6, "thickness": 0.3, "taper": 0.9, "seed": 5.5})
	div.rotation = PI * 0.5
	div.position = Vector2(490.0, 100.0)
	div.size = Vector2(430, 6)
	c.add_child(div)
	_build_detail(c)
	var hint := KeyPrompt.new()
	hint.setup("[↑] [↓] / [W] [S] 移动　[Enter] / [J] 启程　[Esc] 返回", 15, UI.INK_GREY, false)
	hint.position = Vector2(0, CARD.y - 62.0)
	hint.size = Vector2(CARD.x, 30)
	c.add_child(hint)
	_fill_menu()
	_menu.moved.connect(_show_detail)
	_menu.activated.connect(_on_activated)
	_menu.cancelled.connect(close)
	var cur := clampi(int(Game.progress.get("current", 0)), 0, Game.CHAPTERS.size() - 1)
	_menu.select_first(cur)
	_dim.modulate.a = 0.0
	var tw := UI.tween(self)
	tw.tween_property(_dim, "modulate:a", 1.0, 0.22)
	_card.appear()


func _unlocked() -> int:
	return clampi(int(Game.progress.get("unlocked", 1)), 1, Game.CHAPTERS.size())


func _fill_menu() -> void:
	var keep := maxi(_menu.index, 0)
	_menu.clear_items()
	var n := _unlocked()
	for i in Game.CHAPTERS.size():
		var ch: Dictionary = Game.CHAPTERS[i]
		var num := str(ch.get("num", ""))
		if num == "":
			num = "尾声"
		var label := "%s　%s" % [num, str(ch.get("name", ""))] if i < n else "%s　？？？" % num
		var b := _menu.add_item(label, str(i))
		if i >= n:
			b.call("set_disabled", true)
	if keep > 0:
		_menu.select_first(mini(keep, n - 1))


func _build_detail(c: Control) -> void:
	_detail = Control.new()
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.position = Vector2(530, 104)
	_detail.size = Vector2(430, 420)
	c.add_child(_detail)
	_num = UI.label("", "brush", 28, UI.VERMILION)
	_num.position = Vector2(0, 0)
	_num.size = Vector2(300, 40)
	_detail.add_child(_num)
	_name = UI.label("", "title", 68, UI.INK)
	_name.position = Vector2(-4, 36)
	_name.size = Vector2(430, 92)
	_detail.add_child(_name)
	var rule := UI.rule(300.0, Color(UI.GOLD, 0.85), 6.0, 7.7)
	rule.position = Vector2(2, 134)
	_detail.add_child(rule)
	_sub = UI.label("", "body", 21, UI.INK_GREY)
	_sub.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_sub.position = Vector2(2, 152)
	_sub.size = Vector2(400, 96)
	_detail.add_child(_sub)
	_place = UI.label("", "body", 19, UI.BLUE_GREY)
	_place.position = Vector2(2, 378)
	_place.size = Vector2(300, 30)
	_detail.add_child(_place)
	_seal = InkSeal.new()
	_seal.setup("序", 92.0, false, {"seed": 3.1})
	_seal.position = Vector2(318, 296)
	_seal.rotation = deg_to_rad(4.0)
	_detail.add_child(_seal)
	_preview_frame = Panel.new()
	_preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge := StyleBoxFlat.new()
	edge.bg_color = Color("#25201c")
	edge.border_color = Color(UI.GOLD, 0.8)
	edge.set_border_width_all(1)
	_preview_frame.add_theme_stylebox_override("panel", edge)
	UI.place(_preview_frame, Vector2(2, 208), Vector2(290, 164))
	_detail.add_child(_preview_frame)
	_preview_frame.hide()
	_preview = TextureRect.new()
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.place(_preview, Vector2(1, 1), Vector2(288, 162))
	_preview_frame.add_child(_preview)


func _load_preview(id: String) -> void:
	_preview.texture = null
	_preview_atlas = null
	_preview_frame.hide()
	set_process(false)
	if id.is_empty():
		return
	var path := "res://assets/ui/chapter_previews/%s.webp" % id
	var sheet: Texture2D
	if FileAccess.file_exists(path):
		var image := Image.new()
		if image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			sheet = ImageTexture.create_from_image(image)
	elif ResourceLoader.exists(path, "Texture2D"):
		sheet = load(path) as Texture2D
	if sheet == null:
		return
	_preview_atlas = AtlasTexture.new()
	_preview_atlas.atlas = sheet
	_preview_atlas.filter_clip = true
	_preview_atlas.region = Rect2(Vector2.ZERO, PREVIEW_SIZE)
	_preview.texture = _preview_atlas
	_preview_index = 0
	_preview_elapsed = 0.0
	_preview_frame.show()
	set_process(true)


func _process(delta: float) -> void:
	_preview_elapsed = fposmod(_preview_elapsed + delta, PREVIEW_FRAMES / PREVIEW_FPS)
	var frame := int(_preview_elapsed * PREVIEW_FPS) % PREVIEW_FRAMES
	if frame == _preview_index:
		return
	_preview_index = frame
	var column := frame % PREVIEW_COLUMNS
	var row := floori(float(frame) / PREVIEW_COLUMNS)
	_preview_atlas.region = Rect2(Vector2(column, row) * PREVIEW_SIZE, PREVIEW_SIZE)


func _show_detail(i: int) -> void:
	if i == _shown:
		return
	_shown = i
	var ch: Dictionary = Game.CHAPTERS[clampi(i, 0, Game.CHAPTERS.size() - 1)]
	var unlocked := i < _unlocked()
	var num := str(ch.get("num", ""))
	_num.text = num if num != "" else "尾声"
	_name.text = str(ch.get("name", "")) if unlocked else "？？？"
	var sub := str(ch.get("subtitle", ""))
	_sub.text = (sub if sub != "" else "风止，烬犹温。") if unlocked else "尚未行至此处。"
	_place.text = "所在　" + UI.place_name(str(ch.get("map_node", ""))) if unlocked else ""
	_load_preview(str(ch.get("id", "")) if unlocked else "")
	_seal.visible = unlocked
	if unlocked:
		_seal.setup(UI.seal_char_for_num(num), 92.0, false, {"seed": 3.1 + float(i)})
	_detail.modulate.a = 0.0
	_detail.position.x = 542.0
	var tw := UI.tween(_detail)
	tw.set_parallel(true)
	tw.tween_property(_detail, "modulate:a", 1.0, 0.25)
	tw.tween_property(_detail, "position:x", 530.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_activated(i: int, _id: String) -> void:
	if _closing or i >= _unlocked():
		return
	UI.sfx("brush_stroke", -3.0)
	chosen.emit(i)
	close()


func _input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_F9:
			Game.progress["unlocked"] = Game.CHAPTERS.size()
			Game.save_progress()
			_shown = -1
			_fill_menu()
			_show_detail(_menu.index)
			UI.sfx("seal_stamp", -2.0)
			get_viewport().set_input_as_handled()
			return
		# keep the menu underneath from reacting to anything while open
		if not (UI.nav_dir(event) != 0 or UI.is_confirm(event) or UI.is_cancel(event)):
			get_viewport().set_input_as_handled()


func close() -> void:
	if _closing:
		return
	_closing = true
	_menu.active = false
	set_process(false)
	var tw := UI.tween(self)
	tw.tween_property(_dim, "modulate:a", 0.0, 0.2)
	await _card.vanish()
	closed.emit()
	queue_free()

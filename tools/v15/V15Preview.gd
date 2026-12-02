extends Node
## v1.5 卷目预览录制：实跑某一章，从 from_sec 起按 12fps 录 72 帧（320x180，9 列），
## 存成 assets/ui/chapter_previews/<id>.webp（ChapterSelect 的循环预览）。
##   godot --path <proj> res://tools/v15/V15Preview.tscn -- ch6 30 --quick [--stage=N]

const COLS := 9
const FRAMES := 72
const FPS := 12.0
const CELL := Vector2i(320, 180)

var _id := "ch1"
var _from := 8.0
var _elapsed := 0.0
var _tap := 0.0
var _press := false
var _acc := 0.0
var _n := 0
var _sheet: Image
var _busy := false
var _steps := 0


func _ready() -> void:
	var pos: Array = []
	for a in OS.get_cmdline_user_args():
		if not str(a).begins_with("--"):
			pos.append(str(a))
	if pos.size() > 0:
		_id = pos[0]
	if pos.size() > 1:
		_from = float(pos[1])
	_sheet = Image.create(CELL.x * COLS, CELL.y * (FRAMES / COLS), false, Image.FORMAT_RGB8)
	Game.save_enabled = false
	Game._reset_progress()
	Game.current_index = maxi(Game.chapter_index_by_id(_id), 0)
	for s in ["yishui_han", "feng_xiaoxiao"]:
		if Game.current_index >= 4:
			Game.unlock_skill(s)
	var ch: Node = load("res://game/story/Chapter.tscn").instantiate()
	add_child(ch)
	await get_tree().process_frame
	# 预览里不要右上角的观影 / 快进按钮
	for b in [ch.get("_speed_button"), ch.get("_cinema_button")]:
		if b is CanvasItem and (b as Node).get_parent() is CanvasLayer:
			((b as Node).get_parent() as CanvasLayer).visible = false


func _process(delta: float) -> void:
	_elapsed += delta
	_tap += delta
	if _tap > 0.5:
		_tap = 0.0
		_press = not _press
		if _press:
			Input.action_press("attack")
			var ev := InputEventAction.new()
			ev.action = "advance"
			ev.pressed = true
			Input.parse_input_event(ev)
		else:
			Input.action_release("attack")
		# v1.6: 一直按右会让荆轲跑出画面（第三章沙岸）——改成左右来回踱步。
		_steps += 1
		var right := (_steps / 3) % 2 == 0
		Input.action_release("move_left" if right else "move_right")
		Input.action_press("move_right" if right else "move_left")
	if _elapsed < _from or _n >= FRAMES:
		return
	_acc += delta
	if _acc >= 1.0 / FPS and not _busy:
		_acc = 0.0
		_grab()


func _grab() -> void:
	_busy = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	_sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i((_n % COLS) * CELL.x, (_n / COLS) * CELL.y))
	_n += 1
	_busy = false
	if _n >= FRAMES:
		var path := ProjectSettings.globalize_path("res://assets/ui/chapter_previews/%s.webp" % _id)
		_sheet.save_webp(path, true, 0.82)
		print("PREVIEW saved ", _id)
		get_tree().quit()

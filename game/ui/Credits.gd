extends CanvasLayer
## Credits — scrolling credits over aged paper with ink mountains, mist and a
## vertical poem. Holding B (the story fast-forward) speeds it up, Esc skips. Frees itself when done.
##
##   var c := preload("res://game/ui/Credits.gd").new()
##   add_child(c)
##   await c.roll()

signal finished

const UI = preload("res://game/ui/UITheme.gd")
const InkSeal = preload("res://game/ui/InkSeal.gd")
const VerticalText = preload("res://game/ui/VerticalText.gd")

const SPEED := 46.0
const ENTRIES := [
	["seal", "易水"],
	["title", "荆 轲"],
	["subtitle", "易 水 余 烬"],
	["gap", 70],
	["quote", "风萧萧兮易水寒，壮士一去兮不复还。"],
	["gap", 110],
	["role", "制  作"],
	["name", "Mr.Draven 汪鼎翊"],
	["name", "Victor Guo 郭展志"],
	["gap", 54],
	["role", "剧情与关卡"],
	["name", "剧情编写 · 章节演出 · 关卡设计"],
	["small", "取材于《史记·刺客列传》，多有演绎"],
	["gap", 54],
	["role", "程  序"],
	["name", "战斗 · 镜头 · 演出 · 界面"],
	["small", "Godot 4 引擎 · GDScript"],
	["gap", 54],
	["role", "音乐与音效"],
	["name", "本作原创 · 程序化生成"],
	["small", "筑、埙、琴、鼓之声，皆以算法合成"],
	["gap", 54],
	["role", "美  术"],
	["name", "易水十四景 · 场景美术 · 团队原画"],
	["small", "角色像素素材见 res://ASSET_CREDITS.md"],
	["gap", 54],
	["role", "字  体"],
	["name", "Ma Shan Zheng · Zhi Mang Xing · LXGW WenKai"],
	["small", "SIL Open Font License 1.1"],
	["name", "崇羲篆體 · 王心怡、季旭昇"],
	["small", "中央研究院小學堂 · CC BY-ND 3.0 TW"],
	["gap", 54],
	["role", "引  擎"],
	["name", "Godot Engine"],
	["small", "MIT License"],
	["gap", 54],
	["role", "引  用"],
	["name", "司马迁《史记·刺客列传》"],
	["gap", 120],
	["quote", "其义或成或不成，然其立意较然，\n不欺其志，名垂后世，岂妄也哉！"],
	["small", "——《史记·刺客列传》太史公曰"],
	["gap", 200],
	["end", "谢谢游玩"],
]

var _root: Control
var _scroll: Control
var _end_y := 0.0
var _y := 0.0
var _running := false
var _skip := false
var _bg_poem: VerticalText
## Title screen has no playback button, so the hint names the B key there.
var show_speed_hint := false


func _init() -> void:
	layer = 50


func _ready() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.size = Vector2(1280, 720)
	add_child(_root)
	var paper := UI.paper_rect({"seed": 8.8, "age": 0.65})
	paper.size = Vector2(1280, 720)
	_root.add_child(paper)
	_add_mountains()
	_scroll = Control.new()
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.size = Vector2(1280, 10)
	_root.add_child(_scroll)
	_build_entries()
	# soft fades at the top and bottom of the scroll area
	var top := UI.panel_rect({"color": Color(0.914, 0.875, 0.784, 0.95), "feather": Vector4(0, 0, 0, 110), "rough": 0.6, "wash": 0.0, "grain": 0.0})
	top.size = Vector2(1280, 130)
	_root.add_child(top)
	var bottom := UI.panel_rect({"color": Color(0.86, 0.81, 0.71, 0.9), "feather": Vector4(0, 100, 0, 0), "rough": 0.6, "wash": 0.0, "grain": 0.0})
	bottom.position = Vector2(0, 610)
	bottom.size = Vector2(1280, 110)
	_root.add_child(bottom)
	_bg_poem = VerticalText.new()
	_bg_poem.setup("风萧萧兮易水寒\n壮士一去兮不复还", 30, "brush", Color(UI.INK, 0.2))
	_bg_poem.position = Vector2(1280.0 - 70.0 - _bg_poem.size.x, 70.0)
	_root.add_child(_bg_poem)
	var hint := preload("res://game/ui/KeyPrompt.gd").new()
	hint.setup("按住 [B] 快进　[Esc] 跳过" if show_speed_hint else "[Esc] 跳过", 15, UI.INK_GREY, false)
	hint.alignment = BoxContainer.ALIGNMENT_END
	hint.position = Vector2(0, 680)
	hint.size = Vector2(1250, 28)
	_root.add_child(hint)
	_root.modulate.a = 0.0


func _add_mountains() -> void:
	# layered ink-wash ridges along the bottom (procedural)
	var ridges := Ridges.new()
	ridges.size = Vector2(1280, 720)
	_root.add_child(ridges)


func _build_entries() -> void:
	var y := 0.0
	for e in ENTRIES:
		var entry: Array = e
		var kind := str(entry[0])
		match kind:
			"gap":
				y += float(entry[1])
			"seal":
				var s := InkSeal.new()
				s.setup(str(entry[1]), 70.0, false, {"seed": 1.3})
				s.position = Vector2(640.0 - 35.0, y)
				_scroll.add_child(s)
				y += 92.0
			"title":
				y += _add_label(str(entry[1]), "title", 110, UI.INK, y, 20)
			"subtitle":
				y += _add_label(str(entry[1]), "brush", 38, UI.INK_GREY, y, 0)
			"quote":
				y += _add_label(str(entry[1]), "title", 32, UI.INK, y, 0)
			"role":
				var r := UI.rule(140.0, Color(UI.GOLD, 0.9), 5.0, y * 0.01)
				r.position = Vector2(640.0 - 70.0, y + 2.0)
				_scroll.add_child(r)
				y += 12.0
				y += _add_label(str(entry[1]), "brush", 27, UI.VERMILION, y, 0)
			"name":
				y += _add_label(str(entry[1]), "body", 25, UI.INK, y, 0)
			"small":
				y += _add_label(str(entry[1]), "body", 17, UI.INK_GREY, y, 0)
			"end":
				_end_y = y
				y += _add_label(str(entry[1]), "title", 84, UI.INK, y, 0)
				var s2 := InkSeal.new()
				s2.setup("终", 52.0, false, {"seed": 4.4})
				s2.position = Vector2(640.0 + 190.0, y - 70.0)
				_scroll.add_child(s2)
	_scroll.size.y = y


func _add_label(t: String, kind: String, fs: int, col: Color, y: float, spacing: int) -> float:
	var l := UI.label(t, kind, fs, col)
	if spacing > 0:
		l.add_theme_font_override("font", UI.spaced(kind, spacing))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lines := t.count("\n") + 1
	var h := float(fs) * 1.45 * float(lines)
	l.position = Vector2(0, y)
	l.size = Vector2(1280, h)
	_scroll.add_child(l)
	return h + 6.0


## Scroll the credits; returns when they are over (or skipped). Frees itself.
func roll() -> void:
	if _running:
		await finished
		return
	_running = true
	_y = 720.0
	_scroll.position.y = _y
	var tw := UI.tween(_root)
	tw.tween_property(_root, "modulate:a", 1.0, 0.9)
	var stop_y := 360.0 - _end_y - 50.0
	var last := Time.get_ticks_usec()
	while is_inside_tree() and not _skip and _y > stop_y:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := clampf(float(now - last) / 1000000.0, 0.0, 0.1)
		last = now
		_y = maxf(stop_y, _y - SPEED * (6.0 if _fast() else 1.0) * dt)
		_scroll.position.y = _y
	if not _skip and is_inside_tree():
		var hold := 0.0
		while is_inside_tree() and not _skip and hold < 4.0:
			await get_tree().process_frame
			var now2 := Time.get_ticks_usec()
			hold += clampf(float(now2 - last) / 1000000.0, 0.0, 0.1) * (4.0 if _fast() else 1.0)
			last = now2
	if is_inside_tree():
		var out := UI.tween(_root)
		out.tween_property(_root, "modulate:a", 0.0, 0.9)
		await out.finished
	finished.emit()
	queue_free()


## v1.6: 字幕跟剧情用同一个快进——章节里是右上角按钮（长按 B），标题页直接按住 B。
func _fast() -> bool:
	return Game.story_speed > 1.0 or (show_speed_hint and (Input.is_physical_key_pressed(KEY_B) or Input.is_action_pressed("fast_forward")))


func _input(event: InputEvent) -> void:
	if not _running:
		return
	if UI.is_cancel(event):
		_skip = true
		UI.sfx("ui_back", -4.0)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
	elif _y <= 360.0 - _end_y - 49.0 and UI.is_advance(event):
		_skip = true
		get_viewport().set_input_as_handled()


## Ink-wash mountains drawn procedurally along the bottom of the credits.
class Ridges extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ridge(base_y: float, amp: float, freq: float, seed_v: float, col: Color) -> void:
		var pts := PackedVector2Array()
		var x := -10.0
		while x <= 1290.0:
			var y := base_y - amp * (0.55 * sin(x * freq + seed_v) + 0.3 * sin(x * freq * 2.3 + seed_v * 1.7) + 0.15 * sin(x * freq * 5.1 + seed_v * 0.3))
			pts.append(Vector2(x, y))
			x += 8.0
		pts.append(Vector2(1290, 730))
		pts.append(Vector2(-10, 730))
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		_ridge(600.0, 70.0, 0.0042, 1.3, Color(0.36, 0.38, 0.4, 0.12))
		_ridge(640.0, 50.0, 0.0061, 4.1, Color(0.24, 0.24, 0.25, 0.14))
		_ridge(690.0, 30.0, 0.009, 2.2, Color(0.12, 0.11, 0.1, 0.18))

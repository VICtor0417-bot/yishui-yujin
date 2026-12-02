extends Control
## CaptionLayer — text that belongs to the picture rather than to a speaker:
## place cards, narration strips, quotes, chapter title cards, vertical poems
## and small toasts (skill learned).
##
##   await layer.caption("燕王喜二十八年 · 秋 · 易水之滨", 4.0, "place")
##   await layer.chapter_card("第一章", "白衣送别", "太子及宾客知其事者，皆白衣冠以送之")
##   await layer.poem(["风萧萧兮易水寒", "壮士一去兮不复还"], 2.6)

const SealNames = preload("res://game/story/ui/SealNames.gd")
const UI = preload("res://game/ui/UITheme.gd")
const InkSeal = preload("res://game/ui/InkSeal.gd")
const VerticalText = preload("res://game/ui/VerticalText.gd")

var _skip := false
var _card_active := false
var _slots := {}  # style -> current caption root


func _ready() -> void:
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if _card_active and UI.is_advance(event):
		_skip = true
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ captions

func caption(text: String, seconds: float = 3.0, style: String = "place") -> void:
	var old = _slots.get(style, null)
	if old != null and is_instance_valid(old):
		(old as Control).queue_free()
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full_rect(root)
	add_child(root)
	_slots[style] = root
	match style:
		"place":
			var l := SealNames.rich_label(text, "brush", 38, UI.PAPER, 6, Color(0.03, 0.03, 0.03, 0.55))
			UI.place(l, Vector2(84, 112), Vector2(1000, 52))
			var strip := UI.panel_rect({"color": Color(0.04, 0.036, 0.032, 0.62), "feather": Vector4(30, 16, 160, 16),
				"seed": 11.0, "wash": 0.2})
			UI.place(strip, Vector2(40, 100), Vector2(float(text.length()) * 38.0 + 240.0, 76))
			root.add_child(strip)
			root.add_child(l)
			var rule := UI.rule(float(text.length()) * 30.0 + 40.0, UI.VERMILION, 6.0, 8.0)
			rule.position = Vector2(84, 164)
			root.add_child(rule)
			UI.set_param(rule, "reveal", 0.0)
			var tw := UI.tween(root)
			tw.tween_method(func(v: float) -> void: UI.set_param(rule, "reveal", v), 0.0, 1.0, 0.7)
		"quote":
			var strip2 := UI.panel_rect({"color": Color(0.03, 0.028, 0.025, 0.7), "feather": Vector4(220, 40, 220, 40),
				"seed": 13.0, "wash": 0.3})
			UI.place(strip2, Vector2(60, 262), Vector2(1160, 150))
			root.add_child(strip2)
			var size := 44 if text.length() <= 22 else 34
			var q := SealNames.rich_label(text, "brush", size, Color(0.96, 0.9, 0.76), 6, Color(0.03, 0.03, 0.03, 0.6))
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			UI.place(q, Vector2(60, 280), Vector2(1160, 110))
			root.add_child(q)
		"hint":
			var h := SealNames.rich_label(text, "body", 22, UI.PAPER_DIM, 4, Color(0.03, 0.03, 0.03, 0.6))
			h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			UI.place(h, Vector2(140, 598), Vector2(1000, 34))
			root.add_child(h)
		_:
			var strip3 := UI.panel_rect({"color": Color(0.04, 0.036, 0.032, 0.68), "feather": Vector4(200, 22, 200, 22),
				"seed": 17.0, "wash": 0.25})
			var w := clampf(float(text.length()) * 28.0 + 300.0, 420.0, 1180.0)
			UI.place(strip3, Vector2((1280.0 - w) * 0.5, 596), Vector2(w, 70))
			root.add_child(strip3)
			var n := SealNames.rich_label(text, "body", 26, Color(0.93, 0.87, 0.72), 4, Color(0.03, 0.03, 0.03, 0.6))
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			UI.place(n, Vector2(50, 602), Vector2(1180, 58))
			root.add_child(n)
	root.modulate.a = 0.0
	var tw2 := UI.tween(root)
	tw2.tween_property(root, "modulate:a", 1.0, 0.6)
	tw2.tween_interval(maxf(seconds - 1.2, 0.2))
	tw2.tween_property(root, "modulate:a", 0.0, 0.6)
	await tw2.finished
	if is_instance_valid(root):
		if _slots.get(style, null) == root:
			_slots.erase(style)
		root.queue_free()


func clear_captions() -> void:
	for k in _slots.keys():
		var c = _slots[k]
		if c != null and is_instance_valid(c):
			(c as Control).queue_free()
	_slots.clear()


# ------------------------------------------------------------------ chapter card

func chapter_card(num: String, title: String, subtitle: String) -> void:
	var root := Control.new()
	UI.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.032, 0.03, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full_rect(bg)
	root.add_child(bg)
	var blot := UI.blot_rect({"color": Color(0.5, 0.47, 0.42, 0.1), "seed": float(title.length()) * 1.7,
		"progress": 0.0, "soft": 0.3})
	UI.place(blot, Vector2(290, 60), Vector2(700, 600))
	root.add_child(blot)
	var seal := InkSeal.new()
	seal.setup(UI.seal_char_for_num(num), 78.0)
	seal.position = Vector2(601, 150)
	root.add_child(seal)
	var num_l := UI.label(num, "brush", 34, UI.GOLD_PALE)
	num_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(num_l, Vector2(0, 250), Vector2(1280, 46))
	root.add_child(num_l)
	var name_l := UI.label(" ".join(title.split("")), "title", 104, UI.PAPER)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(name_l, Vector2(0, 296), Vector2(1280, 150))
	root.add_child(name_l)
	var rule := UI.rule(420.0, UI.VERMILION, 8.0, 21.0)
	rule.position = Vector2(430, 452)
	UI.set_param(rule, "reveal", 0.0)
	UI.set_param(rule, "center_out", 1.0)
	root.add_child(rule)
	var sub_l := UI.label(subtitle, "body", 25, UI.PAPER_DIM)
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(sub_l, Vector2(0, 482), Vector2(1280, 40))
	root.add_child(sub_l)
	for c in [seal, num_l, name_l, sub_l]:
		(c as CanvasItem).modulate.a = 0.0
	_skip = false
	_card_active = true
	Audio.sfx("chapter_gong", -3.0)
	var tw := UI.tween(root)
	tw.set_parallel(true)
	tw.tween_method(func(v: float) -> void: UI.set_param(blot, "progress", v), 0.0, 1.0, 2.4)
	tw.tween_property(num_l, "modulate:a", 1.0, 0.7).set_delay(0.3)
	tw.tween_property(name_l, "modulate:a", 1.0, 1.1).set_delay(0.6)
	tw.tween_method(func(v: float) -> void: UI.set_param(rule, "reveal", v), 0.0, 1.0, 0.9).set_delay(1.2)
	tw.tween_property(sub_l, "modulate:a", 1.0, 0.9).set_delay(1.7)
	tw.tween_property(seal, "modulate:a", 1.0, 0.05).set_delay(1.0)
	seal.stamp(1.0)
	var t := 0.0
	while t < 5.0 and is_inside_tree():
		await get_tree().process_frame
		t += UI.rdelta(get_process_delta_time())
		if _skip and t > 1.0:
			break
	_card_active = false
	if tw.is_valid():
		tw.kill()
	var out := UI.tween(root)
	out.set_parallel(true)
	for c in [seal, num_l, name_l, sub_l, rule, blot]:
		out.tween_property(c, "modulate:a", 0.0, 0.6)
	await out.finished
	root.queue_free()


# ------------------------------------------------------------------ poem

func poem(lines: Array, interval: float = 2.2) -> void:
	var root := Control.new()
	UI.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var n := lines.size()
	var size := 50
	var pitch := 96.0
	var longest := 1
	for l in lines:
		longest = maxi(longest, str(l).length())
	var height := float(longest) * float(size) * 1.12
	var wash := UI.panel_rect({"color": Color(0.03, 0.028, 0.025, 0.6), "feather": Vector4(110, 90, 110, 90),
		"seed": 23.0, "wash": 0.35})
	UI.place(wash, Vector2(640.0 - pitch * float(n) * 0.5 - 150.0, 360.0 - height * 0.5 - 100.0),
		Vector2(pitch * float(n) + 300.0, height + 200.0))
	root.add_child(wash)
	wash.modulate.a = 0.0
	var fade := UI.tween(root)
	fade.tween_property(wash, "modulate:a", 1.0, 0.8)
	var cols: Array = []
	for i in n:
		var v := VerticalText.new()
		v.setup(str(lines[i]), size, "brush", Color(0.97, 0.93, 0.82))
		v.shadow_color = Color(0, 0, 0, 0.55)
		v.position = Vector2(640.0 + pitch * (float(n) * 0.5 - float(i) - 1.0) + (pitch - float(size)) * 0.5,
			360.0 - height * 0.5 + float(i) * 34.0)
		v.reveal = 0.0
		root.add_child(v)
		cols.append(v)
	for i in n:
		var v2: VerticalText = cols[i]
		Audio.sfx("brush_stroke", -8.0, 1.0, 0.06)
		var tw := UI.tween(root)
		tw.tween_property(v2, "reveal", float(v2.total_chars()) + 2.0, interval * 0.8)
		await UI.wait(root, interval)
	await UI.wait(root, 1.4)
	var out := UI.tween(root)
	out.tween_property(root, "modulate:a", 0.0, 0.9)
	await out.finished
	root.queue_free()


# ------------------------------------------------------------------ toast

## Centre-screen flourish, e.g. toast("习得", "易水寒", "寒").
func toast(small: String, big: String, seal_char: String = "", seconds: float = 2.6) -> void:
	var root := Control.new()
	UI.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var strip := UI.panel_rect({"color": Color(0.04, 0.036, 0.032, 0.8), "feather": Vector4(200, 30, 200, 30),
		"seed": 29.0, "wash": 0.3})
	UI.place(strip, Vector2(290, 196), Vector2(700, 130))
	root.add_child(strip)
	var s := UI.label(small, "body", 22, UI.GOLD_PALE)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(s, Vector2(290, 208), Vector2(700, 30))
	root.add_child(s)
	var b := UI.label(big, "title", 58, UI.PAPER)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(b, Vector2(290, 236), Vector2(700, 80))
	root.add_child(b)
	if seal_char != "":
		var seal := InkSeal.new()
		seal.setup(seal_char, 52.0)
		seal.position = Vector2(820, 250)
		root.add_child(seal)
		seal.stamp(0.25)
	root.modulate.a = 0.0
	var tw := UI.tween(root)
	tw.tween_property(root, "modulate:a", 1.0, 0.3)
	tw.tween_interval(maxf(seconds - 0.8, 0.3))
	tw.tween_property(root, "modulate:a", 0.0, 0.5)
	await tw.finished
	root.queue_free()

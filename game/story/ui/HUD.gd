extends Control
## Combat / exploration HUD: player vitals (hp, posture, qi, skills), boss bar,
## objective, hints, tutorial prompts, wave banners, battle counters and small
## world-space health ticks over wounded enemies. Purely a view: the chapter
## runner feeds it and it reads fighters through their public properties.

const SealNames = preload("res://game/story/ui/SealNames.gd")
const UI = preload("res://game/ui/UITheme.gd")
const KeyPrompt = preload("res://game/ui/KeyPrompt.gd")

const HP_POS := Vector2(86, 36)
const HP_SIZE := Vector2(310, 15)
const BOSS_POS := Vector2(470, 58)
const BOSS_SIZE := Vector2(540, 13)
const SKILLS := [["yishui_han", "寒", "skill_1"], ["feng_xiaoxiao", "风", "skill_2"], ["tuqiong", "匕", "skill_3"]]

var player: Node = null
var boss: Node = null
var counter_text := ""
var guide_dir := 0

var _hp_ghost := 1.0
var _boss_ghost := 1.0
var _t := 0.0
var _objective: RichTextLabel
var _objective_mark: ColorRect
var _hint: RichTextLabel
var _hint_tween: Tween
var _banner: RichTextLabel
var _banner_tween: Tween
var _tut: Control
var _tut_tween: Tween
var _tut_prompt: Control
var _tut_note: Label
var _tut_skip: Label
var _counter: Label
var _boss_name: Label
var _skill_keys: Array = []
var _seen := {}
var _font: Font
var _brush: Font
var _alpha := 0.0
var _want := false


func _ready() -> void:
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = Game.font("body")
	_brush = Game.font("brush")
	modulate.a = 0.0
	_objective_mark = UI.rule(26.0, UI.VERMILION, 6.0, 5.0)
	_objective_mark.position = Vector2(34, 147)
	_objective_mark.visible = false
	add_child(_objective_mark)
	_objective = SealNames.rich_label("", "body", 21, UI.PAPER, 4, Color(0.03, 0.03, 0.03, 0.6))
	UI.place(_objective, Vector2(66, 134), Vector2(520, 30))
	add_child(_objective)
	_hint = SealNames.rich_label("", "body", 22, UI.PAPER, 4, Color(0.03, 0.03, 0.03, 0.65))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(_hint, Vector2(140, 640), Vector2(1000, 34))
	_hint.modulate.a = 0.0
	add_child(_hint)
	_banner = SealNames.rich_label("", "brush", 46, Color(0.98, 0.93, 0.8), 8, Color(0.03, 0.03, 0.03, 0.6))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(_banner, Vector2(0, 176), Vector2(1280, 64))
	_banner.modulate.a = 0.0
	add_child(_banner)
	_counter = UI.label("", "brush", 30, UI.GOLD_PALE, 5, Color(0.03, 0.03, 0.03, 0.6))
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(_counter, Vector2(440, 66), Vector2(600, 40))
	add_child(_counter)
	_boss_name = UI.label("", "brush", 29, Color.WHITE, 4, Color(0.03, 0.03, 0.03, 0.8))
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var seal_font := SealNames.name_font()
	if seal_font != null:
		_boss_name.add_theme_font_override("font", seal_font)
	UI.place(_boss_name, Vector2(BOSS_POS.x, BOSS_POS.y - 43), Vector2(BOSS_SIZE.x, 40))
	_boss_name.visible = false
	add_child(_boss_name)
	# Tutorial card.
	_tut = Control.new()
	_tut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(_tut, Vector2(290, 500), Vector2(700, 120))
	_tut.visible = false
	add_child(_tut)
	var panel := UI.panel_rect({"color": Color(0.05, 0.045, 0.04, 0.84), "feather": Vector4(120, 26, 120, 26),
		"seed": 31.0, "wash": 0.25})
	UI.place(panel, Vector2(0, 0), Vector2(700, 120))
	_tut.add_child(panel)
	_tut_note = UI.label("", "body", 19, UI.GOLD_PALE)
	_tut_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(_tut_note, Vector2(0, 14), Vector2(700, 26))
	_tut.add_child(_tut_note)
	_tut_skip = UI.label("长按 Ctrl 跳过", "body", 14, Color(0.9, 0.86, 0.76, 0.4))
	_tut_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(_tut_skip, Vector2(0, 92), Vector2(700, 20))
	_tut.add_child(_tut_skip)
	for s in SKILLS:
		var keys: Array[String] = KeyPrompt.keys_for(str(s[2]), 1)
		_skill_keys.append(keys[0] if not keys.is_empty() else "")


# ------------------------------------------------------------------ feed

func show_hud(on: bool) -> void:
	_want = on


func set_player(p: Node) -> void:
	player = p
	_hp_ghost = 1.0


func set_boss(b: Node) -> void:
	boss = b
	_boss_ghost = 1.0
	_boss_name.visible = b != null
	_counter.position.y = BOSS_POS.y + 26.0 if b != null else 66.0
	if b != null:
		_boss_name.text = SealNames.seal_spelling(str(b.get("display_name")))


func set_objective(text: String) -> void:
	_objective.clear()
	_objective.add_text(text)
	_objective_mark.visible = text != ""


func set_counter(text: String) -> void:
	_counter.text = text


func hint(text: String, seconds: float = 4.0) -> void:
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint.clear()
	_hint.add_text(text)
	_hint_tween = UI.tween(self)
	_hint_tween.tween_property(_hint, "modulate:a", 1.0, 0.3)
	_hint_tween.tween_interval(maxf(seconds, 0.5))
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.5)


func banner(text: String, seconds: float = 2.2) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner.clear()
	_banner.add_text(text)
	_banner.modulate.a = 0.0
	_banner.scale = Vector2(1.08, 1.08)
	_banner.pivot_offset = Vector2(640, 32)
	_banner_tween = UI.tween(self)
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.22)
	_banner_tween.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(maxf(seconds, 0.4))
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.5)


## Show a tutorial prompt ("按住 [guard] 格挡") with an optional note line.
func tutorial(prompt: String, note: String = "") -> void:
	if _tut_prompt != null and is_instance_valid(_tut_prompt):
		_tut_prompt.queue_free()
	var kp := KeyPrompt.new()
	kp.setup(prompt, 26, UI.PAPER, true)
	_tut.add_child(kp)
	kp.position = Vector2(0, 44 if note != "" else 34)
	kp.size = Vector2(700, 40)
	_tut_prompt = kp
	_tut_note.text = note
	_tut.visible = true
	_tut.modulate = Color(1, 1, 1, 0)
	if _tut_tween != null:
		_tut_tween.kill()
	_tut_tween = UI.tween(self)
	_tut_tween.tween_property(_tut, "modulate:a", 1.0, 0.25)


func tutorial_done() -> void:
	if not _tut.visible:
		return
	Audio.sfx("ui_confirm", -6.0)
	if _tut_tween != null:
		_tut_tween.kill()
	_tut_tween = UI.tween(self)
	_tut_tween.tween_property(_tut, "modulate", Color(1.0, 0.9, 0.6, 1.0), 0.12)
	_tut_tween.tween_property(_tut, "modulate", Color(1, 1, 1, 0), 0.4)
	_tut_tween.tween_callback(func() -> void:
		_tut.visible = false
		_tut.modulate = Color(1, 1, 1, 1))


func tutorial_hide() -> void:
	_tut.visible = false


# ------------------------------------------------------------------ draw

func _process(delta: float) -> void:
	var dt := UI.rdelta(delta)
	_t += dt
	for si in SKILLS.size():
		if not _seen.has(si) and Game.has_skill(str(SKILLS[si][0])):
			_seen[si] = _t if _t > 1.0 else -100.0
	_alpha = move_toward(_alpha, 1.0 if _want else 0.0, dt * 3.5)
	modulate.a = _alpha
	visible = _alpha > 0.01
	if _valid(player):
		var r := _ratio(player)
		_hp_ghost = r if r > _hp_ghost else move_toward(_hp_ghost, r, dt * 0.45)
	if _valid(boss):
		var rb := _ratio(boss)
		_boss_ghost = rb if rb > _boss_ghost else move_toward(_boss_ghost, rb, dt * 0.3)
	elif boss != null:
		set_boss(null)
	if visible:
		queue_redraw()


func _valid(n) -> bool:
	return n != null and is_instance_valid(n) and (n as Node).is_inside_tree()


func _ratio(n: Node) -> float:
	var mh := float(n.get("max_hp")) if n.get("max_hp") != null else 1.0
	var h := float(n.get("hp")) if n.get("hp") != null else mh
	return clampf(h / maxf(mh, 0.001), 0.0, 1.0)


func _posture(n: Node) -> float:
	if n.has_method("posture_ratio"):
		return clampf(float(n.call("posture_ratio")), 0.0, 1.0)
	return 0.0


func _bar(pos: Vector2, size: Vector2, ratio: float, ghost: float, col: Color, back_a: float = 0.62) -> void:
	# Brush-like bar: dark wash, trailing damage, fill with a brighter top edge.
	draw_rect(Rect2(pos - Vector2(3, 3), size + Vector2(6, 6)), Color(0.03, 0.028, 0.025, back_a))
	draw_rect(Rect2(pos, size), Color(0.16, 0.14, 0.12, 0.85))
	if ghost > ratio:
		draw_rect(Rect2(pos, Vector2(size.x * ghost, size.y)), Color(0.93, 0.87, 0.74, 0.75))
	var w := size.x * ratio
	if w > 0.5:
		draw_rect(Rect2(pos, Vector2(w, size.y)), col)
		draw_rect(Rect2(pos, Vector2(w, maxf(2.0, size.y * 0.28))), Color(1, 1, 1, 0.16))
		draw_rect(Rect2(pos + Vector2(w - 2.0, 0), Vector2(2.0, size.y)), Color(1, 0.95, 0.85, 0.5))
	draw_rect(Rect2(pos - Vector2(1, 1), size + Vector2(2, 2)), Color(0.75, 0.62, 0.36, 0.5), false, 1.0)


func _posture_bar(center: Vector2, half: float, ratio: float, h: float) -> void:
	# Posture grows from the centre outwards and reddens as it nears breaking.
	draw_rect(Rect2(center - Vector2(half, 0), Vector2(half * 2.0, h)), Color(0.05, 0.045, 0.04, 0.6))
	if ratio <= 0.005:
		return
	var col := Color(0.93, 0.78, 0.36).lerp(Color(0.86, 0.2, 0.14), smoothstep(0.55, 1.0, ratio))
	if ratio > 0.85:
		col = col.lerp(Color(1, 0.9, 0.8), 0.5 + 0.5 * sin(_t * 18.0))
	draw_rect(Rect2(center - Vector2(half * ratio, 0), Vector2(half * 2.0 * ratio, h)), col)
	draw_rect(Rect2(center - Vector2(1, 2), Vector2(2, h + 4)), Color(1, 0.95, 0.85, 0.8))


func _draw() -> void:
	if _valid(player):
		_draw_player()
	if _valid(boss):
		var rb := _ratio(boss)
		_bar(BOSS_POS, BOSS_SIZE, rb, _boss_ghost, Color(0.66, 0.13, 0.11))
		if not ("posture_enabled" in boss) or boss.get("posture_enabled"):
			_posture_bar(BOSS_POS + Vector2(BOSS_SIZE.x * 0.5, BOSS_SIZE.y + 6.0), BOSS_SIZE.x * 0.36, _posture(boss), 5.0)
	_draw_enemy_ticks()
	if guide_dir != 0:
		var a := 0.45 + 0.4 * sin(_t * 4.0)
		var x := 1236.0 if guide_dir > 0 else 44.0
		var d := float(guide_dir)
		var off := sin(_t * 4.0) * 5.0 * d
		var pts := PackedVector2Array([Vector2(x + off - 10.0 * d, 330), Vector2(x + off + 10.0 * d, 360),
			Vector2(x + off - 10.0 * d, 390)])
		draw_polyline(pts, Color(0.95, 0.9, 0.78, a), 4.0, true)


func _draw_player() -> void:
	if not bool(Game.get_flag("hud_vitals", false)) and int(Game.current_index) < 4:
		_objective.position.y = 40.0
		_objective_mark.position.y = 53.0
		return
	var r := _ratio(player)
	# Seal with the hero's name.
	draw_rect(Rect2(30, 30, 44, 44), Color(0.66, 0.13, 0.11, 0.95))
	draw_rect(Rect2(30, 30, 44, 44), Color(0.9, 0.8, 0.6, 0.35), false, 1.0)
	draw_string(_brush, Vector2(35, 64), "轲", HORIZONTAL_ALIGNMENT_CENTER, 34, 32, Color(0.95, 0.9, 0.8))
	var hp_col := Color(0.72, 0.16, 0.13)
	if r < 0.3:
		hp_col = hp_col.lerp(Color(1.0, 0.45, 0.35), 0.5 + 0.5 * sin(_t * 9.0))
	_bar(HP_POS, HP_SIZE, r, _hp_ghost, hp_col)
	if not ("posture_enabled" in player) or player.get("posture_enabled"):
		_posture_bar(HP_POS + Vector2(HP_SIZE.x * 0.5, HP_SIZE.y + 7.0), HP_SIZE.x * 0.5, _posture(player), 4.0)
	# Qi.
	var mq := float(player.get("max_qi")) if player.get("max_qi") != null else 100.0
	var q := float(player.get("qi")) if player.get("qi") != null else 0.0
	var qr := clampf(q / maxf(mq, 0.001), 0.0, 1.0)
	var qpos := HP_POS + Vector2(0, HP_SIZE.y + 17.0)
	var qsize := Vector2(210, 7)
	draw_rect(Rect2(qpos - Vector2(2, 2), qsize + Vector2(4, 4)), Color(0.03, 0.028, 0.025, 0.6))
	var qcol := Color(0.45, 0.72, 0.86)
	if qr >= 0.999:
		qcol = qcol.lerp(Color(1, 1, 1), 0.3 + 0.3 * sin(_t * 7.0))
	draw_rect(Rect2(qpos, Vector2(qsize.x * qr, qsize.y)), qcol)
	draw_rect(Rect2(qpos + Vector2(qsize.x * 0.35, -1), Vector2(1, qsize.y + 2)), Color(1, 1, 1, 0.35))
	# Skills.
	var x := HP_POS.x + 4.0
	var y := HP_POS.y + 62.0
	var any := false
	for i in SKILLS.size():
		var s: Array = SKILLS[i]
		var owned: bool = Game.has_skill(str(s[0]))
		if not owned:
			continue
		any = true
		var fresh := clampf(1.0 - (_t - float(_seen.get(i, -100.0))) / 8.0, 0.0, 1.0)
		if fresh > 0.0:
			var pc := Vector2(x + 16.0, y)
			var pulse := 0.5 + 0.5 * sin(_t * 10.0)
			draw_circle(pc, 26.0 + 8.0 * pulse, Color(1.0, 0.85, 0.45, 0.28 * fresh))
			draw_arc(pc, 24.0 + 10.0 * pulse, 0.0, TAU, 32, Color(1.0, 0.92, 0.6, 0.9 * fresh), 2.5, true)
			draw_string(_font, Vector2(HP_POS.x + 176.0, y + 6.0), "新招式 · 已习得", HORIZONTAL_ALIGNMENT_LEFT, 200, 16, Color(1.0, 0.92, 0.65, fresh))
		var need := mq if i == 2 else 35.0
		var ready := q >= need - 0.01
		var c := Vector2(x + 16.0, y)
		var base := Color(0.08, 0.07, 0.06, 0.8)
		draw_circle(c, 18.0, base)
		var ring := Color(0.45, 0.72, 0.86) if i < 2 else Color(0.86, 0.24, 0.18)
		if not ready:
			ring = Color(0.5, 0.46, 0.4, 0.5)
		elif i == 2:
			ring = ring.lerp(Color(1, 0.9, 0.7), 0.5 + 0.5 * sin(_t * 8.0))
		draw_arc(c, 18.0, 0.0, TAU, 28, ring, 2.0, true)
		draw_string(_brush, c + Vector2(-13, 9), str(s[1]), HORIZONTAL_ALIGNMENT_CENTER, 26, 24,
			Color(0.95, 0.9, 0.8, 1.0 if ready else 0.4))
		draw_string(_font, c + Vector2(-20, 34), str(_skill_keys[i]), HORIZONTAL_ALIGNMENT_CENTER, 40, 13,
			Color(0.9, 0.86, 0.76, 0.7))
		x += 52.0
	_objective.position.y = 134.0 if any else 96.0
	_objective_mark.position.y = _objective.position.y + 13.0


func _draw_enemy_ticks() -> void:
	var xf := get_viewport().get_canvas_transform()
	for f in get_tree().get_nodes_in_group("fighters"):
		if f == player or f == boss or not (f is Node2D):
			continue
		if int(f.get("team")) != 1 or bool(f.get("dead")):
			continue
		var r := _ratio(f)
		if r >= 0.999:
			continue
		var head := 130.0
		if f.has_method("head_height"):
			head = float(f.call("head_height"))
		var p: Vector2 = xf * ((f as Node2D).global_position + Vector2(0, -head - 8.0))
		var w := 56.0
		draw_rect(Rect2(p.x - w * 0.5 - 1.0, p.y - 1.0, w + 2.0, 6.0), Color(0.03, 0.028, 0.025, 0.7))
		draw_rect(Rect2(p.x - w * 0.5, p.y, w * r, 4.0), Color(0.8, 0.2, 0.15, 0.95))

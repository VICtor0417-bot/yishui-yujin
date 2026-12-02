extends Node2D
## 演武场（梦境）——通关后从标题画面进入的自由练习场。
##
## 关卡同款 HUD（血、气、架势、技能、敌方血条、Boss 条），
## 左侧是像练习模式一样的召唤栏：分「我方 / 敌方」两栏，点按钮就召唤。
## 召唤物都是真的 Fighter：有血条、会掉血、会死、有 AI；我方带淡蓝、敌方带淡红。
##
##   F3      清空场上召唤物 + 荆轲回满血
##   Esc     暂停 / 返回标题（暂停菜单的「重试本段」= 清空重来）

const StageScript = preload("res://game/stage/Stage.gd")
const UI = preload("res://game/ui/UITheme.gd")
const HUD_SCRIPT = preload("res://game/story/ui/HUD.gd")
const AIBRAIN = preload("res://game/combat/FighterAI.gd")
const INK_BUTTON = preload("res://game/ui/InkButton.gd")
const INK_SEAL = preload("res://game/ui/InkSeal.gd")
const PLAYER_SHADER = preload("res://game/arena/player_color.gdshader")
const TEAM_TINT = preload("res://game/arena/team_tint.gdshader")

## 背景用「殿变失手」(s13)：几乎空白的淡墨纸色 + 一条地平线，最像梦境。
const BACKDROP := "s13"
const PLAYER_FRAC := 0.30
const SPAWN_GAP := 260.0
const MAX_SUMMONS := 8
const REGEN_PLAYER := 22.0
## 素材：最后一幕（白汀归燕）湖边那棵虬枝老柳，抠出来单独用。
const TREE_ART := "res://assets/arena/dream_tree.png"
const TREE_FRAC := 0.22
const TREE_SCALE := 0.8

const ALLY_INK := Color(0.24, 0.42, 0.62)
const ALLY_WASH := Color(0.55, 0.70, 0.88)
const ENEMY_INK := Color(0.62, 0.24, 0.20)
const ENEMY_WASH := Color(0.90, 0.62, 0.55)

## 召唤按钮用立绘头像（对话立绘本身就是 384×384 方图，裁成小头像正好）。
const AV_WUYANG := "res://assets/dialogue_portraits/秦舞阳/2026-11-28_秦舞阳_原设候行_v02.png"
const AV_KING := "res://assets/dialogue_portraits/秦王/2026-11-28_秦王_俯视余悸_v02.png"
const AV_JINGKE := "res://assets/dialogue_portraits/荆轲/2026-11-28_荆轲_倚柱而笑_v16.png"
const AV_MINION := "res://assets/dialogue_portraits/秦军剑士/2026-11-28_秦军剑士_原设肃立_v02.png"

var stage: Node2D
var player: Node2D
var hud: Control
var _summons: Array = []
var _summon_serial := 0

var _ui_layer: CanvasLayer
var _panel_layer: CanvasLayer
var _mist_layer: CanvasLayer
var _bars_root: Node2D
var _count_label: Label
var _note: Label


func can_pause() -> bool:
	return true


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.026, 0.026, 0.033))
	Game.story_cinema = false
	Game.set_story_speed(1.0)
	Game.set_flag("hud_vitals", true)
	# 演武场里三式都开，不然没得练。
	for sk in ["yishui_han", "feng_xiaoxiao", "tuqiong"]:
		Game.unlock_skill(sk)
	_build_stage()
	_build_mist()
	_spawn_player()
	_build_hud()
	_build_panel()
	Audio.play_music("qin_palace", 1.4)
	Audio.play_ambience("amb_palace")
	Game.ink(false, 1.0)
	Audio.sfx("chapter_gong", -8.0)
	if hud != null:
		hud.call("hint", "点头像召唤陪练 · 我方淡蓝 / 敌方淡红", 6.0)


# ------------------------------------------------------------------ scene

func _build_stage() -> void:
	stage = StageScript.new()
	add_child(stage)
	stage.call("load_backdrop", BACKDROP, {"weather": "none", "intensity": 0.0, "grade": "ink",
		"zoom": 1.5, "camera_x": PLAYER_FRAC, "ambience": "amb_palace"})
	stage.call("set_fog", 0.55)
	stage.call("set_bounds", stage.get("bounds").x, stage.get("bounds").y)
	_build_scenery()
	_bars_root = Node2D.new()
	_bars_root.name = "UnitBars"
	_bars_root.z_index = 180
	stage.add_child(_bars_root)


## 梦境里的一棵老柳（最后一幕白汀归燕湖边那棵，抠图后用）。
func _build_scenery() -> void:
	var tex := load(TREE_ART) as Texture2D
	if tex == null:
		return
	var tree := Sprite2D.new()
	tree.name = "DreamTree"
	tree.texture = tex
	tree.centered = true
	tree.scale = Vector2.ONE * TREE_SCALE
	tree.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tree.z_index = -2
	var gy: float = float(stage.get("ground_y"))
	var x: float = float(stage.call("frac_to_x", TREE_FRAC))
	var th: float = float(tex.get_height()) * TREE_SCALE
	tree.position = Vector2(x, gy - th * 0.5)
	tree.modulate = Color(0.90, 0.90, 0.93, 0.95)
	stage.add_child(tree)


func _spawn_player() -> void:
	player = stage.call("spawn_actor", "jingke", "player", PLAYER_FRAC, {}) as Node2D
	if player == null:
		return
	player.call("set_controllable", true)
	player.set("arena", Vector2(stage.get("bounds").x, stage.get("bounds").y))
	if player.has_method("set_death_floor"):
		player.call("set_death_floor", 1.0)
	player.call("heal", "full")
	# 淡墨背景下，给荆轲提一点色彩（白袍/红带不至于糊进背景）。
	var psp := player.get("sprite") as AnimatedSprite2D
	if psp != null:
		var pm := ShaderMaterial.new()
		pm.shader = PLAYER_SHADER
		psp.material = pm
	var cam: Node = stage.get("camera")
	if cam != null:
		cam.call("focus", player, true)
		cam.call("zoom_to", 1.45, 0.0)


func _build_mist() -> void:
	# 和标题画面同款雾带，再加两层低雾，让殿内“烟雾缭绕”。
	_mist_layer = CanvasLayer.new()
	_mist_layer.layer = 5
	add_child(_mist_layer)
	var bands := [
		[210.0, 230.0, Color(0.94, 0.95, 1.0, 0.40), 5.0, 330.0, 1.7, 1.0],
		[380.0, 260.0, Color(0.92, 0.94, 1.0, 0.32), -8.0, 270.0, 6.1, 1.1],
		[530.0, 210.0, Color(0.90, 0.93, 1.0, 0.28), 11.0, 300.0, 9.4, 1.2],
		[640.0, 160.0, Color(0.86, 0.89, 0.98, 0.20), -14.0, 380.0, 3.3, 0.9],
	]
	for b in bands:
		var spec: Array = b
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = Vector2(0, float(spec[0]))
		r.size = Vector2(1280, float(spec[1]))
		r.material = UI.mat("mist", {"color": spec[2], "rect_size": r.size, "speed": float(spec[3]),
			"scale": float(spec[4]), "seed": float(spec[5]), "density": float(spec[6])})
		_mist_layer.add_child(r)


# ------------------------------------------------------------------ HUD

func _build_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 10
	add_child(_ui_layer)
	hud = HUD_SCRIPT.new()
	_ui_layer.add_child(hud)
	hud.call("set_player", player)
	hud.call("show_hud", true)
	hud.call("set_objective", "演武场 · 梦境试剑处")
	hud.call("banner", "演武场", 2.4)


# ------------------------------------------------------------------ side panel

func _build_panel() -> void:
	_panel_layer = CanvasLayer.new()
	_panel_layer.layer = 15
	add_child(_panel_layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.size = Vector2(1280, 720)
	_panel_layer.add_child(root)

	var panel := UI.paper_rect({"seed": 3.9, "age": 0.62, "deckle": 16.0})
	panel.position = Vector2(14, 164)
	panel.size = Vector2(196, 548)
	root.add_child(panel)

	# 标题 + 「练」印
	var head := UI.label("召　唤", "brush", 25, Color(UI.INK, 0.94))
	head.position = Vector2(10, 6)
	head.size = Vector2(126, 32)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(head)
	var seal := INK_SEAL.new()
	seal.call("setup", "练", 28.0, false, {"seed": 1.7, "wear": 0.35})
	seal.position = Vector2(150, 10)
	panel.add_child(seal)
	var top_rule := UI.rule(168.0, Color(UI.INK, 0.4), 3.0, 2.1)
	top_rule.position = Vector2(14, 40)
	panel.add_child(top_rule)

	# 我方：3 个头像按钮（2 + 1）
	_panel_header(panel, "我　方", 46.0, ALLY_INK, ALLY_WASH)
	_avatar_cell(panel, AV_WUYANG, "秦舞阳", "ally_wuyang", 0, Vector2(14, 74))
	_avatar_cell(panel, AV_KING, "秦　王", "ally_king", 0, Vector2(94, 74))
	_avatar_cell(panel, AV_MINION, "小怪（弓/兵）", "ally_minion", 0, Vector2(14, 154))

	# 敌方：4 个头像按钮（2 × 2）
	_panel_header(panel, "敌　方", 240.0, ENEMY_INK, ENEMY_WASH)
	_avatar_cell(panel, AV_WUYANG, "秦舞阳", "enemy_wuyang", 1, Vector2(14, 268))
	_avatar_cell(panel, AV_KING, "秦　王", "enemy_king", 1, Vector2(94, 268))
	_avatar_cell(panel, AV_JINGKE, "荆轲（敌）", "enemy_jingke", 1, Vector2(14, 348))
	_avatar_cell(panel, AV_MINION, "小怪（弓/兵）", "enemy_minion", 1, Vector2(94, 348))

	# 底部：两个印章按钮 —— 清空 / 回满血
	_seal_button(panel, "清", "清空", "clear", UI.VERMILION, Vector2(18, 426))
	_seal_button(panel, "满", "回满血", "heal", Color(0.26, 0.42, 0.60), Vector2(86, 426))

	_count_label = UI.label("场上 0 / 8", "body", 13, Color(UI.INK, 0.55))
	_count_label.position = Vector2(14, 488)
	_count_label.size = Vector2(168, 18)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_count_label)
	_note = UI.label("Esc 暂停 / 返回标题", "body", 12, Color(UI.INK, 0.45))
	_note.position = Vector2(14, 506)
	_note.size = Vector2(168, 18)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_note)


## 一栏标题：队色色块 + 标题 + 细线 + 很淡的队色底片。
func _panel_header(panel: Control, title: String, y: float, ink: Color, wash: Color) -> void:
	var band := UI.panel_rect({"color": Color(wash.r, wash.g, wash.b, 0.16),
		"feather": Vector4(9, 9, 9, 9), "seed": y * 0.013})
	band.position = Vector2(10, y - 4)
	band.size = Vector2(176, 26)
	panel.add_child(band)
	var gem := ColorRect.new()
	gem.color = Color(ink.r, ink.g, ink.b, 0.92)
	gem.position = Vector2(20, y + 7)
	gem.size = Vector2(8, 8)
	panel.add_child(gem)
	var head := UI.label(title, "brush", 19, ink)
	head.position = Vector2(34, y - 2)
	head.size = Vector2(120, 24)
	panel.add_child(head)
	var line := UI.rule(150.0, Color(ink.r, ink.g, ink.b, 0.32), 2.0, y * 0.07 + 1.0)
	line.position = Vector2(24, y + 22)
	panel.add_child(line)


## 头像按钮：立绘 + 队色细框 + 名字；阵营淡色也印在头像上。
func _avatar_cell(panel: Control, tex_path: String, label: String, id: String, team: int, pos: Vector2) -> void:
	var cell := Control.new()
	cell.position = pos
	cell.size = Vector2(78, 80)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(cell)
	var ink := ALLY_INK if team == 0 else ENEMY_INK
	var frame := ColorRect.new()
	frame.color = Color(ink.r, ink.g, ink.b, 0.55)
	frame.position = Vector2(3, 0)
	frame.size = Vector2(66, 66)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(frame)
	var bg := ColorRect.new()
	bg.color = Color(0.96, 0.94, 0.88, 0.30)
	bg.position = Vector2(4, 1)
	bg.size = Vector2(64, 64)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(bg)
	var tex := load(tex_path) as Texture2D
	var tint := Color(0.90, 0.95, 1.08) if team == 0 else Color(1.08, 0.93, 0.92)
	if tex != null:
		var btn := TextureButton.new()
		btn.texture_normal = tex
		btn.ignore_texture_size = true
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.position = Vector2(4, 1)
		btn.size = Vector2(64, 64)
		btn.modulate = tint
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		# 不抢键盘焦点：否则点过头像后，按空格/回车会反复触发召唤。
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func() -> void: _on_button(id))
		btn.mouse_entered.connect(func() -> void: btn.modulate = tint.lightened(0.18))
		btn.mouse_exited.connect(func() -> void: btn.modulate = tint)
		cell.add_child(btn)
	var name := UI.label(label, "body", 12, Color(UI.INK, 0.85))
	name.position = Vector2(-3, 64)
	name.size = Vector2(84, 16)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(name)


## 印章按钮：「清」/「满」
func _seal_button(panel: Control, ch: String, label: String, id: String, color: Color, pos: Vector2) -> void:
	var wrap := Control.new()
	wrap.position = pos
	wrap.size = Vector2(54, 66)
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_child(wrap)
	var seal := INK_SEAL.new()
	seal.call("setup", ch, 40.0, false, {"color": color, "seed": 2.2 + float(id.length()), "wear": 0.34})
	seal.position = Vector2(2, 0)
	wrap.add_child(seal)
	wrap.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed \
				and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_on_button(id))
	var lb := UI.label(label, "body", 11, Color(UI.INK, 0.7))
	lb.position = Vector2(0, 46)
	lb.size = Vector2(50, 16)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wrap.add_child(lb)


func _on_button(id: String) -> void:
	match id:
		"ally_wuyang":
			_summon(0, "qinwuyang_spar", "秦舞阳")
		"ally_king":
			_summon(0, "qin_king", "秦王")
		"ally_minion":
			_summon_minions(0)
		"enemy_wuyang":
			_summon(1, "qinwuyang_spar", "秦舞阳")
		"enemy_king":
			_summon(1, "qin_king", "秦王")
		"enemy_jingke":
			_summon(1, "jingke", "荆轲（敌）")
		"enemy_minion":
			_summon_minions(1)
		"clear":
			reset_training()
		"heal":
			if player != null and is_instance_valid(player):
				player.call("heal", "full")
			_hint("荆轲回满血。")


## 预览 / 测试用：按 id 直接召唤一次（tools/v17/ArenaShots 用）。
func debug_summon(id: String) -> void:
	_on_button(id)


## 预览 / 测试用：给某一方的第一个召唤物来一点伤害（看血条）。
func debug_damage(team: int, amount: float) -> void:
	for n in _summons:
		if n != null and is_instance_valid(n) and int(n.get("team")) == team and not bool(n.get("dead")):
			n.call("_apply_damage", amount, null)
			return


# ------------------------------------------------------------------ summons

func _summon(team: int, kind: String, label: String) -> Node:
	if player == null or not is_instance_valid(player):
		return null
	if _summons.size() >= MAX_SUMMONS:
		_hint("场上最多 %d 个召唤物，先清一清。" % MAX_SUMMONS)
		return null
	var lo: float = float(stage.get("bounds").x)
	var hi: float = float(stage.get("bounds").y)
	var side := 1.0 if team == 1 else -1.0
	var px: float = player.global_position.x + side * (SPAWN_GAP + randf_range(0.0, 70.0))
	px = clampf(px, lo + 70.0, hi - 70.0)
	var frac: float = float(stage.call("x_to_frac", px))
	var serial := _summon_serial
	_summon_serial += 1
	var id := "summon_%d" % serial
	var node = stage.call("spawn_actor", id, "enemy:" + kind, frac, {"face": -1 if team == 1 else 1})
	if node == null:
		return null
	_configure_unit(node, team, kind, label)
	_summons.append(node)
	Audio.sfx("sword_draw" if team == 1 else "cloth_tear", -8.0, 1.1)
	return node


func _summon_minions(team: int) -> void:
	var kinds := ["qin_crossbow", "qin_sword", "qin_spear"]
	var labels := {"qin_crossbow": "弓手", "qin_sword": "士兵", "qin_spear": "枪兵"}
	for i in 2:
		var k: String = kinds[randi() % kinds.size()]
		_summon(team, k, labels.get(k, "小怪"))


func _configure_unit(node: Node, team: int, kind: String, label: String) -> void:
	node.set("team", team)
	node.set("display_name", label)
	node.set("is_player", false)
	node.set("brain", null)
	node.set("controllable", false)
	node.set("z_index", 0)
	node.set("min_hp", 0.0)
	node.set("death_floor", 0.0)
	node.set("arena", Vector2(float(stage.get("bounds").x) + 40.0, float(stage.get("bounds").y) - 40.0))
	if node.get("ai") == null:
		var ai = AIBRAIN.new()
		ai.call("setup", node)
		node.set("ai", ai)
	# 阵营淡色：我方偏淡蓝，敌方偏淡红。
	var sp := node.get("sprite") as AnimatedSprite2D
	if sp != null:
		var m := ShaderMaterial.new()
		m.shader = TEAM_TINT
		m.set_shader_parameter("tint", Color(0.84, 0.93, 1.10, 1.0) if team == 0 else Color(1.10, 0.90, 0.88, 1.0))
		sp.material = m
	if kind == "qin_king":
		node.call("set_phase", 3)
	if team == 0:
		_add_ally_bar(node)
	else:
		if kind == "qin_king" and hud != null:
			hud.call("set_boss", node)
	if node.has_signal("died"):
		node.connect("died", func(_f = null) -> void: _on_summon_died(node))
	node.call("set_ai", true)
	if node.has_method("face_to") and player != null:
		node.call("face_to", player)


func _add_ally_bar(node: Node) -> void:
	var bar := AllyBar.new()
	bar.fighter = node
	_bars_root.add_child(bar)


func _on_summon_died(node) -> void:
	_summons.erase(node)
	if hud != null and hud.get("boss") == node:
		hud.call("set_boss", null)


func _clear_summons() -> void:
	for node in _summons.duplicate():
		if node != null and is_instance_valid(node):
			if node.has_meta("actor_id"):
				stage.call("remove_actor", str(node.get_meta("actor_id")))
			else:
				(node as Node).queue_free()
	_summons.clear()
	_summon_serial = 0
	if hud != null:
		hud.call("set_boss", null)


func _hint(text: String) -> void:
	if hud != null:
		hud.call("hint", text, 3.0)


func reset_training() -> void:
	_clear_summons()
	if player != null and is_instance_valid(player):
		player.call("heal", "full")
		if player.has_method("stand_down"):
			player.call("stand_down")


## 暂停菜单里的「重试本段」：演武场里就是清空重来。
func retry_checkpoint() -> void:
	reset_training()


# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
	if player != null and is_instance_valid(player):
		if float(player.get("hp")) < float(player.get("max_hp")):
			player.call("heal", REGEN_PLAYER * delta)
	# 掉出数组的召唤物自动清掉（死亡 / 被移除）。
	for i in range(_summons.size() - 1, -1, -1):
		var n = _summons[i]
		if n == null or not is_instance_valid(n) or bool(n.get("dead")):
			_summons.remove_at(i)
	if _count_label != null:
		_count_label.text = "场上 %d / %d" % [_summons.size(), MAX_SUMMONS]


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_F3:
		reset_training()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ ally hp bar

## 我方召唤物头顶的小血条（敌方的由关卡 HUD 的「敌方血条」负责）。
class AllyBar extends Node2D:
	var fighter: Node = null

	func _process(_delta: float) -> void:
		if fighter == null or not is_instance_valid(fighter) or bool(fighter.get("dead")):
			queue_free()
			return
		var head := 130.0
		if fighter.has_method("head_height"):
			head = float(fighter.call("head_height"))
		global_position = (fighter as Node2D).global_position + Vector2(0.0, -head - 10.0)
		queue_redraw()

	func _draw() -> void:
		if fighter == null or not is_instance_valid(fighter):
			return
		var mx := maxf(float(fighter.get("max_hp")), 1.0)
		var r := clampf(float(fighter.get("hp")) / mx, 0.0, 1.0)
		var w := 56.0
		draw_rect(Rect2(-w * 0.5 - 1.0, -1.0, w + 2.0, 6.0), Color(0.03, 0.028, 0.025, 0.7))
		draw_rect(Rect2(-w * 0.5, 0.0, w * r, 4.0), Color(0.36, 0.64, 0.86, 0.95))

extends Node2D
## Chapter runner: interprets a chapter script's command list (see
## res://game/story/ChapterBase.gd and the chapter files) on top of the Stage,
## and directs battles, tutorials, free-roam talk and retries.
##
## Layers: world 0 · stage post 1–3 · HUD 10 · fade 20 · panels / map /
## minigames 30 · captions 40 · dialogue 45 · (pause 100+, transition 120).
##
## Dev: run with `-- --autoplay [chapter_id]` to play every chapter hands-free
## (used by the smoke test), F9 skips to the next chapter.

const FAST_FORWARD_SPEED := 4.0
const StageScript = preload("res://game/stage/Stage.gd")
const DialogueBox = preload("res://game/story/ui/DialogueBox.gd")
const CaptionLayer = preload("res://game/story/ui/CaptionLayer.gd")
const HUDScript = preload("res://game/story/ui/HUD.gd")
const PortraitDirection = preload("res://game/story/PortraitDirection.gd")
const PANEL_PATH := "res://game/stage/panels/InkPanel.gd"
const MAP_PATH := "res://game/story/Map.gd"
const MINIGAME_PATH := "res://game/story/minigames/Minigame.gd"

const SPEAKERS := {
	"jingke": ["荆轲", "jingke"], "qinwuyang": ["秦舞阳", "qinwuyang"], "dan": ["太子丹", "prince_dan"],
	"gaojianli": ["高渐离", "gao_jianli"], "guest": ["宾客", "white_guest_a"], "crowd": ["乡亲", ""],
	"elder": ["老者", "npc_elder"], "child": ["孩童", "npc_child"], "boatman": ["船夫", "npc_boatman"],
	"bandit": ["山匪", "bandit_sword"], "bandit_chief": ["匪首", "bandit_chief"],
	"gate_officer": ["关吏", "npc_qin_official"], "mengjia": ["蒙嘉", "meng_jia"], "king": ["秦王", "qin_king"],
	"herald": ["谒者", "npc_qin_official"], "xiawuju": ["夏无且", "xia_wuju"], "minister": ["群臣", ""],
	"guard": ["卫士", "npc_qin_guard"], "captain": ["卫尉", "qin_captain"], "soldier": ["秦兵", "npc_qin_soldier"],
	"tianguang": ["田光", ""], "fanwuji": ["樊於期", ""], "narrator": ["", ""], "unknown": ["？？？", ""],
}
const TUTORIALS := {
	"move": ["[move_left] [move_right] 移动", 1], "jump": ["[jump] 跳跃", 1], "light": ["[attack] 轻击", 2],
	"combo": ["连按 [attack] 打出三连击", 1], "heavy": ["按住 [attack] 片刻再松开：重击", 1],
	"charge": ["长按 [attack] 蓄满再松开：蓄力斩", 1], "guard": ["按住 [guard] 格挡来袭", 1],
	"parry": ["敌刃将至的一瞬按下 [guard]：弹反", 1], "dodge": ["[dodge] 闪避", 1],
	"perfect_dodge": ["被击中的前一瞬 [dodge]：见切", 1], "skill_1": ["[skill_1] 易水寒", 1],
	"skill_2": ["[skill_2] 风萧萧", 1], "skill_3": ["气满时 [skill_3] 图穷匕见", 1],
	"execute": ["敌人破势时靠近按 [interact] 处决", 1],
}
const ADVANCED_TUTORIALS := {"heavy": "charge", "guard": "parry", "dodge": "perfect_dodge"}
const SKILL_NAMES := {"yishui_han": ["易水寒", "寒"], "feng_xiaoxiao": ["风萧萧", "风"], "tuqiong": ["图穷匕见", "匕"]}
## Ops that only set things up: they do not trigger the automatic reveal after
## a stage change (so the scene is dressed before the black lifts).
const SETUP_OPS := ["spawn", "spawn_near", "despawn", "control", "hud", "letterbox", "call", "music", "music_stop", "ambience",
	"ambience_stop", "weather", "grade", "objective", "face", "anim", "teleport", "flag", "bond", "sfx", "talkable",
	"rage", "heal_player", "checkpoint", "actor_call", "spar_mode", "unlock_skill", "fade_in", "ink_in", "fade_out",
	"ink_out", "stage", "async", "if_flag", "if_bond", "if_choice", "camera"]
const BLOCKING_OPS := ["say", "narrate", "choice", "battle", "wait_zone", "tutorial", "minigame", "panel", "poem",
	"map", "chapter_card"]

var stage: Node2D
var hud: Control
var dialogue: Control
var caption: Control
var chapter: Node
var autoplay := false

var _speed_button: Button
var _cinema_button: Button
var _hud_layer: CanvasLayer
var _fade_layer: CanvasLayer
var _fade: ColorRect
var _fade_tween: Tween
var _mid_layer: CanvasLayer
var _black := true
var _pending_reveal := false
var _epoch := 0
var _finished := false
var _control := false
var _hud_on := false
var _last_choice := -1
var _talkables := {}        # actor id -> commands
var _talked := {}
var _roaming := false
var _talking := false
var _spawn_log := {}        # actor id -> [kind, x_frac, opts]
var _in_battle := false
var _battle_async := 0
var _force_retry := false
var _player_died := false
var _tut_step := ""
var _tut_count := 0
var _completed_advanced_step := ""
var _skip_hold := 0.0
var _player_conn: Node = null
var _low_hp := 0.0
## Dev (screenshot bot): `--quick` wins fights / walk-to zones by itself while
## the cutscenes still play for real; `--stage=N` starts at the N-th "stage"
## command (0-based) of the chapter.
var _quick := false
var _from_stage := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	autoplay = args.has("--autoplay")
	_quick = args.has("--quick")
	for a0 in args:
		if str(a0).begins_with("--stage="):
			_from_stage = int(str(a0).substr(8))
	if autoplay and not Game.has_meta("autoplay_started"):
		# Hands-free run: fresh progress, never saved, from the given chapter id.
		Game.set_meta("autoplay_started", true)
		Game.save_enabled = false
		Game._reset_progress()
		Game.current_index = 0
		for a in args:
			if not str(a).begins_with("--"):
				Game.start_chapter(maxi(Game.chapter_index_by_id(str(a)), 0))
				return
	stage = StageScript.new()
	stage.name = "Stage"
	add_child(stage)
	_hud_layer = _layer(10)
	hud = HUDScript.new()
	_hud_layer.add_child(hud)
	_fade_layer = _layer(20)
	_fade = ColorRect.new()
	_fade.color = Color(0.035, 0.032, 0.03, 1.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade)
	_mid_layer = _layer(30)
	caption = CaptionLayer.new()
	_layer(40).add_child(caption)
	dialogue = DialogueBox.new()
	_layer(45).add_child(dialogue)
	var playback_layer := _layer(50)
	var button_script = preload("res://game/story/ui/PlaybackButton.gd")
	_speed_button = button_script.new()
	playback_layer.add_child(_speed_button)
	_speed_button.toggled.connect(_on_fast_forward_toggled)
	_cinema_button = button_script.new()
	_cinema_button.set("cinema_button", true)
	_cinema_button.button_pressed = Game.story_cinema
	playback_layer.add_child(_cinema_button)
	_cinema_button.toggled.connect(_on_cinema_toggled)
	_set_playback_available(true)
	var entry: Dictionary = Game.chapter()
	var path := str(entry.get("script", ""))
	if autoplay:
		print("AUTOPLAY begin ", entry.get("id", "?"))
	if path == "" or not ResourceLoader.exists(path):
		push_error("Chapter: no script for chapter '%s'" % str(entry.get("id", "?")))
		_finish_missing()
		return
	var script = load(path)
	chapter = (script as Script).new()
	chapter.set("stage", stage)
	chapter.set("cutscene", self)
	chapter.set("hud", hud)
	chapter.set("dialogue", dialogue)
	chapter.set("caption", caption)
	chapter.name = "ChapterScript"
	add_child(chapter)
	var cmds: Array = chapter.call("build")
	if _from_stage > 0:
		var seen := -1
		for i in cmds.size():
			if cmds[i] is Array and not (cmds[i] as Array).is_empty() and str(cmds[i][0]) == "stage":
				seen += 1
				if seen == _from_stage:
					cmds = cmds.slice(i)
					break
	_run_main(cmds)


func _exit_tree() -> void:
	Game.set_story_speed(1.0)


func _on_fast_forward_toggled(on: bool) -> void:
	Game.set_story_speed(FAST_FORWARD_SPEED if on and not Game.story_cinema else 1.0)


func _on_cinema_toggled(on: bool) -> void:
	Game.story_cinema = on
	dialogue.sync_cinema_choice()
	if on:
		_speed_button.call("cancel_fast_forward")
		Game.set_story_speed(1.0)
	elif _in_battle:
		var p := _player()
		if p != null and p.has_method("set_cinema_combat"):
			p.call("set_cinema_combat", false)


func _set_playback_available(on: bool) -> void:
	if _speed_button != null:
		_speed_button.visible = on
		_speed_button.call("sync_fast_forward")


func _layer(index: int) -> CanvasLayer:
	var l := CanvasLayer.new()
	l.layer = index
	add_child(l)
	return l


func _finish_missing() -> void:
	await get_tree().create_timer(0.5).timeout
	Game.goto_title()


func _run_main(cmds: Array) -> void:
	await get_tree().process_frame
	await _run_list(cmds, 0, _epoch, true)
	if not _finished and is_inside_tree():
		_end_chapter("next")


func can_pause() -> bool:
	return not _finished and not Game.transitioning


## Called by the pause menu: restart the current fight, or the chapter.
func retry_checkpoint() -> void:
	if _in_battle:
		_force_retry = true
	else:
		_finished = true
		Game.cancel_slowmo()
		Game.start_chapter(Game.current_index)


func _unhandled_input(event: InputEvent) -> void:
	if not Game.story_cinema and event.is_action_pressed("ui_debug_next") and not _finished:
		_end_chapter("next")
	elif _roaming and not _talking and not Game.story_cinema and event.is_action_pressed("interact"):
		var id := _nearest_talkable()
		if id != "":
			get_viewport().set_input_as_handled()
			_talk(id)


# ------------------------------------------------------------------ helpers

func _alive() -> bool:
	return is_inside_tree() and not _finished


func _wait(seconds: float) -> void:
	if seconds <= 0.0 or not is_inside_tree():
		return
	if autoplay:
		seconds = minf(seconds, 0.05)
	await get_tree().create_timer(seconds, false).timeout


func _actor(id) -> Node:
	if not (id is String):
		return null
	return stage.get_actor(str(id))


func _player() -> Node:
	var p = stage.player
	if p != null and is_instance_valid(p):
		return p
	return null


func _x(frac) -> float:
	return stage.frac_to_x(float(frac))


func _arg(cmd: Array, i: int, fallback = null):
	return cmd[i] if i < cmd.size() else fallback


func _fade_to(alpha: float, time: float) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_black = alpha > 0.5
	if autoplay:
		time = minf(time, 0.05)
	if time <= 0.0:
		_fade.color.a = alpha
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "color:a", alpha, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _fade_tween.finished


func _reveal_if_pending() -> void:
	if _pending_reveal:
		_pending_reveal = false
		_fade_to(0.0, 0.9)


func _set_control(on: bool) -> void:
	_control = on
	var p := _player()
	if p == null:
		return
	if p.has_method("set_controllable"):
		p.call("set_controllable", on)
	if not _in_battle:
		if on and "arena" in p:
			p.set("arena", Vector2(stage.bounds.x, stage.bounds.y))
		# The companion tags along while the player roams.
		for id in stage.actors.keys():
			var a := _actor(id)
			if a != null and str(a.get_meta("kind", "")).begins_with("ally:") and a.has_method("set_ai"):
				a.call("set_ai", on)
				if not on and a.has_method("stop_moving"):
					a.call("stop_moving")


func _hook_player() -> void:
	var p := _player()
	hud.set_player(p)
	if p == null or p == _player_conn:
		return
	_player_conn = p
	if p.has_signal("action"):
		p.connect("action", _on_player_action)
	if p.has_signal("died"):
		p.connect("died", _on_player_died)


func _on_player_action(action_name: String) -> void:
	if _tut_step == "":
		return
	if action_name == ADVANCED_TUTORIALS.get(_tut_step, ""):
		_completed_advanced_step = action_name
		_tut_count += 1
	elif action_name == _tut_step:
		_tut_count += 1


func _on_player_died(_f = null) -> void:
	_player_died = true


func _speaker(id: String, opts: Dictionary, line: String) -> Array:
	var info: Array = SPEAKERS.get(id, [id, ""])
	var name_s := str(opts.get("name", info[0]))
	var ppath := str(opts.get("portrait", ""))
	if ppath == "":
		var expression := str(opts.get("expression", ""))
		if expression == "":
			expression = PortraitDirection.expression(str(Game.chapter().get("id", "")), stage.backdrop_id, name_s, line)
		ppath = SpriteLib.portrait_path(name_s, expression)
	var sid := str(info[1])
	if opts.has("name"):
		sid = ""
	if ppath == "" and sid != "" and SpriteLib.has(sid):
		var p := str(SpriteLib.info(sid).get("portrait", ""))
		if p != "":
			ppath = p if p.begins_with("res://") else "res://assets/characters/%s/%s" % [sid, p]
	return [name_s, SpriteLib.texture(ppath)]


func _process(delta: float) -> void:
	if stage == null or hud == null:
		return
	# Roaming prompt.
	if _roaming and not _talking and _control and not Game.story_cinema:
		var id := _nearest_talkable()
		if id != "":
			stage.show_prompt(_actor(id), "%s 交谈" % Game.key_hint("interact"))
		else:
			stage.hide_prompt()
	# Heartbeat edge when the hero is nearly spent.
	var p := _player()
	var want := 0.0
	if p != null and _hud_on and p.get("max_hp") != null:
		var r := float(p.get("hp")) / maxf(float(p.get("max_hp")), 1.0)
		if r < 0.3 and r > 0.0:
			want = (0.3 - r) / 0.3 * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.006))
	_low_hp = move_toward(_low_hp, want, delta * 2.0)
	stage.set_pulse(_low_hp)


# ------------------------------------------------------------------ interpreter

func _run_list(cmds: Array, depth: int, epoch: int, main: bool = false) -> void:
	for i in cmds.size():
		if not _alive():
			return
		if not main and epoch != _epoch and depth > 0 and _is_async_stale(epoch):
			return
		var c = cmds[i]
		if not (c is Array) or (c as Array).is_empty():
			continue
		var cmd: Array = c
		if str(cmd[0]) == "stage":
			await _cmd_stage(cmd, cmds, i)
			epoch = _epoch
			continue
		await _exec(cmd, depth)


var _async_epochs := {}
func _is_async_stale(epoch: int) -> bool:
	return epoch != _epoch


func _run_async(cmds: Array, depth: int) -> void:
	var epoch := _epoch
	var in_battle_next := true
	for c in cmds:
		if not _alive() or epoch != _epoch:
			return
		if not (c is Array) or (c as Array).is_empty():
			continue
		await _exec(c as Array, depth + 1, true)
	if in_battle_next:
		pass


func _exec(cmd: Array, depth: int, is_async: bool = false) -> void:
	var op := str(cmd[0])
	if autoplay and BLOCKING_OPS.has(op) and op != "say" and op != "narrate":
		print("AUTOPLAY op ", op, " ", str(cmd[1]).left(90) if cmd.size() > 1 else "")
	if not SETUP_OPS.has(op):
		_reveal_if_pending()
	match op:
		"stage":
			await _cmd_stage(cmd, [], 0)
		# ------------------------------------------------------ scene & look
		"fade_out", "ink_out":
			await _fade_to(1.0, float(_arg(cmd, 1, 1.0)))
		"fade_in", "ink_in":
			_pending_reveal = false
			await _fade_to(0.0, float(_arg(cmd, 1, 1.0)))
		"weather":
			stage.set_weather(str(cmd[1]), float(_arg(cmd, 2, 1.0)))
		"grade":
			stage.set_grade(str(cmd[1]), float(_arg(cmd, 2, 1.0)))
		"letterbox":
			stage.letterbox(bool(cmd[1]))
		"control":
			_set_control(bool(cmd[1]))
		"hud":
			_hud_on = bool(cmd[1])
			hud.show_hud(_hud_on)
		"rage":
			var p := _player()
			if p != null and p.has_method("set_rage"):
				p.call("set_rage", bool(cmd[1]))
		"flash":
			var col := Color(str(_arg(cmd, 1, "#ffffff")))
			Game.flash(col, float(_arg(cmd, 2, 0.15)))
		"shake":
			Game.shake(float(_arg(cmd, 1, 0.4)))
		"slowmo":
			if not autoplay:
				Game.slowmo(float(cmd[1]), float(cmd[2]))
		"camera":
			await _cmd_camera(cmd[1])
		# ------------------------------------------------------ actors
		"spawn":
			_cmd_spawn(cmd)
		# v1.7: 在某个角色旁边（偏移 offset_px）生成角色/道具，用于演员位置不定的剧情：
		#   ["spawn_near", "bag", "prop:medicine_bag", "jingke", -26.0, {"y_offset": -60.0}]
		"spawn_near":
			var near := _actor(str(cmd[3]))
			if near != null and near is Node2D:
				var nx: float = (near as Node2D).global_position.x + float(_arg(cmd, 4, 0.0))
				_cmd_spawn(["spawn", str(cmd[1]), str(cmd[2]), stage.x_to_frac(nx), _arg(cmd, 5, {})])
		"despawn":
			_spawn_log.erase(str(cmd[1]))
			_talkables.erase(str(cmd[1]))
			stage.remove_actor(str(cmd[1]))
		"move", "run":
			var a := _actor(cmd[1])
			if a != null:
				var speed := float(_arg(cmd, 3, 140.0 if op == "move" else 320.0))
				if autoplay:
					speed *= 12.0
				var fn := "run_to" if op == "run" and a.has_method("run_to") else "walk_to"
				if a.has_method(fn):
					if bool(_arg(cmd, 4, true)):
						await a.call(fn, _x(cmd[2]), speed)
					else:
						a.call(fn, _x(cmd[2]), speed)
		# v1.7: 追到另一个角色身边（保持 gap 像素间距，不换位、不瞬移），
		#   ["chase", "jingke", "king", 420.0, 26.0]
		"chase":
			var chaser := _actor(str(cmd[1]))
			var prey := _actor(str(cmd[2]))
			if chaser != null and prey != null and chaser is Node2D and prey is Node2D:
				var gap := float(_arg(cmd, 4, 26.0))
				var cx: float = (chaser as Node2D).global_position.x
				var tx: float = (prey as Node2D).global_position.x
				var side := 1.0 if cx >= tx else -1.0
				var fn2 := "run_to" if chaser.has_method("run_to") else "walk_to"
				if chaser.has_method(fn2) and absf(cx - tx) > gap + 8.0:
					var spd := float(_arg(cmd, 3, 380.0))
					if autoplay:
						spd *= 12.0
					await chaser.call(fn2, tx + side * gap, spd)
		"teleport":
			var a2 := _actor(cmd[1])
			if a2 != null:
				if a2.has_method("teleport"):
					a2.call("teleport", _x(cmd[2]))
				elif a2 is Node2D:
					(a2 as Node2D).global_position.x = _x(cmd[2])
		"face":
			var a3 := _actor(cmd[1])
			if a3 != null:
				stage.face_actor(a3, cmd[2])
		"anim":
			var a4 := _actor(cmd[1])
			if a4 != null:
				stage.play_actor_anim(a4, str(cmd[2]), bool(_arg(cmd, 3, false)))
		"emote":
			var a5 := _actor(cmd[1])
			if a5 != null:
				stage.emote(a5, str(cmd[2]))
				await _wait(0.6)
		"fade_actor":
			var a6 := _actor(cmd[1])
			if a6 != null:
				var t := float(_arg(cmd, 3, 0.8))
				if a6.has_method("fade_to"):
					await a6.call("fade_to", float(cmd[2]), 0.02 if autoplay else t)
				elif a6 is CanvasItem:
					(a6 as CanvasItem).modulate.a = float(cmd[2])
		"jump":
			var a7 := _actor(cmd[1])
			if a7 != null and a7.has_method("jump"):
				await a7.call("jump")
		"actor_call":
			var a8 := _actor(cmd[1])
			var method := str(cmd[2])
			if a8 != null and a8.has_method(method):
				await a8.callv(method, cmd.slice(3))
		"spar_mode":
			var a9 := _actor(cmd[1])
			if a9 != null and a9.has_method("set_training_mode"):
				a9.call("set_training_mode", str(cmd[2]))
		"heal_player":
			var p2 := _player()
			if p2 != null and p2.has_method("heal"):
				p2.call("heal", cmd[1])
		# ------------------------------------------------------ dialogue & text
		"say":
			await _cmd_say(cmd, is_async)
		"narrate":
			var nopts: Dictionary = _arg(cmd, 2, {})
			if autoplay:
				pass
			elif is_async or nopts.has("auto"):
				dialogue.bark("", str(cmd[1]), float(nopts.get("auto", 2.6)))
				await _wait(float(nopts.get("auto", 2.6)))
			else:
				await dialogue.narrate(str(cmd[1]), str(nopts.get("style", "normal")))
		"choice":
			await _cmd_choice(cmd)
		"caption":
			var secs := float(_arg(cmd, 2, 3.0))
			if autoplay:
				secs = 0.3
			if bool(_arg(cmd, 4, false)):
				await caption.caption(str(cmd[1]), secs, str(_arg(cmd, 3, "place")))
			else:
				caption.caption(str(cmd[1]), secs, str(_arg(cmd, 3, "place")))
		"hint":
			hud.hint(str(cmd[1]), float(_arg(cmd, 2, 4.0)))
			if not _hud_on:
				caption.caption(str(cmd[1]), float(_arg(cmd, 2, 4.0)), "hint")
		"objective":
			hud.set_objective(str(cmd[1]))
		"chapter_card":
			var e: Dictionary = Game.chapter()
			var num := str(_arg(cmd, 1, e.get("num", "")))
			var title := str(_arg(cmd, 2, e.get("name", "")))
			var sub := str(_arg(cmd, 3, e.get("subtitle", "")))
			if not autoplay:
				await caption.chapter_card(num, title, sub)
		"poem":
			var po: Dictionary = _arg(cmd, 2, {})
			await caption.poem(cmd[1], 0.05 if autoplay else float(po.get("interval", 2.2)))
		"panel":
			await _cmd_panel(str(cmd[1]), float(_arg(cmd, 2, 4.0)))
		"map":
			await _cmd_map(cmd)
		"minigame":
			Game.cancel_story_fast_forward()
			_set_playback_available(false)
			await _cmd_minigame(str(cmd[1]), _arg(cmd, 2, {}))
			_set_playback_available(true)
		# ------------------------------------------------------ audio
		"music":
			Audio.play_music(str(cmd[1]), float(_arg(cmd, 2, 1.5)), float(_arg(cmd, 3, 0.0)))
		"music_stop":
			Audio.stop_music(float(_arg(cmd, 1, 1.5)))
		"ambience":
			Audio.play_ambience(str(cmd[1]), float(_arg(cmd, 2, 2.0)), float(_arg(cmd, 3, 0.0)))
		"ambience_stop":
			Audio.stop_ambience(float(_arg(cmd, 1, 2.0)))
		"sfx":
			Audio.sfx(str(cmd[1]), float(_arg(cmd, 2, 0.0)))
		# ------------------------------------------------------ flow
		"wait":
			await _wait(float(cmd[1]))
		"wait_zone":
			_set_playback_available(false)
			await _cmd_wait_zone(cmd)
			_set_playback_available(true)
		"talkable":
			_talkables[str(cmd[1])] = cmd[2]
		"battle":
			_set_playback_available(false)
			await _cmd_battle(cmd[1])
			_set_playback_available(true)
		"tutorial":
			_set_playback_available(false)
			await _cmd_tutorial(str(cmd[1]), str(_arg(cmd, 2, "")))
			_set_playback_available(true)
		"unlock_skill":
			var sid := str(cmd[1])
			var had: bool = Game.has_skill(sid)
			Game.unlock_skill(sid)
			if not had and not autoplay:
				var nm: Array = SKILL_NAMES.get(sid, [sid, ""])
				Audio.sfx("seal_stamp", -4.0)
				caption.toast("习得", str(nm[0]), str(nm[1]))
		"flag":
			Game.set_flag(str(cmd[1]), _arg(cmd, 2, true))
		"bond":
			Game.add_bond(int(cmd[1]))
		"if_flag":
			var v = Game.get_flag(str(cmd[1]), null)
			var want = cmd[2]
			var ok: bool = (typeof(v) == typeof(want) and v == want) or (v != null and str(v) == str(want))
			if v == null and want is bool and not bool(want):
				ok = true
			await _run_list(cmd[3] if ok else _arg(cmd, 4, []), depth + 1, _epoch, true)
		"if_bond":
			await _run_list(cmd[2] if Game.bond() >= int(cmd[1]) else _arg(cmd, 3, []), depth + 1, _epoch, true)
		"if_choice":
			await _run_list(cmd[2] if _last_choice == int(cmd[1]) else _arg(cmd, 3, []), depth + 1, _epoch, true)
		"async":
			_run_async(cmd[1], depth)
		"call":
			var m := str(cmd[1])
			if chapter != null and chapter.has_method(m):
				await chapter.callv(m, cmd.slice(2))
			else:
				push_warning("Chapter: chapter script has no method '%s'" % m)
		"checkpoint":
			Game.save_progress()
		"goto_chapter":
			_end_chapter("chapter", str(cmd[1]))
		"next_chapter":
			_end_chapter("next")
		"goto":
			_end_chapter("scene", str(cmd[1]))
		_:
			push_warning("Chapter: unknown op '%s'" % op)


func _end_chapter(kind: String, target: String = "") -> void:
	if _finished:
		return
	_finished = true
	_set_control(false)
	Game.cancel_slowmo()
	stage.hide_prompt()
	Game.save_progress()
	if autoplay:
		print("AUTOPLAY done ", Game.chapter().get("id", "?"))
		var only := ""
		for a in OS.get_cmdline_user_args():
			if not str(a).begins_with("--"):
				only = str(a)
		if kind == "scene" or only != "" or Game.current_index + 1 >= Game.CHAPTERS.size():
			print("AUTOPLAY finished")
			get_tree().quit(0)
			return
	match kind:
		"chapter":
			Game.start_chapter(maxi(Game.chapter_index_by_id(target), 0))
		"scene":
			Game.story_cinema = false
			Game.progress.current = 0
			Game.save_progress()
			Game.goto_scene(target)
		_:
			Game.complete_chapter()


# ------------------------------------------------------------------ stage

func _cmd_stage(cmd: Array, list: Array, index: int) -> void:
	if not _black:
		await _fade_to(1.0, 0.45)
	_epoch += 1
	_talkables.clear()
	_talked.clear()
	_spawn_log.clear()
	_roaming = false
	stage.hide_prompt()
	caption.clear_captions()
	hud.set_boss(null)
	hud.set_counter("")
	stage.clear_actors()
	_player_conn = null
	var opts: Dictionary = _arg(cmd, 2, {})
	stage.load_backdrop(str(cmd[1]), opts)
	_control = false
	# Does the script lift the black itself before anything is said?
	var explicit := false
	for j in range(index + 1, mini(list.size(), index + 60)):
		var c = list[j]
		if not (c is Array) or (c as Array).is_empty():
			continue
		var op := str((c as Array)[0])
		if op == "fade_in" or op == "ink_in":
			explicit = true
			break
		if BLOCKING_OPS.has(op) or op == "stage":
			break
	_pending_reveal = not explicit


func _cmd_spawn(cmd: Array) -> void:
	var id := str(cmd[1])
	var kind := str(cmd[2])
	var opts: Dictionary = _arg(cmd, 4, {})
	_spawn_log[id] = [kind, float(cmd[3]), opts]
	var node: Node = stage.spawn_actor(id, kind, float(cmd[3]), opts)
	if kind == "player":
		# v1.5: 剑已在殿前解下——第六、七章荆轲手里只有那把匕首。
		if str(Game.chapter().get("id", "")) in ["ch6", "ch7"] and node.has_method("set_weapon"):
			node.call("set_weapon", "dagger")
		_hook_player()
		if node.has_method("set_controllable"):
			node.call("set_controllable", false)
	if node != null and "arena" in node and not _in_battle:
		node.set("arena", Vector2(stage.art_rect.position.x - 400.0, stage.art_rect.end.x + 400.0))
	# Outside combat nobody stands around with a drawn weapon.
	if node != null and node.has_method("set_stance"):
		var peaceful := not _in_battle and not kind.begins_with("enemy") and not kind.begins_with("spar")
		node.call("set_stance", str(opts.get("stance", "calm" if peaceful else "")))
		if bool(opts.get("stance_lock", false)):
			node.set_meta("stance_lock", true)


func _set_stance_all(s: String, only_friends: bool = false) -> void:
	for id in stage.actors.keys():
		var a := _actor(id)
		if a == null or not a.has_method("set_stance") or a.has_meta("stance_lock"):
			continue
		if only_friends and str(a.get_meta("kind", "")).begins_with("enemy"):
			continue
		if str(a.get("stance")) == "carry" or (s == "calm" and str(a.get("stance")) == "unarmed"):
			continue
		# bystanders who were disarmed (palace scenes, the fallen boy) stay disarmed
		if str(a.get("stance")) == "unarmed" and a.get("is_player") != true:
			continue
		a.call("set_stance", s)


func _cmd_camera(o: Dictionary) -> void:
	var t := float(o.get("time", 0.0))
	if autoplay:
		t = minf(t, 0.05)
	var wait_it := bool(o.get("wait", true))
	var cam = stage.camera
	if o.has("zoom"):
		cam.zoom_to(float(o["zoom"]), t)
	if o.has("follow") and o["follow"] != null:
		var a := _actor(o["follow"])
		if a is Node2D:
			cam.frame_node = null
			cam.focus(a as Node2D, t <= 0.0)
		if wait_it:
			await _wait(minf(t, 0.6))
		return
	if o.has("x"):
		cam.frame_node = null
		if wait_it:
			await cam.pan_to(_x(o["x"]), t)
		else:
			cam.pan_to(_x(o["x"]), t)
	elif o.has("zoom") and wait_it:
		await _wait(t)


# ------------------------------------------------------------------ dialogue

func _cmd_say(cmd: Array, is_async: bool) -> void:
	var opts: Dictionary = _arg(cmd, 3, {})
	var who: Array = _speaker(str(cmd[1]), opts, str(cmd[2]))
	var style := str(opts.get("style", "normal"))
	if autoplay:
		return
	if is_async or _in_battle or opts.has("auto"):
		var secs := float(opts.get("auto", 2.2))
		dialogue.bark(str(who[0]), str(cmd[2]), secs, style)
		await _wait(secs)
		return
	if style == "shout":
		Game.shake(0.18)
	await dialogue.say(str(who[0]), str(cmd[2]), who[1], style)


func _cmd_choice(cmd: Array) -> void:
	var options: Array = cmd[2]
	var labels: Array = []
	for o in options:
		labels.append(str((o as Array)[0]))
	var index := 0
	if not autoplay:
		var was := _control
		_set_control(false)
		index = await dialogue.choose(str(cmd[1]), labels)
		if was:
			_set_control(true)
	_last_choice = index
	var effect := str((options[index] as Array)[1])
	for part in effect.split(";", false):
		var e := part.strip_edges()
		if e.begins_with("bond"):
			Game.add_bond(int(e.substr(4)))
		elif e.begins_with("flag:"):
			var body := e.substr(5)
			var eq := body.find("=")
			if eq < 0:
				Game.set_flag(body.strip_edges(), true)
			else:
				Game.set_flag(body.substr(0, eq).strip_edges(), body.substr(eq + 1).strip_edges())


# ------------------------------------------------------------------ set pieces

func _cmd_panel(pid: String, seconds: float) -> void:
	if not ResourceLoader.exists(PANEL_PATH):
		await _wait(seconds * 0.5)
		return
	var p: Control = load(PANEL_PATH).new()
	_mid_layer.add_child(p)
	await p.call("play", pid, 0.4 if autoplay else seconds)
	if is_instance_valid(p):
		p.queue_free()


func _cmd_map(cmd: Array) -> void:
	if not ResourceLoader.exists(MAP_PATH):
		return
	var m: Control = load(MAP_PATH).new()
	m.set("auto_select", false)
	_mid_layer.add_child(m)
	if autoplay:
		_tap_advance(1.3)
	await m.call("play_journey", str(cmd[1]), str(cmd[2]), _arg(cmd, 3, {}))
	if is_instance_valid(m):
		m.queue_free()


func _tap_advance(delay: float) -> void:
	await get_tree().create_timer(delay, true, false, true).timeout
	for i in 3:
		Input.action_press("advance")
		await get_tree().process_frame
		Input.action_release("advance")
		await get_tree().process_frame


func _cmd_minigame(id: String, opts: Dictionary) -> void:
	var success := true
	if ResourceLoader.exists(MINIGAME_PATH):
		var was := _control
		_set_control(false)
		var g: Control = load(MINIGAME_PATH).call("create", id, opts)
		if g != null:
			_mid_layer.add_child(g)
			if autoplay:
				await get_tree().create_timer(0.4).timeout
			else:
				success = bool(await g.finished)
			if is_instance_valid(g):
				g.queue_free()
		if was:
			_set_control(true)
	Game.set_flag("last_minigame", success)
	if id == "qte":
		Game.set_flag("last_qte", success)
	elif id == "calm" and not success:
		Game.set_flag("wuyang_trembled", true)


# ------------------------------------------------------------------ roaming

func _nearest_talkable(max_distance: float = 96.0) -> String:
	var p := _player()
	if not (p is Node2D):
		return ""
	var best := ""
	var best_d := max_distance
	for id in _talkables.keys():
		if _talked.has(id):
			continue
		var a := _actor(id)
		if a is Node2D:
			var d := absf((a as Node2D).global_position.x - (p as Node2D).global_position.x)
			if d < best_d:
				best_d = d
				best = str(id)
	return best


func _talk(id: String) -> void:
	_talking = true
	_talked[id] = true
	stage.hide_prompt()
	var was_hud := _hud_on
	_set_control(false)
	hud.show_hud(false)
	var p := _player()
	var a := _actor(id)
	if p != null and a != null:
		stage.face_actor(p, a)
	Audio.sfx("ui_confirm", -8.0)
	# v1.6: 漫步中搭话也是剧情——对话期间把快进按钮还回来（终章几乎全是这种对话）。
	_set_playback_available(true)
	await _run_list(_talkables.get(id, []), 1, _epoch, true)
	if _roaming:
		Game.cancel_story_fast_forward()
		_set_playback_available(false)
	if _alive():
		hud.show_hud(was_hud)
		_set_control(true)
	_talking = false


func _cmd_wait_zone(cmd: Array) -> void:
	var p := _player()
	if not (p is Node2D):
		return
	var x0 := _x(cmd[1])
	var x1 := _x(cmd[2])
	var text := str(_arg(cmd, 3, ""))
	if text != "":
		hud.hint(text, 5.0)
		if not _hud_on:
			caption.caption(text, 4.0, "hint")
	if not _control:
		_set_control(true)
	_roaming = true
	if autoplay:
		for id in _talkables.keys():
			await _run_list(_talkables[id], 1, _epoch, true)
		if p.has_method("teleport"):
			p.call("teleport", (x0 + x1) * 0.5)
	elif _quick:
		await _wait(1.0)
		if p.has_method("teleport"):
			p.call("teleport", (x0 + x1) * 0.5)
	var idle := 0.0
	var cinema_target := INF
	while _alive():
		p = _player()
		if not (p is Node2D):
			break
		var px := (p as Node2D).global_position.x
		var in_zone := px >= x0 and px <= x1
		if not _talking:
			if Game.story_cinema and not autoplay and p.has_method("walk_to"):
				var talk_id := _nearest_talkable(INF)
				var target := (x0 + x1) * 0.5
				if talk_id != "":
					var tx := (_actor(talk_id) as Node2D).global_position.x
					target = clampf(tx - signf(tx - px) * 64.0, stage.bounds.x, stage.bounds.y)
					if absf(tx - px) <= 82.0 or absf(target - px) <= 2.0:
						p.call("stop_moving")
						cinema_target = INF
						await _talk(talk_id)
						continue
				elif in_zone:
					break
				if absf(target - cinema_target) > 12.0:
					cinema_target = target
					stage.hide_prompt()
					p.call("walk_to", target, 170.0)
			else:
				if cinema_target != INF:
					p.call("stop_moving")
					cinema_target = INF
				if in_zone:
					break
		hud.guide_dir = 0
		if not _talking:
			idle += get_process_delta_time()
			if idle > 6.0:
				hud.guide_dir = 1 if px < x0 else -1
		await get_tree().process_frame
	if cinema_target != INF and is_instance_valid(p):
		p.call("stop_moving")
	hud.guide_dir = 0
	_roaming = false
	stage.hide_prompt()


# ------------------------------------------------------------------ tutorial

func _cmd_tutorial(step: String, note: String) -> void:
	var already_completed := step == _completed_advanced_step
	_completed_advanced_step = ""
	if already_completed:
		return
	var p := _player()
	if p == null or not p.has_signal("action"):
		return
	var info: Array = TUTORIALS.get(step, [step, 1])
	if autoplay:
		return
	_hud_on = true
	hud.show_hud(true)
	_set_control(true)
	if step != "move" and step != "jump":
		_set_stance_all("")
	if "arena" in p:
		p.set("arena", Vector2(stage.bounds.x, stage.bounds.y))
	if step.begins_with("skill") and p.get("max_qi") != null:
		p.set("qi", p.get("max_qi"))
	# Training partners act out their drill while a step is being practised.
	var partners: Array = []
	for id in stage.actors.keys():
		var a := _actor(id)
		if a != null and str(a.get_meta("kind", "")).begins_with("spar:") and a.has_method("set_ai"):
			a.call("set_ai", true)
			if "arena" in a:
				a.set("arena", Vector2(stage.bounds.x, stage.bounds.y))
			partners.append(a)
	if not partners.is_empty() and partners[0] is Node2D:
		stage.camera.frame_node = partners[0]
	hud.tutorial(str(info[0]), note)
	_tut_step = step
	_tut_count = 0
	_skip_hold = 0.0
	_player_died = false
	var demo_time := 0.0
	var demo_actions := 0
	while _alive() and _tut_count < int(info[1]):
		await get_tree().process_frame
		if get_tree().paused:
			continue
		if Game.story_cinema and is_instance_valid(p):
			demo_time += get_process_delta_time()
			if demo_time >= 0.65 and str(p.get("state")) == "idle":
				if _demonstrate_lesson(p, step, demo_actions, partners):
					demo_actions += 1
			if demo_time >= (3.6 if step in ["guard", "parry", "perfect_dodge"] else 2.4):
				break
		elif demo_time > 0.0:
			if demo_actions > 0 and is_instance_valid(p):
				_stop_lesson_demo(p)
			demo_actions = 0
			demo_time = 0.0
		if not Game.story_cinema and Input.is_action_pressed("skip"):
			_skip_hold += get_process_delta_time()
			if _skip_hold > 0.8:
				break
		else:
			_skip_hold = 0.0
		p = _player()
		if p == null:
			break
		if _player_died or (p.get("max_hp") != null and float(p.get("hp")) < float(p.get("max_hp")) * 0.35):
			_player_died = false
			if p.has_method("revive"):
				p.call("revive")
			_set_control(true)
		if step.begins_with("skill") and p.get("max_qi") != null and float(p.get("qi")) < float(p.get("max_qi")):
			p.set("qi", p.get("max_qi"))
	if demo_actions > 0 and is_instance_valid(p):
		_stop_lesson_demo(p)
	hud.tutorial_done()
	stage.camera.frame_node = null
	for a in partners:
		if is_instance_valid(a):
			a.call("set_ai", false)
			if a.has_method("heal"):
				a.call("heal", "full")
	p = _player()
	if p != null and p.has_method("heal"):
		p.call("heal", "full")
	await _wait(0.5)
	_tut_step = ""


func _stop_lesson_demo(p: Node) -> void:
	p.set("cinema_lesson_guard", false)
	p.call("stop_moving")
	p.call("exit_guard")


func _demonstrate_lesson(p: Node, step: String, actions: int, partners: Array) -> bool:
	if step == "light" or step == "combo":
		var count := 3 if step == "combo" else 2
		if actions < count:
			var swing := actions + 1 if step == "combo" else 1
			return bool(p.call("start_move", "light%d" % swing))
		return false
	if actions > 0:
		return false
	if step == "parry" or step == "perfect_dodge":
		var incoming := false
		for a in partners:
			if not is_instance_valid(a) or a.state != "attack" or a.phase != 0:
				continue
			var dx: float = a.position.x - p.position.x
			if absf(dx) <= 205.0 and float(a.move.get("windup", 0.0)) - a.phase_t <= 0.16:
				p.set("facing", 1 if dx >= 0.0 else -1)
				incoming = true
				break
		if not incoming:
			return false
	match step:
		"move":
			var px: float = p.position.x
			var goal := clampf(px + 115.0, stage.bounds.x, stage.bounds.y)
			if absf(goal - px) < 20.0:
				goal = clampf(px - 115.0, stage.bounds.x, stage.bounds.y)
			p.call("walk_to", goal)
		"jump": p.call("do_jump")
		"heavy", "charge": return bool(p.call("start_move", step))
		"guard", "parry":
			p.set("guard_age", 0.0 if step == "parry" else 99.0)
			p.set("cinema_lesson_guard", true)
			p.call("enter_guard")
		"dodge", "perfect_dodge": p.call("start_dodge", float(p.get("facing")))
		"execute": return bool(p.call("try_execute"))
		_:
			if step.begins_with("skill_"):
				return bool(p.call("try_skill", int(step.get_slice("_", 1))))
	return true


# ------------------------------------------------------------------ battle

func _cmd_battle(cfg: Dictionary) -> void:
	var p := _player()
	if p == null:
		return
	var prev_music: String = Audio.current_music
	# Remember where everyone stood so a retry can put the scene back.
	var snapshot := {}
	for id in stage.actors.keys():
		var a := _actor(id)
		if a is Node2D:
			snapshot[id] = (a as Node2D).global_position.x
	var rage_on := bool(p.get("rage")) if p.get("rage") != null else false
	# v1.7: 新战场的 arena 可能和当前站位不一致，开战瞬间会被边界夹一下（瞬移）。
	# 先在剧情里把玩家/友军走进场，再开打。
	var arena0 := Vector2(stage.bounds.x, stage.bounds.y)
	if cfg.has("arena"):
		var ar0: Array = cfg["arena"]
		arena0 = Vector2(_x(ar0[0]), _x(ar0[1]))
	var walkers: Array = [p]
	for wid in stage.actors.keys():
		var wa := _actor(wid)
		if wa != null and wa is Node2D and str(wa.get_meta("kind", "")).begins_with("ally:"):
			walkers.append(wa)
	for w in walkers:
		if not (w is Node2D) or not w.has_method("walk_to"):
			continue
		var wn: Node2D = w as Node2D
		var wx := wn.global_position.x
		var tx := clampf(wx, arena0.x + 24.0, arena0.y - 24.0)
		if absf(tx - wx) > 2.0:
			if autoplay:
				wn.global_position = Vector2(tx, wn.global_position.y)
			else:
				await wn.call("walk_to", tx, 320.0)
	_in_battle = true
	_set_stance_all("")
	var attempt := 0
	while _alive():
		attempt += 1
		var won: bool = await _battle_once(cfg, attempt)
		if won or not _alive():
			break
		await _battle_reset(snapshot, rage_on)
	_in_battle = false
	if not _alive():
		return
	_set_stance_all("calm", true)
	hud.set_boss(null)
	hud.set_counter("")
	hud.set_objective("")
	stage.camera.frame_node = null
	p = _player()
	if p != null and "arena" in p:
		p.set("arena", Vector2(stage.art_rect.position.x - 400.0, stage.art_rect.end.x + 400.0))
	if prev_music != "" and prev_music != Audio.current_music and not cfg.has("music"):
		Audio.play_music(prev_music)
	Game.save_progress()


func _battle_reset(snapshot: Dictionary, rage_on: bool) -> void:
	_set_control(false)
	if not autoplay:
		await _wait(1.0)
		caption.caption("壮士未竟 · 再来", 2.2, "quote")
	await _fade_to(1.0, 0.7)
	Game.cancel_slowmo()
	# Wave enemies go; scripted actors return to their marks.
	for id in stage.actors.keys():
		if str(id).begins_with("_w"):
			stage.remove_actor(str(id))
	for id in snapshot.keys():
		var a := _actor(id)
		var gone := a == null
		if a != null and a.get("dead") != null and bool(a.get("dead")):
			gone = true
		if gone and _spawn_log.has(id) and str(id) != stage.player_id:
			var rec: Array = _spawn_log[id]
			a = stage.spawn_actor(str(id), str(rec[0]), float(rec[1]), rec[2])
		if a == null:
			continue
		if a.has_method("revive"):
			a.call("revive")
		if a.has_method("teleport"):
			a.call("teleport", float(snapshot[id]))
	_hook_player()
	var p := _player()
	if p != null and rage_on and p.has_method("set_rage"):
		p.call("set_rage", true)
	await _wait(0.4)
	await _fade_to(0.0, 0.6)


func _fighters_alive(list: Array) -> int:
	var n := 0
	for f in list:
		if f != null and is_instance_valid(f) and not bool(f.get("dead")) and (f as Node).is_inside_tree():
			n += 1
	return n


## Wave keys: spawn [[kind, "left"|"right"|x, count, opts?], ...], delay,
## message (banner), alarm (bool: alarm drum + shake), bark ([name, text]: a
## shouted order), overlap (int: the wave comes while this many of the
## previous one still stand).
## Enemies given a side come charging in from beyond that screen edge, one
## after another, and the edge flashes red just before they appear.
func _spawn_wave(wave: Dictionary, arena: Vector2, enemies: Array, serial: int) -> int:
	var msg := str(wave.get("message", ""))
	if msg != "" and not autoplay:
		hud.banner(msg)
		Audio.sfx("drum_hit", -4.0)
	if not autoplay:
		if bool(wave.get("alarm", false)):
			Audio.sfx("alarm_drum", -2.0)
			Game.shake(0.3)
		var bark = wave.get("bark", null)
		if bark is Array and (bark as Array).size() >= 2:
			dialogue.bark(str(bark[0]), str(bark[1]), 1.8, "shout")
	var p := _player()
	var k := 0
	var per_side := {"left": 0, "right": 0}
	for entry in wave.get("spawn", []):
		var e: Array = entry
		var count := int(e[2])
		var opts: Dictionary = (e[3] as Dictionary).duplicate() if e.size() > 3 else {}
		for i in count:
			var x := 0.0
			var side = e[1]
			var run_x := INF
			var order := 0
			if side is String:
				var view: Rect2 = stage.camera.call("view_rect")
				var s := "left" if str(side) == "left" else "right"
				order = int(per_side[s])
				per_side[s] = order + 1
				# ranged troops hold the edge, the rest press in a little further
				var reach := 50.0 if str(e[0]).contains("crossbow") else 120.0 + 64.0 * float(order)
				if s == "left":
					x = minf(arena.x, view.position.x) - 90.0 - 70.0 * float(k)
					run_x = maxf(arena.x, view.position.x) + reach
				else:
					x = maxf(arena.y, view.end.x) + 90.0 + 70.0 * float(k)
					run_x = minf(arena.y, view.end.x) - reach
				x = clampf(x, stage.art_rect.position.x + 20.0, stage.art_rect.end.x - 20.0)
				run_x = clampf(run_x, arena.x + 12.0, arena.y - 12.0)
				if order == 0:
					_edge_warn(s)
			else:
				x = _x(side) + 46.0 * float(i)
			var id := "_w%d_%d" % [serial, k]
			var node: Node = stage.spawn_actor(id, "enemy:" + str(e[0]), stage.x_to_frac(x), opts)
			k += 1
			if node == null:
				continue
			if "arena" in node:
				node.set("arena", Vector2(minf(arena.x, x) - 10.0, maxf(arena.y, x) + 10.0))
			if p != null:
				stage.face_actor(node, p)
			_arm(node, enemies)
			if run_x != INF and not autoplay:
				_charge_in(node, run_x, 400.0 + 30.0 * float(order % 3), 0.16 * float(order))
	return k


## A wave enemy sprints from beyond the screen edge to its entry mark; its AI
## takes over the moment it arrives (or is struck on the way).
func _charge_in(node: Node, x: float, speed: float, delay: float) -> void:
	if delay > 0.0:
		await _wait(delay)
	if not is_instance_valid(node) or not node.is_inside_tree() or bool(node.get("dead")):
		return
	var fn := "run_to" if node.has_method("run_to") else "walk_to"
	if node.has_method(fn):
		node.call(fn, x, speed)


## Red pulse on the screen edge the next wave is coming from.
func _edge_warn(side: String) -> void:
	if autoplay or _hud_layer == null:
		return
	var g := Gradient.new()
	g.set_color(0, Color(0.86, 0.07, 0.04, 0.78))
	g.set_color(1, Color(0.86, 0.07, 0.04, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 4
	tex.fill_from = Vector2(0.0, 0.5) if side == "left" else Vector2(1.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5) if side == "left" else Vector2(0.0, 0.5)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_top = 0.0
	r.anchor_bottom = 1.0
	r.anchor_left = 0.0 if side == "left" else 0.86
	r.anchor_right = 0.14 if side == "left" else 1.0
	r.modulate.a = 0.0
	_hud_layer.add_child(r)
	_hud_layer.move_child(r, 0)
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 1.0, 0.1)
	tw.tween_property(r, "modulate:a", 0.3, 0.16)
	tw.tween_property(r, "modulate:a", 1.0, 0.1)
	tw.tween_property(r, "modulate:a", 0.0, 0.55)
	tw.tween_callback(r.queue_free)


func _arm(node: Node, enemies: Array) -> void:
	if not enemies.has(node):
		enemies.append(node)
	if node.has_method("set_ai"):
		node.call("set_ai", true)


func _battle_once(cfg: Dictionary, attempt: int) -> bool:
	var p := _player()
	var arena := Vector2(stage.bounds.x, stage.bounds.y)
	if cfg.has("arena"):
		var ar: Array = cfg["arena"]
		arena = Vector2(_x(ar[0]), _x(ar[1]))
	var end: Dictionary = cfg.get("end", {"type": "all_dead"})
	var end_type := str(end.get("type", "all_dead"))
	var enemies: Array = []
	var boss: Node = null
	var state := {"hits": 0, "kills": 0, "yield": false}
	# --- cast
	for id in cfg.get("use_existing", []):
		var a := _actor(id)
		if a != null:
			_arm(a, enemies)
	if cfg.has("boss_existing"):
		boss = _actor(cfg["boss_existing"])
	elif cfg.has("boss"):
		var b: Dictionary = cfg["boss"]
		var bopts: Dictionary = (b.get("opts", {}) as Dictionary).duplicate()
		bopts["boss"] = true
		boss = stage.spawn_actor("_boss", "enemy:" + str(b.get("kind", "qin_captain")), float(b.get("x", 0.8)), bopts)
		if boss != null and p != null:
			stage.face_actor(boss, p)
	if boss != null:
		_arm(boss, enemies)
		if "is_boss" in boss:
			boss.set("is_boss", true)
		hud.set_boss(boss)
		if boss is Node2D:
			stage.camera.frame_node = boss
	elif enemies.size() == 1 and enemies[0] is Node2D and end_type == "enemy_yield":
		boss = enemies[0]
		hud.set_boss(boss)
		stage.camera.frame_node = boss
	# v1.7: 剧情里不该被打死的 BOSS 锁血（匪首要求饶、秦王要接着演、卫尉要问话），
	# 免得最后一击刚好把血打空，后面的过场没有这个人。
	if boss != null and boss.has_method("set_death_floor") \
			and end_type in ["boss_hp_below", "flee_hits", "enemy_yield"]:
		boss.call("set_death_floor", 1.0)
	for f in enemies:
		if "arena" in f:
			f.set("arena", arena)
	var allies: Array = []
	for id in stage.actors.keys():
		var a2 := _actor(id)
		if a2 != null and str(a2.get_meta("kind", "")).begins_with("ally:"):
			allies.append(a2)
			if a2.has_method("set_ai"):
				a2.call("set_ai", true)
			if "arena" in a2:
				a2.set("arena", arena)
	if "arena" in p:
		p.set("arena", arena)
	# --- signals
	var on_hit := func(_att = null, victim = null, _mv = null) -> void:
		if victim != null and victim == boss:
			state["hits"] = int(state["hits"]) + 1
	var on_yield := func(_f = null) -> void:
		state["yield"] = true
	var on_died := func(_f = null) -> void:
		state["kills"] = int(state["kills"]) + 1
	var hook := func(f: Node) -> void:
		if f.has_signal("yielded") and not f.is_connected("yielded", on_yield):
			f.connect("yielded", on_yield)
		if f.has_signal("died") and not f.is_connected("died", on_died):
			f.connect("died", on_died)
	for f in enemies:
		hook.call(f)
	if p.has_signal("hit_landed") and not p.is_connected("hit_landed", on_hit):
		p.connect("hit_landed", on_hit)
	# --- go
	stage.camera.focus(p as Node2D)
	hud.set_objective(str(cfg.get("objective", "")))
	_hud_on = true
	hud.show_hud(true)
	if cfg.has("music"):
		Audio.play_music(str(cfg["music"]), 0.8)
	_player_died = false
	_force_retry = false
	_set_control(true)
	if attempt == 1 and not autoplay and str(cfg.get("objective", "")) != "":
		hud.banner(str(cfg.get("objective", "")), 1.6)
	var waves: Array = cfg.get("waves", [])
	var wave_i := 0
	var serial := attempt * 100
	var wave_timer := 0.0
	var due_t := 0.0
	var clock := 0.0
	var loop_waves := end_type == "survive" or end_type == "kills"
	var won := false
	var auto_t := 0.0
	while _alive():
		await get_tree().physics_frame
		if get_tree().paused:
			continue
		var dt := get_physics_process_delta_time()
		clock += dt
		p = _player()
		if p == null:
			return false
		if p.has_method("set_cinema_combat"):
			p.call("set_cinema_combat", Game.story_cinema)
		if _force_retry or _player_died or bool(p.get("dead")):
			if p.has_method("set_cinema_combat"):
				p.call("set_cinema_combat", false)
			for f in enemies:
				if is_instance_valid(f) and f.has_method("set_ai"):
					f.call("set_ai", false)
			if p.has_signal("hit_landed") and p.is_connected("hit_landed", on_hit):
				p.disconnect("hit_landed", on_hit)
			return false
		var alive := _fighters_alive(enemies)
		# waves
		if wave_i < waves.size() or (loop_waves and not waves.is_empty()):
			var w: Dictionary = waves[wave_i % waves.size()]
			# "overlap": the next wave arrives while that many foes still stand
			var overlap := int(w.get("overlap", 0))
			var due := alive <= overlap or wave_i == 0
			wave_timer += dt
			if end_type == "survive" and wave_timer > float(cfg.get("wave_every", 9.0)) and alive <= 3:
				due = true
			if end_type == "kills" and alive <= maxi(1, overlap):
				due = true
			if due:
				due_t += dt
				if due_t >= float(w.get("delay", 0.0)):
					var before := enemies.size()
					_spawn_wave(w, arena, enemies, serial + wave_i)
					for j in range(before, enemies.size()):
						hook.call(enemies[j])
					wave_i += 1
					wave_timer = 0.0
					due_t = 0.0
					alive = _fighters_alive(enemies)
			else:
				due_t = 0.0
		# autoplay: the hero cannot lose and wins quickly
		if autoplay or _quick:
			auto_t += dt
			if _quick and end_type == "survive":
				clock += dt * 5.0
			if p.has_method("heal"):
				p.call("heal", "full")
			if auto_t > (2.5 if _quick else 0.6):
				auto_t = 0.0
				_autoplay_strike(enemies, boss, p, state, end_type)
		# end conditions
		match end_type:
			"all_dead":
				won = wave_i >= waves.size() and alive == 0 and clock > 0.3
			"boss_hp_below":
				if boss != null and is_instance_valid(boss):
					won = float(boss.get("hp")) <= float(boss.get("max_hp")) * float(end.get("ratio", 0.0)) + 0.001
				else:
					won = true
			"survive":
				var left := maxf(float(end.get("seconds", 30.0)) - clock, 0.0)
				hud.set_counter("坚持 %d" % int(ceil(left)))
				won = left <= 0.0
			"flee_hits":
				var need := int(end.get("count", 5))
				hud.set_counter("%d / %d" % [mini(int(state["hits"]), need), need])
				won = int(state["hits"]) >= need
			"enemy_yield":
				won = bool(state["yield"]) or alive == 0
			"kills":
				var need2 := int(end.get("count", 5))
				hud.set_counter("斩 %d / %d" % [mini(int(state["kills"]), need2), need2])
				won = int(state["kills"]) >= need2
		if won:
			break
	if is_instance_valid(p):
		if p.has_method("set_cinema_combat"):
			p.call("set_cinema_combat", false)
		if p.has_signal("hit_landed") and p.is_connected("hit_landed", on_hit):
			p.disconnect("hit_landed", on_hit)
	if not _alive():
		return true
	# --- curtain: a blink of slow motion, survivors stand down. Kept short
	# (~0.6 s of wall-clock time) so the next beat follows the last blow at once.
	if not autoplay:
		Game.slowmo(0.3, 0.3)
	hud.set_counter("")
	for f in enemies:
		if not is_instance_valid(f) or bool(f.get("dead")):
			continue
		if f.has_method("set_ai"):
			f.call("set_ai", false)
		if f.has_method("stand_down"):
			f.call("stand_down")
		if f.has_method("stop_moving"):
			f.call("stop_moving")
		var fid := str(f.get_meta("actor_id", ""))
		if fid.begins_with("_w"):
			_dismiss(f, fid)
	for a3 in allies:
		if is_instance_valid(a3) and a3.has_method("set_ai"):
			a3.call("set_ai", false)
			if a3.has_method("stand_down"):
				a3.call("stand_down")
			if a3.has_method("stop_moving"):
				a3.call("stop_moving")
	await _wait(0.4)
	return true


func _dismiss(f: Node, id: String) -> void:
	if f.has_method("fade_to"):
		await f.call("fade_to", 0.0, 0.5)
	if not is_instance_valid(f):
		return
	stage.remove_actor(id)


func _autoplay_strike(enemies: Array, boss: Node, p: Node, state: Dictionary, end_type: String) -> void:
	if end_type == "flee_hits":
		state["hits"] = int(state["hits"]) + 1
		return
	if end_type == "enemy_yield":
		state["yield"] = true
		return
	for f in enemies:
		if not is_instance_valid(f) or bool(f.get("dead")):
			continue
		if f == boss and end_type == "boss_hp_below":
			f.set("hp", float(f.get("max_hp")) * 0.01)
		elif f.has_method("_apply_damage"):
			f.call("_apply_damage", 5000.0, p)
		elif f.get("hp") != null:
			f.set("hp", 0.0)
		if end_type == "kills" or end_type == "survive":
			continue
		return

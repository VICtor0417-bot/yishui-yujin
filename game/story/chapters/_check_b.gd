extends SceneTree
## Part-B standalone check for Ch5..Ch8 (Ch1..Ch4 are validated by the
## sibling's validate_chapters.gd).
##
## Run:
##   & "D:/Godot/4.7.2-stable/Godot_v4.7.2-stable_win64_console.exe" --headless --path "<project>" `
##     --log-file "$env:TEMP/godot_story_b.log" -s res://game/story/chapters/_check_b.gd
##
## 1. Loads each chapter source text, swaps the extends path to the local stub
##    (in memory), compiles it, instances it and calls build().
## 2. Validates the command list against the shared vocabulary and id lists
##    (ops, argument counts/types, actor lifetime per stage, ids, battle
##    configs, choice effects, nested lists) and prints per-chapter stats.
## 3. If res://game/story/ChapterBase.gd exists, also loads every chapter
##    against the real base class and calls build().

const STUB := "res://game/story/chapters/_stub_b/ChapterBase_stub.gd"
const BASE := "res://game/story/ChapterBase.gd"
const BASE_EXTENDS := "extends \"res://game/story/ChapterBase.gd\""
const FILES := [
	"res://game/story/chapters/Ch5_Palace.gd",
	"res://game/story/chapters/Ch6_Assassination.gd",
	"res://game/story/chapters/Ch7_Escape.gd",
	"res://game/story/chapters/Ch8_Return.gd",
]

const BACKDROPS := ["s01", "s02", "s03", "s04", "s05", "s06", "s07", "s08", "s09", "s10", "s11", "s12", "s13", "s14",
	"yan_ferry", "reed_mist", "sand_bank", "sunrise_boat", "qin_pass", "qin_city", "palace_gate", "throne_hall", "ruined_ferry"]
const SPRITES := ["jingke", "qinwuyang", "qin_king", "qin_sword", "qin_spear", "qin_crossbow", "qin_captain",
	"bandit_sword", "bandit_spear", "bandit_chief", "prince_dan", "gao_jianli", "white_guest_a", "white_guest_b",
	"white_guest_c", "xia_wuju", "meng_jia", "npc_farmer", "npc_mourner", "npc_mourner_b", "npc_old_woman", "npc_attendant", "npc_qin_guard_b", "npc_qin_soldier_b", "npc_qin_official_b", "npc_boatman", "npc_woman", "npc_child",
	"npc_elder", "npc_merchant", "npc_qin_soldier", "npc_qin_guard", "npc_qin_official"]
const PROPS := ["zhu", "map_box", "head_box", "map_scroll_rolled", "map_scroll_open", "map_scroll_open_nodagger", "dagger",
	"medicine_bag", "crossbow", "bronze_pillar", "willow_branch", "wine_jar", "seal_red", "boat"]
const COMBAT := ["jingke", "qinwuyang_spar", "qinwuyang_ally", "bandit_sword", "bandit_spear", "bandit_chief", "qin_sword",
	"qin_spear", "qin_crossbow", "qin_captain", "qin_king", "dummy"]
const SPEAKERS := ["jingke", "qinwuyang", "dan", "gaojianli", "guest", "crowd", "elder", "child", "boatman", "bandit",
	"bandit_chief", "gate_officer", "mengjia", "king", "herald", "xiawuju", "minister", "guard", "captain", "soldier",
	"tianguang", "fanwuji", "narrator", "unknown"]
const MUSIC := ["title", "farewell", "farewell_song", "river_night", "journey", "battle", "qin_palace", "tension", "boss_king", "spar_tense", "palace_strike",
	"escape", "lament", "return", "ending"]
const AMB := ["amb_river", "amb_reeds", "amb_night", "amb_rain", "amb_palace", "amb_wind", "amb_city", "amb_fire"]
const SFX := ["ui_hover", "ui_click", "ui_confirm", "ui_back", "page_turn", "text_blip", "seal_stamp", "brush_stroke",
	"chapter_gong", "choice_select", "swing_light", "swing_heavy", "swing_whoosh", "spear_thrust", "hit_flesh_light",
	"hit_flesh_heavy", "hit_wood", "clash", "block", "parry_perfect", "posture_break", "execution", "dodge", "perfect_dodge",
	"jump", "land", "footstep_dirt", "footstep_stone", "footstep_wood", "skill_frost", "skill_wind", "skill_ultimate",
	"ultimate_slash", "qi_ready", "arrow_shot", "arrow_hit", "arrow_whiz", "enemy_death", "body_fall", "player_hurt",
	"heartbeat", "sword_draw", "dagger_reveal", "cloth_tear", "pillar_hit", "bell_toll", "drum_hit", "alarm_drum",
	"gate_slam", "crowd_gasp", "rage", "medicine_bag", "shatter", "wind_gust", "water_splash", "zhu_note", "zhu_phrase"]
const MAP_NODES := ["ji", "yishui", "zhongshan", "handan", "taihang", "hangu", "xianyang"]
const PANELS := ["zhu_song", "map_unroll", "dagger", "sleeve", "pillar", "wuyang_fall", "moon_sit", "seasons"]
const MINIGAMES := ["unroll_map", "calm", "qte"]
const TUTORIAL := ["move", "jump", "light", "combo", "heavy", "charge", "guard", "parry", "dodge", "perfect_dodge",
	"skill_1", "skill_2", "skill_3", "execute"]
const WEATHER := ["none", "rain", "snow", "petals", "leaves", "reeds", "mist", "fireflies", "embers", "dust", "light_rays"]
const GRADES := ["normal", "dawn", "day", "dusk", "night", "rain", "palace", "ink", "blood", "memory"]
const EMOTES := ["!", "?", "…", "怒", "泪", "心"]
const SKILLS := ["yishui_han", "feng_xiaoxiao", "tuqiong"]
const SPAR_MODES := ["idle", "guard", "slow_attack", "thrust_only", "spar"]
const CAPTION_STYLES := ["place", "narration", "quote", "hint"]
const SAY_STYLES := ["normal", "shout", "thought", "whisper"]
const END_TYPES := ["all_dead", "boss_hp_below", "survive", "flee_hits", "enemy_yield", "kills"]
const CHAPTER_IDS := ["prologue", "ch1", "ch2", "ch3", "ch4", "ch5", "ch6", "ch7", "ch8", "ending"]
const SPAWN_OPTS := ["face", "anim", "scale", "alpha", "tint", "row", "on_boat", "y_offset", "phase", "pillars", "mode",
	"wounded", "hp", "hp_mult", "name", "aggression", "posture_mult", "damage_mult", "no_ai", "boss", "invincible"]
const STAGE_OPTS := ["weather", "intensity", "grade", "music", "ambience", "camera_x", "zoom", "bounds", "boat"]
const CAMERA_OPTS := ["x", "zoom", "time", "follow", "wait"]
const SAY_OPTS := ["name", "portrait", "style", "auto"]
const BATTLE_KEYS := ["arena", "waves", "boss", "boss_existing", "use_existing", "allies", "end", "objective", "music",
	"wave_every"]
const MAX_LINE := 60

## op -> [min_args, max_args]  (-1 = unbounded)
const OPS := {
	"stage": [1, 2], "fade_out": [0, 1], "fade_in": [0, 1], "ink_out": [0, 1], "ink_in": [0, 1],
	"weather": [1, 2], "grade": [1, 2], "letterbox": [1, 1], "flash": [0, 2], "shake": [0, 1], "slowmo": [2, 2],
	"camera": [1, 1], "spawn": [3, 4], "despawn": [1, 1], "move": [2, 4], "run": [2, 4], "teleport": [2, 2],
	"chase": [2, 4], "spawn_near": [4, 5],
	"face": [2, 2], "anim": [2, 3], "emote": [2, 2], "fade_actor": [2, 3], "jump": [1, 1], "actor_call": [2, -1],
	"spar_mode": [2, 2], "rage": [1, 1], "heal_player": [1, 1], "say": [2, 3], "narrate": [1, 2], "choice": [2, 2],
	"caption": [1, 4], "hint": [1, 2], "objective": [1, 1], "chapter_card": [0, 3], "poem": [1, 2], "panel": [1, 2],
	"wait": [1, 1], "music": [1, 2], "music_stop": [0, 1], "ambience": [1, 2], "ambience_stop": [0, 1], "sfx": [1, 2],
	"control": [1, 1], "hud": [1, 1], "wait_zone": [2, 3], "talkable": [2, 2], "battle": [1, 1], "tutorial": [1, 2],
	"unlock_skill": [1, 1], "flag": [1, 2], "bond": [1, 1], "if_flag": [3, 4], "if_bond": [2, 3], "if_choice": [2, 3],
	"async": [1, 1], "call": [1, -1], "checkpoint": [0, 0], "minigame": [1, 2], "map": [2, 3], "goto_chapter": [1, 1],
	"next_chapter": [0, 0], "goto": [1, 1],
}

var errors: Array[String] = []
var warns: Array[String] = []
var cur := ""
var actors: Dictionary = {}       # actor id -> kind (current stage)
var last_x: Dictionary = {}       # actor id -> last known x fraction
var has_stage := false
var lines := 0
var seconds := 0.0
var battles := 0
var cmd_count := 0
var choices := 0
var script_obj: Object = null


func _initialize() -> void:
	var total := 0
	for path in FILES:
		cur = path.get_file()
		errors.clear()
		warns.clear()
		actors.clear()
		last_x.clear()
		has_stage = false
		lines = 0
		seconds = 0.0
		battles = 0
		cmd_count = 0
		choices = 0
		if not FileAccess.file_exists(path):
			print("[%s] MISSING (not written yet)" % cur)
			continue
		var cmds := _build_with_stub(path)
		if cmds.is_empty() and not errors.is_empty():
			_report()
			total += errors.size()
			continue
		_check_list(cmds, "", true)
		if cmds.is_empty() or not (cmds[0] is Array) or (cmds[0] as Array).is_empty() or str((cmds[0] as Array)[0]) != "chapter_card":
			_err("", "first command must be chapter_card")
		var last: Array = cmds[cmds.size() - 1] if not cmds.is_empty() and cmds[cmds.size() - 1] is Array else []
		if last.is_empty() or not (str(last[0]) in ["next_chapter", "goto", "goto_chapter"]):
			_err("", "chapter must end with next_chapter / goto / goto_chapter")
		_report()
		total += errors.size()
	# Real base class (if the stage builder has written it).
	if ResourceLoader.exists(BASE):
		print("---- real ChapterBase.gd found: loading chapters against it")
		for path in FILES:
			if not FileAccess.file_exists(path):
				continue
			var scr := load(path) as GDScript
			if scr == null or not scr.can_instantiate():
				print("[%s] REAL LOAD FAILED" % path.get_file())
				total += 1
				continue
			var inst: Object = scr.new()
			var res = inst.call("build")
			var n: int = (res as Array).size() if res is Array else -1
			print("[%s] real load OK, build() -> %d commands" % [path.get_file(), n])
			if inst is Node:
				(inst as Node).free()
	else:
		print("---- real ChapterBase.gd not present yet (stub-only check)")
	print("==== TOTAL ERRORS: %d" % total)
	quit(0 if total == 0 else 1)


func _build_with_stub(path: String) -> Array:
	var src := FileAccess.get_file_as_string(path)
	if src.find(BASE_EXTENDS) < 0:
		_err("", "missing exact line: " + BASE_EXTENDS)
		return []
	src = src.replace(BASE_EXTENDS, "extends \"%s\"" % STUB)
	var scr := GDScript.new()
	scr.source_code = src
	var e := scr.reload()
	if e != OK:
		_err("", "compile failed (error %d) — see SCRIPT ERROR lines above" % e)
		return []
	var inst: Object = scr.new()
	if inst == null:
		_err("", "cannot instance")
		return []
	script_obj = inst
	var res = inst.call("build")
	if not (res is Array):
		_err("", "build() did not return an Array")
		return []
	var out: Array = res
	return out


func _report() -> void:
	var mins := seconds / 60.0
	print("[%s] commands=%d lines=%d choices=%d battles=%d est=%.1f min  errors=%d warnings=%d" % [
		cur, cmd_count, lines, choices, battles, mins, errors.size(), warns.size()])
	for e in errors:
		print("   ERROR " + e)
	for w in warns:
		print("   warn  " + w)


func _err(where: String, msg: String) -> void:
	errors.append(("%s: " % where if where != "" else "") + msg)


func _warn(where: String, msg: String) -> void:
	warns.append(("%s: " % where if where != "" else "") + msg)


# ------------------------------------------------------------------ list walk

func _check_list(list: Array, where: String, top: bool) -> void:
	for i in list.size():
		var c = list[i]
		var w := "%s#%d" % [where, i]
		if not (c is Array) or (c as Array).is_empty():
			_err(w, "command is not a non-empty Array")
			continue
		var cmd: Array = c
		_check_cmd(cmd, w + "[" + str(cmd[0]) + "]")


func _num(v) -> bool:
	return v is float or v is int


func _str_in(v, allowed: Array, w: String, what: String) -> void:
	if not (v is String):
		_err(w, "%s must be a String, got %s" % [what, str(v)])
		return
	if not (v in allowed):
		_err(w, "unknown %s '%s'" % [what, v])


func _need_actor(id, w: String) -> void:
	if not (id is String):
		_err(w, "actor id must be String")
		return
	if not actors.has(id):
		_err(w, "actor '%s' not spawned on this stage" % id)


func _text(v, w: String) -> void:
	if not (v is String):
		_err(w, "text must be String")
		return
	var s: String = v
	if s.length() > MAX_LINE:
		_err(w, "line too long (%d > %d): %s" % [s.length(), MAX_LINE, s])
	lines += 1


func _move_time(id: String, x: float, speed: float) -> float:
	var from: float = float(last_x.get(id, x))
	last_x[id] = x
	return absf(x - from) * 2600.0 / maxf(20.0, speed)


func _check_cmd(c: Array, w: String) -> void:
	cmd_count += 1
	var op: String = str(c[0])
	if not OPS.has(op):
		_err(w, "unknown op '%s'" % op)
		return
	var rng: Array = OPS[op]
	var n := c.size() - 1
	var mn: int = rng[0]
	var mx: int = rng[1]
	if n < mn or (mx >= 0 and n > mx):
		_err(w, "bad arg count %d (expected %d..%s)" % [n, mn, str(mx) if mx >= 0 else "n"])
		return
	if op != "stage" and op != "chapter_card" and not has_stage and op in ["spawn", "camera", "weather", "grade", "battle", "wait_zone"]:
		_err(w, "'%s' before any stage" % op)
	match op:
		"stage":
			_str_in(c[1], BACKDROPS, w, "backdrop")
			actors.clear()
			last_x.clear()
			has_stage = true
			seconds += 1.5
			if n >= 2:
				if not (c[2] is Dictionary):
					_err(w, "stage opts must be Dictionary")
				else:
					var o: Dictionary = c[2]
					for k in o.keys():
						if not (k in STAGE_OPTS):
							_err(w, "unknown stage opt '%s'" % k)
					if o.has("weather"):
						_str_in(o["weather"], WEATHER, w, "weather")
					if o.has("grade"):
						_grade(o["grade"], w)
					if o.has("music"):
						_str_in(o["music"], MUSIC, w, "music")
					if o.has("ambience"):
						_str_in(o["ambience"], AMB, w, "ambience")
					if o.has("camera_x") and not _num(o["camera_x"]):
						_err(w, "camera_x must be number")
		"fade_out", "fade_in", "ink_out", "ink_in":
			if n >= 1 and not _num(c[1]):
				_err(w, "time must be number")
			seconds += float(c[1]) if n >= 1 and _num(c[1]) else 1.0
		"weather":
			_str_in(c[1], WEATHER, w, "weather")
			if n >= 2 and not _num(c[2]):
				_err(w, "intensity must be number")
		"grade":
			_grade(c[1], w)
			if n >= 2 and not _num(c[2]):
				_err(w, "time must be number")
		"letterbox", "control", "hud", "rage":
			if not (c[1] is bool):
				_err(w, "argument must be bool")
		"flash":
			if n >= 1 and not (c[1] is String and (c[1] as String).begins_with("#")):
				_err(w, "flash color must be '#rrggbb'")
			if n >= 2 and not _num(c[2]):
				_err(w, "flash time must be number")
		"shake":
			if n >= 1 and not _num(c[1]):
				_err(w, "amount must be number")
		"slowmo":
			if not _num(c[1]) or not _num(c[2]):
				_err(w, "slowmo needs (scale, seconds)")
			else:
				seconds += float(c[2])
		"camera":
			if not (c[1] is Dictionary):
				_err(w, "camera arg must be Dictionary")
			else:
				var o: Dictionary = c[1]
				for k in o.keys():
					if not (k in CAMERA_OPTS):
						_err(w, "unknown camera opt '%s'" % k)
				if o.has("follow") and o["follow"] != null:
					_need_actor(o["follow"], w)
				if o.has("x") and not _num(o["x"]):
					_err(w, "camera x must be number")
				if bool(o.get("wait", true)) and o.has("time") and _num(o["time"]):
					seconds += float(o["time"])
		"spawn":
			_spawn(c, w)
		"despawn":
			_need_actor(c[1], w)
			actors.erase(c[1])
		"move", "run":
			_need_actor(c[1], w)
			if not _num(c[2]):
				_err(w, "x must be a number (fraction)")
			else:
				var x: float = float(c[2])
				if x < -0.3 or x > 1.3:
					_err(w, "x fraction out of range: %s" % str(x))
				var sp: float = float(c[3]) if n >= 3 and _num(c[3]) else (140.0 if op == "move" else 320.0)
				if n >= 3 and not _num(c[3]):
					_err(w, "speed must be number")
				if n >= 4 and not (c[4] is bool):
					_err(w, "wait must be bool")
				var t := _move_time(str(c[1]), x, sp)
				if n < 4 or bool(c[4]):
					seconds += t
		"teleport":
			_need_actor(c[1], w)
			if not _num(c[2]):
				_err(w, "x must be number")
			else:
				last_x[str(c[1])] = float(c[2])
		"face":
			_need_actor(c[1], w)
			var d = c[2]
			if d is String:
				_need_actor(d, w)
			elif _num(d):
				if not (int(d) == 1 or int(d) == -1):
					_err(w, "face must be 1/-1 or an actor id")
			else:
				_err(w, "face must be 1/-1 or an actor id")
		"anim":
			_need_actor(c[1], w)
			_str_in(c[2], ["idle", "move", "run", "light", "light2", "heavy", "dash", "guard", "jump", "skill", "hurt"], w, "anim")
			if n >= 3 and not (c[3] is bool):
				_err(w, "hold must be bool")
		"emote":
			_need_actor(c[1], w)
			_str_in(c[2], EMOTES, w, "emote")
			seconds += 0.4
		"fade_actor":
			_need_actor(c[1], w)
			if not _num(c[2]):
				_err(w, "alpha must be number")
			if n >= 3:
				if not _num(c[3]):
					_err(w, "time must be number")
				else:
					seconds += float(c[3])
		"jump":
			_need_actor(c[1], w)
		"actor_call":
			_need_actor(c[1], w)
			if not (c[2] is String):
				_err(w, "method must be String")
		"spar_mode":
			_need_actor(c[1], w)
			_str_in(c[2], SPAR_MODES, w, "spar mode")
		"heal_player":
			if not (_num(c[1]) or (c[1] is String and c[1] == "full")):
				_err(w, "heal amount must be number or 'full'")
		"say":
			_str_in(c[1], SPEAKERS, w, "speaker")
			_text(c[2], w)
			var auto_t := 0.0
			if n >= 3:
				if not (c[3] is Dictionary):
					_err(w, "say opts must be Dictionary")
				else:
					var o: Dictionary = c[3]
					for k in o.keys():
						if not (k in SAY_OPTS):
							_err(w, "unknown say opt '%s'" % k)
					if o.has("style"):
						_str_in(o["style"], SAY_STYLES, w, "say style")
					if o.has("auto"):
						if not _num(o["auto"]):
							_err(w, "auto must be number")
						else:
							auto_t = float(o["auto"])
			seconds += auto_t if auto_t > 0.0 else 3.5
		"narrate":
			_text(c[1], w)
			seconds += 4.5
			if n >= 2 and not (c[2] is Dictionary):
				_err(w, "narrate opts must be Dictionary")
		"choice":
			_choice(c, w)
		"caption":
			if not (c[1] is String):
				_err(w, "caption text must be String")
			elif (c[1] as String).length() > MAX_LINE:
				_err(w, "caption too long")
			if n >= 2 and not _num(c[2]):
				_err(w, "caption duration must be number")
			if n >= 3:
				_str_in(c[3], CAPTION_STYLES, w, "caption style")
			if n >= 4 and not (c[4] is bool):
				_err(w, "caption wait must be bool")
			if n >= 4 and bool(c[4]):
				seconds += float(c[2])
			else:
				seconds += 0.3
		"hint":
			if not (c[1] is String):
				_err(w, "hint text must be String")
			if n >= 2 and not _num(c[2]):
				_err(w, "hint seconds must be number")
		"objective":
			if not (c[1] is String):
				_err(w, "objective must be String")
		"chapter_card":
			if n != 0 and n != 3:
				_err(w, "chapter_card takes 0 or 3 args")
			seconds += 4.0
		"poem":
			if not (c[1] is Array):
				_err(w, "poem lines must be Array")
			else:
				var iv := 2.2
				if n >= 2 and c[2] is Dictionary:
					iv = float((c[2] as Dictionary).get("interval", 2.2))
				for l in c[1]:
					if not (l is String):
						_err(w, "poem line must be String")
				seconds += float((c[1] as Array).size()) * iv + 2.0
		"panel":
			_str_in(c[1], PANELS, w, "panel")
			if n >= 2 and not _num(c[2]):
				_err(w, "panel seconds must be number")
			seconds += float(c[2]) if n >= 2 and _num(c[2]) else 4.0
		"wait":
			if not _num(c[1]):
				_err(w, "wait seconds must be number")
			else:
				seconds += float(c[1])
		"music":
			_str_in(c[1], MUSIC, w, "music")
			if n >= 2 and not _num(c[2]):
				_err(w, "fade must be number")
		"music_stop", "ambience_stop":
			if n >= 1 and not _num(c[1]):
				_err(w, "fade must be number")
		"ambience":
			_str_in(c[1], AMB, w, "ambience")
		"sfx":
			_str_in(c[1], SFX, w, "sfx")
			if n >= 2 and not _num(c[2]):
				_err(w, "volume_db must be number")
		"wait_zone":
			if not _num(c[1]) or not _num(c[2]):
				_err(w, "wait_zone needs numeric x_min, x_max")
			elif float(c[1]) >= float(c[2]):
				_err(w, "wait_zone x_min >= x_max")
			if n >= 3 and not (c[3] is String):
				_err(w, "wait_zone hint must be String")
			if not actors.has("jingke"):
				_err(w, "wait_zone without a spawned player 'jingke'")
			seconds += 12.0
		"talkable":
			_need_actor(c[1], w)
			if not (c[2] is Array):
				_err(w, "talkable cmds must be Array")
			else:
				var save_a := actors.duplicate()
				var save_s := seconds
				_check_list(c[2], w + ">", false)
				seconds = save_s + (seconds - save_s) * 0.6
				actors = save_a
		"battle":
			_battle(c[1], w)
		"tutorial":
			_str_in(c[1], TUTORIAL, w, "tutorial step")
			if n >= 2 and not (c[2] is String):
				_err(w, "tutorial text must be String")
			seconds += 9.0
		"unlock_skill":
			_str_in(c[1], SKILLS, w, "skill")
		"flag":
			if not (c[1] is String):
				_err(w, "flag key must be String")
		"bond":
			if not (c[1] is int):
				_err(w, "bond delta must be int")
		"if_flag":
			if not (c[1] is String):
				_err(w, "flag key must be String")
			_branches(c, 3, w)
		"if_bond":
			if not (c[1] is int):
				_err(w, "if_bond min must be int")
			_branches(c, 2, w)
		"if_choice":
			if not (c[1] is int):
				_err(w, "if_choice index must be int")
			_branches(c, 2, w)
		"async":
			if not (c[1] is Array):
				_err(w, "async needs a command list")
			else:
				var save_s := seconds
				_check_list(c[1], w + ">", false)
				seconds = save_s
		"call":
			if not (c[1] is String):
				_err(w, "call method must be String")
			elif script_obj != null and not script_obj.has_method(str(c[1])):
				_err(w, "chapter script has no method '%s'" % c[1])
			else:
				seconds += 2.0
		"checkpoint", "next_chapter":
			pass
		"minigame":
			_str_in(c[1], MINIGAMES, w, "minigame")
			if n >= 2 and not (c[2] is Dictionary):
				_err(w, "minigame opts must be Dictionary")
			if str(c[1]) == "qte" and n >= 2 and c[2] is Dictionary:
				var o: Dictionary = c[2]
				if o.has("action") and not (str(o["action"]) in ["move_left", "move_right", "move_up", "move_down", "jump", "attack",
						"guard", "dodge", "skill_1", "skill_2", "skill_3", "interact"]):
					_err(w, "qte action unknown")
			seconds += 20.0 if str(c[1]) != "qte" else 4.0
		"map":
			_str_in(c[1], MAP_NODES, w, "map node")
			_str_in(c[2], MAP_NODES, w, "map node")
			if n >= 3 and not (c[3] is Dictionary):
				_err(w, "map opts must be Dictionary")
			seconds += 10.0
		"goto_chapter":
			_str_in(c[1], CHAPTER_IDS, w, "chapter id")
		"goto":
			if not (c[1] is String) or not (c[1] as String).begins_with("res://"):
				_err(w, "goto needs a res:// path")


func _grade(v, w: String) -> void:
	if v is String and (v as String).begins_with("#"):
		return
	_str_in(v, GRADES, w, "grade")


func _branches(c: Array, first: int, w: String) -> void:
	var base := actors.duplicate()
	var union := {}
	var longest := 0.0
	var s0 := seconds
	for bi in range(first, c.size()):
		if not (c[bi] is Array):
			_err(w, "branch must be a command list")
			continue
		actors = base.duplicate()
		seconds = s0
		_check_list(c[bi], w + (">then" if bi == first else ">else"), false)
		longest = maxf(longest, seconds - s0)
		for k in actors.keys():
			union[k] = actors[k]
	actors = union if not union.is_empty() else base
	seconds = s0 + longest


func _spawn(c: Array, w: String) -> void:
	if not (c[1] is String):
		_err(w, "actor id must be String")
		return
	var id: String = c[1]
	if not (c[2] is String):
		_err(w, "kind must be String")
		return
	var kind: String = c[2]
	if not _num(c[3]):
		_err(w, "x must be number")
	else:
		var x: float = float(c[3])
		if x < -0.3 or x > 1.3:
			_err(w, "x fraction out of range: %s" % str(x))
		last_x[id] = x
	if kind == "player":
		if id != "jingke":
			_warn(w, "player actor id is '%s' (expected 'jingke')" % id)
	elif kind.begins_with("ally:") or kind.begins_with("spar:"):
		if kind.substr(5) != "qinwuyang":
			_err(w, "unknown ally/spar '%s'" % kind)
	elif kind.begins_with("enemy:"):
		_str_in(kind.substr(6), COMBAT, w, "combat kind")
	elif kind.begins_with("npc:"):
		_str_in(kind.substr(4), SPRITES, w, "sprite id")
	elif kind.begins_with("prop:"):
		_str_in(kind.substr(5), PROPS, w, "prop id")
	else:
		_err(w, "unknown spawn kind '%s'" % kind)
	if actors.has(id):
		_err(w, "actor '%s' spawned twice on the same stage" % id)
	actors[id] = kind
	if c.size() >= 5:
		if not (c[4] is Dictionary):
			_err(w, "spawn opts must be Dictionary")
			return
		var o: Dictionary = c[4]
		for k in o.keys():
			if not (k in SPAWN_OPTS):
				_warn(w, "unusual spawn opt '%s'" % k)
		if o.has("face") and not (_num(o["face"]) and absi(int(o["face"])) == 1):
			_err(w, "spawn face must be 1 or -1")
		if o.has("row") and not (str(o["row"]) in ["back", "front"]):
			_err(w, "row must be back/front")
		if o.has("anim"):
			_str_in(o["anim"], ["idle", "move", "run", "light", "light2", "heavy", "dash", "guard", "jump", "skill", "hurt"], w, "anim")


func _choice(c: Array, w: String) -> void:
	choices += 1
	seconds += 6.0
	if not (c[1] is String):
		_err(w, "choice prompt must be String")
	if not (c[2] is Array) or (c[2] as Array).size() < 2:
		_err(w, "choice needs >= 2 options")
		return
	for opt in c[2]:
		if not (opt is Array) or (opt as Array).size() != 2 or not (opt[0] is String) or not (opt[1] is String):
			_err(w, "choice option must be [label, effect]")
			continue
		if (opt[0] as String).length() > 30:
			_warn(w, "long choice label: " + str(opt[0]))
		var eff: String = opt[1]
		if eff == "":
			continue
		for part in eff.split(";"):
			var p := part.strip_edges()
			if p == "bond+1" or p == "bond-1" or p == "":
				continue
			if p.begins_with("flag:") and p.length() > 5:
				continue
			_err(w, "bad choice effect '%s'" % p)


func _battle(v, w: String) -> void:
	battles += 1
	if not (v is Dictionary):
		_err(w, "battle config must be Dictionary")
		return
	var b: Dictionary = v
	for k in b.keys():
		if not (k in BATTLE_KEYS):
			_err(w, "unknown battle key '%s'" % k)
	if not b.has("end") or not (b["end"] is Dictionary):
		_err(w, "battle needs an 'end' Dictionary")
	else:
		var e: Dictionary = b["end"]
		var t: String = str(e.get("type", ""))
		if not (t in END_TYPES):
			_err(w, "bad end type '%s'" % t)
		if t == "boss_hp_below" and not _num(e.get("ratio", null)):
			_err(w, "boss_hp_below needs ratio")
		if t == "survive" and not _num(e.get("seconds", null)):
			_err(w, "survive needs seconds")
		if (t == "flee_hits" or t == "kills") and not (e.get("count", null) is int):
			_err(w, "%s needs int count" % t)
		if (t == "boss_hp_below" or t == "flee_hits") and not (b.has("boss") or b.has("boss_existing")):
			_err(w, "%s needs a boss" % t)
		if t == "enemy_yield" and not (b.has("use_existing") or b.has("boss_existing") or b.has("boss")):
			_err(w, "enemy_yield needs an existing enemy")
	if not b.has("objective") or not (b["objective"] is String):
		_err(w, "battle needs an objective String")
	if b.has("music"):
		_str_in(b["music"], MUSIC, w, "music")
	if b.has("arena"):
		var a = b["arena"]
		if not (a is Array) or (a as Array).size() != 2 or not _num(a[0]) or not _num(a[1]) or float(a[0]) >= float(a[1]):
			_err(w, "arena must be [a, b] with a < b")
	var est := 0.0
	if b.has("waves"):
		if not (b["waves"] is Array):
			_err(w, "waves must be Array")
		else:
			for wi in (b["waves"] as Array).size():
				var wave = b["waves"][wi]
				var ww := "%s.wave%d" % [w, wi]
				if not (wave is Dictionary):
					_err(ww, "wave must be Dictionary")
					continue
				var wd: Dictionary = wave
				for k in wd.keys():
					if not (k in ["spawn", "delay", "message", "alarm", "bark", "overlap"]):
						_err(ww, "unknown wave key '%s'" % k)
				if wd.has("message") and not (wd["message"] is String):
					_err(ww, "message must be String")
				if wd.has("delay") and not _num(wd["delay"]):
					_err(ww, "delay must be number")
				if not (wd.get("spawn", null) is Array):
					_err(ww, "wave needs spawn Array")
					continue
				for s in wd["spawn"]:
					if not (s is Array) or (s as Array).size() < 3:
						_err(ww, "spawn entry must be [kind, side|x, count, opts?]")
						continue
					_str_in(s[0], COMBAT, ww, "combat kind")
					var side = s[1]
					if not ((side is String and (side == "left" or side == "right")) or _num(side)):
						_err(ww, "side must be left/right or x")
					if not (s[2] is int) or int(s[2]) < 1:
						_err(ww, "count must be int >= 1")
					else:
						est += 9.0 * float(s[2])
					if (s as Array).size() >= 4 and not (s[3] is Dictionary):
						_err(ww, "spawn opts must be Dictionary")
	if b.has("boss"):
		if not (b["boss"] is Dictionary):
			_err(w, "boss must be Dictionary")
		else:
			var bo: Dictionary = b["boss"]
			_str_in(bo.get("kind", ""), COMBAT, w, "boss kind")
			if bo.has("x") and not _num(bo["x"]):
				_err(w, "boss x must be number")
		est += 50.0
	if b.has("boss_existing"):
		_need_actor(b["boss_existing"], w)
		var bk: String = str(actors.get(b["boss_existing"], ""))
		if not (bk.begins_with("enemy:") or bk.begins_with("spar:")):
			_err(w, "boss_existing '%s' is not an enemy actor (%s)" % [b["boss_existing"], bk])
		est += 60.0
	for key in ["use_existing", "allies"]:
		if b.has(key):
			if not (b[key] is Array):
				_err(w, "%s must be Array" % key)
			else:
				for a in b[key]:
					_need_actor(a, w)
	if b.has("use_existing"):
		est += 50.0
	var et: Dictionary = b.get("end", {}) if b.get("end", {}) is Dictionary else {}
	if str(et.get("type", "")) == "survive":
		est = maxf(est, float(et.get("seconds", 30.0)))
	seconds += maxf(est, 30.0)

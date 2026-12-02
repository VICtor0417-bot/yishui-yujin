extends SceneTree
## Story chapter validator (owned by story part A).
##
## Usage (PowerShell):
##   & "D:/Godot/4.7.2-stable/Godot_v4.7.2-stable_win64_console.exe" --headless --path "<project>" `
##       --log-file "$env:TEMP/godot_story.log" -s res://game/story/chapters/validate_chapters.gd
## Optional user args after "--": chapter file names to restrict the run (e.g. Ch1_Farewell.gd),
## "--strict" (warnings also fail the run), "--quiet" (no per-chapter warning lines).
##
## Every chapter source is read as text, its extends path is swapped in memory to the stub
## res://game/story/chapters/_stub/ChapterBase_stub.gd, compiled with GDScript.new(), instanced,
## and build() is called; the command list is then validated against the shared contract
## (ops, argument types, ids, actor lifetimes per stage, battle configs, nested lists).
## When res://game/story/ChapterBase.gd exists the chapter is ALSO loaded for real and its
## build() output is compared with the stub run. Exit code 1 when any error was found.

const CHAPTER_DIR := "res://game/story/chapters/"
const CHAPTER_FILES := ["Prologue.gd", "Ch1_Farewell.gd", "Ch2_Boat.gd", "Ch3_Spar.gd", "Ch4_Pass.gd",
	"Ch5_Palace.gd", "Ch6_Assassination.gd", "Ch7_Escape.gd", "Ch8_Return.gd", "Ending.gd"]
const REAL_BASE := "res://game/story/ChapterBase.gd"
const STUB_BASE := "res://game/story/chapters/_stub/ChapterBase_stub.gd"
const MAX_LINE := 60
const MAX_CHOICE_LABEL := 26

const BACKDROPS := ["s01", "s02", "s03", "s04", "s05", "s06", "s07", "s08", "s09", "s10", "s11", "s12", "s13", "s14",
	"yan_ferry", "reed_mist", "sand_bank", "sunrise_boat", "qin_pass", "qin_city", "palace_gate", "throne_hall", "ruined_ferry"]
const LAYERED_BACKDROPS := ["yan_ferry", "reed_mist", "sand_bank", "sunrise_boat", "qin_pass", "qin_city", "palace_gate",
	"throne_hall", "ruined_ferry"]
const SPRITES := ["jingke", "qinwuyang", "qin_king", "qin_sword", "qin_spear", "qin_crossbow", "qin_captain",
	"bandit_sword", "bandit_spear", "bandit_chief", "prince_dan", "gao_jianli", "white_guest_a", "white_guest_b",
	"white_guest_c", "xia_wuju", "meng_jia", "npc_farmer", "npc_mourner", "npc_mourner_b", "npc_old_woman", "npc_attendant", "npc_qin_guard_b", "npc_qin_soldier_b", "npc_qin_official_b", "npc_boatman", "npc_woman", "npc_child",
	"npc_elder", "npc_merchant", "npc_qin_soldier", "npc_qin_guard", "npc_qin_official"]
const PROPS := ["zhu", "map_box", "head_box", "map_scroll_rolled", "map_scroll_open", "map_scroll_open_nodagger",
	"dagger", "medicine_bag", "crossbow", "bronze_pillar", "willow_branch", "wine_jar", "seal_red", "boat"]
const COMBAT_KINDS := ["jingke", "qinwuyang_spar", "qinwuyang_ally", "bandit_sword", "bandit_spear", "bandit_chief",
	"qin_sword", "qin_spear", "qin_crossbow", "qin_captain", "qin_king", "dummy"]
const ENEMY_KINDS := ["bandit_sword", "bandit_spear", "bandit_chief", "qin_sword", "qin_spear", "qin_crossbow",
	"qin_captain", "qin_king", "dummy"]
const SPEAKERS := ["jingke", "qinwuyang", "dan", "gaojianli", "guest", "crowd", "elder", "child", "boatman", "bandit",
	"bandit_chief", "gate_officer", "mengjia", "king", "herald", "xiawuju", "minister", "guard", "captain", "soldier",
	"tianguang", "fanwuji", "narrator", "unknown"]
const MUSIC := ["title", "farewell", "farewell_song", "river_night", "journey", "battle", "qin_palace", "tension",
	"boss_king", "spar_tense", "palace_strike", "escape", "lament", "return", "ending"]
const AMBIENCE := ["amb_river", "amb_reeds", "amb_night", "amb_rain", "amb_palace", "amb_wind", "amb_city", "amb_fire"]
const SFX := ["ui_hover", "ui_click", "ui_confirm", "ui_back", "page_turn", "text_blip", "seal_stamp", "brush_stroke",
	"chapter_gong", "choice_select", "swing_light", "swing_heavy", "swing_whoosh", "spear_thrust", "hit_flesh_light",
	"hit_flesh_heavy", "hit_wood", "clash", "block", "parry_perfect", "posture_break", "execution", "dodge",
	"perfect_dodge", "jump", "land", "footstep_dirt", "footstep_stone", "footstep_wood", "skill_frost", "skill_wind",
	"skill_ultimate", "ultimate_slash", "qi_ready", "arrow_shot", "arrow_hit", "arrow_whiz", "enemy_death", "body_fall",
	"player_hurt", "heartbeat", "sword_draw", "dagger_reveal", "cloth_tear", "pillar_hit", "bell_toll", "drum_hit",
	"alarm_drum", "gate_slam", "crowd_gasp", "rage", "medicine_bag", "shatter", "wind_gust", "water_splash", "zhu_note",
	"zhu_phrase"]
const MAP_NODES := ["ji", "yishui", "zhongshan", "handan", "taihang", "hangu", "xianyang"]
const WEATHER := ["none", "rain", "snow", "petals", "leaves", "reeds", "mist", "fireflies", "embers", "dust", "light_rays"]
const GRADES := ["normal", "dawn", "day", "dusk", "night", "rain", "palace", "ink", "blood", "memory"]
const PANELS := ["zhu_song", "map_unroll", "dagger", "sleeve", "pillar", "wuyang_fall", "moon_sit", "seasons"]
const MINIGAMES := ["unroll_map", "calm", "qte"]
const TUTORIAL_STEPS := ["move", "jump", "light", "combo", "heavy", "charge", "guard", "parry", "dodge",
	"perfect_dodge", "skill_1", "skill_2", "skill_3", "execute"]
const EMOTES := ["!", "?", "…", "怒", "泪", "心"]
const SPAR_MODES := ["idle", "guard", "slow_attack", "thrust_only", "spar"]
const SKILLS := ["yishui_han", "feng_xiaoxiao", "tuqiong"]
const CAPTION_STYLES := ["place", "narration", "quote", "hint"]
const SAY_STYLES := ["normal", "shout", "thought", "whisper"]
const ROWS := ["back", "front"]
const STD_ANIMS := ["idle", "move", "run", "light", "light2", "heavy", "dash", "guard", "jump", "skill", "hurt"]
const END_TYPES := ["all_dead", "boss_hp_below", "survive", "flee_hits", "enemy_yield", "kills"]
const BATTLE_KEYS := ["arena", "waves", "boss", "boss_existing", "use_existing", "allies", "end", "objective", "music",
	"wave_every"]
const WAVE_KEYS := ["spawn", "delay", "message", "alarm", "bark", "overlap"]
const STAGE_OPT_KEYS := ["weather", "intensity", "grade", "music", "ambience", "camera_x", "zoom", "bounds", "boat"]
const CAMERA_KEYS := ["x", "zoom", "time", "follow", "wait"]
const SAY_OPT_KEYS := ["name", "portrait", "style", "auto"]
const KNOWN_SPAWN_OPTS := ["face", "anim", "scale", "alpha", "tint", "row", "on_boat", "y_offset", "phase", "pillars",
	"mode", "wounded", "hp", "level", "name", "flip", "hold"]
const INPUT_ACTIONS := ["move_left", "move_right", "move_up", "move_down", "jump", "attack", "guard", "dodge",
	"skill_1", "skill_2", "skill_3", "interact", "advance", "pause", "skip"]
const CHAPTER_IDS := ["prologue", "ch1", "ch2", "ch3", "ch4", "ch5", "ch6", "ch7", "ch8", "ending"]
const END_OPS := ["next_chapter", "goto", "goto_chapter"]

## Seconds used for the time estimate.
const T_SAY := 3.5
const T_NARRATE := 4.5
const T_BATTLE := 80.0
const T_TUTORIAL := 8.0
const T_WAIT_ZONE := 25.0

var _frame := 0
var _strict := false
var _quiet := false
var _only: Array = []


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false
	var code := _run()
	quit(code)
	return true


func _run() -> int:
	for a in OS.get_cmdline_user_args():
		var s: String = str(a)
		if s == "--strict":
			_strict = true
		elif s == "--quiet":
			_quiet = true
		elif s.ends_with(".gd"):
			_only.append(s.get_file())
	var real_base := FileAccess.file_exists(REAL_BASE) or ResourceLoader.exists(REAL_BASE)
	print("=== 荆轲：易水余烬 · chapter validator ===")
	print("real ChapterBase.gd present: %s" % str(real_base))
	var total_err := 0
	var total_warn := 0
	var checked := 0
	for f in CHAPTER_FILES:
		var fname: String = str(f)
		if not _only.is_empty() and not _only.has(fname):
			continue
		var path := CHAPTER_DIR + fname
		if not FileAccess.file_exists(path):
			print("[%s] not present yet — skipped" % fname)
			continue
		checked += 1
		var res := _validate_file(path, real_base)
		total_err += int(res.get("errors", 0))
		total_warn += int(res.get("warnings", 0))
	print("=== TOTAL: %d chapter(s) checked, %d error(s), %d warning(s) ===" % [checked, total_err, total_warn])
	if total_err > 0 or (_strict and total_warn > 0):
		return 1
	return 0


# ------------------------------------------------------------------ per file

func _new_ctx(fname: String) -> Dictionary:
	return {"file": fname, "errors": [], "warnings": [], "n_cmds": 0, "n_lines": 0, "n_opt_lines": 0,
		"n_battles": 0, "n_choices": 0, "n_talkables": 0, "inst": null, "stage": "", "last_choice_n": 0,
		"checkpoint_armed": false, "optional": 0, "speakers": {}}


func _validate_file(path: String, real_base: bool) -> Dictionary:
	var ctx := _new_ctx(path.get_file())
	var src := FileAccess.get_file_as_string(path)
	if src.is_empty():
		_err(ctx, "-", "cannot read source (empty file?)")
		return _report(ctx, 0.0)
	var first_extends := ""
	for raw_line in src.split("\n"):
		var line: String = str(raw_line).strip_edges()
		if line.begins_with("extends"):
			first_extends = line
			break
	if first_extends != "extends \"res://game/story/ChapterBase.gd\"":
		_err(ctx, "-", "first line must be: extends \"res://game/story/ChapterBase.gd\" (found: %s)" % first_extends)
	for raw_line in src.split("\n"):
		var line: String = str(raw_line).strip_edges()
		if line.begins_with("class_name"):
			_err(ctx, "-", "chapter scripts must not declare class_name")
	var stub_src := src.replace("\"res://game/story/ChapterBase.gd\"", "\"%s\"" % STUB_BASE)
	var script := GDScript.new()
	script.source_code = stub_src
	var rc := script.reload()
	if rc != OK:
		_err(ctx, "-", "compile against the stub failed (error %d) — see the parse error printed above" % rc)
		return _report(ctx, 0.0)
	if not script.can_instantiate():
		_err(ctx, "-", "compiled script cannot be instantiated")
		return _report(ctx, 0.0)
	var inst: Object = script.new()
	if inst == null or not inst.has_method("build"):
		_err(ctx, "-", "instance has no build()")
		return _report(ctx, 0.0)
	var built: Variant = inst.call("build")
	if not (built is Array):
		_err(ctx, "-", "build() must return an Array (got %s)" % type_string(typeof(built)))
		_free(inst)
		return _report(ctx, 0.0)
	var cmds: Array = built
	ctx["inst"] = inst
	if cmds.is_empty():
		_err(ctx, "-", "build() returned an empty list")
	else:
		var first: Variant = cmds[0]
		if not (first is Array) or (first as Array).is_empty() or str((first as Array)[0]) != "chapter_card":
			_warn(ctx, "#1", "chapter should start with [\"chapter_card\"]")
		var last: Variant = cmds[cmds.size() - 1]
		if not (last is Array) or (last as Array).is_empty() or not END_OPS.has(str((last as Array)[0])):
			_err(ctx, "#%d" % cmds.size(), "chapter must end with next_chapter / goto / goto_chapter")
	var actors := {}
	var secs := _check_list(cmds, ctx, actors, "#")
	if real_base:
		_real_load(ctx, path, cmds)
	ctx["inst"] = null
	_free(inst)
	return _report(ctx, secs)


func _real_load(ctx: Dictionary, path: String, stub_cmds: Array) -> void:
	var res: Resource = load(path)
	if res == null or not (res is GDScript):
		_err(ctx, "-", "real load(%s) failed against ChapterBase.gd" % path)
		return
	var gd := res as GDScript
	if not gd.can_instantiate():
		_err(ctx, "-", "real chapter script cannot be instantiated (ChapterBase.gd compile problem?)")
		return
	var inst: Object = gd.new()
	if inst == null or not inst.has_method("build"):
		_err(ctx, "-", "real instance has no build()")
		_free(inst)
		return
	var built: Variant = inst.call("build")
	if not (built is Array):
		_err(ctx, "-", "real build() did not return an Array")
	elif (built as Array).size() != stub_cmds.size() or var_to_str(built) != var_to_str(stub_cmds):
		_warn(ctx, "-", "real build() output differs from the stub run (ChapterBase.build side effects?)")
	else:
		print("[%s] real load against ChapterBase.gd: OK" % ctx["file"])
	_free(inst)


func _free(o: Object) -> void:
	if o == null:
		return
	if o is Node:
		(o as Node).free()


func _report(ctx: Dictionary, secs: float) -> Dictionary:
	var errs: Array = ctx["errors"]
	var warns: Array = ctx["warnings"]
	var status := "OK" if errs.is_empty() else "FAILED"
	var speakers: Dictionary = ctx["speakers"]
	print("[%s] %s — %d commands, %d dialogue lines (+%d optional talk lines), %d choices, %d battles, %d talkables, est. %.1f min; speakers: %s" % [
		ctx["file"], status, int(ctx["n_cmds"]), int(ctx["n_lines"]), int(ctx["n_opt_lines"]), int(ctx["n_choices"]),
		int(ctx["n_battles"]), int(ctx["n_talkables"]), secs / 60.0, ", ".join(PackedStringArray(speakers.keys()))])
	for e in errs:
		print("  ERROR %s" % str(e))
	if not _quiet:
		for w in warns:
			print("  warn  %s" % str(w))
	return {"errors": errs.size(), "warnings": warns.size()}


func _err(ctx: Dictionary, p: String, msg: String) -> void:
	(ctx["errors"] as Array).append("%s: %s" % [p, msg])


func _warn(ctx: Dictionary, p: String, msg: String) -> void:
	(ctx["warnings"] as Array).append("%s: %s" % [p, msg])


# ------------------------------------------------------------------ helpers

func _short(v: Variant) -> String:
	var s := var_to_str(v)
	if s.length() > 80:
		s = s.substr(0, 80) + "…"
	return s


func _is_num(v: Variant) -> bool:
	return v is int or v is float


func _num(v: Variant, fallback: float = 0.0) -> float:
	if v is int or v is float:
		return float(v)
	return fallback


func _arg(cmd: Array, i: int, fallback: Variant = null) -> Variant:
	if i < cmd.size():
		return cmd[i]
	return fallback


func _nargs(ctx: Dictionary, p: String, cmd: Array, lo: int, hi: int) -> bool:
	var n := cmd.size() - 1
	if n < lo or (hi >= 0 and n > hi):
		var want := ("%d" % lo) if lo == hi else ("%d..%s" % [lo, ("%d" % hi) if hi >= 0 else "n"])
		_err(ctx, p, "expects %s argument(s), got %d: %s" % [want, n, _short(cmd)])
		return false
	return true


func _need_str(ctx: Dictionary, p: String, v: Variant, what: String, allow_empty: bool = false) -> bool:
	if not (v is String) or (not allow_empty and str(v).is_empty()):
		_err(ctx, p, "%s must be a %sString (got %s)" % [what, "" if allow_empty else "non-empty ", _short(v)])
		return false
	return true


func _need_num(ctx: Dictionary, p: String, v: Variant, what: String, lo: float = -INF, hi: float = INF) -> bool:
	if not _is_num(v):
		_err(ctx, p, "%s must be a number (got %s)" % [what, _short(v)])
		return false
	var f := float(v)
	if f < lo or f > hi:
		_err(ctx, p, "%s = %s is outside [%s, %s]" % [what, str(f), str(lo), str(hi)])
		return false
	return true


func _need_bool(ctx: Dictionary, p: String, v: Variant, what: String) -> bool:
	if not (v is bool):
		_err(ctx, p, "%s must be true/false (got %s)" % [what, _short(v)])
		return false
	return true


func _need_in(ctx: Dictionary, p: String, v: Variant, list: Array, what: String) -> bool:
	if not (v is String) or not list.has(v):
		_err(ctx, p, "unknown %s %s" % [what, _short(v)])
		return false
	return true


func _check_x(ctx: Dictionary, p: String, v: Variant, what: String = "x") -> bool:
	if not _is_num(v):
		_err(ctx, p, "%s must be a fraction of the walkable range (got %s)" % [what, _short(v)])
		return false
	var f := float(v)
	if f < -0.35 or f > 1.35:
		_err(ctx, p, "%s = %s is far outside the walkable range (fractions 0..1, ±0.1 for off-screen)" % [what, str(f)])
		return false
	if f < -0.2 or f > 1.2:
		_warn(ctx, p, "%s = %s is well off-screen" % [what, str(f)])
	return true


func _check_text(ctx: Dictionary, p: String, v: Variant, what: String = "text", limit: int = MAX_LINE, allow_empty: bool = false) -> bool:
	if not _need_str(ctx, p, v, what, allow_empty):
		return false
	var s: String = v
	if s.length() > limit:
		_err(ctx, p, "%s is %d chars (max %d): %s" % [what, s.length(), limit, s])
		return false
	if s.find("\"") != -1:
		_warn(ctx, p, "%s contains a straight double quote; prefer 「」" % what)
	return true


func _need_actor(ctx: Dictionary, p: String, actors: Dictionary, v: Variant) -> bool:
	if not (v is String) or str(v).is_empty():
		_err(ctx, p, "actor id must be a non-empty String (got %s)" % _short(v))
		return false
	if not actors.has(v):
		_err(ctx, p, "actor '%s' is not spawned on the current stage (spawn it after the last stage command, before use)" % str(v))
		return false
	return true


func _actor_kind(actors: Dictionary, id: String) -> String:
	if not actors.has(id):
		return ""
	var a: Dictionary = actors[id]
	return str(a.get("kind", ""))


func _has_player(actors: Dictionary) -> bool:
	for k in actors.keys():
		var a: Dictionary = actors[k]
		if str(a.get("kind", "")) == "player":
			return true
	return false


func _stage_width(ctx: Dictionary) -> float:
	return 3200.0 if LAYERED_BACKDROPS.has(str(ctx["stage"])) else 2300.0


# ------------------------------------------------------------------ lists

func _check_list(list: Array, ctx: Dictionary, actors: Dictionary, path: String) -> float:
	var secs := 0.0
	for i in list.size():
		var p := "%s%d" % [path, i + 1]
		var c: Variant = list[i]
		if not (c is Array) or (c as Array).is_empty() or not ((c as Array)[0] is String):
			_err(ctx, p, "not a command (expected [op, args...]): %s" % _short(c))
			continue
		var cmd: Array = c
		ctx["n_cmds"] = int(ctx["n_cmds"]) + 1
		secs += _check_cmd(cmd, ctx, actors, "%s[%s]" % [p, str(cmd[0])])
	return secs


## Validates then/else branches; afterwards `actors` holds only actors guaranteed on both paths.
func _check_branches(cmd: Array, first: int, ctx: Dictionary, actors: Dictionary, p: String) -> float:
	var then_v: Variant = _arg(cmd, first, null)
	var else_v: Variant = _arg(cmd, first + 1, [])
	if not (then_v is Array):
		_err(ctx, p, "then-branch must be an Array of commands (got %s)" % _short(then_v))
		return 0.0
	if not (else_v is Array):
		_err(ctx, p, "else-branch must be an Array of commands (got %s)" % _short(else_v))
		else_v = []
	if cmd.size() > first + 2:
		_err(ctx, p, "too many arguments (then, else only)")
	var a1: Dictionary = actors.duplicate(true)
	var a2: Dictionary = actors.duplicate(true)
	var s1 := _check_list(then_v as Array, ctx, a1, p + ">then#")
	var s2 := _check_list(else_v as Array, ctx, a2, p + ">else#")
	var keys: Array = actors.keys()
	for k in keys:
		if not (a1.has(k) and a2.has(k)):
			actors.erase(k)
	for k in a1.keys():
		if a2.has(k):
			actors[k] = a1[k]
	return maxf(s1, s2)


# ------------------------------------------------------------------ commands

func _check_cmd(cmd: Array, ctx: Dictionary, actors: Dictionary, p: String) -> float:
	var op: String = cmd[0]
	match op:
		# ---------------------------------------------------------- scene & look
		"stage":
			if not _nargs(ctx, p, cmd, 1, 2):
				return 0.0
			_need_in(ctx, p, cmd[1], BACKDROPS, "backdrop id")
			actors.clear()
			ctx["stage"] = str(cmd[1])
			ctx["boat"] = false
			if cmd.size() > 2:
				_check_stage_opts(ctx, p, cmd[2])
			return 2.0
		"fade_out", "fade_in", "ink_out", "ink_in":
			if not _nargs(ctx, p, cmd, 0, 1):
				return 0.0
			if cmd.size() > 1:
				if _need_num(ctx, p, cmd[1], "time", 0.0, 10.0):
					return float(cmd[1])
				return 0.0
			return 1.0
		"weather":
			if _nargs(ctx, p, cmd, 1, 2):
				_need_in(ctx, p, cmd[1], WEATHER, "weather kind")
				if cmd.size() > 2:
					_need_num(ctx, p, cmd[2], "intensity", 0.0, 3.0)
			return 0.0
		"grade":
			if _nargs(ctx, p, cmd, 1, 2):
				_check_grade(ctx, p, cmd[1])
				if cmd.size() > 2:
					_need_num(ctx, p, cmd[2], "time", 0.0, 30.0)
			return 0.0
		"letterbox", "control", "hud", "rage":
			if _nargs(ctx, p, cmd, 1, 1):
				_need_bool(ctx, p, cmd[1], "value")
				if op == "rage" and not _has_player(actors):
					_err(ctx, p, "rage needs a spawned player")
			return 0.0
		"flash":
			if _nargs(ctx, p, cmd, 0, 2):
				if cmd.size() > 1 and (not (cmd[1] is String) or not Color.html_is_valid(str(cmd[1]))):
					_err(ctx, p, "flash colour must be \"#rrggbb\" (got %s)" % _short(cmd[1]))
				if cmd.size() > 2:
					_need_num(ctx, p, cmd[2], "time", 0.0, 5.0)
			return 0.0
		"shake":
			if _nargs(ctx, p, cmd, 0, 1) and cmd.size() > 1:
				_need_num(ctx, p, cmd[1], "amount", 0.0, 3.0)
			return 0.0
		"slowmo":
			if _nargs(ctx, p, cmd, 2, 2):
				_need_num(ctx, p, cmd[1], "scale", 0.01, 1.0)
				_need_num(ctx, p, cmd[2], "real_seconds", 0.0, 10.0)
			return 0.0
		"camera":
			if _nargs(ctx, p, cmd, 1, 1):
				return _check_camera(ctx, p, actors, cmd[1])
			return 0.0
		# ---------------------------------------------------------- actors
		"spawn":
			_check_spawn(ctx, p, actors, cmd)
			return 0.0
		"despawn":
			if _nargs(ctx, p, cmd, 1, 1) and _need_actor(ctx, p, actors, cmd[1]):
				actors.erase(cmd[1])
			return 0.0
		"move", "run":
			if not _nargs(ctx, p, cmd, 2, 4):
				return 0.0
			if not _need_actor(ctx, p, actors, cmd[1]) or not _check_x(ctx, p, cmd[2]):
				return 0.0
			var speed := 140.0 if op == "move" else 320.0
			if cmd.size() > 3 and _need_num(ctx, p, cmd[3], "speed", 10.0, 2000.0):
				speed = float(cmd[3])
			var wait := true
			if cmd.size() > 4 and _need_bool(ctx, p, cmd[4], "wait"):
				wait = bool(cmd[4])
			var a: Dictionary = actors[cmd[1]]
			var old_x: float = _num(a.get("x", cmd[2]), float(cmd[2]))
			a["x"] = float(cmd[2])
			if _actor_kind(actors, str(cmd[1])).begins_with("prop:"):
				_warn(ctx, p, "moving a prop")
			if wait:
				return minf(absf(float(cmd[2]) - old_x) * _stage_width(ctx) / speed, 12.0)
			return 0.0
		"teleport":
			if _nargs(ctx, p, cmd, 2, 2) and _need_actor(ctx, p, actors, cmd[1]) and _check_x(ctx, p, cmd[2]):
				var a: Dictionary = actors[cmd[1]]
				a["x"] = float(cmd[2])
			return 0.0
		# v1.7: 相对走位 / 相对刷新
		"chase":
			if _nargs(ctx, p, cmd, 2, 4) and _need_actor(ctx, p, actors, cmd[1]) and _need_actor(ctx, p, actors, cmd[2]):
				pass
			return 0.0
		"spawn_near":
			if _nargs(ctx, p, cmd, 4, 5):
				_need_actor(ctx, p, actors, cmd[3])
			return 0.0
		"face":
			if _nargs(ctx, p, cmd, 2, 2) and _need_actor(ctx, p, actors, cmd[1]):
				var d: Variant = cmd[2]
				if d is String:
					if _need_actor(ctx, p, actors, d) and str(d) == str(cmd[1]):
						_warn(ctx, p, "actor faces itself")
				elif not (_is_num(d) and (int(d) == 1 or int(d) == -1)):
					_err(ctx, p, "face direction must be 1, -1 or an actor id (got %s)" % _short(d))
			return 0.0
		"anim":
			if _nargs(ctx, p, cmd, 2, 3) and _need_actor(ctx, p, actors, cmd[1]):
				if _need_str(ctx, p, cmd[2], "animation name") and not STD_ANIMS.has(cmd[2]):
					_warn(ctx, p, "non-standard animation '%s' (standard: %s)" % [str(cmd[2]), ", ".join(PackedStringArray(STD_ANIMS))])
				if cmd.size() > 3:
					_need_bool(ctx, p, cmd[3], "hold")
			return 0.0
		"emote":
			if _nargs(ctx, p, cmd, 2, 2) and _need_actor(ctx, p, actors, cmd[1]):
				_need_in(ctx, p, cmd[2], EMOTES, "emote")
			return 0.6
		"fade_actor":
			if _nargs(ctx, p, cmd, 2, 3) and _need_actor(ctx, p, actors, cmd[1]):
				_need_num(ctx, p, cmd[2], "alpha", 0.0, 1.0)
				if cmd.size() > 3 and _need_num(ctx, p, cmd[3], "time", 0.0, 10.0):
					return float(cmd[3]) * 0.5
			return 0.0
		"jump":
			if _nargs(ctx, p, cmd, 1, 1):
				_need_actor(ctx, p, actors, cmd[1])
			return 0.6
		"actor_call":
			if _nargs(ctx, p, cmd, 2, -1) and _need_actor(ctx, p, actors, cmd[1]):
				_need_str(ctx, p, cmd[2], "method name")
			return 0.0
		"spar_mode":
			if _nargs(ctx, p, cmd, 2, 2) and _need_actor(ctx, p, actors, cmd[1]):
				if not _actor_kind(actors, str(cmd[1])).begins_with("spar:"):
					_err(ctx, p, "spar_mode target '%s' is not a spar:* actor" % str(cmd[1]))
				_need_in(ctx, p, cmd[2], SPAR_MODES, "spar mode")
			return 0.0
		"heal_player":
			if _nargs(ctx, p, cmd, 1, 1):
				var v: Variant = cmd[1]
				if not (_is_num(v) or (v is String and str(v) == "full")):
					_err(ctx, p, "heal amount must be a number or \"full\" (got %s)" % _short(v))
				if not _has_player(actors):
					_err(ctx, p, "heal_player needs a spawned player")
			return 0.0
		# ---------------------------------------------------------- dialogue & text
		"say":
			if not _nargs(ctx, p, cmd, 2, 3):
				return 0.0
			if _need_in(ctx, p, cmd[1], SPEAKERS, "speaker id"):
				var spk: Dictionary = ctx["speakers"]
				spk[str(cmd[1])] = true
			_check_text(ctx, p, cmd[2], "line")
			var auto := false
			if cmd.size() > 3:
				auto = _check_say_opts(ctx, p, cmd[3])
			_count_line(ctx)
			return 1.8 if auto else T_SAY
		"narrate":
			if not _nargs(ctx, p, cmd, 1, 2):
				return 0.0
			_check_text(ctx, p, cmd[1], "narration")
			if cmd.size() > 2:
				_check_say_opts(ctx, p, cmd[2])
			_count_line(ctx)
			return T_NARRATE
		"choice":
			_check_choice(ctx, p, cmd)
			return 6.0
		"caption":
			if not _nargs(ctx, p, cmd, 1, 4):
				return 0.0
			var style := "place"
			if cmd.size() > 3 and _need_in(ctx, p, cmd[3], CAPTION_STYLES, "caption style"):
				style = str(cmd[3])
			_check_text(ctx, p, cmd[1], "caption", 40 if style == "quote" else MAX_LINE)
			var dur := 3.0
			if cmd.size() > 2 and _need_num(ctx, p, cmd[2], "duration", 0.3, 30.0):
				dur = float(cmd[2])
			if cmd.size() > 4 and _need_bool(ctx, p, cmd[4], "wait") and bool(cmd[4]):
				return dur
			return 0.0
		"hint":
			if _nargs(ctx, p, cmd, 1, 2):
				_check_text(ctx, p, cmd[1], "hint")
				if cmd.size() > 2:
					_need_num(ctx, p, cmd[2], "seconds", 0.3, 30.0)
			return 0.0
		"objective":
			if _nargs(ctx, p, cmd, 1, 1):
				_check_text(ctx, p, cmd[1], "objective", 30, true)
			return 0.0
		"chapter_card":
			if cmd.size() != 1 and cmd.size() != 4:
				_err(ctx, p, "chapter_card takes no args or [num, name, subtitle]")
			elif cmd.size() == 4:
				for i in range(1, 4):
					_need_str(ctx, p, cmd[i], "chapter_card field", true)
			return 5.0
		"poem":
			if not _nargs(ctx, p, cmd, 1, 2):
				return 0.0
			var interval := 2.2
			if cmd.size() > 2:
				if cmd[2] is Dictionary:
					var o: Dictionary = cmd[2]
					for k in o.keys():
						if str(k) != "interval":
							_warn(ctx, p, "unknown poem option '%s'" % str(k))
					if o.has("interval") and _need_num(ctx, p, o["interval"], "interval", 0.3, 10.0):
						interval = float(o["interval"])
				else:
					_err(ctx, p, "poem options must be a Dictionary")
			if not (cmd[1] is Array) or (cmd[1] as Array).is_empty():
				_err(ctx, p, "poem lines must be a non-empty Array of Strings")
				return 0.0
			for line in (cmd[1] as Array):
				_check_text(ctx, p, line, "poem line", 16)
			return interval * float((cmd[1] as Array).size()) + 2.0
		"panel":
			if not _nargs(ctx, p, cmd, 1, 2):
				return 0.0
			_need_in(ctx, p, cmd[1], PANELS, "panel id")
			if cmd.size() > 2 and _need_num(ctx, p, cmd[2], "seconds", 0.5, 30.0):
				return float(cmd[2])
			return 4.0
		# ---------------------------------------------------------- flow & audio
		"wait":
			if _nargs(ctx, p, cmd, 1, 1) and _need_num(ctx, p, cmd[1], "seconds", 0.0, 60.0):
				return float(cmd[1])
			return 0.0
		"music":
			if _nargs(ctx, p, cmd, 1, 3):
				_need_in(ctx, p, cmd[1], MUSIC, "music id")
				if cmd.size() > 2:
					_need_num(ctx, p, cmd[2], "fade", 0.0, 20.0)
				if cmd.size() > 3:
					_need_num(ctx, p, cmd[3], "volume_db", -60.0, 12.0)
			return 0.0
		"music_stop", "ambience_stop":
			if _nargs(ctx, p, cmd, 0, 1) and cmd.size() > 1:
				_need_num(ctx, p, cmd[1], "fade", 0.0, 20.0)
			return 0.0
		"ambience":
			if _nargs(ctx, p, cmd, 1, 3):
				_need_in(ctx, p, cmd[1], AMBIENCE, "ambience id")
				for i in range(2, cmd.size()):
					_need_num(ctx, p, cmd[i], "ambience arg", -60.0, 20.0)
			return 0.0
		"sfx":
			if _nargs(ctx, p, cmd, 1, 2):
				_need_in(ctx, p, cmd[1], SFX, "sfx id")
				if cmd.size() > 2:
					_need_num(ctx, p, cmd[2], "volume_db", -60.0, 12.0)
			return 0.0
		"wait_zone":
			if _nargs(ctx, p, cmd, 2, 3):
				if _check_x(ctx, p, cmd[1], "x_min") and _check_x(ctx, p, cmd[2], "x_max") and float(cmd[1]) >= float(cmd[2]):
					_err(ctx, p, "x_min must be < x_max")
				if cmd.size() > 3:
					_check_text(ctx, p, cmd[3], "hint", MAX_LINE, true)
				if not _has_player(actors):
					_err(ctx, p, "wait_zone needs a spawned player")
			return T_WAIT_ZONE
		"talkable":
			if _nargs(ctx, p, cmd, 2, 2) and _need_actor(ctx, p, actors, cmd[1]):
				if _actor_kind(actors, str(cmd[1])) == "player":
					_err(ctx, p, "the player cannot be talkable")
				if not (cmd[2] is Array) or (cmd[2] as Array).is_empty():
					_err(ctx, p, "talkable commands must be a non-empty Array")
				else:
					ctx["n_talkables"] = int(ctx["n_talkables"]) + 1
					ctx["optional"] = int(ctx["optional"]) + 1
					var copy: Dictionary = actors.duplicate(true)
					_check_list(cmd[2] as Array, ctx, copy, p + ">talk#")
					ctx["optional"] = int(ctx["optional"]) - 1
					for k in copy.keys():
						if not actors.has(k):
							_warn(ctx, p, "talkable spawns '%s' (it only exists after that conversation)" % str(k))
					for k in actors.keys():
						if not copy.has(k):
							_err(ctx, p, "talkable despawns '%s' — later references would break" % str(k))
			return 0.0
		"battle":
			_check_battle(ctx, p, actors, cmd)
			return T_BATTLE
		"tutorial":
			if _nargs(ctx, p, cmd, 1, 2):
				_need_in(ctx, p, cmd[1], TUTORIAL_STEPS, "tutorial step")
				if cmd.size() > 2:
					_check_text(ctx, p, cmd[2], "tutorial text")
				if not _has_player(actors):
					_err(ctx, p, "tutorial needs a spawned player")
			return T_TUTORIAL
		"unlock_skill":
			if _nargs(ctx, p, cmd, 1, 1):
				_need_in(ctx, p, cmd[1], SKILLS, "skill id")
			return 0.0
		"flag":
			if _nargs(ctx, p, cmd, 1, 2):
				_need_str(ctx, p, cmd[1], "flag key")
			return 0.0
		"bond":
			if _nargs(ctx, p, cmd, 1, 1) and not (cmd[1] is int):
				_err(ctx, p, "bond delta must be an int")
			return 0.0
		"if_flag":
			if not _nargs(ctx, p, cmd, 3, 4):
				return 0.0
			_need_str(ctx, p, cmd[1], "flag key")
			return _check_branches(cmd, 3, ctx, actors, p)
		"if_bond":
			if not _nargs(ctx, p, cmd, 2, 3):
				return 0.0
			if not (cmd[1] is int):
				_err(ctx, p, "if_bond min must be an int")
			return _check_branches(cmd, 2, ctx, actors, p)
		"if_choice":
			if not _nargs(ctx, p, cmd, 2, 3):
				return 0.0
			if not (cmd[1] is int):
				_err(ctx, p, "if_choice index must be an int")
			elif int(ctx["last_choice_n"]) <= 0:
				_err(ctx, p, "if_choice without a preceding choice")
			elif int(cmd[1]) < 0 or int(cmd[1]) >= int(ctx["last_choice_n"]):
				_err(ctx, p, "if_choice index %d out of range for the last choice (%d options)" % [int(cmd[1]), int(ctx["last_choice_n"])])
			return _check_branches(cmd, 2, ctx, actors, p)
		"async":
			if _nargs(ctx, p, cmd, 1, 1):
				if not (cmd[1] is Array):
					_err(ctx, p, "async body must be an Array of commands")
				else:
					var copy: Dictionary = actors.duplicate(true)
					_check_list(cmd[1] as Array, ctx, copy, p + ">async#")
					for k in actors.keys():
						if not copy.has(k):
							actors.erase(k)
			return 0.0
		"call":
			if _nargs(ctx, p, cmd, 1, -1) and _need_str(ctx, p, cmd[1], "method name"):
				var inst: Object = ctx["inst"]
				if inst != null and not inst.has_method(str(cmd[1])):
					_err(ctx, p, "chapter script has no method '%s'" % str(cmd[1]))
			return 6.0
		"checkpoint":
			_nargs(ctx, p, cmd, 0, 0)
			ctx["checkpoint_armed"] = true
			return 0.0
		"minigame":
			return _check_minigame(ctx, p, actors, cmd)
		"map":
			if _nargs(ctx, p, cmd, 2, 3):
				_need_in(ctx, p, cmd[1], MAP_NODES, "map node")
				_need_in(ctx, p, cmd[2], MAP_NODES, "map node")
				if cmd.size() > 3:
					if not (cmd[3] is Dictionary):
						_err(ctx, p, "map options must be a Dictionary")
					else:
						var o: Dictionary = cmd[3]
						for k in o.keys():
							if not ["caption", "slow"].has(str(k)):
								_warn(ctx, p, "unknown map option '%s'" % str(k))
						if o.has("caption"):
							_check_text(ctx, p, o["caption"], "map caption", 20)
						if o.has("slow"):
							_need_bool(ctx, p, o["slow"], "slow")
			return 12.0
		"goto_chapter":
			if _nargs(ctx, p, cmd, 1, 1):
				_need_in(ctx, p, cmd[1], CHAPTER_IDS, "chapter id")
			return 0.0
		"next_chapter":
			_nargs(ctx, p, cmd, 0, 0)
			return 0.0
		"goto":
			if _nargs(ctx, p, cmd, 1, 1) and _need_str(ctx, p, cmd[1], "scene path"):
				if not str(cmd[1]).begins_with("res://"):
					_err(ctx, p, "goto path must be a res:// path")
				elif not FileAccess.file_exists(str(cmd[1])) and not ResourceLoader.exists(str(cmd[1])):
					_warn(ctx, p, "goto target %s does not exist (yet)" % str(cmd[1]))
			return 0.0
		_:
			_err(ctx, p, "unknown op '%s'" % op)
	return 0.0


func _count_line(ctx: Dictionary) -> void:
	if int(ctx["optional"]) > 0:
		ctx["n_opt_lines"] = int(ctx["n_opt_lines"]) + 1
	else:
		ctx["n_lines"] = int(ctx["n_lines"]) + 1


func _check_grade(ctx: Dictionary, p: String, v: Variant) -> void:
	if v is String and str(v).begins_with("#"):
		if not Color.html_is_valid(str(v)):
			_err(ctx, p, "grade tint %s is not a valid #rrggbb colour" % str(v))
		return
	_need_in(ctx, p, v, GRADES, "grade preset")


func _check_stage_opts(ctx: Dictionary, p: String, v: Variant) -> void:
	if not (v is Dictionary):
		_err(ctx, p, "stage options must be a Dictionary")
		return
	var o: Dictionary = v
	for k in o.keys():
		if not STAGE_OPT_KEYS.has(str(k)):
			_err(ctx, p, "unknown stage option '%s'" % str(k))
	if o.has("weather"):
		_need_in(ctx, p, o["weather"], WEATHER, "weather kind")
	if o.has("intensity"):
		_need_num(ctx, p, o["intensity"], "intensity", 0.0, 3.0)
	if o.has("grade"):
		_check_grade(ctx, p, o["grade"])
	if o.has("music"):
		_need_in(ctx, p, o["music"], MUSIC, "music id")
	if o.has("ambience"):
		_need_in(ctx, p, o["ambience"], AMBIENCE, "ambience id")
	if o.has("camera_x"):
		_check_x(ctx, p, o["camera_x"], "camera_x")
	if o.has("zoom"):
		_need_num(ctx, p, o["zoom"], "zoom", 0.5, 3.0)
	if o.has("bounds"):
		var b: Variant = o["bounds"]
		if not (b is Array) or (b as Array).size() != 2 or not _is_num((b as Array)[0]) or not _is_num((b as Array)[1]) \
				or float((b as Array)[0]) >= float((b as Array)[1]):
			_err(ctx, p, "bounds must be [a, b] with a < b")
	if o.has("boat"):
		var bt: Variant = o["boat"]
		if not (bt is Dictionary):
			_err(ctx, p, "boat must be a Dictionary {x, drift}")
		else:
			var bd: Dictionary = bt
			for k in bd.keys():
				if not ["x", "drift"].has(str(k)):
					_warn(ctx, p, "unknown boat option '%s'" % str(k))
			if bd.has("x"):
				_check_x(ctx, p, bd["x"], "boat x")
			if bd.has("drift"):
				_need_num(ctx, p, bd["drift"], "boat drift", -200.0, 200.0)
		ctx["boat"] = true


func _check_camera(ctx: Dictionary, p: String, actors: Dictionary, v: Variant) -> float:
	if not (v is Dictionary):
		_err(ctx, p, "camera options must be a Dictionary")
		return 0.0
	var o: Dictionary = v
	for k in o.keys():
		if not CAMERA_KEYS.has(str(k)):
			_err(ctx, p, "unknown camera option '%s'" % str(k))
	if o.has("x"):
		_check_x(ctx, p, o["x"], "camera x")
	if o.has("zoom"):
		_need_num(ctx, p, o["zoom"], "zoom", 0.5, 3.0)
	var t := 0.0
	if o.has("time") and _need_num(ctx, p, o["time"], "time", 0.0, 20.0):
		t = float(o["time"])
	if o.has("follow") and o["follow"] != null:
		_need_actor(ctx, p, actors, o["follow"])
	var wait := true
	if o.has("wait") and _need_bool(ctx, p, o["wait"], "wait"):
		wait = bool(o["wait"])
	return t if wait else 0.0


func _check_say_opts(ctx: Dictionary, p: String, v: Variant) -> bool:
	if not (v is Dictionary):
		_err(ctx, p, "say/narrate options must be a Dictionary")
		return false
	var o: Dictionary = v
	for k in o.keys():
		if not SAY_OPT_KEYS.has(str(k)):
			_err(ctx, p, "unknown say option '%s'" % str(k))
	if o.has("name"):
		_check_text(ctx, p, o["name"], "name override", 8)
	if o.has("portrait") and _need_str(ctx, p, o["portrait"], "portrait"):
		if not str(o["portrait"]).begins_with("res://"):
			_err(ctx, p, "portrait must be a res:// path")
	if o.has("style"):
		_need_in(ctx, p, o["style"], SAY_STYLES, "say style")
	if o.has("auto"):
		if _need_num(ctx, p, o["auto"], "auto", 0.3, 15.0):
			return true
	return false


func _check_effect(ctx: Dictionary, p: String, v: Variant) -> void:
	if not (v is String):
		_err(ctx, p, "choice effect must be a String (got %s)" % _short(v))
		return
	var s: String = v
	if s.strip_edges().is_empty():
		return
	for part in s.split(";"):
		var e: String = str(part).strip_edges()
		if e.is_empty():
			_err(ctx, p, "empty effect between ';' in '%s'" % s)
			continue
		if e.begins_with("bond+") or e.begins_with("bond-"):
			if not e.substr(5).is_valid_int():
				_err(ctx, p, "bad bond effect '%s'" % e)
		elif e.begins_with("flag:"):
			var body := e.substr(5)
			var key := body.split("=")[0]
			if key.strip_edges().is_empty():
				_err(ctx, p, "bad flag effect '%s'" % e)
		else:
			_err(ctx, p, "unknown choice effect '%s' (use bond+N, bond-N, flag:key, flag:key=value)" % e)


func _check_choice(ctx: Dictionary, p: String, cmd: Array) -> void:
	if not _nargs(ctx, p, cmd, 2, 2):
		ctx["last_choice_n"] = 0
		return
	_check_text(ctx, p, cmd[1], "choice prompt", 40)
	if not (cmd[2] is Array):
		_err(ctx, p, "choice options must be an Array of [label, effect]")
		ctx["last_choice_n"] = 0
		return
	var opts: Array = cmd[2]
	if opts.size() < 2 or opts.size() > 4:
		_err(ctx, p, "a choice needs 2..4 options (got %d)" % opts.size())
	for o in opts:
		if not (o is Array) or (o as Array).size() != 2:
			_err(ctx, p, "choice option must be [label, effect] (got %s)" % _short(o))
			continue
		var pair: Array = o
		_check_text(ctx, p, pair[0], "choice label", MAX_CHOICE_LABEL)
		_check_effect(ctx, p, pair[1])
	ctx["last_choice_n"] = opts.size()
	ctx["n_choices"] = int(ctx["n_choices"]) + 1


func _check_spawn(ctx: Dictionary, p: String, actors: Dictionary, cmd: Array) -> void:
	if not _nargs(ctx, p, cmd, 3, 4):
		return
	if str(ctx["stage"]).is_empty():
		_err(ctx, p, "spawn before any stage command")
	if not _need_str(ctx, p, cmd[1], "actor id") or not _need_str(ctx, p, cmd[2], "actor kind"):
		return
	var id: String = cmd[1]
	var kind: String = cmd[2]
	_check_x(ctx, p, cmd[3])
	var ok := true
	if kind == "player":
		if _has_player(actors) and _actor_kind(actors, id) != "player":
			_err(ctx, p, "a second player spawned while one exists")
		if id != "jingke":
			_warn(ctx, p, "player actor id is '%s' (convention: \"jingke\")" % id)
	elif kind == "ally:qinwuyang" or kind == "spar:qinwuyang":
		pass
	elif kind.begins_with("enemy:"):
		ok = _need_in(ctx, p, kind.substr(6), ENEMY_KINDS, "enemy combat kind")
	elif kind.begins_with("npc:"):
		ok = _need_in(ctx, p, kind.substr(4), SPRITES, "npc sprite id")
	elif kind.begins_with("prop:"):
		ok = _need_in(ctx, p, kind.substr(5), PROPS, "prop id")
	else:
		_err(ctx, p, "unknown actor kind '%s' (player, ally:qinwuyang, spar:qinwuyang, enemy:<kind>, npc:<sprite>, prop:<prop>)" % kind)
		ok = false
	if cmd.size() > 4:
		if not (cmd[4] is Dictionary):
			_err(ctx, p, "spawn options must be a Dictionary")
		else:
			var o: Dictionary = cmd[4]
			for k in o.keys():
				if not KNOWN_SPAWN_OPTS.has(str(k)):
					_warn(ctx, p, "uncommon spawn option '%s' (passed through to the actor)" % str(k))
			if o.has("face") and not (_is_num(o["face"]) and (int(o["face"]) == 1 or int(o["face"]) == -1)):
				_err(ctx, p, "spawn face must be 1 or -1")
			if o.has("row"):
				_need_in(ctx, p, o["row"], ROWS, "row")
			if o.has("alpha"):
				_need_num(ctx, p, o["alpha"], "alpha", 0.0, 1.0)
			if o.has("scale"):
				_need_num(ctx, p, o["scale"], "scale", 0.1, 4.0)
			if o.has("y_offset"):
				_need_num(ctx, p, o["y_offset"], "y_offset", -600.0, 600.0)
			if o.has("tint") and (not (o["tint"] is String) or not Color.html_is_valid(str(o["tint"]))):
				_err(ctx, p, "tint must be \"#rrggbb\"")
			if o.has("anim") and _need_str(ctx, p, o["anim"], "anim") and not STD_ANIMS.has(o["anim"]):
				_warn(ctx, p, "non-standard spawn animation '%s'" % str(o["anim"]))
			if o.has("on_boat"):
				if _need_bool(ctx, p, o["on_boat"], "on_boat") and bool(o["on_boat"]) and not bool(ctx.get("boat", false)):
					_err(ctx, p, "on_boat used but the current stage has no \"boat\" option")
			if o.has("mode"):
				if not kind.begins_with("spar:"):
					_warn(ctx, p, "mode option on a non-spar actor")
				else:
					_need_in(ctx, p, o["mode"], SPAR_MODES, "spar mode")
			if o.has("pillars"):
				var pl: Variant = o["pillars"]
				if not (pl is Array):
					_err(ctx, p, "pillars must be an Array of fractions")
				else:
					for x in (pl as Array):
						_check_x(ctx, p, x, "pillar x")
			if o.has("wounded"):
				_need_bool(ctx, p, o["wounded"], "wounded")
	if actors.has(id):
		_warn(ctx, p, "'%s' spawned again while still present (old one is replaced?)" % id)
	if not ok:
		_warn(ctx, p, "'%s' registered despite the invalid kind (to avoid cascading errors)" % id)
	actors[id] = {"kind": kind, "x": _num(cmd[3], 0.5)}


func _check_minigame(ctx: Dictionary, p: String, actors: Dictionary, cmd: Array) -> float:
	if not _nargs(ctx, p, cmd, 1, 2):
		return 0.0
	if not _need_in(ctx, p, cmd[1], MINIGAMES, "minigame id"):
		return 0.0
	var id: String = cmd[1]
	var o: Dictionary = {}
	if cmd.size() > 2:
		if not (cmd[2] is Dictionary):
			_err(ctx, p, "minigame options must be a Dictionary")
		else:
			o = cmd[2]
	if id == "qte":
		if not o.has("action"):
			_warn(ctx, p, "qte without \"action\" (defaults to attack?)")
		else:
			_need_in(ctx, p, o["action"], INPUT_ACTIONS, "input action")
		if o.has("text"):
			_check_text(ctx, p, o["text"], "qte text", 16)
		if o.has("window"):
			_need_num(ctx, p, o["window"], "window", 0.15, 5.0)
	if not _has_player(actors):
		_warn(ctx, p, "minigame while no player is spawned")
	return 25.0 if id == "unroll_map" else 12.0


func _check_battle(ctx: Dictionary, p: String, actors: Dictionary, cmd: Array) -> void:
	ctx["n_battles"] = int(ctx["n_battles"]) + 1
	if not bool(ctx["checkpoint_armed"]):
		_warn(ctx, p, "no [\"checkpoint\"] before this battle")
	ctx["checkpoint_armed"] = false
	if not _nargs(ctx, p, cmd, 1, 1):
		return
	if not (cmd[1] is Dictionary):
		_err(ctx, p, "battle config must be a Dictionary")
		return
	if not _has_player(actors):
		_err(ctx, p, "battle without a spawned player")
	var c: Dictionary = cmd[1]
	for k in c.keys():
		if not BATTLE_KEYS.has(str(k)):
			_err(ctx, p, "unknown battle key '%s'" % str(k))
	var enemy_sources := 0
	if c.has("arena"):
		var a: Variant = c["arena"]
		if not (a is Array) or (a as Array).size() != 2:
			_err(ctx, p, "arena must be [a, b]")
		elif _check_x(ctx, p, (a as Array)[0], "arena a") and _check_x(ctx, p, (a as Array)[1], "arena b"):
			if float((a as Array)[0]) >= float((a as Array)[1]):
				_err(ctx, p, "arena a must be < b")
	if c.has("wave_every"):
		_need_num(ctx, p, c["wave_every"], "wave_every", 1.0, 120.0)
	if c.has("waves"):
		var w: Variant = c["waves"]
		if not (w is Array):
			_err(ctx, p, "waves must be an Array")
		else:
			var wi := 0
			for wave_v in (w as Array):
				wi += 1
				var wp := "%s wave %d" % [p, wi]
				if not (wave_v is Dictionary):
					_err(ctx, wp, "wave must be a Dictionary")
					continue
				var wave: Dictionary = wave_v
				for k in wave.keys():
					if not WAVE_KEYS.has(str(k)):
						_err(ctx, wp, "unknown wave key '%s'" % str(k))
				if wave.has("delay"):
					_need_num(ctx, wp, wave["delay"], "delay", 0.0, 120.0)
				if wave.has("alarm") and not (wave["alarm"] is bool):
					_err(ctx, wp, "alarm must be a bool")
				if wave.has("overlap") and (not (wave["overlap"] is int) or int(wave["overlap"]) < 0 or int(wave["overlap"]) > 6):
					_err(ctx, wp, "overlap must be an int 0..6")
				if wave.has("bark"):
					var bk: Variant = wave["bark"]
					if not (bk is Array) or (bk as Array).size() != 2 or not (bk[0] is String) or not (bk[1] is String):
						_err(ctx, wp, "bark must be [name, text]")
					else:
						_check_text(ctx, wp, bk[1], "wave bark", 30)
				if wave.has("message"):
					_check_text(ctx, wp, wave["message"], "wave message", 30)
				else:
					_warn(ctx, wp, "wave has no \"message\"")
				var sp: Variant = wave.get("spawn", null)
				if not (sp is Array) or (sp as Array).is_empty():
					_err(ctx, wp, "wave needs a non-empty \"spawn\" list")
					continue
				for entry_v in (sp as Array):
					if not (entry_v is Array) or (entry_v as Array).size() < 3 or (entry_v as Array).size() > 4:
						_err(ctx, wp, "spawn entry must be [kind, \"left\"|\"right\"|x, count, opts?] (got %s)" % _short(entry_v))
						continue
					var e: Array = entry_v
					_need_in(ctx, wp, e[0], ENEMY_KINDS, "enemy combat kind")
					var side: Variant = e[1]
					if side is String:
						if not ["left", "right"].has(side):
							_err(ctx, wp, "spawn side must be \"left\", \"right\" or a fraction")
					else:
						_check_x(ctx, wp, side, "spawn x")
					if not (e[2] is int) or int(e[2]) < 1 or int(e[2]) > 8:
						_err(ctx, wp, "spawn count must be an int 1..8")
					else:
						enemy_sources += int(e[2])
					if e.size() > 3 and not (e[3] is Dictionary):
						_err(ctx, wp, "spawn opts must be a Dictionary")
	var has_boss := false
	if c.has("boss"):
		var b: Variant = c["boss"]
		if not (b is Dictionary):
			_err(ctx, p, "boss must be a Dictionary {kind, x, opts}")
		else:
			var bd: Dictionary = b
			_need_in(ctx, p, bd.get("kind", null), ENEMY_KINDS, "boss kind")
			if bd.has("x"):
				_check_x(ctx, p, bd["x"], "boss x")
			if bd.has("opts") and not (bd["opts"] is Dictionary):
				_err(ctx, p, "boss opts must be a Dictionary")
			has_boss = true
			enemy_sources += 1
	if c.has("boss_existing"):
		if has_boss:
			_err(ctx, p, "use either boss or boss_existing, not both")
		if _need_actor(ctx, p, actors, c["boss_existing"]):
			var k := _actor_kind(actors, str(c["boss_existing"]))
			if not (k.begins_with("enemy:") or k.begins_with("spar:")):
				_err(ctx, p, "boss_existing '%s' is not an enemy:* actor (%s)" % [str(c["boss_existing"]), k])
		has_boss = true
		enemy_sources += 1
	if c.has("use_existing"):
		var u: Variant = c["use_existing"]
		if not (u is Array):
			_err(ctx, p, "use_existing must be an Array of actor ids")
		else:
			for id in (u as Array):
				if _need_actor(ctx, p, actors, id):
					var k := _actor_kind(actors, str(id))
					if not (k.begins_with("enemy:") or k.begins_with("spar:")):
						_err(ctx, p, "use_existing '%s' is not an enemy:* / spar:* actor (%s)" % [str(id), k])
					enemy_sources += 1
	if c.has("allies"):
		var al: Variant = c["allies"]
		if not (al is Array):
			_err(ctx, p, "allies must be an Array of actor ids")
		else:
			for id in (al as Array):
				if _need_actor(ctx, p, actors, id) and not _actor_kind(actors, str(id)).begins_with("ally:"):
					_warn(ctx, p, "ally '%s' is not an ally:* actor" % str(id))
	if enemy_sources == 0:
		_err(ctx, p, "battle has no enemies (waves, boss, boss_existing or use_existing)")
	if c.has("objective"):
		_check_text(ctx, p, c["objective"], "objective", 30)
	else:
		_warn(ctx, p, "battle has no \"objective\"")
	if c.has("music"):
		_need_in(ctx, p, c["music"], MUSIC, "music id")
	if not c.has("end"):
		_err(ctx, p, "battle needs an \"end\" condition")
		return
	if not (c["end"] is Dictionary):
		_err(ctx, p, "end must be a Dictionary {type, ...}")
		return
	var en: Dictionary = c["end"]
	var t: Variant = en.get("type", null)
	if not _need_in(ctx, p, t, END_TYPES, "end type"):
		return
	match str(t):
		"boss_hp_below":
			if not has_boss:
				_err(ctx, p, "boss_hp_below needs boss or boss_existing")
			_need_num(ctx, p, en.get("ratio", null), "end ratio", 0.0, 1.0)
		"flee_hits":
			if not has_boss:
				_err(ctx, p, "flee_hits needs boss or boss_existing")
			if not (en.get("count", null) is int):
				_err(ctx, p, "flee_hits needs an int count")
		"survive":
			_need_num(ctx, p, en.get("seconds", null), "survive seconds", 1.0, 600.0)
		"kills":
			if not (en.get("count", null) is int) or int(en.get("count", 0)) < 1:
				_err(ctx, p, "kills needs an int count >= 1")
			elif int(en.get("count", 0)) > enemy_sources and enemy_sources > 0:
				_warn(ctx, p, "kills count %d exceeds the %d scripted enemies (unless waves loop)" % [int(en.get("count", 0)), enemy_sources])
		"enemy_yield":
			if not c.has("use_existing") and not has_boss:
				_err(ctx, p, "enemy_yield needs use_existing or a boss")

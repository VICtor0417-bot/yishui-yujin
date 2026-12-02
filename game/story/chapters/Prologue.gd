extends "res://game/story/ChapterBase.gd"
## 序章 易水寒  (~3 min, no combat)
##   s13 殿变失手（ink）  冷开场：倚柱而笑 —— 与第六章结尾的画面、台词逐句对应
##   yan_ferry 燕渡      出发前夜，独行易水：田光之死 · 太子顿首 · 樊於期之死 · 「我在等一个人」
## Writes flag: pro_answer = "humble" | "silent"（终章开头读取）。
## Actor ids: "jingke" (player), "king", "dan", "tian"（田光的影子，npc_elder）。


func build() -> Array:
	var c: Array = []
	c.append_array(_pillar())
	c.append_array(_yishui())
	c.append(["next_chapter"])
	return c


func _q(sp: String, text: String) -> Array:
	return ["say", sp, text]


func _qt(text: String) -> Array:
	return ["say", "jingke", text, {"style": "thought"}]


# ------------------------------------------------------------------ s13 倚柱而笑

func _pillar() -> Array:
	return [
		["chapter_card"],
		["hud", false],
		["control", false],
		["stage", "s13", {"grade": "ink", "weather": "embers", "intensity": 0.25, "ambience": "amb_palace",
			"camera_x": 0.5, "zoom": 1.7}],
		["letterbox", true],
		["spawn", "pillar", "prop:bronze_pillar", 0.50, {}],
		["spawn", "stuck", "prop:dagger", 0.505, {"y_offset": -70.0}],
		["spawn", "king", "npc:qin_king", 0.72, {"face": -1, "stance": ""}],
		["spawn", "g1", "npc:npc_qin_guard", 0.335, {"face": 1}],
		["spawn", "g2", "npc:npc_qin_guard_b", 0.415, {"face": 1}],
		["spawn", "g3", "npc:npc_qin_guard", 0.585, {"face": -1}],
		["spawn", "g4", "npc:npc_qin_guard_b", 0.665, {"face": -1, "row": "back"}],
		["spawn", "jingke", "player", 0.49, {"face": 1, "wounded": true, "stance": "unarmed", "stance_lock": true}],
		["actor_call", "jingke", "set_wounded", true],
		["anim", "jingke", "guard", true],
		["fade_in", 2.5],
		["sfx", "heartbeat"],
		["caption", "秦王政二十年 · 咸阳宫", 3.5, "place", true],
		["sfx", "heartbeat", -4.0],
		["narrate", "轲自知事不就，倚柱而笑，箕踞以骂。"],
		_q("jingke", "哈……哈哈哈……"),
		["emote", "king", "?"],
		_q("king", "……死到临头，你笑什么。"),
		_q("jingke", "笑这根柱子。秦国的铜，比燕国的硬。"),
		["camera", {"x": 0.48, "zoom": 2.0, "time": 3.0, "wait": false}],
		["sfx", "wind_gust", -8.0],
		_qt("（这阵风，是从哪里吹起来的。）"),
		_q("king", "左右。"),
		["async", [["move", "g2", 0.42, 90.0]]],
		["async", [["move", "g3", 0.56, 90.0]]],
		["sfx", "sword_draw"],
		["wait", 0.5],
		["sfx", "heartbeat", 2.0],
		["slowmo", 0.3, 1.0],
		["flash", "#ffffff", 0.2],
		["fade_out", 0.15],
		["ambience_stop", 0.5],
		["wait", 1.4],
		["caption", "那一年的风，是从易水吹起来的。", 3.5, "narration", true],
	]


# ------------------------------------------------------------------ yan_ferry 出发前夜

func _yishui() -> Array:
	return [
		["stage", "yan_ferry", {"grade": "dusk", "weather": "leaves", "intensity": 0.3, "music": "farewell",
			"ambience": "amb_river", "camera_x": 0.1}],
		["spawn", "jingke", "player", 0.08, {"face": 1}],
		["fade_in", 2.0],
		["caption", "燕王喜二十八年 · 秋 · 出发前夜", 3.5, "place", true],
		_qt("（匕首淬过了药。图卷好了。睡不着，到水边走一走。）"),
		["camera", {"follow": "jingke", "time": 0.8}],
		["move", "jingke", 0.46, 150.0],

		# ---- 田光
		["grade", "memory", 1.2],
		["sfx", "zhu_note", -10.0],
		["spawn", "tian", "npc:npc_elder", 0.62, {"face": -1, "alpha": 0.0}],
		["fade_actor", "tian", 0.5, 0.9],
		["face", "jingke", "tian"],
		_q("tianguang", "燕秦不两立。光老矣——所善荆卿，可使也。"),
		_qt("（田先生把我荐给了太子。然后，用一把剑，替自己封了口。）"),
		["sfx", "sword_draw", -6.0],
		["fade_actor", "tian", 0.0, 0.9],
		["despawn", "tian"],

		# ---- 太子顿首
		["spawn", "dan", "npc:prince_dan", 0.66, {"face": -1, "alpha": 0.0}],
		["fade_actor", "dan", 0.7, 0.9],
		_q("dan", "诚得劫秦王，使悉反诸侯侵地，则大善矣。则不可，因而刺杀之。"),
		_q("dan", "此丹之上愿。唯荆卿留意焉。"),
		["anim", "dan", "guard", true],
		["sfx", "body_fall", -12.0],
		["emote", "jingke", "…"],
		["choice", "太子顿首于地——", [["「此国之大事也，臣驽下。」", "flag:pro_answer=humble"],
			["（久久不语）", "flag:pro_answer=silent"]]],
		["if_choice", 0, [
			_q("jingke", "此国之大事也。臣驽下，恐不足任使。"),
			_q("dan", "……荆卿。丹，再拜。"),
		], [
			["wait", 1.6],
			["sfx", "wind_gust", -10.0],
			_q("dan", "……荆卿不答，丹便不起。"),
		]],
		["fade_actor", "dan", 0.0, 1.0],
		["despawn", "dan"],

		# ---- 樊於期
		_qt("（樊将军问我有什么计策。我说，要借他的头。他笑了。）"),
		["sfx", "sword_draw", -4.0],
		["flash", "#ffffff", 0.12],
		["grade", "dusk", 1.5],

		# ---- 等一个人
		["face", "jingke", 1],
		["camera", {"zoom": 1.7, "time": 2.0, "wait": false}],
		["call", "play_art", "jingke", "story_draw_dagger", 3, "dagger_reveal"],
		_qt("（两条命，一个国。都押在一把一尺八寸的匕首上。）"),
		["anim", "jingke", "idle"],
		_qt("（万事俱备。我却在等一个人。）"),
		["sfx", "wind_gust", -6.0],
		["caption", "天快亮了。", 2.5, "narration", true],
		["fade_out", 1.5],
	]

extends "res://game/story/ChapterBase.gd"
## 第六章 殿上惊变 「图穷而匕首见」 (~9 min, 2 boss phases)
##   s12 殿内展绢  袖绝之后：剑坚不可立拔 · 群臣皆愕 · 郎中非诏不得上
##                 【战 A】秦王环柱而走（flee_hits 6）
##                 夏无且药囊 · 「王负剑！」 · 【战 B】长剑相搏（boss_hp_below 0.35）
##                 抵喉之择 · 断其左股 · 掷匕中柱
##   s13 殿变失手  倚柱而笑、箕踞以骂 · 秦舞阳扑向郎中 · 「左右既前」
## Reads flags: warned_wuyang (ch1), asked_fear (ch2), wuyang_trembled (ch5), last_qte. Bond >= 3.
## Writes flag: ch6_intent = "capture" | "kill".
## Actor ids: "jingke" (player), "king" (enemy:qin_king), "wuyang" (npc:qinwuyang — no AI, he is
## frozen at the foot of the steps), "xiawuju", "pillar" / "pillar_far" (prop:bronze_pillar).
## Bespoke calls (null-safe): ch6_tremble, ch6_carry, ch6_uncarry, ch6_throw
## v1.7: ch6_knock_fly, ch6_eight_cuts.

const FX = preload("res://game/combat/FX.gd")


func build() -> Array:
	var c: Array = []
	c.append_array(_sleeve_torn())
	c.append_array(_medicine_bag())
	c.append_array(_blade_at_throat())
	c.append_array(_pillar())
	c.append_array(_wuyang())
	c.append(["next_chapter"])
	return c


# ------------------------------------------------------------------ helpers

func _q(sp: String, text: String) -> Array:
	return ["say", sp, text]


func _qw(sp: String, text: String) -> Array:
	return ["say", sp, text, {"style": "whisper"}]


func _qt(text: String) -> Array:
	return ["say", "jingke", text, {"style": "thought"}]


func _qx(sp: String, text: String) -> Array:
	return ["say", sp, text, {"style": "shout"}]


func _qb(sp: String, text: String, secs: float = 1.8, style: String = "normal") -> Array:
	return ["say", sp, text, {"style": style, "auto": secs}]


# ------------------------------------------------------------------ s12 袖绝 · 环柱而走

func _sleeve_torn() -> Array:
	return [
		["chapter_card"],
		["hud", false],
		["control", false],
		["stage", "s12", {"ambience": "amb_palace", "grade": "palace", "weather": "dust", "intensity": 0.5,
			"camera_x": 0.68, "zoom": 1.6}],
		["music", "palace_strike", 0.0],
		["letterbox", true],
		["spawn", "pillar", "prop:bronze_pillar", 0.70, {}],
		["spawn", "pillar_far", "prop:bronze_pillar", 0.86, {}],
		["spawn", "king", "enemy:qin_king", 0.88, {"face": -1, "phase": 1, "pillars": [0.55, 0.70, 0.86], "stance": "calm", "stance_lock": true}],
		["actor_call", "king", "set_ai", false],
		["spawn", "xiawuju", "npc:xia_wuju", 0.75, {"face": -1, "row": "back"}],
		["spawn", "m1", "npc:npc_qin_official", 0.30, {"face": 1, "row": "back"}],
		["spawn", "m2", "npc:npc_qin_official_b", 0.37, {"face": 1, "row": "back"}],
		["spawn", "m3", "npc:npc_qin_official", 0.47, {"face": 1, "row": "back"}],
		["spawn", "m4", "npc:npc_qin_official_b", 0.54, {"face": 1, "row": "back"}],
		["spawn", "m5", "npc:npc_qin_official", 0.81, {"face": -1, "row": "back"}],
		["spawn", "gd1", "npc:npc_qin_guard", 0.08, {"face": 1, "row": "back"}],
		["spawn", "gd2", "npc:npc_qin_guard_b", 0.14, {"face": 1, "row": "back"}],
		["spawn", "headbox", "prop:head_box", 0.635, {}],
		["spawn", "mapfloor", "prop:map_scroll_open_nodagger", 0.65, {}],
		["spawn", "jingke", "player", 0.62, {"face": 1, "stance": ""}],
		["spawn", "wuyang", "npc:qinwuyang", 0.40, {"face": 1, "stance": "unarmed"}],
		["fade_in", 0.6],
		["wait", 0.8],
		["sfx", "heartbeat"],
		_qt("（半幅衣袖，还攥在左手里。）"),
		_qt("（人，在七步之外。）"),
		# 剑坚不可立拔
		["call", "play_art", "king", "story_draw_blocked", 2, "block"],
		["sfx", "block", -6.0],
		["wait", 0.4],
		["sfx", "block", -4.0],
		["emote", "king", "!"],
		["narrate", "拔剑，剑长，操其室。时惶急，剑坚，故不可立拔。"],
		["say", "king", "剑——！", {"style": "shout", "expression": "仓促失措"}],
		["anim", "king", "idle"],
		# 群臣皆愕
		["camera", {"x": 0.42, "zoom": 1.5, "time": 1.0}],
		["sfx", "crowd_gasp"],
		["emote", "m2", "!"],
		["emote", "m4", "!"],
		["narrate", "群臣皆愕，卒起不意，尽失其度。"],
		_qb("minister", "护、护驾——谁有兵刃？！", 1.6, "shout"),
		_qb("minister", "殿上不得持尺寸之兵……这是大王亲定的法！", 2.2, "whisper"),
		# 郎中非诏不得上
		["camera", {"x": 0.16, "time": 0.9}],
		["async", [["move", "gd1", 0.12, 200.0]]],
		["move", "gd2", 0.18, 200.0],
		["emote", "gd1", "!"],
		["say", "guard", "殿上有变！上——", {"style": "shout", "name": "郎中"}],
		["say", "guard", "站住！无诏上殿者，斩！", {"style": "shout", "name": "郎中令"}],
		["emote", "gd2", "…"],
		["narrate", "诸郎中执兵皆陈殿下，非有诏召不得上。方急时，不及召下兵。"],
		_qt("（秦法。——今日头一回觉得，秦法不坏。）"),
		# 阶下的少年
		["camera", {"x": 0.44, "zoom": 1.7, "time": 0.9}],
		["async", [["call", "ch6_tremble", "wuyang", 3.0]]],
		["face", "jingke", "wuyang"],
		["emote", "wuyang", "…"],
		["if_flag", "wuyang_trembled", true, [
			_qt("（舞阳还站在原地。脸白得像易水边的白衣。）"),
		], [
			_qt("（舞阳还站在原地。过廊时稳住的那口气，到底散了。）"),
		]],
		_qt("（站着就好。别动，别出声。——他们未必顾得上你。）"),
		["face", "jingke", "king"],
		["camera", {"x": 0.72, "zoom": 1.5, "time": 0.9}],
		_q("king", "燕丹……好一个燕丹。"),
		_q("king", "图是假的，降是假的。只有樊於期的头，是真的。"),
		_q("jingke", "匕首也是真的。"),
		["music", "boss_king", 0.5],
		_qx("jingke", "嬴政——！"),
		["letterbox", false],
		["camera", {"follow": "jingke", "time": 0.5}],
		["hud", true],
		["control", true],
		["hint", "秦王绕柱而走，剑一时拔不出——追上去，逼住他！", 4.5],
		["actor_call", "king", "set_ai", true],
		["checkpoint"],
		["async", [
			["wait", 5.0],
			_qb("minister", "大王——绕柱！绕着柱子走！", 2.0, "shout"),
			["wait", 8.0],
			_qb("king", "剑……拔不出——！", 1.6, "shout"),
			["wait", 9.0],
			["say", "guard", "无诏……无诏不得上殿……", {"style": "whisper", "auto": 2.0, "name": "郎中"}],
			["wait", 9.0],
			_qb("jingke", "你欠天下的，今日一并还来！", 2.0, "shout"),
		]],
		["battle", {"arena": [0.44, 0.97], "boss_existing": "king", "end": {"type": "flee_hits", "count": 6},
			"objective": "追击环柱而走的秦王", "music": "boss_king"}],
	]


# ------------------------------------------------------------------ 药囊 · 王负剑

func _medicine_bag() -> Array:
	return [
		["control", false],
		["hud", false],
		["actor_call", "king", "set_ai", false],
		["actor_call", "king", "stop_moving"],
		["camera", {"follow": "jingke", "zoom": 1.6, "time": 0.6}],
		["slowmo", 0.35, 0.8],
		# v1.7: 秦王不再走位（移过去太生硬）；荆轲直接追到秦王身边，镜头跟着荆轲，
		# 夏无且与药囊按两人现在的位置刷新。
		["chase", "jingke", "king", 420.0, 150.0],
		["face", "jingke", "king"],
		["face", "king", "jingke"],
		["flash", "#ffffff", 0.15],
		["shake", 0.25],
		["anim", "king", "hurt", true],
		["letterbox", true],
		["camera", {"follow": "jingke", "zoom": 1.7, "time": 0.8}],
		_qt("（朝服上六道口子。——都只划破了衣裳。）"),
		_qt("（再一步。）"),
		# 夏无且原来站在固定的 0.75 格；人一追远，药囊就够不着——按荆轲的位置刷新他。
		["despawn", "xiawuju"],
		["spawn_near", "xiawuju", "npc:xia_wuju", "jingke", -120.0, {"face": 1, "row": "back", "alpha": 0.0}],
		["fade_actor", "xiawuju", 1.0, 0.5],
		["face", "xiawuju", "jingke"],
		_qx("xiawuju", "大王——！"),
		["sfx", "swing_whoosh"],
		["sfx", "medicine_bag"],
		["spawn_near", "bag", "prop:medicine_bag", "jingke", -26.0, {}],
		["shake", 0.45],
		["flash", "#ffffff", 0.1],
		["anim", "jingke", "hurt", true],
		["sfx", "shatter", -8.0],
		["narrate", "是时，侍医夏无且以其所奉药囊提荆轲也。"],
		["anim", "king", "idle"],
		["run", "king", 0.93, 380.0, false],
		["anim", "jingke", "idle"],
		["face", "jingke", "xiawuju"],
		["emote", "jingke", "?"],
		_qt("（……药囊。）"),
		_qt("（满殿文武，头一个敢动手的，是个大夫。）"),
		["emote", "xiawuju", "…"],
		_q("xiawuju", "臣……臣手边，只有这个。"),
		["face", "jingke", "king"],
		# 王负剑
		["sfx", "crowd_gasp", -4.0],
		_qb("minister", "王负剑！", 1.2, "shout"),
		_qb("minister", "王负剑——！把剑推到背上拔！", 2.0, "shout"),
		["narrate", "秦王方环柱走，卒惶急，不知所为，左右乃曰：「王负剑！」"],
		["face", "king", "jingke"],
		# v1.5: 镜头右移，把退到殿东的秦王让进画面正中再负剑。
		["camera", {"x": 0.91, "zoom": 1.45, "time": 0.9}],
		["call", "play_art", "king", "story_draw_back", 3, "sword_draw"],
		["flash", "#ffffff", 0.2],
		["shake", 0.3],
		["actor_call", "king", "set_stance", ""],
		["actor_call", "king", "set_phase", 2],
		["anim", "king", "idle"],
		["narrate", "负剑，遂拔。"],
		["wait", 0.5],
		["say", "king", "……荆轲。", {"expression": "决意拔剑"}],
		_q("king", "寡人十三岁即位。想杀寡人的，你不是头一个。"),
		_q("jingke", "巧了。我认得一个少年，十三岁上，也做过一件大事。"),
		_q("jingke", "他比你老实。怕了，就抖。"),
		_q("king", "那么现在，该你抖了。"),
		["heal_player", 30],
		["letterbox", false],
		["camera", {"follow": "jingke", "zoom": 1.7, "time": 0.5}],
		["hud", true],
		["control", true],
		["hint", "长剑势大力沉：弹反、见切，打乱他的架势", 4.5],
		["actor_call", "king", "set_ai", true],
		["checkpoint"],
		["async", [
			["wait", 6.0],
			_qb("king", "一尺八寸，也敢近寡人之身！", 2.0, "shout"),
			["wait", 12.0],
			_qb("minister", "大王神武——！", 1.5, "shout"),
			["wait", 10.0],
			_qb("jingke", "一尺八寸，够了。", 1.6),
		]],
		["battle", {"arena": [0.44, 0.97], "boss_existing": "king", "end": {"type": "boss_hp_below", "ratio": 0.35},
			"objective": "与秦王的长剑相搏", "music": "boss_king"}],
	]


# ------------------------------------------------------------------ 抵喉 · 断股 · 掷匕

func _blade_at_throat() -> Array:
	return [
		["control", false],
		["hud", false],
		["actor_call", "king", "set_ai", false],
		["actor_call", "king", "stop_moving"],
		["sfx", "posture_break"],
		# v1.7: 秦王干脆不动；荆轲单方面抢身贴上，再定格抵喉。
		["camera", {"follow": "jingke", "zoom": 1.8, "time": 0.6}],
		["chase", "jingke", "king", 420.0, 26.0],
		["slowmo", 0.3, 1.0],
		["face", "jingke", "king"],
		["face", "king", "jingke"],
		["flash", "#ffffff", 0.15],
		["actor_call", "king", "hold_frame", "hurt", 2],
		# v1.5: 定格在突刺的那一帧——匕首尖正抵在秦王喉前。
		["actor_call", "jingke", "hold_frame", "dash", 2, 28.0, 0.14],
		["music_stop", 0.6],
		["letterbox", true],
		["camera", {"follow": "jingke", "zoom": 2.0, "time": 1.2}],
		["sfx", "heartbeat"],
		["narrate", "匕首，抵住了秦王的咽喉。"],
		["wait", 0.6],
		_qt("（太子说：诚得劫秦王，使悉反诸侯侵地，则大善矣。）"),
		_qt("（则不可，因而刺杀之。）"),
		["sfx", "heartbeat", 2.0],
		["choice", "匕首抵在秦王喉前——", [["「立约。悉反诸侯侵地。」", "flag:ch6_intent=capture"],
			["（不必多言。刺下去。）", "flag:ch6_intent=kill"]]],
		["if_choice", 0, [
			_q("jingke", "嬴政。立约——悉反诸侯侵地。"),
			_q("jingke", "当着你满殿的臣子，说。"),
			_q("king", "……你千里而来，要的是一句话？"),
			_q("king", "燕丹糊涂。寡人的话，匕首在喉，才作数。匕首一移——"),
		], [
			_qt("（约契是太子要的。我要的，只是这一下。）"),
			["anim", "jingke", "heavy"],
			_qt("（——可手抬起来的那一瞬，我还是想了一想。）"),
			_qt("（就这一想。）"),
		]],
		# 断其左股
		["anim", "king", "heavy"],
		["sfx", "swing_heavy"],
		["sfx", "hit_flesh_heavy"],
		["flash", "#8a0000", 0.3],
		["shake", 0.8],
		# v1.7: 这一刀把荆轲击飞到铜柱（0.70）左边，后面掷匕才钉在柱上。
		["anim", "jingke", "hurt", true],
		["call", "ch6_knock_fly", "jingke", 0.60, 0.55],
		["actor_call", "jingke", "set_wounded", true],
		["actor_call", "jingke", "knock_down"],
		["sfx", "body_fall"],
		["narrate", "遂拔以击荆轲，断其左股。"],
		["anim", "king", "idle"],
		["run", "king", 0.78, 300.0],
		["face", "king", "jingke"],
		["camera", {"x": 0.70, "zoom": 1.6, "time": 0.9}],
		_qt("（左腿……不听使唤了。）"),
		_qt("（他就在几步之外。我，再走不出一步。）"),
		["narrate", "荆轲废，乃引其匕首以掷秦王。"],
		["actor_call", "jingke", "revive"],
		# v1.8: 掷匕前必须转身面对秦王（不管之前倒向哪边）。
		["actor_call", "jingke", "face_to", 1],
		["anim", "jingke", "guard", true],
		["slowmo", 0.3, 1.2],
		["minigame", "qte", {"action": "attack", "text": "掷出匕首！", "window": 0.7}],
		["actor_call", "jingke", "face_to", 1],
		["anim", "jingke", "light"],
		["sfx", "swing_whoosh"],
		["spawn_near", "fly", "prop:dagger", "jingke", -20.0, {"y_offset": -60.0}],
		["call", "ch6_throw", "fly", "pillar", 0.28],
		["actor_call", "jingke", "set_stance", "unarmed"],
		["sfx", "pillar_hit"],
		["shake", 0.6],
		["flash", "#ffffff", 0.15],
		["panel", "pillar", 3.0],
		["narrate", "不中，中铜柱。"],
		["if_flag", "last_qte", true, [
			_qt("（偏了三寸。——他躲得不慢。）"),
		], [
			_qt("（手上，已经没有准头了。）"),
		]],
		["anim", "jingke", "hurt", true],
		["sfx", "zhu_note", -12.0],
		["wait", 0.8],
		# 八创
		["face", "king", "jingke"],
		_q("king", "没有了？"),
		_q("jingke", "没有了。"),
		["chase", "king", "jingke", 240.0, 90.0],
		# v1.7: 八创不再只用音效+闪，秦王真的挥八剑（轻/重交替，带刀光、命中火花、镜头抖）。
		["call", "ch6_eight_cuts"],
		["narrate", "秦王复击轲，轲被八创。"],
		_qx("king", "诏——郎中上殿！"),
		["sfx", "alarm_drum"],
		_qt("（匕首钉在柱上。离我，不过二十步。）"),
		_qt("（爬过去。死，也死在自己的兵刃旁边。）"),
		["grade", "ink", 1.5],
		["wait", 1.2],
		["fade_out", 0.8],
	]


# ------------------------------------------------------------------ s13 倚柱而笑

func _pillar() -> Array:
	return [
		["stage", "s13", {"grade": "ink", "weather": "embers", "intensity": 0.25, "ambience": "amb_palace",
			"camera_x": 0.5, "zoom": 1.7}],
		["letterbox", true],
		["spawn", "pillar", "prop:bronze_pillar", 0.50, {}],
		["spawn", "stuck", "prop:dagger", 0.505, {"y_offset": -70.0}],
		["spawn", "king", "npc:qin_king", 0.72, {"face": -1, "stance": ""}],
		["spawn", "xiawuju", "npc:xia_wuju", 0.79, {"face": -1, "row": "back"}],
		["spawn", "m1", "npc:npc_qin_official_b", 0.86, {"face": -1, "row": "back"}],
		["spawn", "m2", "npc:npc_qin_official", 0.92, {"face": -1, "row": "back"}],
		["spawn", "g1", "npc:npc_qin_guard", 0.335, {"face": 1}],
		["spawn", "g2", "npc:npc_qin_guard_b", 0.415, {"face": 1}],
		["spawn", "ambush", "npc:qin_sword", 0.165, {"face": 1}],
		["spawn", "g3", "npc:npc_qin_guard", 0.585, {"face": -1}],
		["spawn", "g4", "npc:npc_qin_guard_b", 0.665, {"face": -1, "row": "back"}],
		["spawn", "wuyang", "npc:qinwuyang", 0.20, {"face": 1, "stance": "unarmed"}],
		["spawn", "jingke", "player", 0.49, {"face": 1, "wounded": true, "stance": "unarmed", "stance_lock": true}],
		["actor_call", "jingke", "set_wounded", true],
		["async", [["call", "play_art", "jingke", "story_pillar_sit"]]],
		["fade_in", 1.5],
		["sfx", "heartbeat", -4.0],
		["narrate", "轲自知事不就，倚柱而笑，箕踞以骂。"],
		_q("jingke", "哈……哈哈哈……"),
		["emote", "king", "?"],
		_q("king", "……死到临头，你笑什么。"),
		_q("jingke", "笑这根柱子。秦国的铜，比燕国的硬。"),
		["wait", 0.6],
		_q("king", "八处剑创，还有心说笑。"),
		_q("jingke", "正因为到了这儿，才要说笑。"),
		["wait", 0.5],
		_q("jingke", "事所以不成者，以欲生劫之——"),
		_q("jingke", "必得约契，以报太子也。"),
		["if_flag", "ch6_intent", "capture", [
			_qt("（太子。约契……我没能替你拿到。）"),
		], [
			_qt("（说是要杀他。手抬起来时，心里想的，仍是那一纸约契。）"),
			_qt("（于是慢了半分。）"),
		]],
		_q("king", "约契。……燕丹要的，竟是一张纸。"),
		_q("king", "寡人给你一个痛快。"),
		["camera", {"x": 0.48, "zoom": 2.0, "time": 2.5, "wait": false}],
		_qt("（血是热的。地是凉的。）"),
		_qt("（殿外在下雨。……像易水边的那种雨。）"),
		_q("king", "左右。"),
		["async", [["move", "g2", 0.42, 90.0]]],
		["async", [["move", "g3", 0.56, 90.0]]],
		["sfx", "sword_draw"],
		["wait", 0.6],
	]


# ------------------------------------------------------------------ 秦舞阳

func _wuyang() -> Array:
	return [
		# v1.5: 舞阳一动，荆轲的笑就收了。
		["actor_call", "jingke", "hold_frame", "story_pillar_sit", 4],
		["camera", {"x": 0.30, "zoom": 1.7, "time": 1.4}],
		["async", [["call", "ch6_tremble", "wuyang", 2.6]]],
		["sfx", "heartbeat"],
		_qt("（舞阳。）"),
		_qt("（别动。你只是个捧地图的副使——他们未必杀你。）"),
		["wait", 0.8],
		["if_flag", "wuyang_trembled", true, [
			_qw("qinwuyang", "手……还在抖。"),
			_qw("qinwuyang", "……抖就抖吧。"),
		], [
			_qw("qinwuyang", "怪了。这会儿……手倒不抖了。"),
		]],
		["emote", "wuyang", "怒"],
		["if_flag", "warned_wuyang", true, [
			_q("qinwuyang", "荆卿说得对。咸阳，不是燕市。"),
			_q("qinwuyang", "可我秦舞阳——到哪儿，都是秦舞阳！"),
		], [
			_q("qinwuyang", "荆卿夸过我的。少年意气，好。"),
			_q("qinwuyang", "我秦舞阳，总不能叫他白夸！"),
		]],
		["face", "g1", "wuyang"],
		["emote", "g1", "?"],
		["say", "guard", "副使！站着别动！", {"style": "shout", "name": "郎中"}],
		["call", "ch6_carry", "wuyang", "map_box"],
		["sfx", "hit_wood", -8.0],
		_q("qinwuyang", "他叫我捧好地图，站稳。"),
		_q("qinwuyang", "图没了。……匣子还在。"),
		["face", "jingke", "wuyang"],
		_qx("jingke", "舞阳！退下——"),
		# v1.5: 抱匣前冲的同时，身后的秦军剑士追上来；匣子砸下的一瞬，剑从背后刺到。
		_qb("qinwuyang", "荆卿——站起来——！", 1.6, "shout"),
		["async", [["run", "ambush", 0.305, 430.0]]],
		["call", "ch6_box_charge"],
		["sfx", "hit_wood"],
		["sfx", "shatter"],
		["shake", 0.5],
		["call", "ch6_uncarry", "wuyang", "map_box"],
		["spawn", "box_lid", "prop:图匣脱落木盖", 0.35, {}],
		["actor_call", "g2", "knock_down"],
		["face", "ambush", "wuyang"],
		["anim", "ambush", "light"],
		["sfx", "swing_light"],
		["wait", 0.16],
		["sfx", "hit_flesh_heavy"],
		["flash", "#8a0000", 0.25],
		["slowmo", 0.25, 1.5],
		["wait", 0.12],
		["music", "lament", 1.0],
		["panel", "wuyang_fall", 4.5],
		["actor_call", "wuyang", "knock_down"],
		["anim", "ambush", "idle"],
		["emote", "g3", "!"],
		["emote", "king", "!"],
		["camera", {"x": 0.36, "zoom": 2.0, "time": 1.5}],
		["if_flag", "asked_fear", true, [
			_qw("qinwuyang", "荆卿……这回不是假话。"),
			_qw("qinwuyang", "我……不怕了。"),
		], [
			_qw("qinwuyang", "荆卿……你看见了么。"),
			_qw("qinwuyang", "我没……逃。"),
		]],
		["if_bond", 3, [
			["wait", 0.6],
			_qw("qinwuyang", "易水寒……"),
			_qw("qinwuyang", "你还没……教我……"),
		], [
			["wait", 0.6],
			_qw("qinwuyang", "……好冷。"),
		]],
		["actor_call", "wuyang", "scripted_death"],
		["wait", 1.2],
		["emote", "jingke", "…"],
		["narrate", "史书写到这里，只余一句：左右既前，杀轲。"],
		["narrate", "史书没有写：有一个少年，替他多挣了一息。"],
		["camera", {"x": 0.47, "zoom": 1.8, "time": 1.2}],
		_qt("（一息。）"),
		["actor_call", "jingke", "revive"],
		["anim", "jingke", "idle"],
		["sfx", "rage"],
		["grade", "blood", 1.2],
		["shake", 0.6],
		_qx("jingke", "舞阳——！！"),
		["sfx", "alarm_drum"],
		["spawn", "n1", "npc:npc_qin_soldier", -0.06, {"face": 1}],
		["spawn", "n2", "npc:npc_qin_soldier_b", -0.10, {"face": 1}],
		["spawn", "n3", "npc:npc_qin_soldier", 1.06, {"face": -1}],
		["spawn", "n4", "npc:npc_qin_soldier_b", 1.10, {"face": -1}],
		["async", [["run", "n1", 0.14, 300.0]]],
		["async", [["run", "n2", 0.08, 300.0]]],
		["async", [["run", "n3", 0.90, 300.0]]],
		["async", [["run", "n4", 0.96, 300.0]]],
		["camera", {"x": 0.5, "zoom": 1.4, "time": 1.6}],
		_qx("king", "还等什么——杀了他！"),
		_qt("（够了。）"),
		["caption", "一息之间，可以死。也可以站起来。", 4.0, "narration", true],
		["fade_out", 1.0],
	]


# ------------------------------------------------------------------ bespoke calls

func _p6_actor(id: String) -> Node2D:
	if stage == null or not stage.has_method("get_actor"):
		return null
	var a = stage.get_actor(id)
	if a == null or not is_instance_valid(a):
		return null
	if a is Node2D:
		return a as Node2D
	return null


func _p6_sprite(a: Node2D) -> AnimatedSprite2D:
	var found: Array[Node] = a.find_children("*", "AnimatedSprite2D", true, false)
	if found.is_empty():
		return null
	return found[0] as AnimatedSprite2D


## Make an actor's sprite shiver for `seconds`.
func ch6_tremble(actor_id: String, seconds: float = 2.0) -> void:
	var a := _p6_actor(actor_id)
	if a == null:
		return
	var spr := _p6_sprite(a)
	if spr == null:
		return
	var tree := a.get_tree()
	if tree == null:
		return
	var base: Vector2 = spr.position
	var t := 0.0
	while t < seconds:
		if not is_instance_valid(spr):
			return
		spr.position = base + Vector2(randf_range(-1.6, 1.6), randf_range(-0.5, 0.5))
		await tree.create_timer(0.045, false).timeout
		t += 0.045
	if is_instance_valid(spr):
		spr.position = base


## Attach a prop sprite (res://assets/props/<prop_id>.png) in front of an actor's chest.
func ch6_carry(actor_id: String, prop_id: String) -> void:
	var a := _p6_actor(actor_id)
	if a == null:
		return
	if prop_id.ends_with("_box") and a.has_method("set_stance"):
		a.call("set_stance", "carry")
		return
	var path := "res://assets/props/%s.png" % prop_id
	var tex := SpriteLib.texture(path)
	if tex == null:
		return
	ch6_uncarry(actor_id, prop_id)
	var k := 1.55
	var spr := _p6_sprite(a)
	if spr != null:
		var ra: float = absf(a.global_transform.get_scale().y)
		var rs: float = absf(spr.global_transform.get_scale().y)
		if ra > 0.001 and rs > 0.001:
			k = rs / ra
	var s := Sprite2D.new()
	s.name = "Carry_" + prop_id
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var big: float = maxf(1.0, float(maxi(tex.get_width(), tex.get_height())))
	s.scale = Vector2.ONE * (22.0 * k / big)
	s.position = Vector2(0.0, -40.0 * k)
	s.z_index = 3
	a.add_child(s)


func ch6_uncarry(actor_id: String, prop_id: String) -> void:
	var a := _p6_actor(actor_id)
	if a == null:
		return
	if prop_id.ends_with("_box") and a.has_method("set_stance") and str(a.get("stance")) == "carry":
		a.call("set_stance", "unarmed")
	var old := a.get_node_or_null("Carry_" + prop_id)
	if old != null:
		old.name = "Carry_" + prop_id + "_old"
		old.queue_free()


## Fly a prop actor horizontally to another actor's x while spinning (the thrown dagger),
## then leave it stuck there at an angle.
func ch6_throw(prop_id: String, target_id: String, seconds: float = 0.3) -> void:
	var p := _p6_actor(prop_id)
	var t := _p6_actor(target_id)
	if p == null or t == null:
		return
	var tree := p.get_tree()
	if tree == null:
		return
	var from_x: float = p.global_position.x
	var to_x: float = t.global_position.x - 6.0
	var dur: float = maxf(0.05, seconds)
	var e := 0.0
	while e < dur:
		if not is_instance_valid(p):
			return
		var k: float = e / dur
		p.global_position.x = lerpf(from_x, to_x, k)
		p.rotation = k * TAU * 2.0
		await tree.process_frame
		e += p.get_process_delta_time()
	if is_instance_valid(p):
		p.global_position.x = to_x
		p.rotation = -0.6


## 把角色「击飞」到某个位置：水平抛出 + 一个小抛物线，落地后再交给 knock_down。
## v1.7: 秦王断股那一刀把荆轲打到铜柱左边，掷匕才会钉在柱上。
func ch6_knock_fly(actor_id: String, x_frac: float, seconds: float = 0.55) -> void:
	var a := _p6_actor(actor_id)
	if a == null:
		return
	var from_y := a.global_position.y
	var to_x: float = stage.frac_to_x(x_frac)
	var dur := maxf(0.15, seconds)
	var fly := create_tween().set_parallel(true)
	fly.tween_property(a, "global_position:x", to_x, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var hop := create_tween()
	hop.tween_property(a, "global_position:y", from_y - 80.0, dur * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(a, "global_position:y", from_y, dur * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fly.finished
	if is_instance_valid(a):
		a.global_position = Vector2(to_x, from_y)


## 秦王复击轲 · 八创：秦王真的挥八剑（轻/重交替），每一剑有金色刀光 + 墨色弧线；
## 命中时荆轲挨一下（受击帧 + 小位移 + 火花 + 红闪 + 镜头抖）。约 2.6 秒。
func ch6_eight_cuts() -> void:
	var king := _p6_actor("king")
	var jingke := _p6_actor("jingke")
	if king == null or jingke == null:
		return
	var fx_root = stage.get("fx_root")
	var ks: AnimatedSprite2D = king.get("sprite")
	var kscale: float = float(king.get("extra_scale")) if king.get("extra_scale") != null else 1.0
	for i in 8:
		if not is_instance_valid(king) or not is_instance_valid(jingke):
			return
		var heavy := i == 7
		var dir: float = 1.0 if jingke.global_position.x >= king.global_position.x else -1.0
		var chest: Vector2 = king.chest()
		king.call("face_to", jingke)
		var anim := "heavy" if heavy else ("light2" if i % 2 == 1 else "light")
		if ks != null and not ks.sprite_frames.has_animation(anim):
			anim = "light"
		king.call("play_anim", anim, false)
		if ks != null:
			ks.speed_scale = 1.6 if heavy else 2.2
		if fx_root != null:
			FX.spawn_sheet(fx_root, "king_gold",
				chest + Vector2(32.0 * dir * kscale, 4.0 * kscale), dir,
				Vector2(155.0, 90.0) * kscale, 0.26)
			FX.spawn(fx_root, "slash", chest + Vector2(0.0, 10.0),
				{"dir": dir, "a0": -110.0, "a1": 30.0, "r": 150.0,
				"col": Color(0.07, 0.06, 0.06), "dur": 0.2})
		Audio.sfx("swing_heavy" if heavy else "swing_light", -3.0)
		await get_tree().create_timer(0.13).timeout
		# 命中
		if not is_instance_valid(king) or not is_instance_valid(jingke):
			return
		Audio.sfx("hit_flesh_heavy" if heavy else "hit_flesh_light", -2.0)
		Game.flash(Color("#8a0000"), 0.12 if heavy else 0.08)
		Game.shake(0.6 if heavy else 0.32)
		jingke.call("play_anim", "hurt", true)
		if jingke.has_method("stop_moving"):
			jingke.call("stop_moving")
		var jn: Node2D = jingke
		var x0 := jn.global_position.x
		var jolt := create_tween()
		jolt.tween_property(jn, "global_position:x", x0 - 7.0 * dir, 0.05)
		jolt.tween_property(jn, "global_position:x", x0, 0.16)
		if fx_root != null:
			FX.spawn(fx_root, "spark", jn.global_position + Vector2(0.0, -88.0),
				{"dir": dir, "heavy": heavy})
		await get_tree().create_timer(0.2 if not heavy else 0.35).timeout
	if is_instance_valid(king):
		king.call("play_anim", "idle", true)


func ch6_box_charge() -> void:
	var actor := _p6_actor("wuyang")
	var sprite := _p6_sprite(actor) if actor != null else null
	if sprite == null or not sprite.sprite_frames.has_animation(&"story_box_charge"):
		if actor != null:
			await actor.call("run_to", stage.frac_to_x(0.34), 400.0)
		return
	actor.call("face_to", 1)
	var duration := SpriteLib.clip_duration(sprite.sprite_frames, &"story_box_charge")
	var move := create_tween()
	move.tween_property(actor, "position:x", stage.frac_to_x(0.34), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await play_art("wuyang", "story_box_charge")

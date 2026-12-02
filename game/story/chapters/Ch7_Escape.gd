extends "res://game/story/ChapterBase.gd"
## 第七章 血染咸阳 「壮士一去兮」 (~10 min, 5 battles) —— 史书之外的「如果」
##   s13 殿变失手（blood）  以秦王断袖裹伤 · 拔匕于柱 · 图穷（skill_3）· 【战1 殿上郎中 all_dead】
##                          合上少年的眼 · 夏无且的药
##   palace_gate 宫门外朝   兵阑前的旧剑（抉择）· 【战2 箭雨 survive 24】· 【战3 夺门 kills 6】
##   qin_city 城中市井      邯郸妇人 · 【战4 长街 all_dead】· 【战5 卫尉 boss all_dead】
##   s09 秦阙初见           雨中出城，独行
## Reads flags: warned_wuyang, wuyang_trembled, ch6_intent. Bond >= 3.
## Writes flags: took_wuyang_sword (bool), ch7_spared_captain (bool).
## Actor ids: "jingke" (player), "wuyang" (npc:qinwuyang, fallen), "xiawuju", "captain".
## No bespoke calls.


func build() -> Array:
	var c: Array = []
	c.append_array(_hall())
	c.append_array(_gate())
	c.append_array(_city())
	c.append_array(_outside())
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


func _qn(sp: String, name: String, text: String, style: String = "normal") -> Array:
	return ["say", sp, text, {"name": name, "style": style}]


# ------------------------------------------------------------------ s13 殿上

func _hall() -> Array:
	return [
		["chapter_card"],
		["hud", false],
		["control", false],
		["stage", "s13", {"grade": "blood", "weather": "embers", "intensity": 0.5, "ambience": "amb_palace",
			"camera_x": 0.47, "zoom": 1.8}],
		["letterbox", true],
		["spawn", "pillar", "prop:bronze_pillar", 0.50, {}],
		["spawn", "stuck", "prop:dagger", 0.505, {"y_offset": -70.0}],
		# Everyone who speaks stands inside the frame (s13 is ~2540 px wide: 0.1 = 254 px).
		["spawn", "king", "npc:qin_king", 0.64, {"face": -1, "stance": ""}],
		["spawn", "xiawuju", "npc:xia_wuju", 0.80, {"face": -1, "row": "back"}],
		["spawn", "g1", "npc:npc_qin_guard", 0.385, {"face": 1}],
		["spawn", "g3", "npc:npc_qin_guard_b", 0.59, {"face": -1}],
		["spawn", "n1", "npc:npc_qin_soldier", 0.14, {"face": 1}],
		["spawn", "n2", "npc:npc_qin_soldier_b", 0.08, {"face": 1}],
		["spawn", "n3", "npc:npc_qin_soldier", 0.90, {"face": -1}],
		["spawn", "wuyang", "npc:qinwuyang", 0.34, {"face": 1, "stance": "unarmed"}],
		["actor_call", "wuyang", "lie_down"],
		["spawn", "jingke", "player", 0.475, {"face": 1, "wounded": true, "stance": "unarmed"}],
		["actor_call", "jingke", "set_wounded", true],
		["fade_in", 1.2],
		["sfx", "heartbeat"],
		["narrate", "史书说，他死在这根铜柱之下。"],
		["narrate", "——这里要讲的，是史书没有写的那一种。"],
		["wait", 0.5],
		_qt("（左腿。）"),
		_qt("（左手里，还攥着那半幅衣袖。秦王的衣袖。）"),
		["call", "play_art", "jingke", "story_bind_wound", 2, "cloth_tear"],
		["narrate", "他用秦王的断袖，一圈一圈，勒死了腿上的创口。"],
		["anim", "jingke", "idle"],
		_q("jingke", "料子不坏。"),
		["emote", "g3", "?"],
		["emote", "king", "!"],
		# 拔匕于柱
		["face", "jingke", "pillar"],
		["call", "play_art", "jingke", "story_retrieve_dagger", 3, "dagger_reveal", "stuck"],
		["actor_call", "jingke", "set_stance", ""],
		["flash", "#ffffff", 0.15],
		["shake", 0.35],
		["narrate", "匕首入铜三寸。他把它拔了出来。"],
		# 图穷：匕首离柱、怒意上身的这一瞬，藏了一路的那一式才第一次示人。
		["rage", true],
		["sfx", "rage"],
		["flash", "#b00000", 0.3],
		["shake", 0.55],
		["slowmo", 0.35, 0.9],
		["music", "escape", 0.8],
		["camera", {"zoom": 2.15, "time": 0.45}],
		_qt("（图已尽了。藏了一路的那一式，不必再藏。）"),
		["hud", true],
		["sfx", "ultimate_slash", -6.0],
		["flash", "#ffffff", 0.12],
		["unlock_skill", "tuqiong"],
		["sfx", "qi_ready"],
		_q("jingke", "图穷——匕见。"),
		["face", "jingke", "king"],
		["camera", {"x": 0.55, "zoom": 1.5, "time": 0.8}],
		_q("jingke", "嬴政。约契，我不要了。"),
		["if_flag", "ch6_intent", "capture", [
			_q("jingke", "方才问你要一句话。现在，一个字也不必说。"),
		], [
			_q("jingke", "方才慢了半分。这一回，不会了。"),
		]],
		_qx("king", "拦住他——！护驾！"),
		["async", [["move", "g3", 0.62, 160.0]]],
		["run", "king", 1.08, 420.0, false],
		["wait", 0.9],
		["narrate", "秦王在郎中簇拥之下，退入了后殿。"],
		["despawn", "king"],
		_qt("（走了。……也罢。）"),
		_qt("（今日这把匕首，先替舞阳讨。）"),
		# 图穷 · 试招
		["letterbox", false],
		["camera", {"follow": "jingke", "time": 0.6}],
		["control", true],
		["emote", "g1", "…"],
		["async", [["move", "g1", 0.36, 120.0]]],
		["async", [["move", "g3", 0.64, 120.0]]],
		_qn("guard", "郎中", "他……他站起来了。八处剑创，他站起来了！"),
		["tutorial", "skill_3", "怒意已满——施展「图穷」"],
		["shake", 0.5],
		["sfx", "ultimate_slash"],
		["sfx", "alarm_drum"],
		_qn("guard", "郎中令", "怕什么！他只有一个人、一条腿！上！", "shout"),
		["despawn", "g1"],
		["despawn", "g3"],
		["despawn", "n1"],
		["despawn", "n2"],
		["despawn", "n3"],
		["checkpoint"],
		["async", [
			["wait", 5.0],
			["say", "guard", "一起上！别给他喘气的工夫！", {"name": "郎中", "style": "shout", "auto": 2.0}],
			["wait", 10.0],
			_qb("jingke", "这一下，是替他还的。", 1.8),
			["wait", 10.0],
			["say", "guard", "这哪里是人……是鬼！", {"name": "郎中", "style": "whisper", "auto": 2.0}],
		]],
		# 三队郎中前后脚压上：前一队还剩一人，下一队已自殿门冲入。
		["battle", {"arena": [0.12, 0.92],
			"waves": [
				{"spawn": [["qin_sword", "left", 2], ["qin_spear", "right", 1]], "delay": 0.0,
					"message": "郎中上殿！", "alarm": true, "bark": ["郎中令", "拿下刺客——死活不论！"]},
				{"spawn": [["qin_spear", "left", 1], ["qin_sword", "right", 1], ["qin_crossbow", "right", 1]],
					"delay": 0.5, "overlap": 1, "message": "又一队郎中涌上殿来！", "alarm": true},
				{"spawn": [["qin_sword", "left", 1], ["qin_spear", "right", 1]], "delay": 0.5, "overlap": 1,
					"message": "殿门大开——戟士压上！", "bark": ["郎中", "围死他！别叫他出殿！"]},
			],
			"end": {"type": "all_dead"}, "objective": "杀退上殿的郎中", "music": "escape"}],

		# ---- 少年（切黑换位：不让伤腿慢慢挪过半座大殿）
		["control", false],
		["hud", false],
		["music", "lament", 1.5],
		["fade_out", 0.35],
		["letterbox", true],
		["teleport", "jingke", 0.405],
		["face", "jingke", -1],
		# 夏无且：乱战时缩在铜柱后头
		["teleport", "xiawuju", 0.58],
		["face", "xiawuju", "jingke"],
		["camera", {"x": 0.37, "zoom": 1.9, "time": 0.0, "follow": null}],
		["fade_in", 0.5],
		["move", "jingke", 0.37, 70.0],
		["face", "jingke", "wuyang"],
		["anim", "jingke", "guard", true],
		["wait", 0.8],
		_qt("（眼睛还睁着。瞪着殿顶——像在跟谁赌气。）"),
		["if_flag", "warned_wuyang", true, [
			_q("jingke", "我说过，咸阳不是燕市。"),
			_q("jingke", "……你倒好。把咸阳，当了一回燕市。"),
		], [
			_q("jingke", "少年意气，好。"),
			_q("jingke", "……好得过了头。"),
		]],
		["if_flag", "wuyang_trembled", true, [
			_qt("（抖成那样，还是冲上来了。）"),
			_qt("（舞阳。这比不抖的人，难得多。）"),
		], [
			_qt("（过廊时你说「我好了」。——原来不是说给我听的。）"),
		]],
		["narrate", "他伸手，合上了少年的眼睛。"],
		["if_bond", 3, [
			_qw("jingke", "易水寒，我没忘。"),
			_qw("jingke", "等办完了，教你。"),
		], [
			_qw("jingke", "这一趟，你没有逃。我看见了。"),
		]],
		["wait", 0.8],
		# 夏无且
		["anim", "jingke", "idle"],
		# 镜头先摇到两人之间（荆轲 0.37 · 夏无且 0.58），二人同框、相向而立再开口。
		["face", "jingke", "xiawuju"],
		["face", "xiawuju", "jingke"],
		["camera", {"x": 0.475, "zoom": 1.5, "time": 1.0}],
		["emote", "xiawuju", "!"],
		_q("xiawuju", "别、别过来……老夫只是个大夫。"),
		_q("jingke", "我知道。你的药囊，救了你的王。"),
		_q("jingke", "大夫。那个孩子——你救得了么？"),
		# 他往左走到少年身边：镜头跟着他一路摇过去。
		["camera", {"x": 0.40, "zoom": 1.7, "time": 3.0, "wait": false}],
		["move", "xiawuju", 0.43, 120.0],
		["face", "xiawuju", "wuyang"],
		["face", "jingke", "xiawuju"],
		["wait", 0.7],
		["emote", "xiawuju", "…"],
		_q("xiawuju", "……晚了。"),
		["wait", 0.4],
		["face", "xiawuju", "jingke"],
		["face", "jingke", "xiawuju"],
		_q("xiawuju", "你腿上那道口子，再走三百步，血就流干了。"),
		["sfx", "medicine_bag", -8.0],
		["spawn", "bag", "prop:medicine_bag", 0.40, {}],
		_q("xiawuju", "囊里还剩半包金创药。……方才砸你的，就是它。"),
		_q("jingke", "你是秦王的侍医。"),
		_q("xiawuju", "老夫是大夫。大夫见不得血白流。"),
		_q("xiawuju", "拿了，就走。出了这殿，老夫今日什么也没看见。"),
		["heal_player", "full"],
		["despawn", "bag"],
		_q("jingke", "他叫秦舞阳。燕国人。十三岁就敢杀人，夜里睡着了，会叫娘。"),
		_q("jingke", "劳驾，替他把衣裳理一理。"),
		["face", "xiawuju", "jingke"],
		["emote", "xiawuju", "…"],
		_q("xiawuju", "……老夫记下了。"),
		# 鼓响即走：不等他一步一步挪出殿门，人一动就切。
		["sfx", "alarm_drum"],
		["shake", 0.3],
		["face", "jingke", -1],
		["letterbox", false],
		["run", "jingke", -0.06, 300.0, false],
		["fade_out", 0.6],
	]


# ------------------------------------------------------------------ palace_gate 宫门

func _gate() -> Array:
	var take: Array = [
		["sfx", "sword_draw", -4.0],
		["narrate", "他把那柄旧剑，缚在了背上。"],
		_qt("（走。带你出咸阳。）"),
	]
	var leave: Array = [
		["flag", "took_wuyang_sword", false],
		["wait", 0.8],
		_qt("（带不动了。一条腿，一把匕首，已是全部。）"),
		_qt("（舞阳。剑留在这里，替你再吓一吓秦人。）"),
	]
	return [
		["stage", "palace_gate", {"weather": "rain", "intensity": 1.2, "grade": "rain", "ambience": "amb_rain",
			"music": "escape", "camera_x": 0.86}],
		["spawn", "jingke", "player", 0.92, {"face": -1, "wounded": true}],
		["rage", true],
		["fade_in", 0.8],
		["caption", "咸阳宫 · 外朝", 3.0, "place"],
		["sfx", "alarm_drum"],
		_qt("（雨还在下。进来的时候，是两个人。）"),
		["hud", true],
		["control", true],
		["camera", {"follow": "jingke", "time": 0.5}],
		["objective", "冒雨冲向宫门"],
		["wait_zone", 0.66, 0.78, "向西，宫门的方向"],
		["control", false],
		# 兵阑（就地停步：伤腿不再多挪一段）
		["face", "jingke", -1],
		["narrate", "阶下的兵阑上，还架着上殿前解下的兵刃。"],
		_qt("（左边那柄，剑穗磨秃了。）"),
		_qt("（「这剑跟了我七年。」）"),
		["choice", "兵阑上，秦舞阳的旧剑——", [["（取下，缚在背上）", "flag:took_wuyang_sword;bond+1"],
			["（看了一眼，没有伸手）", ""]]],
		["if_choice", 0, take, leave],
		["sfx", "arrow_whiz"],
		["sfx", "arrow_hit"],
		["shake", 0.3],
		["emote", "jingke", "!"],
		_qn("soldier", "弩手", "在那儿！阶下——放！", "shout"),
		["hint", "弩箭可以格挡，也可以闪开——撑到箭歇", 4.0],
		["control", true],
		["checkpoint"],
		["async", [
			["wait", 5.0],
			["sfx", "arrow_whiz"],
			["say", "soldier", "再放——！", {"name": "弩手", "style": "shout", "auto": 1.4}],
			["wait", 9.0],
			["say", "soldier", "他还站着！他怎么还站着！", {"name": "弩手", "auto": 2.0}],
		]],
		# 二十四息：每七息压上一队，弩、戟、剑轮番从两翼冲进来。
		["battle", {"arena": [0.36, 0.92], "wave_every": 7.0,
			"waves": [
				{"spawn": [["qin_crossbow", "left", 2], ["qin_sword", "right", 1]], "delay": 0.0,
					"message": "弩手列阵！", "alarm": true},
				{"spawn": [["qin_spear", "left", 1], ["qin_sword", "right", 1]], "delay": 0.0,
					"message": "戟士自两翼包抄！", "alarm": true, "bark": ["卫士", "合围！别让他近宫门！"]},
				{"spawn": [["qin_crossbow", "right", 1], ["qin_spear", "left", 1]], "delay": 0.0,
					"message": "又一队赶到阶下！", "bark": ["弩手", "上弦——放！"]},
			],
			"end": {"type": "survive", "seconds": 24.0}, "objective": "在箭雨中撑住", "music": "escape"}],
		["control", false],
		["sfx", "gate_slam", -6.0],
		["shake", 0.3],
		_qn("soldier", "卫士", "闭宫门——！快闭宫门！", "shout"),
		_qt("（门一合，这里就是我的坟。）"),
		["heal_player", 40],
		["control", true],
		["checkpoint"],
		["async", [
			["wait", 6.0],
			["sfx", "gate_slam", -10.0],
			["say", "soldier", "顶住！门就要合上了！", {"name": "卫士", "style": "shout", "auto": 1.8}],
			["wait", 10.0],
			_qb("jingke", "让开。", 1.2),
		]],
		# 斩六人：场上还剩两人，下一队就到——前有堵门，后有追兵。
		["battle", {"arena": [0.10, 0.70],
			"waves": [
				{"spawn": [["qin_spear", "left", 2], ["qin_sword", "left", 1]], "delay": 0.0,
					"message": "卫士堵住了宫门！", "alarm": true},
				{"spawn": [["qin_sword", "right", 2], ["qin_crossbow", "right", 1]], "delay": 1.2, "overlap": 2,
					"message": "追兵从身后赶到！", "alarm": true, "bark": ["卫士", "刺客在门下！截住他！"]},
				{"spawn": [["qin_spear", "left", 1], ["qin_sword", "right", 1], ["qin_crossbow", "left", 1]],
					"delay": 1.2, "overlap": 1, "message": "门缝只剩一线！"},
			],
			"end": {"type": "kills", "count": 6}, "objective": "杀出宫门（斩六人）", "music": "escape"}],
		# 第六人倒地即闯门：人一动就切，不等伤腿走完全场。
		["control", false],
		["objective", ""],
		["face", "jingke", -1],
		["run", "jingke", -0.06, 320.0, false],
		["sfx", "gate_slam"],
		["shake", 0.6],
		["fade_out", 0.5],
	]


# ------------------------------------------------------------------ qin_city 市井

func _city() -> Array:
	var spare: Array = [
		_q("jingke", "你的王问起，就说：荆轲，往东去了。"),
		["emote", "captain", "?"],
		_q("captain", "……你不杀我？"),
		_q("jingke", "今日的账，不在你身上。"),
		["flag", "ch7_spared_captain", true],
	]
	var finish: Array = [
		["anim", "jingke", "heavy"],
		["sfx", "execution"],
		["flash", "#8a0000", 0.2],
		["actor_call", "captain", "scripted_death"],
		_qt("（宫门是你守的。那一矛，是你的人刺的。）"),
		_qt("（……可杀了你，他也不会再睁眼。）"),
		["flag", "ch7_spared_captain", false],
	]
	return [
		["stage", "qin_city", {"weather": "rain", "intensity": 0.9, "grade": "rain", "ambience": "amb_rain",
			"music": "escape", "camera_x": 0.08}],
		["spawn", "jingke", "player", 0.10, {"face": 1, "wounded": true}],
		["rage", true],
		["spawn", "woman", "npc:npc_woman", 0.30, {"face": -1}],
		["spawn", "merchant", "npc:npc_merchant", 0.345, {"face": 1, "row": "back"}],
		# 镜头定在荆轲停步处（0.16）与妇人（0.30）之间：两人自始至终同框。
		["camera", {"x": 0.23, "time": 0.0, "follow": null}],
		["fade_in", 0.8],
		["caption", "咸阳 · 市井", 3.0, "place"],
		["sfx", "alarm_drum", -6.0],
		["run", "merchant", 0.50, 300.0, false],
		["move", "jingke", 0.16, 110.0],
		["despawn", "merchant"],
		["narrate", "满街的门板，一扇接一扇地合上。"],
		["face", "jingke", "woman"],
		["face", "woman", "jingke"],
		["emote", "woman", "!"],
		_qn("crowd", "妇人", "你……宫里的鼓，是为你响的？"),
		_q("jingke", "是。大嫂要喊人，便喊。"),
		["wait", 0.8],
		_qn("crowd", "妇人", "我是邯郸人。城破那年，叫人掳到这儿来的。"),
		_qn("crowd", "妇人", "往东，过两个巷口是东市门。卫尉的兵，多半已经到了。"),
		_qn("crowd", "妇人", "……你把他，杀了没有？"),
		_q("jingke", "没有。"),
		["emote", "woman", "…"],
		_qn("crowd", "妇人", "那就活着出去。——活着，才有下一回。"),
		# 她擦着荆轲的肩走过去：镜头跟着她移，直到人没入巷口。
		["camera", {"x": 0.19, "time": 1.6, "wait": false}],
		["move", "woman", 0.21, 130.0],
		["fade_actor", "woman", 0.0, 0.5],
		["despawn", "woman"],
		_qt("（邯郸人。……这咸阳城里，原来也不全是秦人。）"),
		["heal_player", 40],
		["hud", true],
		["control", true],
		["camera", {"follow": "jingke", "time": 0.5}],
		["objective", "穿过长街，往东市门"],
		["wait_zone", 0.34, 0.46, "向东"],
		["sfx", "arrow_whiz"],
		["shake", 0.25],
		_qn("soldier", "秦卒", "刺客在此！围住——别放他进巷子！", "shout"),
		["checkpoint"],
		["async", [
			["wait", 7.0],
			["say", "soldier", "他腿上有伤！攻他左边！", {"name": "秦卒", "style": "shout", "auto": 2.0}],
			["wait", 12.0],
			_qb("jingke", "左边？……左边早就不疼了。", 2.0),
		]],
		["battle", {"arena": [0.20, 0.72],
			"waves": [
				{"spawn": [["qin_sword", "right", 2], ["qin_spear", "left", 1]], "delay": 0.0,
					"message": "秦卒封住了长街！", "alarm": true},
				{"spawn": [["qin_crossbow", "right", 2], ["qin_sword", "left", 1]], "delay": 0.5, "overlap": 1,
					"message": "屋檐下，弩机上弦！", "bark": ["秦卒", "弩手上前！射他的腿！"]},
				{"spawn": [["qin_spear", "right", 2], ["qin_sword", "left", 1], ["qin_crossbow", "left", 1]],
					"delay": 0.5, "overlap": 1, "message": "最后一队，自两头合围！", "alarm": true},
			],
			"end": {"type": "all_dead"}, "objective": "杀穿长街", "music": "battle"}],

		# ---- 卫尉（切黑换位，卫尉大步进场）
		["control", false],
		["heal_player", "full"],
		["fade_out", 0.3],
		["grade", "blood", 1.0],
		["weather", "rain", 1.3],
		["teleport", "jingke", 0.66],
		["face", "jingke", 1],
		["camera", {"x": 0.75, "zoom": 1.5, "time": 0.0, "follow": null}],
		["spawn", "captain", "enemy:qin_captain", 0.97, {"face": -1}],
		["actor_call", "captain", "set_ai", false],
		["fade_in", 0.4],
		["sfx", "alarm_drum", -4.0],
		["move", "captain", 0.84, 190.0],
		["sfx", "drum_hit"],
		["shake", 0.3],
		["face", "jingke", "captain"],
		_q("captain", "燕人荆轲。"),
		_q("captain", "卫尉在此。宫门归我守，今日之事，我当族诛。"),
		_q("captain", "拿你的头回去，或许还能换我一家老小。"),
		_q("jingke", "我的头，今日有人替我付过价钱了。"),
		_q("jingke", "很贵。你买不起。"),
		_qx("captain", "那就试试！"),
		["music", "boss_king", 0.6],
		["hint", "卫尉甲重剑沉：破其架势，以「图穷」重创", 4.5],
		["camera", {"follow": "jingke", "time": 0.5}],
		["control", true],
		["actor_call", "captain", "set_ai", true],
		["checkpoint"],
		["async", [
			["wait", 8.0],
			_qb("captain", "一个瘸子，也想出咸阳！", 2.0, "shout"),
			["wait", 14.0],
			_qb("captain", "你……为何还不倒！", 1.8, "shout"),
			["wait", 6.0],
			_qb("jingke", "有人叫我站起来。", 1.8),
		]],
		["battle", {"arena": [0.48, 0.97], "boss_existing": "captain",
			"end": {"type": "boss_hp_below", "ratio": 0.12}, "objective": "击败卫尉", "music": "boss_king"}],
		["control", false],
		["hud", false],
		["actor_call", "captain", "set_ai", false],
		["actor_call", "captain", "stop_moving"],
		["slowmo", 0.3, 1.0],
		["sfx", "posture_break"],
		["anim", "captain", "hurt", true],
		["music_stop", 1.5],
		["letterbox", true],
		["face", "jingke", "captain"],
		_q("captain", "咳……杀吧。横竖是个死。"),
		["choice", "卫尉的剑，脱了手——", [["「就说：荆轲，往东去了。」", "bond+1"], ["（一匕封喉）", ""]]],
		["if_choice", 0, spare, finish],
		["wait", 0.4],
		["face", "jingke", 1],
		["move", "jingke", 1.06, 100.0, false],
		["fade_out", 1.0],
	]


# ------------------------------------------------------------------ s09 出城

func _outside() -> Array:
	return [
		["stage", "s09", {"weather": "rain", "intensity": 0.8, "grade": "rain", "ambience": "amb_rain",
			"camera_x": 0.72, "zoom": 1.5}],
		["letterbox", true],
		["spawn", "jingke", "player", 0.80, {"face": -1, "wounded": true}],
		["rage", false],
		["heal_player", "full"],
		["fade_in", 2.0],
		["music", "lament", 2.0],
		["caption", "咸阳城外 · 暮", 3.0, "place"],
		["move", "jingke", 0.72, 60.0],
		["face", "jingke", 1],
		["wait", 0.6],
		["narrate", "于是秦王大怒，益发兵诣赵，诏王翦军以伐燕。"],
		_qt("（鼓声远了。）"),
		_qt("（来时，他在这里说：连风都是红的。）"),
		["sfx", "wind_gust", -6.0],
		["wait", 0.8],
		["if_flag", "took_wuyang_sword", true, [
			_qt("（背上的剑，一路磕着肩胛骨。像有人在后头，催我走快些。）"),
		], [
			_qt("（身后少了一个人的脚步声。——比雨声还吵。）"),
		]],
		_qt("（事不成。约契没有。秦王活着。）"),
		_qt("（去的时候，是壮士。回的时候，算什么？）"),
		["wait", 1.0],
		["emote", "jingke", "…"],
		_qt("（……不知道。）"),
		_qt("（只知道有个少年，拿命替我换了一息。）"),
		_qt("（这一息，不能死在咸阳。）"),
		["face", "jingke", -1],
		["camera", {"x": 0.40, "zoom": 1.3, "time": 4.0, "wait": false}],
		["move", "jingke", 0.30, 55.0, false],
		["poem", ["风萧萧兮易水寒", "壮士一去兮——"], {"interval": 3.0}],
		["wait", 1.0],
		["caption", "那后半句，他没有唱完。", 4.0, "narration", true],
		["fade_out", 2.5],
	]

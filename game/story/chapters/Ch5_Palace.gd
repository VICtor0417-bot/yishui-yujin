extends "res://game/story/ChapterBase.gd"
## 第五章 咸阳献图  (~8 min, no combat)
##   s10 日轮秦宫  九宾之礼 · 殿前解剑 · 天色骤变
##   s11 雨庭入朝  雨中慢行（自由行走，分段低语）
##   s08 朱帷过廊  秦舞阳镇定（minigame calm）
##   s12 殿内展绢  献首 · 色变振恐 · 顾笑前谢 · 取图 · 图穷匕见 · 把袖
## Reads flags: warned_wuyang (ch1), asked_fear (ch2), last_qte.
## Writes flag: wuyang_trembled (reset to false right before the calm minigame,
## which sets it to true on failure). Bond (Game.bond) >= 3 adds a line.
## Actor ids: "jingke" (player), "wuyang" (ally:qinwuyang), "king" (npc:qin_king).
## Speaker id for 秦舞阳 is "qinwuyang".
## Bespoke calls (all null-safe, never block for long): ch5_carry, ch5_uncarry,
## ch5_tremble.


func build() -> Array:
	var c: Array = []
	c.append_array(_sun_palace())
	c.append_array(_rain_court())
	c.append_array(_corridor())
	c.append_array(_throne_hall())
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


# ------------------------------------------------------------------ s10 日轮秦宫

func _sun_palace() -> Array:
	return [
		["chapter_card"],
		["hud", false],
		["control", false],
		["stage", "s10", {"music": "qin_palace", "ambience": "amb_palace", "weather": "light_rays",
			"intensity": 0.7, "grade": "dusk", "camera_x": 0.06}],
		["letterbox", true],
		# 阶下甲士（后排）与传宣的谒者
		["spawn", "g1", "npc:npc_qin_guard", 0.24, {"face": -1, "row": "back"}],
		["spawn", "g2", "npc:npc_qin_guard_b", 0.33, {"face": -1, "row": "back"}],
		["spawn", "g3", "npc:npc_qin_guard", 0.42, {"face": -1, "row": "back"}],
		["spawn", "g4", "npc:npc_qin_guard_b", 0.51, {"face": -1, "row": "back"}],
		["spawn", "g5", "npc:npc_qin_guard", 0.60, {"face": -1, "row": "back"}],
		["spawn", "g6", "npc:npc_qin_guard_b", 0.69, {"face": -1, "row": "back"}],
		["spawn", "g7", "npc:npc_qin_guard", 0.78, {"face": -1, "row": "back"}],
		["spawn", "herald", "npc:npc_qin_official", 0.47, {"face": -1}],
		["spawn", "gs1", "npc:npc_qin_guard_b", 0.52, {"face": -1}],
		["spawn", "gs2", "npc:npc_qin_guard", 0.55, {"face": -1}],
		["spawn", "jingke", "player", -0.06, {"face": 1, "stance": "unarmed"}],
		["spawn", "wuyang", "ally:qinwuyang", -0.12, {"face": 1, "stance": "unarmed"}],
		["call", "ch5_carry", "jingke", "head_box"],
		["call", "ch5_carry", "wuyang", "map_box"],
		["caption", "秦王政二十年 · 咸阳宫", 3.5, "place"],
		["camera", {"follow": "jingke", "time": 1.2, "wait": false}],
		["async", [["move", "wuyang", 0.10, 100.0]]],
		["move", "jingke", 0.16, 100.0],
		["narrate", "荆轲奉樊於期头函，而秦舞阳奉地图柙，以次进。"],
		["face", "jingke", "wuyang"],
		_qw("qinwuyang", "荆卿，这台阶……比蓟城的城墙还高。"),
		_qw("jingke", "看路，莫看天。仰头太久，脖子要酸的。"),
		_qw("qinwuyang", "……都到这儿了，你还有心说笑。"),
		_qw("jingke", "正因为到了这儿，才要说笑。"),
		["face", "jingke", 1],
		["async", [
			["sfx", "drum_hit"], ["wait", 0.8], ["sfx", "drum_hit"], ["wait", 0.8],
			["sfx", "drum_hit", 2.0], ["shake", 0.15],
		]],
		["async", [["move", "wuyang", 0.32, 100.0]]],
		["move", "jingke", 0.37, 100.0],
		["sfx", "bell_toll"],
		_qx("herald", "宣——燕国使者，觐见——！"),
		_qb("guard", "宣燕使——觐见——", 1.5, "shout"),
		_qb("guard", "……燕使……觐见……", 1.5, "whisper"),
		["caption", "设九宾：九重礼官，层层传宣，声达殿上。", 3.5, "narration"],
		["emote", "wuyang", "…"],
		_qw("qinwuyang", "九宾之礼……秦王倒是给足了燕国面子。"),
		_qw("jingke", "面子越足，离他越近。"),
		# 殿前解剑
		["move", "herald", 0.42, 100.0],
		_q("herald", "且慢。"),
		_q("herald", "秦法：殿上之臣，不得持尺寸之兵。请二位解剑。"),
		["narrate", "秦法，群臣侍殿上者不得持尺寸之兵；诸郎中执兵皆陈殿下，非有诏召不得上。"],
		["move", "gs1", 0.40, 120.0],
		["face", "gs1", "jingke"],
		["sfx", "sword_draw", -10.0],
		["wait", 0.5],
		_qt("（剑离了身，倒也轻快。真正要用的，本就不在腰间。）"),
		["move", "gs2", 0.35, 120.0],
		["face", "gs2", "wuyang"],
		_q("guard", "副使，剑。"),
		["emote", "wuyang", "怒"],
		_q("qinwuyang", "这剑跟了我七年。我十三岁那年，就是用它——"),
		_qw("jingke", "舞阳。"),
		["wait", 0.6],
		_q("qinwuyang", "……拿去。"),
		["sfx", "sword_draw", -12.0],
		["async", [["move", "gs1", 0.56, 120.0]]],
		["move", "gs2", 0.60, 120.0],
		["face", "wuyang", "jingke"],
		["face", "jingke", "wuyang"],
		_qw("qinwuyang", "没了剑，我浑身不自在。"),
		_qw("jingke", "剑在殿下，人在殿上。我们要的，本就不是剑。"),
		# 天色骤变
		["sfx", "wind_gust", -6.0],
		["weather", "rain", 0.35],
		["grade", "rain", 3.0],
		["caption", "日色忽暗，咸阳落雨。", 3.0, "narration"],
		["wait", 1.0],
		_qw("qinwuyang", "……下雨了。"),
		_qw("jingke", "走吧。"),
		["face", "jingke", 1],
		["async", [["move", "wuyang", 0.66, 110.0]]],
		["async", [["move", "jingke", 0.72, 110.0]]],
		["wait", 2.0],
	]


# ------------------------------------------------------------------ s11 雨庭入朝

func _rain_court() -> Array:
	return [
		["stage", "s11", {"weather": "rain", "intensity": 1.0, "grade": "rain", "ambience": "amb_rain",
			"camera_x": 0.06}],
		["letterbox", false],
		["spawn", "r1", "npc:npc_qin_guard_b", 0.20, {"face": -1, "row": "back"}],
		["spawn", "r2", "npc:npc_qin_guard", 0.32, {"face": -1, "row": "back"}],
		["spawn", "r3", "npc:npc_qin_guard_b", 0.44, {"face": -1, "row": "back"}],
		["spawn", "r4", "npc:npc_qin_guard", 0.56, {"face": -1, "row": "back"}],
		["spawn", "r5", "npc:npc_qin_guard_b", 0.68, {"face": -1, "row": "back"}],
		["spawn", "r6", "npc:npc_qin_guard", 0.80, {"face": -1, "row": "back"}],
		["spawn", "r7", "npc:npc_qin_guard_b", 0.92, {"face": -1, "row": "back"}],
		["spawn", "jingke", "player", 0.06, {"face": 1, "stance": "unarmed", "walk_only": true}],
		["spawn", "wuyang", "ally:qinwuyang", 0.02, {"face": 1, "stance": "unarmed", "walk_only": true}],
		["call", "ch5_carry", "jingke", "head_box"],
		["call", "ch5_carry", "wuyang", "map_box"],
		["caption", "雨庭 · 殿前百步", 3.0, "place"],
		["objective", "冒雨穿过雨庭"],
		["control", true],
		["hint", "雨中慢行。秦舞阳会跟在你身后。", 3.5],
		["wait_zone", 0.30, 0.42, "向前走"],
		["control", false],
		["move", "wuyang", 0.27, 150.0],
		["face", "jingke", "wuyang"],
		["face", "wuyang", "jingke"],
		_qw("qinwuyang", "荆卿……这雨下得人心里发毛。"),
		_qw("jingke", "是好雨。雨声大，旁人听不见我们说话。"),
		_qw("qinwuyang", "那……我说句实话，你别笑我。"),
		_qw("jingke", "说。"),
		["call", "ch5_tremble", "wuyang", 1.6],
		_qw("qinwuyang", "我的手……停不下来。"),
		["emote", "wuyang", "…"],
		_qw("qinwuyang", "大概……是冷的。"),
		["wait", 0.6],
		_qw("jingke", "嗯。是冷的。"),
		["if_flag", "warned_wuyang", true, [
			_qw("qinwuyang", "易水边你说，咸阳不是燕市。我当时只当你看不起我。"),
			_qw("qinwuyang", "现在……我懂了。"),
			_qw("jingke", "懂了就好。懂了的人，才走得回去。"),
		], [
			_qt("（十三岁杀人，燕市无人敢与他对视。）"),
			_qt("（可燕市终究不是咸阳。）"),
		]],
		["face", "jingke", 1],
		["control", true],
		["wait_zone", 0.60, 0.70, ""],
		["control", false],
		["move", "wuyang", 0.56, 150.0],
		["face", "r5", "wuyang"],
		["emote", "r5", "?"],
		["face", "wuyang", "r5"],
		_qw("qinwuyang", "……那个卫士在看我。"),
		_qw("jingke", "他在看雨。"),
		_qw("qinwuyang", "他在看我。"),
		_qw("jingke", "那你也看雨。"),
		["face", "r5", -1],
		["face", "wuyang", "jingke"],
		["face", "jingke", "wuyang"],
		["if_flag", "asked_fear", true, [
			_qw("qinwuyang", "船上你问我怕不怕。我说不怕。"),
			_qw("qinwuyang", "荆卿……那是假话。"),
			_qw("jingke", "我知道。说出来，就轻了一半。"),
		], [
			_qw("qinwuyang", "荆卿，你……一点都不怕吗？"),
			_qw("jingke", "怕。所以我数着步子走。一步，一步。"),
		]],
		_qw("qinwuyang", "……数到几步了？"),
		_qw("jingke", "三百二十七。"),
		_qw("qinwuyang", "……你真数了？"),
		_qw("jingke", "没有。可你方才忘了发抖。"),
		["emote", "wuyang", "!"],
		_qw("qinwuyang", "……你这人。"),
		["face", "jingke", 1],
		["control", true],
		["wait_zone", 0.88, 1.02, ""],
		["control", false],
		["objective", ""],
		["sfx", "bell_toll"],
		["move", "wuyang", 0.84, 150.0],
		_qw("jingke", "进殿之前，还有最后一道廊。"),
		_qw("jingke", "过了那道廊，就再没有回头的路了。"),
		["async", [["move", "wuyang", 1.02, 110.0]]],
		["async", [["move", "jingke", 1.08, 110.0]]],
		["wait", 1.5],
	]


# ------------------------------------------------------------------ s08 朱帷过廊

func _corridor() -> Array:
	return [
		["stage", "s08", {"grade": "palace", "weather": "dust", "intensity": 0.4, "ambience": "amb_palace",
			"camera_x": 0.22}],
		["music_stop", 3.0],
		["letterbox", true],
		["spawn", "o1", "npc:npc_qin_official_b", 0.46, {"face": -1, "row": "back"}],
		["spawn", "o2", "npc:npc_qin_official", 0.53, {"face": -1, "row": "back"}],
		["spawn", "o3", "npc:npc_qin_guard", 0.62, {"face": -1, "row": "back"}],
		["spawn", "o4", "npc:npc_qin_guard_b", 0.70, {"face": -1, "row": "back"}],
		["spawn", "jingke", "player", 0.08, {"face": 1, "stance": "unarmed"}],
		["spawn", "wuyang", "ally:qinwuyang", 0.03, {"face": 1, "stance": "unarmed"}],
		["call", "ch5_carry", "jingke", "head_box"],
		["call", "ch5_carry", "wuyang", "map_box"],
		["caption", "朱帷长廊 · 殿门之外", 3.0, "place"],
		["async", [["move", "wuyang", 0.20, 100.0]]],
		["move", "jingke", 0.30, 100.0],
		["sfx", "heartbeat"],
		["wait", 0.8],
		["sfx", "heartbeat", 2.0],
		["async", [["call", "ch5_tremble", "wuyang", 2.4]]],
		["emote", "wuyang", "…"],
		["face", "jingke", "wuyang"],
		_qw("jingke", "舞阳？"),
		_qw("qinwuyang", "荆卿……我听见自己的心跳了。"),
		_qw("qinwuyang", "像擂鼓。他们……是不是也听得见？"),
		["move", "jingke", 0.25, 70.0],
		["face", "jingke", "wuyang"],
		_qw("jingke", "看着我。别看帷幔，也别看那扇门。"),
		_qw("jingke", "还记得易水边的风么？吸气——像那风一样，慢慢地。"),
		["flag", "wuyang_trembled", false],
		["minigame", "calm", {}],
		["if_flag", "wuyang_trembled", true, [
			["sfx", "heartbeat", 3.0],
			["call", "ch5_tremble", "wuyang", 1.5],
			_qw("qinwuyang", "我……我没事。走吧。"),
			_qt("（他的指节都白了。）"),
			_qt("（舞阳，再撑一会儿。只要一会儿。）"),
		], [
			_qw("qinwuyang", "……好了。我好了。"),
			_qw("jingke", "这才是燕市的秦舞阳。"),
			_qw("qinwuyang", "哼……谢了。"),
		]],
		["sfx", "bell_toll"],
		_qx("herald", "燕使——上殿——！"),
		["face", "jingke", 1],
		["face", "wuyang", 1],
		["async", [["move", "wuyang", 0.52, 110.0]]],
		["async", [["move", "jingke", 0.58, 110.0]]],
		["wait", 2.0],
	]


# ------------------------------------------------------------------ s12 殿内展绢

func _throne_hall() -> Array:
	return [
		["stage", "s12", {"music": "qin_palace", "ambience": "amb_palace", "grade": "palace", "weather": "dust",
			"intensity": 0.5, "camera_x": 0.56}],
		["letterbox", true],
		["spawn", "king", "npc:qin_king", 0.68, {"face": -1}],
		["spawn", "xiawuju", "npc:xia_wuju", 0.75, {"face": -1, "row": "back"}],
		["spawn", "m1", "npc:npc_qin_official_b", 0.30, {"face": 1, "row": "back"}],
		["spawn", "m2", "npc:npc_qin_official", 0.37, {"face": 1, "row": "back"}],
		["spawn", "m3", "npc:npc_qin_official_b", 0.44, {"face": 1, "row": "back"}],
		["spawn", "m4", "npc:npc_qin_official", 0.52, {"face": 1, "row": "back"}],
		["spawn", "m5", "npc:npc_qin_official_b", 0.81, {"face": -1, "row": "back"}],
		["spawn", "herald", "npc:npc_qin_official", 0.60, {"face": -1, "row": "back"}],
		["spawn", "gd1", "npc:npc_qin_guard", 0.08, {"face": 1, "row": "back"}],
		["spawn", "gd2", "npc:npc_qin_guard_b", 0.14, {"face": 1, "row": "back"}],
		["spawn", "jingke", "player", 0.17, {"face": 1, "stance": "unarmed"}],
		["spawn", "wuyang", "ally:qinwuyang", 0.12, {"face": 1, "stance": "unarmed"}],
		["call", "ch5_carry", "jingke", "head_box"],
		["call", "ch5_carry", "wuyang", "map_box"],
		["caption", "咸阳宫 · 正殿", 3.0, "place"],
		_q("king", "燕王……终于肯低头了。"),
		_q("minister", "大王威加四海，燕人岂敢不服。"),
		_q("king", "寡人倒想看看，燕国派来的是何等人物。"),
		_q("king", "宣。"),
		_qx("herald", "燕国正使荆轲、副使秦舞阳——上殿——！"),
		["camera", {"x": 0.54, "time": 3.0, "wait": false}],
		["async", [
			["wait", 0.8], ["sfx", "drum_hit"], ["wait", 2.2], ["sfx", "drum_hit"], ["wait", 2.2], ["sfx", "drum_hit"],
		]],
		["async", [["move", "wuyang", 0.40, 95.0]]],
		["move", "jingke", 0.46, 95.0],
		# 至陛：色变振恐
		["sfx", "heartbeat"],
		["async", [["call", "ch5_tremble", "wuyang", 6.0]]],
		["emote", "wuyang", "…"],
		["narrate", "至陛，秦舞阳色变振恐，群臣怪之。"],
		["sfx", "crowd_gasp", -6.0],
		["emote", "m3", "?"],
		["emote", "m4", "?"],
		_qb("minister", "燕国副使……怎么抖成这样？", 1.8, "whisper"),
		["if_flag", "wuyang_trembled", true, [
			_qb("minister", "脸白得像纸。莫非心里有鬼？", 2.0, "whisper"),
			["emote", "xiawuju", "?"],
			["emote", "king", "?"],
			_q("king", "……燕国副使，为何战栗？"),
			["sfx", "heartbeat", 3.0],
		], [
			_qb("minister", "莫非……有诈？", 1.6, "whisper"),
			["emote", "king", "?"],
		]],
		["wait", 0.5],
		["face", "jingke", "wuyang"],
		["wait", 0.5],
		_q("jingke", "哈哈哈哈……"),
		["narrate", "荆轲顾笑舞阳，前谢曰——"],
		["face", "jingke", "king"],
		["move", "jingke", 0.50, 70.0],
		_q("jingke", "北蕃蛮夷之鄙人，未尝见天子，故振慴。"),
		_q("jingke", "愿大王少假借之，使得毕使于前。"),
		["wait", 0.8],
		_q("king", "……哼。乡野之人，没见过世面。"),
		_q("king", "罢了。先呈樊於期的首级。"),
		# 献首
		["move", "jingke", 0.60, 75.0],
		["call", "ch5_uncarry", "jingke", "head_box"],
		["spawn", "headbox", "prop:head_box", 0.635, {}],
		["sfx", "hit_wood", -12.0],
		["move", "jingke", 0.57, 60.0],
		["face", "jingke", "king"],
		["wait", 0.6],
		_q("king", "樊於期……"),
		_q("king", "你背弃寡人，逃往燕国。寡人以千金、万户求你的头。"),
		_q("king", "今日，你终于回来了。"),
		_qt("（樊将军……你的头颅，换来了这十步之距。）"),
		_q("king", "好。燕王有心了。"),
		_q("king", "取舞阳所持地图。"),
		# 取图
		["face", "jingke", "wuyang"],
		["camera", {"x": 0.47, "time": 1.4, "wait": false}],
		["move", "jingke", 0.44, 100.0],
		["face", "jingke", "wuyang"],
		["face", "wuyang", "jingke"],
		["call", "ch5_uncarry", "wuyang", "map_box"],
		["call", "ch5_carry", "jingke", "map_box"],
		_qw("qinwuyang", "荆卿……我……"),
		_qw("jingke", "站在这里，别动。剩下的，交给我。"),
		["if_bond", 3, [
			_qw("qinwuyang", "……荆卿。你要活着下来。"),
			_qw("jingke", "嗯。"),
		], [
			_qw("qinwuyang", "……"),
		]],
		# 图穷匕见
		["face", "jingke", "king"],
		["music", "tension", 1.0],
		["camera", {"x": 0.62, "zoom": 1.75, "time": 3.0, "wait": false}],
		["move", "jingke", 0.62, 70.0],
		["narrate", "轲既取图奏之。"],
		["say", "king", "展开。", {"expression": "审视来使"}],
		["call", "ch5_uncarry", "jingke", "map_box"],
		["minigame", "unroll_map", {}],
		["panel", "map_unroll", 4.0],
		["narrate", "秦王发图——"],
		["wait", 0.3],
		["sfx", "dagger_reveal"],
		["flash", "#ffffff", 0.18],
		["panel", "dagger", 2.8],
		["caption", "图穷而匕首见。", 3.2, "quote", true],
		["call", "play_art", "jingke", "story_map_dagger"],
		["anim", "jingke", "idle"],
		["spawn", "mapfloor", "prop:map_scroll_open_nodagger", 0.65, {}],
		["call", "ch5_carry", "jingke", "dagger"],
		["emote", "king", "!"],
		["slowmo", 0.35, 1.2],
		["minigame", "qte", {"action": "attack", "text": "抓住衣袖！", "window": 0.8}],
		["if_flag", "last_qte", true, [
			_qt("（抓住了——！）"),
		], [
			_qt("（迟了半息——指尖只勾住了衣角！）"),
		]],
		["panel", "sleeve", 3.0],
		["sfx", "cloth_tear"],
		["shake", 0.5],
		["narrate", "因左手把秦王之袖，而右手持匕首揕之。"],
		["narrate", "未至身，秦王惊，自引而起，袖绝。"],
		["run", "king", 0.88, 420.0],
		["sfx", "crowd_gasp"],
		_qb("minister", "有刺客——！", 1.4, "shout"),
		_qx("king", "大胆——！"),
		["music_stop", 0.4],
		["flash", "#ffffff", 0.25],
		["wait", 0.6],
	]


# ------------------------------------------------------------------ bespoke calls

func _p5_actor(id: String) -> Node2D:
	if stage == null or not stage.has_method("get_actor"):
		return null
	var a = stage.get_actor(id)
	if a == null or not is_instance_valid(a):
		return null
	if a is Node2D:
		return a as Node2D
	return null


## Scale of the actor's character sprite relative to the actor root, so props
## are sized/placed in body proportions whether the root or the sprite is scaled.
func _p5_body_scale(a: Node2D) -> float:
	var found: Array[Node] = a.find_children("*", "AnimatedSprite2D", true, false)
	if found.is_empty():
		return 1.55
	var spr := found[0] as AnimatedSprite2D
	if spr == null:
		return 1.55
	var ra: float = absf(a.global_transform.get_scale().y)
	var rs: float = absf(spr.global_transform.get_scale().y)
	if ra < 0.001 or rs < 0.001:
		return 1.55
	return rs / ra


## Attach a prop sprite (res://assets/props/<prop_id>.png) in front of an
## actor's chest so it moves with them. Silently does nothing if the actor or
## texture is missing.
func ch5_carry(actor_id: String, prop_id: String) -> void:
	var a := _p5_actor(actor_id)
	if a == null:
		return
	# v1.5: 匣子用专门的捧匣姿态（双手真的托着匣），不再把道具贴在空手帧上。
	if prop_id.ends_with("_box") and a.has_method("set_stance"):
		a.call("set_stance", "carry")
		return
	var path := "res://assets/props/%s.png" % prop_id
	var tex := SpriteLib.texture(path)
	if tex == null:
		return
	ch5_uncarry(actor_id, prop_id)
	# Figures are ~77 art px tall at the body scale (1.55 -> ~120 world px).
	var k: float = _p5_body_scale(a)
	var s := P5Carry.new()
	s.name = "Carry_" + prop_id
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var big: float = maxf(1.0, float(maxi(tex.get_width(), tex.get_height())))
	var anchor: Array = SpriteLib.prop_art(prop_id).get("anchor", [])
	if anchor.size() == 2:
		s.offset = tex.get_size() * 0.5 - Vector2(anchor[0], anchor[1])
	var size_art: float = 31.0 if prop_id == "dagger" else 22.0
	s.scale = Vector2.ONE * (size_art * k / big)
	s.side = (8.0 if prop_id == "dagger" else 9.0) * k
	s.position = Vector2(s.side, -(37.0 if prop_id == "dagger" else 40.0) * k)
	s.z_index = 3
	a.add_child(s)


func ch5_uncarry(actor_id: String, prop_id: String) -> void:
	var a := _p5_actor(actor_id)
	if a == null:
		return
	if prop_id.ends_with("_box") and a.has_method("set_stance") and str(a.get("stance")) == "carry":
		a.call("set_stance", "unarmed")
	var old := a.get_node_or_null("Carry_" + prop_id)
	if old != null:
		old.name = "Carry_" + prop_id + "_old"
		old.queue_free()


## Make an actor's sprite shiver for `seconds` (秦舞阳色变振恐).
func ch5_tremble(actor_id: String, seconds: float = 2.0) -> void:
	var a := _p5_actor(actor_id)
	if a == null:
		return
	var found: Array[Node] = a.find_children("*", "AnimatedSprite2D", true, false)
	if found.is_empty():
		return
	var spr := found[0] as AnimatedSprite2D
	if spr == null:
		return
	var base: Vector2 = spr.position
	var tree := a.get_tree()
	if tree == null:
		return
	var t := 0.0
	while t < seconds:
		if not is_instance_valid(spr):
			return
		spr.position = base + Vector2(randf_range(-1.6, 1.6), randf_range(-0.5, 0.5))
		await tree.create_timer(0.045, false).timeout
		t += 0.045
	if is_instance_valid(spr):
		spr.position = base


## Carried prop that keeps itself on the actor's facing side.
class P5Carry extends Sprite2D:
	var side: float = 14.0
	var _spr: AnimatedSprite2D = null

	func _process(_delta: float) -> void:
		if _spr == null or not is_instance_valid(_spr):
			var p: Node = get_parent()
			if p == null:
				return
			var found: Array[Node] = p.find_children("*", "AnimatedSprite2D", true, false)
			if found.is_empty():
				return
			_spr = found[0] as AnimatedSprite2D
			if _spr == null:
				return
		var pf: float = 1.0
		var p2 := get_parent() as Node2D
		if p2 != null and p2.global_transform.x.x < 0.0:
			pf = -1.0
		var sf: float = -1.0 if _spr.global_transform.x.x < 0.0 else 1.0
		if _spr.flip_h:
			sf = -sf
		var lf: float = sf * pf
		position.x = side * lf
		flip_h = lf < 0.0

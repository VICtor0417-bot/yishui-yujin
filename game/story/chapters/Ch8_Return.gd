extends "res://game/story/ChapterBase.gd"
## 终章 故渡归燕 「属于荆轲的故事，还在继续」 (~9 min, no combat)
##   地图 咸阳 → 易水（慢）
##   ruined_ferry 故渡归燕（夜，余烬）  五年之后：废渡 · 老人 · 筑 · 一壶酒 · 月下独坐
##   s14 白汀归燕（memory → dawn）     四时流转之后：折柳的孩子 · 易水寒 · 「早去，早回」
## Reads flags: pro_answer (prologue), took_willow (ch1), gao_song (ch1), ch6_intent (ch6),
## took_wuyang_sword / ch7_spared_captain (ch7). Bond >= 3.
## Writes flags: ch8_taught (bool), took_willow (set true when the branch is finally accepted).
## Actor ids: "jingke" (player), "elder", "zhu", "wine", "child", "willow".
## Props "zhu" / "wine" / "willow" are used as talkables.
## No bespoke calls.


func build() -> Array:
	var c: Array = []
	c.append_array(_ruined_ferry())
	c.append_array(_moon())
	c.append_array(_white_shore())
	c.append(["next_chapter"])
	return c


# ------------------------------------------------------------------ helpers

func _q(sp: String, text: String) -> Array:
	return ["say", sp, text]


func _qw(sp: String, text: String) -> Array:
	return ["say", sp, text, {"style": "whisper"}]


func _qt(text: String) -> Array:
	return ["say", "jingke", text, {"style": "thought"}]


# ------------------------------------------------------------------ ruined_ferry 故渡

func _ruined_ferry() -> Array:
	var elder_talk: Array = [
		["face", "elder", "jingke"],
		_q("elder", "过路的？这渡口早没有船了。"),
		_q("jingke", "老人家起得早。"),
		["emote", "elder", "?"],
		_q("elder", "半夜三更，哪来的早……"),
		["wait", 0.8],
		["emote", "elder", "!"],
		_q("elder", "……这声口。五年前，也有人这么答过老朽。"),
		_q("elder", "老朽眼睛不成了。先生走近些。"),
		["move", "jingke", 0.33, 70.0],
		["face", "jingke", "elder"],
		_q("elder", "那年老朽说：早去，早回。"),
		_q("elder", "先生——这可算不得早。"),
		_q("jingke", "路上，耽搁了。"),
		_q("elder", "耽搁得好。回来得早的，都埋在蓟城底下了。"),
		["emote", "jingke", "…"],
		_q("elder", "先生走后第二年，王翦破了蓟。王上逃去辽东。"),
		_q("elder", "秦人追得急。王上……就砍了太子的头，献给秦王。"),
		["narrate", "燕王乃使使斩太子丹，欲献之秦。秦复进兵攻之。"],
		_q("elder", "没用。今年开春，辽东也破了，王上叫人掳了去。"),
		_q("elder", "燕国，没了。"),
		["wait", 0.8],
		["if_flag", "ch6_intent", "capture", [
			_qt("（太子。你要的那张约契，我开过口。）"),
			_qt("（他没有给。——到头来，是你的父亲，把你给了他。）"),
		], [
			_qt("（太子。你说「则不可，因而刺杀之」。）"),
			_qt("（我两样都没办成。你的头，却到底去了咸阳。）"),
		]],
		["if_flag", "pro_answer", "silent", [
			_qt("（那夜你伏在地上，我久久不答。）"),
			_qt("（若是一直不答……你我，会不会都还活着。）"),
		], [
			_qt("（「臣驽下，恐不足任使。」那夜这句话，原来不是客气。）"),
		]],
		_q("elder", "先生既回来了，就住下。这渡口的破屋，随便哪间。"),
		_q("elder", "燕国没了。易水，还在。"),
	]
	var zhu_talk: Array = [
		["sfx", "zhu_note", -6.0],
		["narrate", "一张筑。十三根弦，断了七根。"],
		_qt("（是燕市上那一张。琴尾有我醉后刻的字，刻歪了。）"),
		["if_flag", "gao_song", "old", [
			_qt("（那天他弹的，是燕市醉后的那支。他说，要两个人唱。）"),
			_qt("（渐离。你唱。这一回，我和。）"),
		], [
			_qt("（那天我要他弹一支送葬的曲子。）"),
			_qt("（他说：就当送你，也送我自己的一部分。）"),
			_qt("（……那一部分，他留在这里了。）"),
		]],
		["sfx", "zhu_note", -10.0],
	]
	var wine_talk: Array = [
		["sfx", "hit_wood", -14.0],
		["narrate", "一只酒坛，泥封未动。坛口压着半片竹简。"],
		["caption", "「欠酒者自饮。——渐离」", 4.0, "quote", true],
		["emote", "jingke", "…"],
		_qt("（「总得有人记着，你还欠我一壶。」）"),
		_qt("（记性真好。连利钱，都替我备下了。）"),
	]
	return [
		["chapter_card"],
		["hud", false],
		["control", false],
		["map", "xianyang", "yishui", {"caption": "五年，三千里", "slow": true}],
		["stage", "ruined_ferry", {"weather": "embers", "intensity": 0.3, "grade": "night", "ambience": "amb_night",
			"music": "return", "camera_x": 0.10}],
		["spawn", "elder", "npc:npc_elder", 0.38, {"face": 1}],
		["spawn", "zhu", "prop:zhu", 0.58, {}],
		["spawn", "wine", "prop:wine_jar", 0.62, {}],
		["spawn", "jingke", "player", 0.04, {"face": 1, "wounded": true}],
		["actor_call", "jingke", "set_wounded", true],
		["fade_in", 3.0],
		["caption", "秦王政二十五年 · 秋 · 易水故渡", 4.0, "place", true],
		["narrate", "那一年，从咸阳走出来的人，没有回燕国。"],
		["narrate", "他在太行山里养了一冬的伤，又在故赵的空村里，种了四年粟。"],
		["narrate", "后五年，秦卒灭燕，虏燕王喜。——他回来的时候，已经没有燕国了。"],
		["wait", 0.6],
		_qt("（柳树烧了。渡口的桩子，也烂在了水里。）"),
		_qt("（只有风没变。还是往人心里头吹。）"),
		["sfx", "wind_gust", -8.0],
		["camera", {"follow": "jingke", "time": 1.0}],
		["control", true],
		["objective", "看看故渡，还剩下什么"],
		["talkable", "elder", elder_talk],
		["talkable", "zhu", zhu_talk],
		["talkable", "wine", wine_talk],
		["wait_zone", 0.76, 0.92, "走到水边去"],
		["control", false],
		["objective", ""],
	]


# ------------------------------------------------------------------ 月下独坐

func _moon() -> Array:
	return [
		["letterbox", true],
		["move", "jingke", 0.82, 70.0],
		["face", "jingke", 1],
		["camera", {"x": 0.80, "zoom": 1.7, "time": 2.5, "follow": null}],
		["music", "lament", 2.5],
		["anim", "jingke", "guard", true],
		["wait", 1.0],
		["narrate", "他在水边坐下，拍开了那坛酒的泥封。"],
		["sfx", "water_splash", -12.0],
		_q("jingke", "田先生。你说骐骥老了，驽马先之。"),
		_q("jingke", "驽马回来了。敬你。"),
		["sfx", "water_splash", -12.0],
		_q("jingke", "樊将军。你的头，我送到了。别的……没有办到。"),
		["sfx", "water_splash", -12.0],
		_q("jingke", "太子。"),
		["wait", 1.0],
		_q("jingke", "……燕国的酒，还是这么薄。"),
		["sfx", "water_splash", -12.0],
		["wait", 0.8],
		_q("jingke", "舞阳。"),
		["emote", "jingke", "…"],
		["if_flag", "took_wuyang_sword", true, [
			["narrate", "他解下背了五年的旧剑，横在膝上。剑穗早就磨秃了。"],
			_q("jingke", "你的剑，我替你带回来了。七年，加五年。"),
			_q("jingke", "十二年的剑，该比我的匕首有出息。"),
		], [
			_q("jingke", "你的剑，我没带回来。留在咸阳，替你吓唬秦人。"),
			_q("jingke", "听说那兵阑，后来没人敢靠近。"),
		]],
		["if_flag", "ch7_spared_captain", true, [
			_q("jingke", "那天有个卫尉，我没杀。"),
			_q("jingke", "你若在，定要骂我。——骂吧，我听着。"),
		], []],
		_q("jingke", "你不喝酒。你娘不许。"),
		_q("jingke", "那就看着我喝。"),
		["wait", 1.0],
		["panel", "moon_sit", 6.0],
		["sfx", "zhu_phrase", -8.0],
		["narrate", "那一夜没有人击筑。易水自己，响了一夜。"],
		["wait", 1.0],
		["fade_out", 2.5],
		["panel", "seasons", 7.0],
		["caption", "冬去。春来。又一年的柳，发了芽。", 4.0, "narration", true],
	]


# ------------------------------------------------------------------ s14 白汀归燕

func _white_shore() -> Array:
	var willow_talk: Array = [
		["narrate", "一截柳桩，烧得焦黑。断口边上，抽出了三根新条。"],
		_qt("（烧不死的东西，原来不止我一个。）"),
	]
	var teach: Array = [
		["flag", "ch8_taught", true],
		_q("jingke", "看好了。只教一遍。"),
		["async", [["wait", 0.5], ["face", "child", 1]]],
		["move", "jingke", 0.70, 80.0],
		["face", "jingke", 1],
		["wait", 0.6],
		["sfx", "qi_ready"],
		["anim", "jingke", "skill"],
		["sfx", "skill_frost"],
		["flash", "#dff4ff", 0.25],
		["weather", "snow", 0.5],
		["shake", 0.25],
		["wait", 1.2],
		["anim", "jingke", "idle"],
		["face", "child", "jingke"],  # v1.6: 荆轲走到了孩子另一侧，孩子要跟着转过来
		["emote", "child", "!"],
		_q("child", "好冷！……水面上结霜了！"),
		_q("jingke", "这一剑，叫易水寒。"),
		["if_bond", 3, [
			_qt("（舞阳。看清了么。）"),
			_qt("（欠你的。——今日，办完了。）"),
		], [
			_qt("（有个人问我讨过这一招。我一直没有教。）"),
			_qt("（今日补上。他看不看得见，都算数。）"),
		]],
		["weather", "petals", 0.4],
		["face", "jingke", "child"],
		["face", "child", "jingke"],
		_q("child", "先生先生！学会了这个，是不是就能杀秦王？"),
		["wait", 0.8],
		_q("jingke", "不能。"),
		_q("jingke", "学会了，是让你知道水有多冷。知道了，就不会轻易叫别人下水。"),
		["emote", "child", "?"],
		_q("child", "……听不懂。"),
		_q("jingke", "十三岁的时候听不懂，最好。"),
	]
	var refuse: Array = [
		["flag", "ch8_taught", false],
		_q("jingke", "不教。"),
		["emote", "child", "怒"],
		_q("child", "小气！"),
		_q("jingke", "上一个问我讨这一招的人，十三岁就杀过人。"),
		_q("jingke", "他后来很勇敢。勇敢得，没能回来。"),
		["emote", "child", "…"],
		_q("jingke", "我教你种粟。粟种好了，明年这块地，就还姓你的姓。"),
		_q("child", "……种粟有什么威风。"),
		_q("jingke", "没有威风。可是能等到人回来。"),
		_qt("（舞阳。那一招，我只留给你一个人。）"),
	]
	return [
		["stage", "s14", {"weather": "petals", "intensity": 0.35, "grade": "memory", "ambience": "amb_river",
			"music": "return", "camera_x": 0.12}],
		["letterbox", false],
		["spawn", "willow", "prop:willow_branch", 0.34, {}],
		["spawn", "child", "npc:npc_child", 0.60, {"face": 1}],
		["spawn", "jingke", "player", 0.08, {"face": 1}],
		["fade_in", 3.0],
		["grade", "dawn", 6.0],
		["caption", "又一年 · 春 · 易水白汀", 4.0, "place", true],
		["narrate", "他没有再走。老人说得对：破屋，随便哪间。"],
		_qt("（腿还是瘸的。下雨天，比老汉的膝盖报得还准。）"),
		["camera", {"follow": "jingke", "time": 1.0}],
		["control", true],
		["objective", "沿白汀走走"],
		["talkable", "willow", willow_talk],
		["wait_zone", 0.46, 0.58, "汀上有个孩子"],
		["control", false],
		["objective", ""],
		["letterbox", true],
		["move", "jingke", 0.52, 80.0],
		["face", "child", "jingke"],
		["emote", "child", "!"],
		_q("child", "瘸子先生！你又来看水！"),
		_q("jingke", "水好看。"),
		_q("child", "爷爷说你是五年前从这儿走的那个人。我不信。"),
		_q("child", "那个人走路带风的。你走路……带拐。"),
		_q("jingke", "风用完了。"),
		["emote", "child", "?"],
		# 折柳
		["if_flag", "took_willow", true, [
			_q("child", "那我考考你。那个人走的时候，拿了我一样东西。"),
			["wait", 0.6],
			["narrate", "他从怀里摸出一截枯枝。干透了，一片叶子也没有，却一寸也没有断。"],
			["emote", "child", "!"],
			_q("child", "……柳枝。"),
			_q("jingke", "你说，拿了它，就得留下来。我当时没有答应。"),
			_q("jingke", "走了三千里，才想明白——拿都拿了。"),
			["emote", "child", "泪"],
			_q("child", "那、那你迟到了五年！"),
			_q("jingke", "嗯。路上，耽搁了。"),
		], [
			_q("child", "那个人可小气了。我折柳给他，他看都没看，就走了。"),
			_q("jingke", "他不敢看。看了，就走不动了。"),
			["emote", "child", "…"],
			["narrate", "孩子想了想，转身从焦桩上折下一根新条，递了过来。"],
			_q("child", "那……现在给你。「柳」就是「留」。这回你拿不拿？"),
			["wait", 0.8],
			["sfx", "page_turn", -8.0],
			_q("jingke", "拿。"),
			["flag", "took_willow", true],
			_qt("（五年前不敢接的东西。原来，这么轻。）"),
		]],
		["wait", 0.6],
		_q("child", "先生，我今年十三了。"),
		["emote", "jingke", "…"],
		_qt("（十三。）"),
		_q("child", "爷爷说你会使剑。教我一招吧！要最厉害的那招！"),
		["choice", "孩子仰着脸，等你一句话——", [["「看好了。只教一遍。」", "flag:ch8_taught"],
			["「不教。我教你种粟。」", ""]]],
		["if_choice", 0, teach, refuse],
		["wait", 0.8],
		# 远行
		["music", "farewell_song", 3.0],
		["camera", {"x": 0.62, "zoom": 1.6, "time": 2.5, "follow": null}],
		["face", "jingke", 1],
		["face", "child", "jingke"],
		_q("child", "先生，你背着包袱。……你又要走？"),
		_q("jingke", "去一趟宋子。听说那里有个帮佣的，听人击筑，总要多嘴。"),
		["narrate", "高渐离变名姓为人庸保，匿作于宋子。闻其家堂上客击筑，傍偟不能去。"],
		_q("jingke", "我欠他一壶酒。去年喝的那坛，是他垫的，不算。"),
		["emote", "child", "怒"],
		_q("child", "你拿了柳枝的！"),
		_q("jingke", "拿了。所以这一回，是要回来的。"),
		["wait", 0.8],
		["face", "child", "jingke"],
		["emote", "child", "…"],
		_q("child", "……那说好了。"),
		["face", "jingke", "child"],
		_q("jingke", "说好了。"),
		["face", "jingke", 1],
		["camera", {"x": 0.70, "zoom": 1.35, "time": 4.0, "wait": false}],
		["move", "jingke", 0.84, 60.0],
		["poem", ["风萧萧兮易水寒", "壮士一去兮——"], {"interval": 3.0}],
		["wait", 0.8],
		_q("child", "先生——！"),
		["face", "jingke", "child"],
		["face", "child", "jingke"],
		["say", "child", "早去——早回——！", {"style": "shout"}],
		["sfx", "wind_gust", -8.0],
		["wait", 1.2],
		["emote", "jingke", "…"],
		_q("jingke", "……嗯。"),
		["say", "jingke", "这一回，早回。"],
		["face", "jingke", 1],
		["async", [
			["move", "jingke", 0.98, 60.0],
			["fade_actor", "jingke", 0.0, 0.65],
			["despawn", "jingke"],
		]],
		["sfx", "zhu_note", -6.0],
		["wait", 2.5],
		["caption", "属于荆轲的故事，还在继续。", 5.0, "narration", true],
		["letterbox", false],
		["fade_out", 3.0],
	]

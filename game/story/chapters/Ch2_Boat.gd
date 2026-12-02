extends "res://game/story/ChapterBase.gd"
## 第二章 月下同舟 —— 月下行舟 (s03, 夜) → 苇汀听风 (s05, 晨)
## 精简版：一句吹嘘、乱石滩 QTE、匣中樊将军、「荆卿怕死吗？」，清晨的梦话与约战。
## 田光 / 樊於期的经过已在序章交代，这里不再复述。目标时长约 1.5 分钟。


func build() -> Array:
	# ---------------------------------------------------------------- 乱石滩 QTE
	var rapids_ok: Array = [
		["sfx", "block"],
		["shake", 0.2],
		["say", "boatman", "好身手！先生这一撑，比老汉还稳当。"],
		["say", "jingke", "舞阳，你抓船舷抓得很用力。"],
	]
	var rapids_fail: Array = [
		["jump", "wuyang"],
		["fade_actor", "wuyang", 0.0, 0.15],
		["sfx", "water_splash"],
		["shake", 0.45],
		["wait", 0.7],
		["fade_actor", "wuyang", 1.0, 0.5],
		["sfx", "water_splash", -6],
		["emote", "wuyang", "怒"],
		["say", "qinwuyang", "噗——咳咳！我……我是故意下去，看看水有多深！"],
	]

	# ---------------------------------------------------------------- 「荆卿怕死吗？」
	var fear_yes: Array = [
		["say", "jingke", "怕。正因为怕，才知此行之重。"],
		["say", "qinwuyang", "……你倒实在。我还当大侠都说不怕。"],
	]
	var fear_no: Array = [
		["say", "jingke", "死有何惧。"],
		["say", "qinwuyang", "好！我就说嘛，咱俩一样！"],
	]
	var fear_ask: Array = [
		["say", "jingke", "你怕吗？"],
		["say", "qinwuyang", "我？我怕什——……我不知道。没想过。"],
		["say", "jingke", "怕，不丢人。丢人的是，怕了就逃。"],
	]

	# ---------------------------------------------------------------- 约战
	var duel_kind: Array = [
		["say", "jingke", "好，点到为止。"],
		["emote", "wuyang", "心"],
	]
	var duel_cold: Array = [
		["say", "jingke", "刀剑无眼，你可想好了。"],
		["emote", "wuyang", "怒"],
	]

	return [
		["chapter_card"],
		["stage", "s03", {"weather": "fireflies", "intensity": 0.45, "grade": "night", "music": "river_night",
			"ambience": "amb_night", "camera_x": 0.1, "zoom": 1.45, "boat": {"x": 0.1, "drift": 10}}],
		["control", false],
		["hud", false],
		["spawn", "boatman", "npc:npc_boatman", 0.07, {"face": 1, "on_boat": true}],
		["spawn", "headbox", "prop:head_box", 0.086, {"on_boat": true}],
		["spawn", "wuyang", "npc:qinwuyang", 0.1, {"face": 1, "on_boat": true}],
		["spawn", "jingke", "player", 0.125, {"face": -1, "on_boat": true}],
		["camera", {"follow": "jingke", "time": 0.5}],
		["fade_in", 1.6],
		["caption", "夜 · 易水中流", 2.5, "place", true],
		["say", "qinwuyang", "荆卿，你可知燕市的人叫我什么？——小煞星！卖肉的见了我都把刀收起来。"],
		["say", "jingke", "那是怕你赊账。"],
		["emote", "wuyang", "怒"],

		# ---- 乱石滩
		["sfx", "water_splash"],
		["shake", 0.5],
		["say", "boatman", "坐稳！前头是乱石滩，水要翻了！", {"style": "shout"}],
		["minigame", "qte", {"action": "guard", "text": "稳住船身！", "window": 1.0}],
		["if_flag", "last_qte", true, rapids_ok, rapids_fail],

		# ---- 匣中人
		["weather", "fireflies", 0.7],
		["say", "jingke", "舞阳。你身后那只匣子里，是樊於期将军的头。"],
		["emote", "wuyang", "!"],
		["shake", 0.2],
		["say", "qinwuyang", "……我一路上，还拿它当枕头。"],
		["say", "qinwuyang", "为了这一趟，已经死了两个人。荆卿，你……怕死吗？"],
		["choice", "荆卿怕死吗？", [["「怕。正因为怕，才知此行之重。」", "bond+1"], ["「死有何惧。」", ""],
			["「你怕吗？」", "bond+1;flag:asked_fear"]]],
		["if_choice", 0, fear_yes, [["if_choice", 1, fear_no, fear_ask]]],
		["narrate", "夜色无声。只有篙声，一下，一下。"],
		["sfx", "water_splash", -14],
		["wait", 0.8],

		# ---------------------------------------------------------------- 拂晓 · 苇梢渡江（空镜）
		["stage", "s04", {"weather": "reeds", "intensity": 1.3, "grade": "dawn", "ambience": "amb_reeds",
			"camera_x": 0.02, "zoom": 1.25, "boat": {"x": 0.62, "drift": 9}}],
		["spawn", "boatman", "npc:npc_boatman", 0.59, {"face": 1, "on_boat": true}],
		["spawn", "wuyang", "npc:qinwuyang", 0.62, {"face": 1, "on_boat": true}],
		["spawn", "jingke", "player", 0.645, {"face": 1, "on_boat": true}],
		["letterbox", true],
		# 空镜自左向右：先落在左岸苇丛（船在画外右侧），再随苇絮一路摇到船上。
		# （放船时镜头会自动对准船，所以这里先把起点摆回左边。）
		["camera", {"x": 0.36, "time": 0.0, "follow": null}],
		["caption", "拂晓 · 苇梢渡江", 3.0, "place"],
		["sfx", "wind_gust", -8],
		["camera", {"x": 0.61, "zoom": 1.4, "time": 6.5, "follow": null}],
		["narrate", "苇花如雪。少年睡着了，梦里叫了一声娘。"],
		["say", "jingke", "天要亮了。他终究没有来。", {"style": "thought"}],
		["letterbox", false],

		# ---------------------------------------------------------------- 晨 · 苇汀听风
		["stage", "s05", {"weather": "reeds", "intensity": 0.5, "grade": "day", "music": "journey", "ambience": "amb_reeds",
			"camera_x": 0.34, "zoom": 1.45, "boat": {"x": 0.34, "drift": 7}}],
		["spawn", "boatman", "npc:npc_boatman", 0.31, {"face": 1, "on_boat": true}],
		["spawn", "headbox", "prop:head_box", 0.326, {"on_boat": true}],
		["spawn", "wuyang", "npc:qinwuyang", 0.34, {"face": 1, "on_boat": true}],
		["spawn", "jingke", "player", 0.365, {"face": -1, "on_boat": true}],
		["camera", {"follow": "jingke", "time": 0.5}],
		["caption", "晨 · 苇汀", 2.5, "place"],
		["emote", "wuyang", "!"],
		["say", "qinwuyang", "咳。我……夜里没说梦话吧？"],
		["say", "jingke", "说了。先喊「秦王看枪」，后来，叫了一声娘。"],
		["emote", "wuyang", "怒"],
		["shake", 0.2],
		["say", "qinwuyang", "没、没有的事！——靠岸之后，与我比一场！我倒要看看，太子为何如此看重你。"],
		["choice", "秦舞阳握紧了枪杆——", [["「好，点到为止。」", "bond+1"], ["「刀剑无眼，你可想好了。」", "flag:provoked"]]],
		["if_choice", 0, duel_kind, duel_cold],
		["say", "boatman", "前头就是沙岸了。二位要比划，可别把老汉的船踩翻。"],
		["fade_out", 1.2],
		["next_chapter"],
	]

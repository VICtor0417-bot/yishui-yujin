extends "res://game/story/ChapterBase.gd"
## 第一章 白衣送别 —— 柳岸候舟 (s01) → 古渡辞燕 (s02)
## 精简版：乡亲对话各留两三句（可选交谈），太子催行与「竖子」之怒、秦舞阳登场、
## 击筑而歌「风萧萧兮易水寒」，终已不顾。目标时长约 2 分钟，尽快进入沙岸比武。


func build() -> Array:
	# ---------------------------------------------------------------- 柳岸乡亲（可选）
	var elder_talk: Array = [
		["face", "elder", "jingke"],
		["say", "elder", "邯郸破了。下一个……就是咱们燕国。"],
		["say", "elder", "老朽不懂大事。只盼先生——早去，早回。"],
		["say", "jingke", "早去，早回么。", {"style": "thought"}],
	]
	var child_talk: Array = [
		["face", "child", "jingke"],
		["emote", "child", "!"],
		["say", "child", "先生！这个给你！「柳」就是「留」，拿了它，就不许走！"],
		["sfx", "page_turn", -8],
		["say", "jingke", "……我却没有答应。", {"style": "thought"}],
		["flag", "took_willow", true],
	]
	var mother_talk: Array = [
		["face", "mother", "jingke"],
		["say", "crowd", "他爹去年戍边没回来。打那以后，他见了远行的人就折柳。", {"name": "妇人"}],
		["say", "crowd", "先生……一路当心。", {"name": "妇人"}],
	]
	var farmer_talk: Array = [
		["face", "farmer", "jingke"],
		["say", "crowd", "今年粟子收得好。可谁知道，明年这块地还姓不姓燕。", {"name": "农夫"}],
		["say", "jingke", "若能让你明年还在这地里收粟——有人走这一趟，也值。"],
	]
	var boatman_talk: Array = [
		["face", "boatman", "jingke"],
		["say", "boatman", "先生，船备好了，就在下游古渡候着。"],
		["say", "boatman", "只是今早这风……是往人心里头吹的。"],
		["sfx", "wind_gust", -6],
	]

	# ---------------------------------------------------------------- 秦舞阳与抉择
	var choice_good: Array = [
		["say", "jingke", "少年意气，好。"],
		["emote", "wuyang", "心"],
		["say", "qinwuyang", "哈！还是荆卿识货！到了秦王跟前，我替你壮胆！"],
	]
	var choice_warn: Array = [
		["say", "jingke", "咸阳不是燕市。在那里，没有人会因为你杀过人，就不敢看你。"],
		["emote", "wuyang", "怒"],
		["say", "qinwuyang", "……哼。到了咸阳，你就知道我秦舞阳是什么人了。"],
	]

	# ---------------------------------------------------------------- 高渐离的曲子
	var song_old: Array = [
		["say", "gaojianli", "……那支曲子，是要两个人一起唱的。你唱，我和。"],
		["flag", "gao_song", "old"],
	]
	var song_dirge: Array = [
		["say", "gaojianli", "……好。就当送你，也送我自己的一部分。"],
		["flag", "gao_song", "dirge"],
	]

	return [
		["chapter_card"],
		["stage", "s01", {"weather": "mist", "intensity": 0.55, "grade": "dawn", "music": "farewell",
			"ambience": "amb_river", "camera_x": 0.04, "zoom": 1.5}],
		["control", false],
		["hud", false],
		["spawn", "jingke", "player", 0.04, {"face": 1}],
		["spawn", "elder", "npc:npc_elder", 0.24, {"face": -1}],
		["spawn", "child", "npc:npc_child", 0.37, {"face": 1}],
		["spawn", "mother", "npc:npc_woman", 0.42, {"face": -1}],
		["spawn", "farmer", "npc:npc_farmer", 0.51, {"face": -1}],
		["spawn", "boatman", "npc:npc_boatman", 0.6, {"face": -1}],
		["fade_in", 1.6],
		["caption", "燕王喜二十八年 · 秋 · 易水之滨", 3.0, "place", true],
		["narrate", "秦破赵，兵至燕南界。燕国的生死，系于一人一剑。"],
		["say", "jingke", "天还没亮透。……他还是没有来。", {"style": "thought"}],
		["camera", {"follow": "jingke", "time": 1.0}],
		["control", true],
		["hud", true],
		["tutorial", "move", "沿着柳岸向东走，太子在尽头等候"],
		["objective", "沿柳岸东行（可与乡亲交谈）"],
		["talkable", "elder", elder_talk],
		["talkable", "child", child_talk],
		["talkable", "mother", mother_talk],
		["talkable", "farmer", farmer_talk],
		["talkable", "boatman", boatman_talk],
		["wait_zone", 0.7, 0.86, "向东去，太子在柳岸尽头等候"],

		# ---- 太子丹与白衣宾客
		["control", false],
		["hud", false],
		["sfx", "wind_gust", -4],
		["move", "jingke", 0.72, 130],
		["camera", {"x": 0.84, "time": 1.4, "follow": null}],
		["spawn", "dan", "npc:prince_dan", 1.08, {"face": -1}],
		["spawn", "guest_a", "npc:white_guest_a", 1.13, {"face": -1}],
		["spawn", "guest_b", "npc:white_guest_b", 1.17, {"face": -1}],
		["spawn", "guest_c", "npc:white_guest_c", 1.21, {"face": -1}],
		["spawn", "mourner_1", "npc:npc_mourner", 1.12, {"face": -1, "row": "back"}],
		["spawn", "mourner_2", "npc:npc_mourner_b", 1.2, {"face": -1, "row": "back"}],
		["move", "guest_a", 0.9, 110, false],
		["move", "guest_b", 0.94, 110, false],
		["move", "guest_c", 0.98, 110, false],
		["move", "mourner_1", 0.88, 100, false],
		["move", "mourner_2", 0.95, 100, false],
		["move", "dan", 0.83, 120],
		["face", "jingke", "dan"],
		["narrate", "太子及宾客知其事者，皆白衣冠以送之。"],
		["say", "dan", "荆卿迟迟不发……日已尽矣。丹请得先遣秦舞阳。"],
		["emote", "jingke", "怒"],
		["shake", 0.35],
		["sfx", "drum_hit", -6],
		["say", "jingke", "何太子之遣？往而不返者，竖子也！", {"style": "shout"}],
		["say", "jingke", "仆所以留者，待吾客与俱。今太子迟之——请辞决矣！", {"style": "shout"}],
		["emote", "guest_a", "!"],

		# ---- 秦舞阳登场
		["say", "unknown", "哈哈哈哈！吵什么，吵什么！", {"style": "shout"}],
		["camera", {"x": 0.68, "time": 0.9, "follow": null}],
		# v1.7: 从画面右外跑进来再站位（原来在镜头里凭空出现，只在原地跑两步）。
		["spawn", "wuyang", "npc:qinwuyang", 1.02, {"face": -1}],
		["run", "wuyang", 0.78, 340],
		["jump", "wuyang"],
		["anim", "wuyang", "light"],
		["sfx", "swing_whoosh"],
		["wait", 0.5],
		["anim", "wuyang", "idle"],
		["face", "jingke", "wuyang"],
		["say", "qinwuyang", "太子莫急！我十三岁就在燕市杀过人——有我秦舞阳，这一趟稳了！"],
		["face", "wuyang", "jingke"],
		["say", "qinwuyang", "荆卿还在等谁？有我，何需旁人！"],
		["choice", "看着这个少年……", [["「少年意气，好。」", "bond+1"], ["「咸阳不是燕市。」", "flag:warned_wuyang"]]],
		["if_choice", 0, choice_good, choice_warn],
		["say", "dan", "荆卿，渐离已在古渡等候。他说，今日要为你击筑。"],
		["say", "jingke", "走吧。"],

		# ---------------------------------------------------------------- 古渡辞燕
		["stage", "s02", {"weather": "leaves", "intensity": 0.35, "grade": "normal", "ambience": "amb_river",
			"camera_x": 0.5, "zoom": 1.5}],
		["spawn", "gao", "npc:gao_jianli", 0.53, {"face": -1}],
		["spawn", "zhu", "prop:zhu", 0.5, {"face": -1}],
		["spawn", "wine", "prop:wine_jar", 0.6, {}],
		["spawn", "dan", "npc:prince_dan", 0.63, {"face": -1}],
		["spawn", "guest_a", "npc:white_guest_a", 0.69, {"face": -1}],
		["spawn", "guest_b", "npc:white_guest_b", 0.73, {"face": -1}],
		["spawn", "guest_c", "npc:white_guest_c", 0.77, {"face": -1}],
		["spawn", "mourner_1", "npc:npc_mourner_b", 0.58, {"face": -1, "row": "back"}],
		["spawn", "mourner_2", "npc:npc_mourner_b", 0.66, {"face": -1, "row": "back"}],
		["spawn", "mourner_3", "npc:npc_mourner", 0.74, {"face": -1, "row": "back"}],
		["spawn", "mourner_4", "npc:npc_old_woman", 0.82, {"face": -1, "row": "back"}],
		["spawn", "child", "npc:npc_child", 0.86, {"face": -1}],
		["spawn", "jingke", "player", 0.2, {"face": 1}],
		["spawn", "wuyang", "npc:qinwuyang", 0.14, {"face": 1}],
		["caption", "古渡", 2.5, "place"],
		["move", "wuyang", 0.33, 140, false],
		["move", "jingke", 0.4, 130],
		["face", "jingke", "gao"],
		["say", "gaojianli", "来了。总得有人记着，你还欠我一壶酒。"],
		["say", "gaojianli", "荆卿，今日想听什么？"],
		["choice", "让渐离弹——", [["「燕市醉后常唱的那支。」", "flag:gao_song=old"], ["「一支送葬的曲子。」", "flag:gao_song=dirge"]]],
		["if_choice", 0, song_old, song_dirge],

		# ---- 击筑而歌
		["letterbox", true],
		["music", "farewell_song", 2.0],
		["ambience", "amb_wind"],
		["sfx", "zhu_phrase"],
		["camera", {"x": 0.47, "zoom": 1.75, "time": 2.5}],
		["grade", "dusk", 6.0],
		["panel", "zhu_song", 4.0],
		["narrate", "高渐离击筑，荆轲和而歌，为变徵之声，士皆垂泪涕泣。"],
		["emote", "guest_b", "泪"],
		["weather", "leaves", 1.0],
		["sfx", "wind_gust"],
		["poem", ["风萧萧兮易水寒", "壮士一去兮不复还"], {"interval": 2.4}],
		["shake", 0.25],
		["emote", "guest_a", "怒"],
		["camera", {"x": 0.45, "zoom": 1.5, "time": 1.5}],
		["say", "qinwuyang", "……这歌，怎么听着像是唱给死人的。", {"style": "whisper"}],
		["say", "jingke", "本来就是。", {"style": "whisper"}],
		["face", "jingke", "dan"],
		["say", "dan", "荆卿……燕国，拜托了。"],
		["emote", "dan", "泪"],
		["face", "jingke", -1],
		["face", "wuyang", -1],
		["say", "qinwuyang", "荆卿，不再回头看一眼？"],
		["say", "jingke", "看了，就走不动了。"],
		["camera", {"x": 0.42, "time": 1.2}],
		["move", "jingke", -0.08, 120, false],
		["wait", 0.4],
		["move", "wuyang", -0.1, 120, false],
		["narrate", "于是荆轲就车而去，终已不顾。"],
		["sfx", "zhu_note", -4],
		["wait", 1.6],
		["letterbox", false],
		["fade_out", 1.6],
		["next_chapter"],
	]

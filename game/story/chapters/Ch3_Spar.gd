extends "res://game/story/ChapterBase.gd"
## 第三章 沙岸论剑 —— 沙岸对练 (s06)
## 秦舞阳自封教头，荆轲一边「受教」一边冷幽默；逐一教学：移动、跳跃、轻击、连击、
## 重击、蓄力、格挡、弹反、闪避、见切、易水寒、风萧萧、切磋约定；
## 然后真刀真枪切磋一场，以秦舞阳认输告终；落日下的伏笔：「脸上不能变色」。


func build() -> Array:
	var trust_yes: Array = [
		["say", "jingke", "我信你。"],
		["emote", "wuyang", "心"],
		["say", "qinwuyang", "……哼。这话你记着，到了咸阳，可别反悔。"],
	]
	var trust_maybe: Array = [
		["say", "jingke", "但愿如此。"],
		["emote", "wuyang", "怒"],
		["say", "qinwuyang", "什么叫但愿！到时候你睁大眼睛看着！"],
	]

	return [
		["chapter_card"],
		["stage", "s06", {"weather": "leaves", "intensity": 0.45, "grade": "dusk", "music": "spar_tense",
			"ambience": "amb_river", "camera_x": 0.42, "zoom": 1.5}],
		["control", false],
		["hud", false],
		["spawn", "jingke", "player", 0.36, {"face": 1, "posture_enabled": false}],
		["spawn", "wuyang", "spar:qinwuyang", 0.52, {"face": -1, "mode": "idle", "posture_enabled": false}],
		["spawn", "boatman", "npc:npc_boatman", 0.13, {"face": 1}],
		["spawn", "headbox", "prop:head_box", 0.18, {}],
		["spawn", "mapbox", "prop:map_box", 0.2, {}],
		["camera", {"x": 0.44, "time": 0.1}],
		["fade_in", 1.6],
		["caption", "中山故地 · 沙岸", 3.0, "place", true],
		["say", "qinwuyang", "就这儿！沙地软，摔了不疼——我是说，你摔了不疼。"],
		["say", "jingke", "……容我先活动活动筋骨。"],

		# ---- 移动 / 跳跃
		["camera", {"follow": "jingke", "time": 0.8}],
		["hud", true],
		["control", true],
		["objective", "随秦舞阳演练身手"],
		["say", "qinwuyang", "先走两步，让我瞧瞧你的步子。"],
		["tutorial", "move"],
		["tutorial", "jump", "步法练好了，跳一次继续"],
		["say", "qinwuyang", "……跳得比我家的鸡，高那么一点。"],

		# ---- 轻击 / 连击：亮剑，血条与招式在此刻才出现
		["spar_mode", "wuyang", "idle"],
		["say", "qinwuyang", "先说好，我出手没轻没重。吃不消就喊一声「舞阳兄饶命」，我立马收枪。"],
		["say", "qinwuyang", "来，冲我出剑！别客气，往这儿招呼！"],
		["sfx", "sword_draw"],
		["flag", "hud_vitals", true],
		["hint", "左上：气血 · 内息", 3.5],
		["tutorial", "light"],
		["say", "qinwuyang", "就这？挠痒痒呢？连着来，一口气砍完！"],
		["tutorial", "combo"],
		["say", "qinwuyang", "嘶……有点意思了。"],

		# ---- 重击 / 蓄力
		["say", "qinwuyang", "秦卫的甲厚，轻剑砍不透。按住了出剑——来记重的！"],
		["tutorial", "heavy"],
		["tutorial", "charge"],
		["shake", 0.3],
		["emote", "wuyang", "!"],

		# ---- 格挡 / 弹反
		["say", "qinwuyang", "换我来了！枪尖到的那一刹顶回去——这叫弹反！"],
		["spar_mode", "wuyang", "slow_attack"],
		["tutorial", "guard"],
		["say", "jingke", "你这一枪慢得，够我先喝口水。"],
		["emote", "wuyang", "怒"],
		["tutorial", "parry"],
		["sfx", "parry_perfect", -4],
		["say", "qinwuyang", "……你、你怎么一学就会？"],

		# ---- 闪避 / 见切
		["spar_mode", "wuyang", "thrust_only"],
		["tutorial", "dodge"],
		["say", "jingke", "在他枪尖将至未至之时侧身——这叫「见切」。看清了，便不必怕。"],
		["hint", "见切成功时，时间会慢下来——趁势反击", 4.0],
		["tutorial", "perfect_dodge"],

		# ---- 易水寒 / 风萧萧
		["spar_mode", "wuyang", "idle"],
		["say", "qinwuyang", "荆卿，你总该有点压箱底的绝招吧？"],
		["unlock_skill", "yishui_han"],
		["sfx", "qi_ready"],
		["say", "jingke", "这一剑，叫易水寒。"],
		["tutorial", "skill_1"],
		["emote", "wuyang", "!"],
		["unlock_skill", "feng_xiaoxiao"],
		["sfx", "wind_gust", -4],
		["say", "jingke", "还有一式。风萧萧——"],
		["tutorial", "skill_2"],
		["shake", 0.3],
		["say", "qinwuyang", "哇！差点把我吹回燕国去！还有吗？"],
		["say", "jingke", "还有一招。——不到图穷，不给人看。"],
		["emote", "wuyang", "?"],
		["say", "qinwuyang", "图……什么穷？小气！迟早叫你使出来！"],

		# ---- 切磋约定
		["say", "qinwuyang", "行了，我也该认真了！点到为止，我撑不住了自会认输。"],
		["hint", "将秦舞阳的气血打到三成以下，他便认输", 5.0],
		["say", "qinwuyang", "看枪！"],
		# ---- 真正的切磋
		["checkpoint"],
		["spar_mode", "wuyang", "spar"],
		["async", [
			["wait", 5.0],
			["say", "qinwuyang", "躲得挺快嘛！", {"auto": 1.8}],
			["wait", 9.0],
			["say", "qinwuyang", "再来！我还没热身完呢！", {"auto": 2.0}],
			["wait", 11.0],
			["say", "qinwuyang", "看我这招——燕山回马枪！", {"auto": 2.0}],
		]],
		["battle", {"use_existing": ["wuyang"], "end": {"type": "enemy_yield"}, "objective": "与秦舞阳切磋",
			"music": "battle"}],

		# ---- 落日
		["control", false],
		["hud", false],
		["music", "journey", 2.5],
		["anim", "wuyang", "hurt", true],
		["say", "qinwuyang", "不打了，不打了！……我认输。"],
		["anim", "wuyang", "idle"],
		["face", "jingke", "wuyang"],
		["face", "wuyang", "jingke"],
		["camera", {"x": 0.5, "zoom": 1.6, "time": 2.0, "follow": null}],
		["grade", "dusk", 2.0],
		["say", "qinwuyang", "荆卿的剑，像这易水——看着平静，底下全是寒意。"],
		["say", "jingke", "到了咸阳，无论发生什么，脸上不能变色。"],
		["say", "qinwuyang", "我秦舞阳何曾怕过！"],
		["choice", "少年仰着脸，等你一句话——", [["「我信你。」", "bond+1"], ["「但愿如此。」", ""]]],
		["if_choice", 0, trust_yes, trust_maybe],
		["wait", 0.8],
		["say", "qinwuyang", "荆卿。等这事办完了，你教我那招易水寒吧。"],
		["say", "jingke", "等办完了。", {"style": "thought"}],
		["say", "boatman", "二位，天要黑了。前头的路，老汉就送不了啦。"],
		["caption", "此去咸阳，尚有千里。", 4.0, "narration", true],
		["fade_out", 1.8],
		["next_chapter"],
	]

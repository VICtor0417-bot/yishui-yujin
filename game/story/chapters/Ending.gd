extends "res://game/story/ChapterBase.gd"
## 余烬  (~1.5 min) —— 合上史书。
##   s14 白汀归燕（ink，雪）  空汀 · 高渐离的结局 · 太史公曰 · 制作人员 · 回标题
## Reads flag: ch8_taught. Bespoke call: roll_credits (null-safe, awaits Credits.roll()).


func build() -> Array:
	return [
		["chapter_card"],
		["hud", false],
		["control", false],
		["stage", "s14", {"grade": "ink", "weather": "snow", "intensity": 0.4, "ambience": "amb_wind",
			"music": "ending", "camera_x": 0.5, "zoom": 1.4}],
		["letterbox", true],
		["spawn", "zhu", "prop:zhu", 0.52, {}],
		["spawn", "willow", "prop:willow_branch", 0.56, {}],
		["fade_in", 3.0],
		["camera", {"x": 0.54, "zoom": 1.7, "time": 14.0, "wait": false}],
		["wait", 1.0],
		["narrate", "史书上，荆轲死在咸阳宫的铜柱之下。"],
		["narrate", "高渐离后来被矐了双目，举筑扑秦皇帝，不中，诛。"],
		["sfx", "zhu_note", -6.0],
		["narrate", "他们有没有再喝上那一壶酒，史书没有写。"],
		["if_flag", "ch8_taught", true, [
			["narrate", "只是易水边的人说：很多年后，有个种粟的汉子，一剑挥出，水面生霜。"],
		], [
			["narrate", "只是易水边的人说：那块粟田，年年有人种。地，一直姓着原来的姓。"],
		]],
		["wait", 0.8],
		["caption", "太史公曰：", 2.5, "quote", true],
		["caption", "此其义或成或不成，然其立意较然，", 4.5, "quote", true],
		["caption", "不欺其志，名垂后世，岂妄也哉！", 5.0, "quote", true],
		["wait", 1.0],
		["sfx", "wind_gust", -8.0],
		["poem", ["风萧萧兮易水寒", "壮士一去兮……"], {"interval": 3.0}],
		["caption", "灰烬里，还有一点是热的。", 4.0, "narration", true],
		["fade_out", 3.0],
		["call", "roll_credits"],
		["call", "unlock_dream_page"],
		["goto", "res://game/ui/Title.tscn"],
	]


## Roll the credits and wait for them to finish (or be skipped). Null-safe.
func roll_credits() -> void:
	var path := "res://game/ui/Credits.gd"
	if not ResourceLoader.exists(path):
		return
	var scr = load(path)
	if scr == null or not (scr is GDScript) or not (scr as GDScript).can_instantiate():
		return
	var c = (scr as GDScript).new()
	if c == null or not (c is Node):
		return
	add_child(c)
	if not is_inside_tree():
		(c as Node).queue_free()
		return
	if c.has_method("roll"):
		await c.roll()
	if is_instance_valid(c) and not (c as Node).is_queued_for_deletion():
		(c as Node).queue_free()


## 字幕播完后的一页：「演武场」已解锁。
## 先落旗标并存档（就算玩家跳过这一页也算解锁），再放页面等确认。
func unlock_dream_page() -> void:
	Game.set_flag("dream_unlocked", true)
	Game.save_progress()
	# 自动通关（测试）时不停留。
	if is_instance_valid(cutscene) and bool(cutscene.get("autoplay")):
		return
	var path := "res://game/ui/DreamUnlockPage.gd"
	if not ResourceLoader.exists(path):
		return
	var scr = load(path)
	if scr == null or not (scr is GDScript) or not (scr as GDScript).can_instantiate():
		return
	var page = (scr as GDScript).new()
	if page == null or not (page is Node):
		return
	add_child(page)
	if not is_inside_tree():
		(page as Node).queue_free()
		return
	if page.has_method("open"):
		await page.call("open")
	if is_instance_valid(page) and not (page as Node).is_queued_for_deletion():
		(page as Node).queue_free()

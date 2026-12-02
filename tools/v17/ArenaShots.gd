extends Node2D
## v1.8 演武场预览出图：空场 / 召唤影 / 秦王 / 敌方荆轲 / 小怪 / 我方秦王 / 解锁页 / 标题入口。
##   godot --path <proj> res://tools/v17/ArenaShots.tscn

const PAGE := "res://game/ui/DreamUnlockPage.gd"
const TITLE := "res://game/ui/Title.tscn"
const DIR := "res://tools/v17/_view/arena/"


func _ready() -> void:
	Game.save_enabled = false
	Game.set_flag("dream_unlocked", true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var arena = load("res://game/arena/TrainingGround.tscn").instantiate()
	add_child(arena)
	await _wait(2.4)
	await _shot("arena_empty")
	arena.call("debug_summon", "enemy_wuyang")
	await _wait(1.6)
	await _shot("arena_wuyang")
	arena.call("debug_summon", "enemy_king")
	await _wait(1.6)
	await _shot("arena_king")
	arena.call("debug_summon", "enemy_jingke")
	await _wait(1.2)
	arena.call("debug_damage", 1, 70.0)
	await _wait(0.5)
	await _shot("arena_jingke")
	arena.call("debug_summon", "enemy_minion")
	await _wait(1.4)
	await _shot("arena_minions")
	arena.call("debug_summon", "ally_king")
	await _wait(1.2)
	arena.call("debug_damage", 0, 180.0)
	await _wait(0.5)
	await _shot("arena_ally_king")
	arena.queue_free()
	await _wait(0.6)
	var page = load(PAGE).new()
	add_child(page)
	page.call("open")
	await _wait(1.8)
	await _shot("unlock_page")
	page.queue_free()
	await _wait(0.4)
	var t = load(TITLE).instantiate()
	add_child(t)
	await _wait(1.0)
	t.call("skip_intro")
	await _wait(1.2)
	await _shot("title_unlocked")
	print("ARENASHOTS done")
	get_tree().quit(0)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(DIR + shot_name + ".png"))
	print("ARENASHOTS ", shot_name)

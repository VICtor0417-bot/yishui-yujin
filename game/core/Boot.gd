extends Node2D
## Boot: brief ink splash, then the title screen. Falls back to a minimal menu
## if the title scene is missing so the game always opens.

var _t := 0.0
var _done := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.035, 0.032, 0.03))
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.032, 0.03)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var title := Label.new()
	title.text = "易 水 余 烬"
	title.add_theme_font_override("font", Game.font("title"))
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.modulate.a = 0.0
	title.name = "Mark"
	layer.add_child(title)
	var tw := create_tween()
	tw.tween_property(title, "modulate:a", 1.0, 0.9)
	tw.tween_interval(1.3)
	tw.tween_callback(_go)


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and _t > 0.3:
		_go()


func _process(dt: float) -> void:
	_t += dt


func _go() -> void:
	if _done:
		return
	_done = true
	# Dev / smoke test of an exported build: `game.exe -- --autoplay` plays every
	# chapter hands-free (exported binaries cannot be given a scene path).
	if OS.get_cmdline_user_args().has("--autoplay"):
		Game.save_enabled = false
		Game.goto_scene("res://game/story/Chapter.tscn")
		return
	if ResourceLoader.exists(Game.TITLE_SCENE):
		Game.goto_scene(Game.TITLE_SCENE)
	else:
		push_warning("Title scene missing; starting prologue")
		Game.start_new_game()

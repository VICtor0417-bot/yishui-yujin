extends Node
## Scratch probe for engine behaviors used by the UI (run as a scene).

const Probe = preload("res://game/ui/tests/probe_static.gd")
const InkFx = preload("res://game/ui/InkFadeEffect.gd")

signal three(a, b, c)
signal two(a, b)

var got := []


func _ready() -> void:
	print("version ", Engine.get_version_info().string)
	await get_tree().process_frame
	print("static access Game.VERSION -> ", Probe.ver())
	three.connect(_on_any)
	two.connect(_on_any)
	three.emit(1, 2, 3)
	two.emit("x", "y")
	print("variadic got ", got)
	var t0 := Time.get_ticks_msec()
	await Probe.wait(self, 0.2)
	print("static await waited ms ", Time.get_ticks_msec() - t0)
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.size = Vector2(400, 200)
	var fx := InkFx.new()
	rtl.install_effect(fx)
	rtl.text = "[ink]你好，\n世界[color=red]红[/color]字[/ink]"
	add_child(rtl)
	fx.reveal = 100.0
	await get_tree().process_frame
	await get_tree().process_frame
	print("parsed text: ", rtl.get_parsed_text().c_escape(), " len ", rtl.get_parsed_text().length(), " total chars ", rtl.get_total_character_count())
	get_tree().quit()


func _on_any(...args: Array) -> void:
	got.append(args.size())

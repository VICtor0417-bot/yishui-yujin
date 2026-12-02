extends Node
## Base class of every chapter script. A chapter is data: build() returns a list
## of commands ([op, args...]) that res://game/story/Chapter.gd interprets.
## Bespoke moments are methods on the chapter itself, run with ["call", name].
##
## The runner fills these in before build() is called:

var stage = null      # res://game/stage/Stage.gd
var cutscene = null   # the runner (res://game/story/Chapter.gd)
var hud = null        # res://game/story/ui/HUD.gd
var dialogue = null   # res://game/story/ui/DialogueBox.gd
var caption = null    # res://game/story/ui/CaptionLayer.gd


func build() -> Array:
	return []


## Play a non-looping art clip at its authored timing, and hold its final pose.
## An optional cue fires as the selected source frame begins.
func play_art(id: String, clip: String, cue_frame: int = -1, cue: String = "", hide_prop: String = "") -> void:
	var actor: Node = stage.get_actor(id) if is_instance_valid(stage) else null
	if not is_instance_valid(actor) or not actor.has_method("play_anim"):
		return
	var sprite := actor.get("sprite") as AnimatedSprite2D
	if not is_instance_valid(sprite) or not sprite.sprite_frames.has_animation(clip):
		if cue != "":
			Audio.sfx(cue)
		return
	var sf := sprite.sprite_frames
	if hide_prop != "":
		stage.remove_actor(hide_prop)
	actor.call("play_anim", clip, true)
	var fps := maxf(sf.get_animation_speed(clip), 0.01)
	for i in sf.get_frame_count(clip):
		if not is_instance_valid(actor) or not actor.is_inside_tree():
			return
		if i == cue_frame and cue != "":
			# Trigger from the displayed frame so a low FPS or pause cannot put
			# the sound ahead of the drawable frame.
			var time_left := 0.25
			while is_instance_valid(sprite) and time_left > 0.0:
				if sprite.animation == StringName(clip) and sprite.frame >= i:
					Audio.sfx(cue)
					break
				await get_tree().process_frame
				if not get_tree().paused:
					time_left -= get_process_delta_time()
		await get_tree().create_timer(sf.get_frame_duration(clip, i) / fps, false).timeout

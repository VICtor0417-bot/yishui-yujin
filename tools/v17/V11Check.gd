extends Node2D
## v11 跳跃素材自检：荆轲 / 秦舞阳 jump 动画 29 帧。

const IDS := ["jingke", "qinwuyang"]


func _ready() -> void:
	var fails := 0
	for id in IDS:
		var sf: SpriteFrames = SpriteLib.frames(id)
		if not sf.has_animation("jump"):
			print(id, " jump=MISSING")
			fails += 1
			continue
		var n := sf.get_frame_count("jump")
		var tex := sf.get_frame_texture("jump", 0)
		var ok := n == 29 and tex != null
		if not ok:
			fails += 1
		var dur := 0.0
		for i in n:
			dur += sf.get_frame_duration("jump", i)
		print("%s jump frames=%d ok=%s total=%.2fs" % [id, n, str(ok), dur / sf.get_animation_speed("jump")])
	print("V11CHECK fails=", fails)
	get_tree().quit(0 if fails == 0 else 1)

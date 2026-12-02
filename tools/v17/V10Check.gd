extends Node2D
## v10 移动素材替换自检：确认每个角色 move / run 都是 8 帧、帧纹理有效。

const IDS := [
	"white_guest_a", "white_guest_b", "white_guest_c", "npc_mourner", "npc_mourner_b",
	"bandit_chief", "bandit_spear", "bandit_sword", "qin_captain", "qin_king",
	"qin_spear", "qin_sword", "qin_crossbow", "npc_qin_soldier", "npc_qin_soldier_b",
	"npc_qin_guard", "npc_qin_guard_b",
]


func _ready() -> void:
	var fails := 0
	for id in IDS:
		var sf: SpriteFrames = SpriteLib.frames(id)
		var line := "%s" % id
		for anim in ["move", "run"]:
			if not sf.has_animation(anim):
				line += "  %s=MISSING" % anim
				fails += 1
				continue
			var n := sf.get_frame_count(anim)
			var tex := sf.get_frame_texture(anim, 0)
			var ok := n == 8 and tex != null
			if not ok:
				fails += 1
			line += "  %s frames=%d ok=%s" % [anim, n, str(ok)]
		print(line)
	print("V10CHECK fails=", fails)
	get_tree().quit(0 if fails == 0 else 1)

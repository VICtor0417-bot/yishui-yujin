extends Node2D
## Visual check for combat poses: wounded idle / limp (armed and unarmed), the
## mirrored idle + guard, Qin Wuyang's thrust, the 斩 + F key cue and the
## parry / dodge call-outs. Saves res://game/story/tests/shots/feel_<n>.png.
##   godot --path <proj> res://game/combat/tests/FeelShots.tscn

const Combat = preload("res://game/combat/Combat.gd")

var _t := 0.0
var _n := 0
var _fs: Array = []


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.55, 0.56, 0.5))
	var cam := Camera2D.new()
	cam.position = Vector2(640, 470)
	cam.zoom = Vector2(1.35, 1.35)
	add_child(cam)
	cam.make_current()
	var specs := [
		["jingke", {"wounded": true}, "", 0.0],
		["jingke", {"wounded": true}, "unarmed", 0.0],
		["jingke", {"wounded": true}, "", 60.0],
		["jingke", {}, "", 0.0],
		["jingke", {}, "calm", 0.0],
		["qin_sword", {"face": -1}, "", 0.0],
		["qin_spear", {"face": -1}, "", 0.0],
		["qinwuyang_ally", {}, "", 0.0],
	]
	var x := 230.0
	for s in specs:
		var f: Node2D = Combat.spawn(str(s[0]), s[1], self, Vector2(x, 580))
		f.set("ground_y", 580.0)
		if str(s[2]) != "":
			f.call("set_stance", str(s[2]))
		f.set("move_dir", 0.0)
		_fs.append([f, float(s[3])])
		x += 118.0
	# cues
	var p: Node2D = _fs[3][0]
	p.call("_cue", "弹反", Color(1.0, 0.9, 0.55))
	var e: Node2D = _fs[5][0]
	e.set("posture_broken", true)
	e.set("state", "broken")
	e.set("_broken_t", 99.0)
	(_fs[7][0] as Node2D).call("start_move", "qw_thrust")


func _physics_process(_d: float) -> void:
	for it in _fs:
		if float(it[1]) != 0.0:
			(it[0] as Node2D).set("velocity", Vector2(float(it[1]), 0.0))
			(it[0] as Node2D).position.x -= float(it[1]) * _d


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.45 + 0.21 * float(_n):
		_n += 1
		_shot(_n)


func _shot(n: int) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://game/story/tests/shots/feel_%d.png" % n))
	print("FEEL SHOT ", n)
	if n >= 4:
		get_tree().quit()

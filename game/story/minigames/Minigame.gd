extends RefCounted
## Minigame factory for the story runner.
##
##   const Minigame = preload("res://game/story/minigames/Minigame.gd")
##   var mg: Control = Minigame.create("qte", {"action": "attack", "text": "抓住衣袖！", "window": 0.8})
##   layer.add_child(mg)                 # starts by itself in _ready
##   var ok: bool = await mg.finished    # signal finished(success: bool)
##   mg.queue_free()
##
## ids: "qte" {action, text, window} · "calm" {} · "unroll_map" {}.
## Unknown ids return a stub that reports finished(true) on the next frames, so
## the story can never soft-lock. All games run in real time (they ignore
## Engine.time_scale) and work with keyboard, mouse and gamepad.

const Base = preload("res://game/story/minigames/MinigameBase.gd")
const SCRIPTS := {
	"qte": "res://game/story/minigames/QteGame.gd",
	"calm": "res://game/story/minigames/CalmGame.gd",
	"unroll_map": "res://game/story/minigames/UnrollMapGame.gd",
}


static func create(id: String, opts: Dictionary) -> Control:
	var path := str(SCRIPTS.get(id, ""))
	var mg: Control = null
	if path != "" and ResourceLoader.exists(path):
		mg = load(path).new()
	if mg == null:
		push_warning("Minigame: unknown id '%s'" % id)
		mg = Base.new()
	mg.set("opts", opts)
	mg.name = "Minigame_" + id
	return mg

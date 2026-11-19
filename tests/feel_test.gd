extends SceneTree
var errors: int = 0
func check(ok: bool, desc: String) -> void:
 print(("PASS " if ok else "FAIL ")+desc)
 if not ok: errors+=1
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var arena=load("res://scenes/CombatArena.tscn").instantiate()
 root.add_child(arena)
 await physics_frame
 arena.set_process(false)
 var p: Fighter=arena.player
 var e: Fighter=arena.enemy
 p.set_physics_process(false)
 e.set_physics_process(false)
 p.enabled=true
 e.enabled=true
 p.position=Vector2(400,580)
 e.position=Vector2(1000,580)
 p.state="Idle"
 p.start_attack(load("res://resources/Light.tres"))
 p.timer=p.attack.windup
 p._physics_process(.016)
 check(not p.struck,"first active tick misses distant target")
 e.position=Vector2(500,580)
 await physics_frame
 p._physics_process(.016)
 check(p.struck and e.stats.posture==12,"target entering later active tick is hit")
 var before: float=e.stats.posture
 p.frozen=0
 p._physics_process(.016)
 check(e.stats.posture==before,"same swing never damages target twice")
 p.state="Guard"
 p.guard_age=.03
 p.frozen=.10
 p.sprite.animation="run"
 p.sprite.frame=2
 var frame_: int=p.sprite.frame
 p._physics_process(.05)
 await process_frame
 check(p.guard_age==.03,"hitstop preserves parry window")
 check(p.sprite.frame==frame_,"hitstop freezes visual frame")
 var ev := InputEventMouseButton.new()
 ev.button_index=MOUSE_BUTTON_LEFT
 ev.pressed=true
 p._input(ev)
 ev.pressed=false
 p._input(ev)
 check(p.queued_attack!=null,"mouse request accepted during hitstop")
 var left: float=p.buffer_left
 p._physics_process(.01)
 check(p.buffer_left==left,"hitstop preserves buffered request")
 p.frozen=0
 p.state="Attack"
 p.attack=load("res://resources/Light.tres")
 p.timer=.20
 p.buffer_left=.18
 p.queued_attack=load("res://resources/Heavy.tres")
 p._physics_process(.016)
 check(p.state=="Attack" and p.attack.damage==16 and p.timer<.03,"queued heavy chains during recovery")
 check(p.queued_attack==null,"chained attack consumes input once")
 p.state="Attack"
 p.attack=load("res://resources/Heavy.tres")
 p.timer=.05
 p.dodge_buffer=.12
 p.cooldown=0
 p._physics_process(.016)
 check(p.state=="Attack","cannot dodge cancel heavy windup")
 p.timer=.29
 p.dodge_buffer=.12
 p.queued_attack=load("res://resources/Light.tres")
 p.buffer_left=.18
 p._physics_process(.016)
 check(p.state=="Dodge" and p.queued_attack==null,"dodge wins over queued combo and clears it")
 print("RESULT failures=",errors)
 arena.queue_free()
 await process_frame
 quit(errors)

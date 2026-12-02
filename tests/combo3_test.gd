extends SceneTree
var failures: int=0
func check(ok: bool, text_: String) -> void:
 print(("PASS " if ok else "FAIL ")+text_)
 if not ok: failures+=1
func click(p: Fighter) -> void:
 var ev:=InputEventMouseButton.new()
 ev.button_index=MOUSE_BUTTON_LEFT
 ev.pressed=true
 p._input(ev)
 ev.pressed=false
 p._input(ev)
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var a=load("res://scenes/CombatArena.tscn").instantiate()
 a.dummy_mode=true
 root.add_child(a)
 for i in range(30): await physics_frame
 var p: Fighter=a.player
 p.position=Vector2(700,580)
 click(p)
 for i in range(2): await physics_frame
 click(p)
 click(p)
 var stages: Dictionary={}
 var first_time: float=0
 var saw_second: bool=false
 for i in range(65):
  if p.state=="Attack":
   stages[p.light_step]=true
   if p.light_step==1: first_time=p.timer
   if p.light_step==2: saw_second=true
  await physics_frame
 check(stages.has(1) and stages.has(2) and stages.has(3),"three fast clicks produce three attack stages")
 check(saw_second and first_time>=.28 and first_time<.40,"second hit respects cadence and cancels late recovery")
 check(a.enemy.hits==3 and a.enemy.total_damage==33,"three distinct attacks hit exactly once each")
 check(p.queued_attack==null and p.pending_strikes.is_empty(),"no fourth phantom attack")
 for i in range(40): await physics_frame
 click(p)
 for i in range(2): await physics_frame
 check(p.light_step==1,"combo restarts after idle gap")
 p.state="Idle"
 p.frozen=0
 p.start_attack(load("res://resources/Heavy.tres"))
 check(p.light_step==0 and p.attack.damage==16,"heavy stays separate")
 check(load("res://resources/Thrust.tres").windup==.72,"readable enemy thrust windup")
 a.queue_free()
 await process_frame
 print("RESULT failures=",failures)
 quit(failures)

extends SceneTree
var failures: int=0
func check(ok: bool, desc: String) -> void:
 print(("PASS " if ok else "FAIL ")+desc)
 if not ok: failures+=1
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var scene=load("res://scenes/CombatArena.tscn")
 var a=scene.instantiate()
 root.add_child(a)
 check(a.enemy.name=="QinWuyang","Qin is default opponent")
 var attacks: Dictionary={}
 var guards: bool=false
 for i in range(650):
  a.player.stats.health=100
  a.player.invincible=1
  if a.enemy.state=="Attack": attacks[a.enemy.attack.resource_path]=true
  if a.enemy.state=="Guard": guards=true
  await physics_frame
 check(attacks.size()==3,"AI cycles all three attacks")
 check(guards,"AI guards after recovery")
 a.player.position=a.enemy.position-Vector2(100,0)
 a.player.facing=1
 a.player.state="Guard"
 a.player.guard_age=0
 a.enemy.stats.posture=75
 a.player.invincible=0
 a.player.receive(a.enemy,load("res://resources/Slash.tres"))
 check(a.enemy.state=="Stagger","parry breaks enemy posture")
 var ev:=InputEventKey.new()
 ev.physical_keycode=KEY_E
 ev.pressed=true
 Input.parse_input_event(ev)
 Input.action_press("interact")
 a._process(0.0)
 await process_frame
 await process_frame
 check(a.combat_over and a.enemy.state=="Defeated","E completes sparring")
 ev.pressed=false
 Input.parse_input_event(ev)
 a.queue_free()
 await process_frame
 var b=scene.instantiate()
 b.dummy_mode=true
 root.add_child(b)
 await process_frame
 check(b.enemy.name=="TrainingDummy","dummy mode remains available")
 b.queue_free()
 await process_frame
 print("RESULT failures=",failures)
 quit(failures)

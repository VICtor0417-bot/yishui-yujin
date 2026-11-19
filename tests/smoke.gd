extends SceneTree
var failures: int = 0
func check(ok: bool, text_: String) -> void:
 print(("PASS " if ok else "FAIL ")+text_)
 if not ok: failures+=1
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 var level = load("res://scenes/RiverbankLevel.tscn").instantiate()
 root.add_child(level)
 await process_frame
 check(level.mode=="opening", "opening dialogue loaded")
 level.mode="play"
 for i in range(90): await physics_frame
 var p: Fighter=level.player
 var e: Fighter=level.enemy
 check(p.is_on_floor() and absf(p.position.y-580)<2, "gravity and ground collision")
 Input.action_press("right")
 var x: float=p.position.x
 for i in range(20): await physics_frame
 Input.action_release("right")
 check(p.position.x>x+50, "movement input")
 Input.action_press("jump")
 await physics_frame
 await physics_frame
 Input.action_release("jump")
 check(p.velocity.y<0, "jump input")
 for i in range(90): await physics_frame
 p.moved=250
 p.jumped=true
 await process_frame
 await process_frame
 await process_frame
 print("stage ",level.tutorial.stage," mode ",level.mode)
 check(level.tutorial.stage==1, "movement tutorial advances")
 p.position=Vector2(700,580)
 e.position=Vector2(800,580)
 e.state="Idle"
 for i in range(3):
  p.state="Idle"
  p.start_attack(load("res://resources/Light.tres"))
  for j in range(60): await physics_frame
 check(level.tutorial.stage==2, "three physical attack hits advance tutorial")
 level.mode="test"
 e.enabled=false
 p.enabled=false
 p.state="Guard"
 p.facing=1
 p.guard_age=1
 p.receive(e,load("res://resources/Slash.tres"))
 check(p.stats.posture>0 and level.tutorial.stage==3, "ordinary guard and tutorial")
 e.stats.posture=0
 for i in range(2):
  p.state="Guard"
  p.guard_age=.1
  p.receive(e,load("res://resources/Slash.tres"))
 check(e.stats.posture==68 and level.tutorial.stage==4, "two precise parries and tutorial")
 p.guard_age=.17
 p.state="Guard"
 var posture_before: float=e.stats.posture
 p.receive(e,load("res://resources/Slash.tres"))
 check(e.stats.posture==posture_before, "outside 0.16 second window is ordinary guard")
 p.state="Guard"
 p.guard_age=.01
 p.receive(e,load("res://resources/Slash.tres"))
 check(e.state=="Stagger", "posture break")
 p.invincible=.2
 p.state="Dodge"
 var hp: float=p.stats.health
 p.receive(e,load("res://resources/Slash.tres"))
 check(p.stats.health==hp,"dodge invulnerability")
 p.invincible=0
 p.state="Idle"
 p.receive(e,load("res://resources/Slash.tres"))
 check(p.state=="Hurt" and p.stats.health<hp,"hurt and health")
 p.state="Hurt"
 p.start_attack(load("res://resources/Light.tres"))
 check(p.state=="Hurt","hurt prevents attack")
 e.state="Idle"
 e.stage=4
 e.cooldown=0
 e.ai_cycle=0
 e.ai_step()
 check(e.state=="Attack" and e.attack.reach==205,"AI thrust selection")
 e.state="Idle"
 e.cooldown=0
 e.ai_step()
 check(e.combo_left==1,"AI double attack selection")
 e.state="Stagger"
 p.state="Idle"
 level.mode="play"
 Input.action_press("interact")
 await process_frame
 await process_frame
 Input.action_release("interact")
 check(level.mode=="finish","finisher trigger")
 level.ending_time=3
 await process_frame
 await process_frame
 check(level.mode=="ending","finisher leads to ending dialogue")
 level.mode="fade"
 level.ending_time=9
 await process_frame
 await process_frame
 check(level.mode=="complete" and level.menu.visible,"completion screen")
 print("RESULT failures=",failures)
 quit(failures)

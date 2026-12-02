extends SceneTree
var failures: int=0
func check(ok: bool, label: String) -> void:
 print(("PASS " if ok else "FAIL ")+label)
 if not ok: failures+=1
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var a=load("res://scenes/CombatArena.tscn").instantiate()
 root.add_child(a)
 a.sound.stream=null
 a.swing_sound.stream=null
 await physics_frame
 var p: Fighter=a.player
 var e: Fighter=a.enemy
 p.set_physics_process(false)
 e.set_physics_process(false)
 p.state="Idle"
 p.start_attack(load("res://resources/Light.tres"))
 p.queued_attack=load("res://resources/Light.tres")
 p.pending_strikes.append(p.queued_attack)
 p.buffer_left=.65
 var ev:=InputEventMouseButton.new()
 ev.button_index=MOUSE_BUTTON_RIGHT
 ev.pressed=true
 p._input(ev)
 p._physics_process(1.0/60)
 check(p.state=="Guard","early light startup cancels into tap guard")
 check(p.queued_attack==null and p.pending_strikes.is_empty(),"defense clears queued swings")
 p.position=e.position-Vector2(100,0)
 p.facing=1
 e.state="Idle"
 e.start_attack(load("res://resources/Combo.tres"))
 e.combo_left=2
 p.receive(e,load("res://resources/Combo.tres"))
 check(e.state=="Recovery" and e.combo_left==0,"tap guard parries and stops enemy combo")
 p.state="Idle"
 p.frozen=0
 p.position=Vector2(200,580)
 p.guard_buffer=0
 p.start_attack(load("res://resources/Light.tres"))
 p.timer=p.attack.windup+.01
 p._input(ev)
 p._physics_process(1.0/60)
 check(p.state=="Attack","active swing cannot instantly guard")
 p.timer=p.attack.windup+p.attack.active+p.attack.guard_after+.001
 p.frozen=0
 p._physics_process(1.0/60)
 check(p.state=="Guard","recent tap buffers into recovery guard")
 p.state="Idle"
 p.guard_buffer=0
 p.start_attack(load("res://resources/Heavy.tres"))
 p._input(ev)
 p._physics_process(1.0/60)
 check(p.state=="Attack","heavy startup remains committed")
 e.state="Attack"
 e.combo_left=2
 e.timer=.1
 e.frozen=0
 e.knockback=0
 e.stats.posture=0
 var light: AttackData=load("res://resources/Light.tres")
 var initial_health:=e.stats.health
 e.receive(p,light)
 check(e.state=="Attack" and e.combo_left==2 and e.timer==.1 and e.knockback==0,"light hit preserves Qin attack, combo and position")
 check(e.stats.health==initial_health-light.damage and e.stats.posture==light.pressure,"light hit still damages HP and posture")
 e._physics_process(.01)
 check(e.timer==.1,"light hit pauses animation briefly")
 e._physics_process(.05)
 check(e.state=="Attack" and e.timer>.1,"Qin resumes the same attack after hitstop")
 e.receive(p,load("res://resources/Heavy.tres"))
 check(e.state=="Hurt" and e.combo_left==0 and e.knockback!=0,"heavy hit interrupts Qin and clears his combo")
 e.state="Idle"
 e.start_attack(load("res://resources/Combo.tres"))
 e.combo_left=2
 e.stats.posture=e.stats.max_posture-light.pressure
 e.receive(p,light)
 check(e.state=="Stagger" and e.combo_left==0,"posture break from light hit still stops Qin")
 check(load("res://resources/Thrust.tres").reach==155,"charged slash no longer has invisible thrust reach")
 a.sound.stop()
 a.swing_sound.stop()
 await create_timer(.15).timeout
 a.queue_free()
 await process_frame
 print("RESULT failures=",failures)
 quit(failures)

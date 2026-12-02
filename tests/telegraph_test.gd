extends SceneTree
var failures: int=0
var contact_frame: int=-1
func record_contact(_kind: String, fighter: Fighter) -> void:
 contact_frame=fighter.sprite.frame
func check(ok: bool, label: String) -> void:
 print(("PASS " if ok else "FAIL ")+label)
 if not ok: failures+=1
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var arena=load("res://scenes/CombatArena.tscn").instantiate()
 root.add_child(arena)
 await physics_frame
 var p: Fighter=arena.player
 var e: Fighter=arena.enemy
 p.resolved.connect(record_contact.bind(e))
 p.set_physics_process(false)
 e.set_physics_process(false)
 p.position=Vector2(600,580)
 e.position=Vector2(700,580)
 await physics_frame
 for name_ in ["Slash","Thrust","Combo","Combo"]:
  contact_frame=-1
  p.state="Idle"
  p.stats.health=100
  p.invincible=0
  e.state="Idle"
  e.frozen=0
  e.combo_left=0
  e.start_attack(load("res://resources/"+name_+".tres"))
  while e.timer+1.0/60.0<e.attack.windup:
   e._physics_process(1.0/60.0)
  check(p.stats.health==100,name_+" does no damage during windup")
  check(absf(e.sprite.rotation)>.08,name_+" holds anticipation pose")
  var expected: int=4 if e.sprite.animation=="attack" else (3 if e.sprite.animation=="attack2" else 6)
  check(e.sprite.frame<expected,name_+" windup stays before contact artwork")
  e._physics_process(1.0/60.0)
  check(p.stats.health<100,name_+" hits only when active")
  check(contact_frame==expected,name_+" damage callback sees contact artwork")
  var held_frame: int=e.sprite.frame
  e._physics_process(.01)
  check(e.sprite.frame==held_frame,name_+" hitstop holds contact artwork")
  check(is_zero_approx(e.sprite.rotation),name_+" releases pose on active frame")
  e.frozen=0
  e.timer=e.attack.windup+e.attack.active+.01
  e._physics_process(1.0/60.0)
  check(e.state=="Attack" and e.timer<e.attack.windup+e.attack.active+e.attack.recovery,name_+" leaves recovery punish window")
  check(e.sprite.frame>expected+1,name_+" recovery stays after contact artwork")
 arena.sound.stop()
 arena.swing_sound.stop()
 # Let the audio thread release voices created by manual physics stepping.
 await create_timer(.15).timeout
 arena.queue_free()
 await process_frame
 await process_frame
 print("RESULT failures=",failures)
 quit(failures)

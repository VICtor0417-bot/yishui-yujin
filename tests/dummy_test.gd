extends SceneTree
var failures: int=0
func check(ok: bool, title: String) -> void:
 print(("PASS " if ok else "FAIL ")+title)
 if not ok: failures+=1
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var a=load("res://scenes/CombatArena.tscn").instantiate()
 root.add_child(a)
 for i in range(30): await physics_frame
 var p: Fighter=a.player
 var d=a.enemy
 check(d.name=="TrainingDummy","dummy replaces Qin")
 check(p.sprite.sprite_frames==load("res://resources/MartialHero3.tres"),"new hero frames")
 p.position=Vector2(690,580)
 p.start_attack(load("res://resources/Light.tres"))
 p.update_visual(0)
 check(p.sprite.animation=="attack","first light animation")
 for i in range(30): await physics_frame
 check(d.hits==1 and d.total_damage==9,"light collision hits once")
 p.start_attack(load("res://resources/Light.tres"))
 p.update_visual(0)
 check(p.sprite.animation=="attack2","second light animation")
 for i in range(30): await physics_frame
 p.position=Vector2(690,580)
 p.start_attack(load("res://resources/Heavy.tres"))
 p.update_visual(0)
 check(p.sprite.animation=="skill","heavy uses third attack")
 for i in range(35): await physics_frame
 check(d.hits==3 and d.total_damage==34,"heavy and repeat hit totals")
 check(d.state=="Idle" and d.position==Vector2(800,580),"dummy stays anchored and never attacks")
 check(p.stats.health==100,"dummy does not damage player")
 d.receive(p,load("res://resources/Heavy.tres"))
 check(a.shake==12 and absf(d.recoil_speed)>0,"strong heavy shake and recoil")
 check(p.sprite.sprite_frames.get_frame_count("hurt")==3,"dedicated hurt animation")
 print("RESULT failures=",failures)
 a.queue_free()
 await process_frame
 quit(failures)

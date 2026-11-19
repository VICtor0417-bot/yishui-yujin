extends SceneTree
var errors: int = 0
func check(ok: bool, desc: String) -> void:
 print(("PASS " if ok else "FAIL ")+desc)
 if not ok: errors+=1
func mouse(pressed_: bool, button: MouseButton) -> void:
 var ev := InputEventMouseButton.new()
 ev.button_index=button
 ev.pressed=pressed_
 Input.parse_input_event(ev)
func ticks(count_: int) -> void:
 for i in range(count_): await physics_frame
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var arena=load("res://scenes/CombatArena.tscn").instantiate()
 root.add_child(arena)
 await ticks(60)
 var p: Fighter=arena.player
 var e: Fighter=arena.enemy
 e.enabled=false
 e.position=Vector2(1100,580)
 p.position=Vector2(400,580)
 check(p.is_on_floor(),"arena ground")
 check(p.sprite.sprite_frames==load("res://resources/Samurai.tres"),"new sprite resource")
 mouse(true,MOUSE_BUTTON_LEFT)
 await ticks(4)
 check(p.state!="Attack" and p.charging,"press charges without early light")
 mouse(false,MOUSE_BUTTON_LEFT)
 await ticks(2)
 check(p.state=="Attack" and p.attack.damage==9,"short click light")
 await ticks(35)
 mouse(true,MOUSE_BUTTON_LEFT)
 await ticks(22)
 mouse(false,MOUSE_BUTTON_LEFT)
 await ticks(2)
 check(p.state=="Attack" and p.attack.damage==16,"long press heavy")
 await ticks(40)
 mouse(true,MOUSE_BUTTON_RIGHT)
 await ticks(2)
 check(p.state=="Guard" and p.guard_age<.16,"right mouse guard and parry window")
 e.position=p.position+Vector2(100,0)
 e.stats.posture=0
 p.receive(e,load("res://resources/Slash.tres"))
 check(e.stats.posture==34,"right mouse parry")
 await ticks(20)
 p.receive(e,load("res://resources/Slash.tres"))
 check(p.stats.posture>0,"held right mouse ordinary block")
 mouse(false,MOUSE_BUTTON_RIGHT)
 await ticks(8)
 e.position=p.position+Vector2(100,0)
 e.state="Idle"
 p.state="Idle"
 p.start_attack(load("res://resources/Light.tres"))
 await ticks(8)
 check(p.frozen>0 or e.stats.posture>34,"actual collision and hitstop")
 await ticks(25)
 check(e.knockback>0 or e.position.x>p.position.x+100,"knockback reaction")
 p.frozen=0
 p.state="Attack"
 p.attack=load("res://resources/Light.tres")
 p.timer=.21
 p.cooldown=0
 p.dodge_buffer=.12
 await ticks(2)
 check(p.state=="Dodge","dodge cancels attack recovery")
 print("RESULT failures=",errors)
 arena.queue_free()
 await process_frame
 quit(errors)

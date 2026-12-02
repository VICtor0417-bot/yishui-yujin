extends SceneTree
var failures:=0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var arena=load("res://scenes/OneStrikeArena.tscn").instantiate()
	root.add_child(arena)
	await physics_frame
	arena.set_physics_process(false)
	var p: Fighter=arena.player
	var q: Fighter=arena.enemy
	p.set_physics_process(false)
	for f in arena.foes: f.set_physics_process(false)
	arena.sound.stream=null
	arena.swing_sound.stream=null
	arena.update_focus(.2,true)
	check(Engine.time_scale<1 and arena.focus_charge<arena.FOCUS_SECONDS,"focus slows combat and costs real time")
	arena.update_focus(2,true)
	check(Engine.time_scale==1 and arena.focus_spent,"exhausted focus returns to full speed")
	arena.update_focus(.5,false)
	check(arena.focus_charge>0 and not arena.focus_spent,"release replenishes focus")
	p.position=Vector2(310,580)
	q.position=Vector2(430,580)
	await physics_frame
	arena.swing_at(arena.body_center(q))
	check(q.stats.health==1,"cover prevents clicking through")
	p.position.x=250
	q.position.x=540
	p.state="Idle"
	arena.swing_at(arena.body_center(q))
	check(q.stats.health==1,"out of range click misses")
	q.position.x=295
	await physics_frame
	p.state="Idle"
	arena.swing_at(Vector2.ZERO)
	check(q.stats.health==1,"empty click misses")
	q.state="Idle"
	q.start_attack(load("res://resources/Slash.tres"))
	q.timer=q.attack.windup-.04
	p.state="Idle"
	arena.swing_at(arena.body_center(q))
	check(q.state=="Recovery" and q.stats.health==1 and q.combo_left==0,"timed attack parries")
	arena._physics_process(.016)
	check(q.stats.health==1,"the same swing cannot kill after parrying")
	p.state="Idle"
	p.frozen=0
	p.state="Dodge"
	arena.cursor_world=arena.body_center(q)
	arena.click_remaining=.11
	arena._physics_process(.016)
	check(q.stats.health==1 and arena.click_remaining>0,"dash buffers the target click")
	p.state="Idle"
	arena._physics_process(.016)
	check(q.stats.health==0 and not arena.combat_over and arena.click_remaining==0,"buffered strike fires once after dash")
	arena.arrows.append({"position":arena.body_center(p)+Vector2(65,0),"direction":Vector2.LEFT})
	p.state="Idle"
	p.frozen=0
	arena.swing_at(Vector2.ZERO)
	check(arena.arrows.is_empty() and p.stats.health==1,"left click cuts nearby arrow")
	arena.arrows.append({"position":Vector2(420,535),"direction":Vector2.LEFT})
	arena._physics_process(.1)
	check(arena.arrows.is_empty() and p.stats.health==1,"cover stops incoming arrow")
	p.position.x=70
	var late: Fighter=arena.foes[1]
	late.position=Vector2(270,580)
	p.state="Idle"
	arena.swing_at(Vector2(510,525))
	check(late.stats.health==1,"swing starts outside blade reach")
	late.position.x=170
	p.timer=arena.slash.windup+arena.slash.active+.001
	arena._physics_process(.016)
	check(late.stats.health==1,"recovery cannot deal a late hit")
	p.state="Idle"
	late.position.x=270
	arena.swing_at(Vector2(510,525))
	late.position.x=170
	p.timer=arena.slash.windup+.025
	arena._physics_process(.016)
	check(late.stats.health==0,"swing hits an enemy entering the blade away from the cursor")
	arena.arrows.append({"position":arena.body_center(p)+Vector2(23,0),"direction":Vector2.LEFT})
	arena._physics_process(.05)
	check(p.stats.health==0 and arena.combat_over,"arrow hit defeats player immediately")
	arena.queue_free()
	await process_frame
	quit(failures)

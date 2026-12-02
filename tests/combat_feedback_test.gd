extends SceneTree

var failures:=0

func check(condition: bool, label: String) -> void:
 print(("PASS " if condition else "FAIL ")+label)
 if not condition: failures+=1

func _initialize() -> void:
 call_deferred("run")

func run() -> void:
 var arena=load("res://scenes/CombatArena.tscn").instantiate()
 root.add_child(arena)
 var qin: Fighter=arena.enemy
 var player: Fighter=arena.player
 qin.set_physics_process(false)
 player.set_physics_process(false)
 qin.position=Vector2(700,580)
 player.position=Vector2(598,580)
 player.facing=1
 qin.facing=-1
 qin.update_visual(0.0)
 player.update_visual(0.0)
 var light: AttackData=load("res://resources/Light.tres")
 check(qin.stats.health==180 and arena.duel_meter.fighter==qin,"top HUD tracks Qin's 180 HP")
 qin.state="Guard"
 qin.receive(player,light)
 check(qin.stats.health==180 and qin.stats.posture>0,"blocked hit adds posture without HP loss")
 var block_color: Color=arena.impact_fx.particles[-1].color
 qin.state="Idle"
 qin.receive(player,light)
 check(qin.stats.health==171 and arena.duel_meter.trail_delay>0,"clean hit damages HP and triggers trail")
 check(arena.impact_fx.particles[-1].color!=block_color,"clean hit and block have different particles")
 await create_timer(.045).timeout
 if "--capture" in OS.get_cmdline_user_args():
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://combat-review.png")
 await create_timer(.45).timeout
 check(arena.impact_fx.particles.is_empty() and arena.camera.offset==Vector2.ZERO,"particles expire and camera settles")
 check(arena.duel_meter.trailing_health<1.0,"delayed health strip settles toward actual HP")
 qin.stats.health=light.damage
 qin.receive(player,light)
 check(arena.combat_over and qin.state=="Defeated" and not player.enabled,"zero Qin HP ends duel as a victory")
 arena.sound.stop()
 arena.swing_sound.stop()
 await create_timer(.15).timeout
 arena.queue_free()
 await process_frame
 print("RESULT failures=",failures)
 quit(failures)

extends SceneTree

func _initialize() -> void:
 call_deferred("run")

func run() -> void:
 var arena = load("res://scenes/CombatArena.tscn").instantiate()
 root.add_child(arena)
 await physics_frame
 var qin: Fighter = arena.enemy
 var player: Fighter = arena.player
 qin.set_physics_process(false)
 player.set_physics_process(false)
 qin.position=Vector2(700,580)
 player.position=Vector2(600,580)
 arena.sound.stream=null
 arena.swing_sound.stream=null
 arena.use_blademaster=true
 arena.apply_blademaster()
 var frames := qin.sprite.sprite_frames
 var passed := qin.asset_preview and frames.get_frame_count("attack")==10
 for clip in ["idle","run","hurt"]:
  passed=passed and frames.has_animation(clip)
 qin.start_attack(load("res://resources/Slash.tres"))
 qin.timer=qin.attack.windup-.005
 qin.update_visual(0)
 passed=passed and qin.sprite.frame==0
 await physics_frame
 qin._physics_process(.016)
 passed=passed and qin.sprite.frame==1 and player.stats.health<100
 arena.use_blademaster=false
 arena.apply_blademaster()
 passed=passed and not qin.asset_preview and qin.sprite.frame==4
 print("Qin contact and restore: ", passed)
 arena.use_blademaster=true
 arena.apply_blademaster()
 arena.use_swordmaster=true
 arena.apply_swordmaster()
 passed=passed and qin.asset_preview and player.asset_preview
 passed=passed and player.sprite.sprite_frames.get_frame_count("attack")==11
 print("Both previews enabled: ", player.asset_preview, ", ", qin.asset_preview)
 qin.state="Idle"
 qin.update_visual(0)
 player.state="Idle"
 player.frozen=0
 player.start_attack(load("res://resources/Light.tres"))
 player.timer=player.attack.windup-.005
 player.update_visual(0)
 passed=passed and player.sprite.frame==4
 print("Swordmaster windup: ", player.sprite.frame)
 await physics_frame
 player._physics_process(.016)
 passed=passed and player.sprite.frame==5 and qin.stats.health==171
 print("Swordmaster contact: ", player.sprite.frame, ", Qin HP: ", qin.stats.health)
 if "--capture" in OS.get_cmdline_user_args():
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://wuxia-duel-preview.png")
 arena.use_swordmaster=false
 arena.apply_swordmaster()
 passed=passed and not player.asset_preview and qin.asset_preview and player.sprite.frame==4
 print("Swordmaster restore: ", player.sprite.frame, ", light step: ", player.light_step)
 arena.queue_free()
 await process_frame
 print("Swordmaster and Blademaster previews and damage frames: ", "PASS" if passed else "FAIL")
 quit(0 if passed else 1)

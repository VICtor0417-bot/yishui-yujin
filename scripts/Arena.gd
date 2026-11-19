extends Node2D
var player: Fighter
var enemy: Fighter
var hud: Label
var message: Label
var shake: float = 0
var impact: float = 0
var camera: Camera2D
var sparks: Array[Dictionary] = []
var sound: AudioStreamPlayer
var paused: bool = false
var combat_over: bool = false
var camera_kick: float = 0.0
var impact_origin: Vector2 = Vector2.ZERO
var impact_heavy: bool = false
func _ready() -> void:
 var font := SystemFont.new()
 font.font_names=PackedStringArray(["Microsoft YaHei"])
 ThemeDB.fallback_font=font
 var bindings := {"left":KEY_A,"right":KEY_D,"jump":KEY_SPACE,"dodge":KEY_SHIFT,"interact":KEY_E,"pause":KEY_ESCAPE,"restart":KEY_R}
 for action in bindings:
  if not InputMap.has_action(action): InputMap.add_action(action)
  InputMap.action_erase_events(action)
  var ev := InputEventKey.new()
  ev.physical_keycode=bindings[action]
  InputMap.action_add_event(action,ev)
 for action in ["strike","guard"]:
  if not InputMap.has_action(action): InputMap.add_action(action)
  InputMap.action_erase_events(action)
  var ev := InputEventMouseButton.new()
  ev.button_index=MOUSE_BUTTON_LEFT if action=="strike" else MOUSE_BUTTON_RIGHT
  InputMap.action_add_event(action,ev)
 var ground := StaticBody2D.new()
 var cs := CollisionShape2D.new()
 var rect := RectangleShape2D.new()
 rect.size=Vector2(1400,100)
 cs.shape=rect
 ground.position=Vector2(640,630)
 ground.add_child(cs)
 add_child(ground)
 player=preload("res://scenes/Player.tscn").instantiate()
 enemy=preload("res://scenes/QinWuyang.tscn").instantiate()
 player.position=Vector2(450,580)
 enemy.position=Vector2(800,580)
 add_child(player)
 add_child(enemy)
 player.target=enemy
 enemy.target=player
 for fighter in [player,enemy]:
  fighter.enabled=true
  fighter.stage=4
 enemy.facing=-1
 player.resolved.connect(feedback.bind(false))
 enemy.resolved.connect(feedback.bind(true))
 camera=Camera2D.new()
 camera.position=Vector2(640,360)
 add_child(camera)
 var layer := CanvasLayer.new()
 add_child(layer)
 hud=Label.new()
 hud.position=Vector2(40,25)
 hud.add_theme_font_size_override("font_size",22)
 layer.add_child(hud)
 message=Label.new()
 message.position=Vector2(40,650)
 message.add_theme_font_size_override("font_size",22)
 layer.add_child(message)
 sound=AudioStreamPlayer.new()
 sound.stream=preload("res://assets/clash.wav")
 add_child(sound)
func feedback(kind: String, from_enemy: bool) -> void:
 var struck: Fighter=enemy if from_enemy else player
 if kind=="down":
  combat_over=true
  player.enabled=false
  enemy.enabled=false
 message.text={"hit":"命中", "parry":"精准弹反！", "block":"格挡", "break":"破势 · 靠近按 E 制伏", "down":"倒地 · R 重试"}.get(kind,kind)
 if kind in ["hit","parry","block","break"]:
  impact_heavy=struck.last_hit_heavy
  sound.pitch_scale=1.45 if kind=="parry" else (.70 if impact_heavy else 1.05)
  sound.volume_db=-3 if kind=="parry" else (-5 if impact_heavy else -10)
  sound.play()
  shake=5 if kind=="parry" else (3.5 if impact_heavy else 1.4)
  camera_kick=struck.last_hit_direction*(6 if impact_heavy else 2.5)
  impact=.10 if impact_heavy else .055
  impact_origin=struck.position-Vector2(0,55)
  for i in range(24 if kind=="parry" else (18 if impact_heavy else 9)):
   sparks.append({"p":impact_origin,"v":Vector2(struck.last_hit_direction*randf_range(80,420),randf_range(-230,120)),"t":.24})
func _process(dt: float) -> void:
 if Input.is_action_just_pressed("restart"): get_tree().reload_current_scene()
 if Input.is_action_just_pressed("pause") and not combat_over:
  paused=not paused
  player.enabled=not paused
  enemy.enabled=not paused
 if enemy.state=="Stagger" and Input.is_action_just_pressed("interact") and player.position.distance_to(enemy.position)<180:
  combat_over=true
  enemy.state="Defeated"
  player.enabled=false
  enemy.enabled=false
  message.text="切磋获胜 · R 重新开始"
 shake=move_toward(shake,0,40*dt)
 camera_kick=move_toward(camera_kick,0,65*dt)
 camera.offset=Vector2(camera_kick+sin(Time.get_ticks_msec()*.12)*shake,cos(Time.get_ticks_msec()*.17)*shake*.45)
 impact=maxf(0,impact-dt)
 hud.text="荆轲  生命 %d  架势 %d       秦舞阳  架势 %d
左键短按轻击 / 按住 0.28 秒后松开重击   右键格挡/弹反
A D 移动   Space 跳跃   Shift 闪避   R 重置   Esc 暂停" % [player.stats.health,player.stats.posture,enemy.stats.posture]
 if player.charging: message.text="蓄力就绪 · 松开左键重击" if player.charge_time>=player.charge_threshold else "蓄力…"
 if paused: message.text="已暂停"
 for s in sparks:
  s.p+=s.v*dt
  s.t-=dt
 sparks=sparks.filter(func(s: Dictionary) -> bool: return s.t>0)
 queue_redraw()
func _draw() -> void:
 draw_rect(Rect2(0,0,1280,720),Color("151923"))
 draw_rect(Rect2(0,580,1280,140),Color("242936"))
 draw_line(Vector2(80,580),Vector2(1200,580),Color("707d95"),2)
 for x in range(80,1240,80): draw_line(Vector2(x,580),Vector2(x,588),Color("454d62"),1)
 if impact>0:
  draw_line(impact_origin-Vector2(18,28),impact_origin+Vector2(18,28),Color(1,.95,.8,impact*10),4 if impact_heavy else 2)
 for s in sparks: draw_line(s.p,s.p-s.v*.035,Color(1,.85,.5,s.t*4),2)
 for f in [player,enemy]:
  if f.state=="Attack" and f.timer>=f.attack.windup and f.timer<f.attack.windup+f.attack.active:
   var center: Vector2=f.position-Vector2(0,55)
   var angle: float=0 if f.facing>0 else PI
   draw_arc(center,f.attack.reach*.7,angle-.9,angle+.9,16,Color(1,.93,.7),5)
  if f.state=="Attack" and f.timer<f.attack.windup and f.enemy:
   draw_circle(f.position-Vector2(0,120),5,Color("ff6969"))

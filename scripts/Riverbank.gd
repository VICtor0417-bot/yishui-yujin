extends Node2D
const DIALOGUE = preload("res://scripts/DialogueManager.gd")
var player: Fighter
var enemy: Fighter
var tutorial: Node
var mode: String = "opening"
var resume_mode: String = "play"
var line: int = 0
var clock: float = 0
var ending_time: float = 0
var flash: float = 0
var notice: String = ""
var notice_time: float = 0
var ui: Label
var hint: Label
var dialogue: Label
var overlay: ColorRect
var menu: VBoxContainer
var sparks: Array[Dictionary] = []
var sound: AudioStreamPlayer
func label_at(pos: Vector2, size_: Vector2, font_size: int) -> Label:
 var l := Label.new()
 l.position=pos
 l.size=size_
 l.add_theme_font_size_override("font_size",font_size)
 l.add_theme_color_override("font_color",Color("e3dfcc"))
 l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 add_child(l)
 return l
func _ready() -> void:
 var font := SystemFont.new()
 font.font_names=PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC"])
 ThemeDB.fallback_font=font
 var bindings := {"left":KEY_A,"right":KEY_D,"jump":KEY_SPACE,"light":KEY_J,"heavy":KEY_K,"guard":KEY_L,"dodge":KEY_SHIFT,"interact":KEY_E,"advance":KEY_ENTER,"pause":KEY_ESCAPE}
 for action in bindings:
  InputMap.add_action(action)
  var ev := InputEventKey.new()
  ev.physical_keycode=bindings[action]
  InputMap.action_add_event(action,ev)
 var ground := StaticBody2D.new()
 var collision := CollisionShape2D.new()
 var shape := RectangleShape2D.new()
 shape.size=Vector2(1400,100)
 collision.shape=shape
 ground.position=Vector2(640,630)
 ground.add_child(collision)
 add_child(ground)
 player=preload("res://scenes/Player.tscn").instantiate()
 enemy=preload("res://scenes/QinWuyang.tscn").instantiate()
 player.position=Vector2(390,580)
 enemy.position=Vector2(890,580)
 add_child(player)
 add_child(enemy)
 enemy.facing=-1
 player.target=enemy
 enemy.target=player
 tutorial=preload("res://scripts/TutorialManager.gd").new()
 add_child(tutorial)
 player.resolved.connect(feedback.bind(false))
 enemy.resolved.connect(feedback.bind(true))
 var title := label_at(Vector2(50,24),Vector2(700,45),28)
 title.text="荆轲 · 易水余烬     /     公元前227年"
 ui=label_at(Vector2(50,88),Vector2(1180,50),18)
 hint=label_at(Vector2(50,152),Vector2(1180,55),22)
 dialogue=label_at(Vector2(80,616),Vector2(1120,96),23)
 sound=AudioStreamPlayer.new()
 sound.stream=preload("res://assets/clash.wav")
 add_child(sound)
 overlay=ColorRect.new()
 overlay.color=Color(0,0,0,0)
 overlay.size=Vector2(1280,720)
 overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(overlay)
 menu=VBoxContainer.new()
 menu.position=Vector2(490,390)
 menu.size=Vector2(300,140)
 add_child(menu)
 for text_ in ["重新开始","退出游戏"]:
  var b := Button.new()
  b.text=text_
  b.custom_minimum_size=Vector2(300,52)
  menu.add_child(b)
  if text_=="重新开始": b.pressed.connect(func() -> void: get_tree().reload_current_scene())
  else: b.pressed.connect(func() -> void: get_tree().quit())
 menu.hide()
func feedback(kind: String, from_enemy: bool) -> void:
 tutorial.event(kind,from_enemy)
 notice={"parry":"铮！精准弹反", "block":"守 · 格挡", "hit":"剑锋命中", "break":"破势！靠近按 E 收剑", "down":"切磋失利 · 按 E 重试"}.get(kind,kind)
 notice_time=1.2
 if kind=="parry": sound.play()
 var origin: Vector2 = (enemy.position+player.position)*.5-Vector2(0,65)
 for i in range(18): sparks.append({"p":origin,"v":Vector2(randf_range(-250,250),randf_range(-240,50)),"life":.45})
 if kind=="down": mode="down"
func _process(dt: float) -> void:
 if Input.is_action_just_pressed("pause") and mode not in ["complete","down"]:
  if mode=="pause": mode=resume_mode
  else:
   resume_mode=mode
   mode="pause"
 clock+=dt
 notice_time-=dt
 var interact := Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("advance")
 if mode in ["opening","ending"]:
  var lines: Array[String] = DIALOGUE.OPENING if mode=="opening" else DIALOGUE.ENDING
  dialogue.text=lines[line]+"   [E / Enter]"
  if interact:
   line+=1
   if line>=lines.size():
    line=0
    mode="play" if mode=="opening" else "fade"
 elif mode=="play":
  dialogue.text="J 轻击   K 重击   L 防御 / 弹反   Shift 闪避   Esc 暂停"
  if tutorial.stage==0 and player.moved>200 and player.jumped: tutorial.stage=1
  if tutorial.stage==4 and enemy.state=="Stagger" and interact and absf(player.position.x-enemy.position.x)<180:
   mode="finish"
   ending_time=0
   player.position=enemy.position-Vector2(88,0)
   player.facing=1
 elif mode=="finish":
  ending_time+=dt
  dialogue.text="剑锋停在咽喉之前。胜负已分，性命无损。"
  player.sprite.play("attack")
  player.sprite.pause()
  player.sprite.frame=10
  enemy.sprite.play("hurt")
  if ending_time>2.2:
   mode="ending"
   enemy.state="Defeated"
 elif mode=="fade":
  ending_time+=dt
  player.sprite.flip_h=true
  player.facing=-1
  dialogue.text="公元前227年，燕国易水。
壮士西行，前路未卜。"
  overlay.color.a=clampf((ending_time-4)/3,0,1)
  if ending_time>8:
   mode="complete"
   overlay.color.a=0
   menu.show()
   for child in get_children():
    if child is Label: child.hide()
 elif mode=="down":
  dialogue.text="切磋失利 · 按 E 重新开始"
  if interact: get_tree().reload_current_scene()
 player.enabled=mode=="play"
 enemy.enabled=mode=="play"
 player.stage=tutorial.stage
 enemy.stage=tutorial.stage
 hint.text="暂停 · Esc 继续" if mode=="pause" else tutorial.HINTS[tutorial.stage]
 if notice_time>0: hint.text+="   /   "+notice
 ui.text="荆轲  生命 %d / 100     架势 %d / 100                                  秦舞阳  架势 %d / 100" % [player.stats.health,player.stats.posture,enemy.stats.posture]
 if mode=="complete":
  hint.text=""
  dialogue.text=""
 for s in sparks:
  s.p+=s.v*dt
  s.life-=dt
 sparks=sparks.filter(func(s: Dictionary) -> bool: return s.life>0)
 queue_redraw()
func _draw() -> void:
 draw_rect(Rect2(0,0,1280,720),Color("172c34"))
 draw_circle(Vector2(1040,210),62,Color("b6b49a"))
 for k in range(3):
  var pts := PackedVector2Array([Vector2(0,460)])
  for x in range(0,1320,40): pts.append(Vector2(x,330+k*32+sin(x*.006+k*4)*45+cos(x*.013)*18))
  pts.append(Vector2(1280,520))
  draw_colored_polygon(pts,Color(.12+k*.025,.23+k*.025,.25+k*.025))
 draw_rect(Rect2(0,445,1280,135),Color("48686b"))
 for i in range(35):
  var x: float=fmod(i*117.0+clock*14,1280)
  var y: float=465+(i%6)*15
  draw_line(Vector2(x,y),Vector2(x+40+i%4*10,y),Color(.65,.74,.7,.19),1)
 draw_rect(Rect2(0,580,1280,140),Color("263533"))
 draw_line(Vector2(0,580),Vector2(1280,580),Color("a99b70"),3)
 for x in range(35,1280,73):
  draw_line(Vector2(x,580),Vector2(x-8,557),Color("797f62"),2)
  draw_line(Vector2(x,580),Vector2(x+5,548),Color("797f62"),2)
 draw_rect(Rect2(34,16,1212,194),Color(.025,.05,.06,.76))
 draw_rect(Rect2(50,126,300,5),Color("3f4847"))
 draw_rect(Rect2(50,126,3*player.stats.health,5),Color("b4c58b"))
 draw_rect(Rect2(50,138,3*player.stats.posture,5),Color("e4b36d"))
 draw_rect(Rect2(800,126,400,5),Color("3f4847"))
 draw_rect(Rect2(800,126,4*enemy.stats.posture,5),Color("e4b36d"))
 draw_rect(Rect2(50,607,1180,105),Color(.025,.05,.06,.9))
 for actor in [player,enemy]:
  if actor.state=="Attack":
   var c := Color("ffcd77") if actor.timer<actor.attack.windup else Color("fff3ca")
   draw_arc(actor.position+Vector2(0,-60),85,-1.4,1.4,20,c,3)
 for s in sparks: draw_line(s.p,s.p-s.v*.05,Color(1,.8,.3,s.life*2),2)
 if mode=="complete":
  draw_rect(Rect2(0,0,1280,720),Color.BLACK)
  draw_string(ThemeDB.fallback_font,Vector2(490,260),"教程完成",HORIZONTAL_ALIGNMENT_LEFT,-1,44,Color("d9be80"))
  draw_string(ThemeDB.fallback_font,Vector2(460,325),"《荆轲：易水余烬》",HORIZONTAL_ALIGNMENT_LEFT,-1,30)

class_name Fighter
extends CharacterBody2D
signal resolved(kind: String)
@export var enemy: bool = false
@export var charge_threshold: float = 0.28
var charge_time: float = 0.0
var charging: bool = false
var queued_attack: AttackData
var buffer_left: float = 0.0
var jump_buffer: float = 0.0
var dodge_buffer: float = 0.0
var knockback: float = 0.0
var flash_left: float = 0.0
var coyote: float = 0.0
var target: Fighter
var enabled: bool = false
var stage: int = 0
var facing: float = 1.0
var state: String = "Idle"
var timer: float = 0.0
var guard_age: float = 99.0
var frozen: float = 0.0
var invincible: float = 0.0
var cooldown: float = 0.0
var attack: AttackData
var struck: bool = false
var combo_left: int = 0
var ai_cycle: int = 0
var moved: float = 0.0
var jumped: bool = false
var stats: CombatStats
var sprite: AnimatedSprite2D
var hurtbox: Area2D
var hitbox: Area2D
func _ready() -> void:
 stats = CombatStats.new()
 add_child(stats)
 collision_layer = 2
 collision_mask = 1
 var shape := CollisionShape2D.new()
 var rect := RectangleShape2D.new()
 rect.size = Vector2(34, 90)
 shape.shape = rect
 shape.position.y = -45
 add_child(shape)
 hurtbox = Area2D.new()
 hurtbox.collision_layer = 4
 hurtbox.collision_mask = 0
 var hs := CollisionShape2D.new()
 hs.shape = rect
 hs.position.y = -45
 hurtbox.add_child(hs)
 add_child(hurtbox)
 hitbox = Area2D.new()
 hitbox.collision_layer = 0
 hitbox.collision_mask = 4
 var box := CollisionShape2D.new()
 var hr := RectangleShape2D.new()
 hr.size = Vector2(150, 80)
 box.shape = hr
 hitbox.add_child(box)
 add_child(hitbox)
 sprite = AnimatedSprite2D.new()
 sprite.sprite_frames = preload("res://resources/Samurai.tres")
 sprite.position.y = -56
 sprite.scale = Vector2(4,4)
 if enemy: sprite.modulate = Color(.95,.65,.55)
 sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 add_child(sprite)
# Capture edges before hitstop, so brief clicks are not lost between physics ticks.
func _input(event: InputEvent) -> void:
 if enemy or not enabled: return
 if event.is_action_pressed("strike") and not event.is_echo():
  charging=true
  charge_time=0
 if event.is_action_released("strike") and charging:
  charging=false
  queued_attack=preload("res://resources/Heavy.tres") if charge_time>=charge_threshold else preload("res://resources/Light.tres")
  buffer_left=.18
 if event.is_action_pressed("guard"):
  guard_age=0
  charging=false
  queued_attack=null
 if event.is_action_pressed("jump"): jump_buffer=.12
 if event.is_action_pressed("dodge"): dodge_buffer=.12
func reset_inputs() -> void:
 charging=false
 charge_time=0
 queued_attack=null
 buffer_left=0
 jump_buffer=0
 dodge_buffer=0
 guard_age=99
func start_attack(data: AttackData) -> void:
 if state in ["Attack", "Stagger", "Hurt", "Defeated", "Dodge"]: return
 attack = data
 state = "Attack"
 timer = 0.0
 struck = false
 facing = signf(target.position.x-position.x)
 if facing == 0: facing = 1
func _physics_process(dt: float) -> void:
 if not enabled:
  reset_inputs()
  return
 guard_age+=dt
 if charging: charge_time+=dt
 if frozen > 0:
  frozen -= dt
  return
 if not enabled: return
 buffer_left=maxf(0,buffer_left-dt)
 jump_buffer=maxf(0,jump_buffer-dt)
 dodge_buffer=maxf(0,dodge_buffer-dt)
 flash_left=maxf(0,flash_left-dt)
 coyote=.10 if is_on_floor() else maxf(0,coyote-dt)
 if not enemy and state not in ["Hurt","Stagger","Defeated","Dodge"]:
  if dodge_buffer>0 and cooldown<=0 and (state!="Attack" or timer>attack.windup+attack.active):
   state="Dodge"
   timer=0
   dodge_buffer=0
   invincible=.20
   cooldown=.43
   charging=false
  elif state=="Attack" and timer>attack.windup+attack.active+.05 and Input.is_action_pressed("guard"):
   state="Guard"
 invincible = maxf(0, invincible-dt)
 cooldown -= dt
 timer += dt
 if state != "Stagger": stats.recover(dt)
 velocity.x = 0
 if state == "Defeated": return
 if state in ["Hurt", "Stagger", "Dodge"]:
  if state == "Dodge": velocity.x = facing * 720
  if timer > (2.8 if state == "Stagger" else (.20 if state=="Dodge" else .18)):
   if state == "Stagger": stats.posture = 25
   state = "Recovery"
   timer = 0
 elif state == "Attack":
  if not enemy and timer < attack.windup+attack.active:
   velocity.x=facing*(170 if attack.damage<15 else 250)
  if timer >= attack.windup and not struck:
   struck = true
   hitbox.position = Vector2(facing * attack.reach * .5, -45)
   (hitbox.get_child(0).shape as RectangleShape2D).size.x = attack.reach
   # Shape query uses the same physical hurtbox layer, once per swing.
   var query := PhysicsShapeQueryParameters2D.new()
   query.shape = hitbox.get_child(0).shape
   query.transform = Transform2D(0, global_position + hitbox.position)
   query.collision_mask = 4
   query.collide_with_areas = true
   query.collide_with_bodies = false
   for result in get_world_2d().direct_space_state.intersect_shape(query):
    if result.collider == target.hurtbox: target.receive(self, attack)
  if timer >= attack.windup + attack.active + attack.recovery:
   state = "Recovery"
   timer = 0
   cooldown = .6
   if combo_left > 0:
    combo_left -= 1
    start_attack(preload("res://resources/Combo.tres"))
 elif enemy: ai_step()
 else: player_step(dt)
 velocity.x += knockback
 knockback=move_toward(knockback,0,1800*dt)
 velocity.y += 1500 * dt
 move_and_slide()
 position.x = clampf(position.x, 90, 1190)
 sprite.flip_h = facing < 0
 var anim := "idle"
 if absf(velocity.x)>1: anim="run"
 if not is_on_floor(): anim="jump"
 if state=="Attack": anim="attack" if attack.damage<15 else "skill"
 if state in ["Hurt","Stagger"]: anim="hurt"
 if sprite.animation!=anim: sprite.play(anim)
 if state=="Attack":
  sprite.pause()
  # Frame 2 is the blade extension: sync impact to configured windup.
  var phase: float = timer / maxf(.01,attack.windup)
  var index: int = mini(1,int(phase*2))
  if timer>=attack.windup:
   index=2+mini(5,int((timer-attack.windup)/maxf(.01,attack.active+attack.recovery)*6))
  sprite.frame=index
 elif state=="Guard" or charging:
  sprite.play("attack")
  sprite.pause()
  sprite.frame=0 if charging else 1
 elif not sprite.is_playing(): sprite.play(anim)
 sprite.self_modulate = Color(3,3,3) if flash_left>0 else Color.WHITE
func player_step(_dt: float) -> void:
 var axis := Input.get_axis("left","right")
 state="Idle"
 if axis!=0: facing=signf(axis)
 if Input.is_action_pressed("guard"):
  state="Guard"
  velocity.x=axis*90
 else:
  velocity.x=axis*(150 if charging else 330)
 moved+=absf(velocity.x)*_dt
 if jump_buffer>0 and coyote>0:
  velocity.y=-580
  jump_buffer=0
  coyote=0
  jumped=true
 if stage>=1 and buffer_left>0 and queued_attack!=null and state!="Guard":
  var next: AttackData=queued_attack
  queued_attack=null
  buffer_left=0
  start_attack(next)
func ai_step() -> void:
 facing=signf(target.position.x-position.x)
 if stage<2:
  state="Guard" if stage==1 else "Idle"
  return
 if absf(target.position.x-position.x)>125:
  state="Approach"
  velocity.x=facing*135
 elif cooldown<=0:
  ai_cycle+=1
  var data: AttackData = preload("res://resources/Slash.tres")
  if stage==4:
   if ai_cycle%3==1: data=preload("res://resources/Thrust.tres")
   if ai_cycle%3==2:
    data=preload("res://resources/Combo.tres")
    combo_left=1
  start_attack(data)
func receive(source: Fighter, data: AttackData) -> void:
 if invincible>0 or state in ["Defeated","Stagger"]: return
 var front: bool = (source.position.x-position.x)*facing>=0
 if state=="Guard" and front:
  if not enemy and guard_age <= stats.parry_window:
   source.state="Recovery"
   source.timer=0
   source.cooldown=.7
   if source.stats.pressure(stats.parry_pressure): source.break_posture()
   frozen=.07
   source.frozen=.07
   resolved.emit("parry")
  else:
   if stats.pressure(data.pressure): break_posture()
   frozen=.035
   source.frozen=.035
   resolved.emit("hit" if enemy and stage==1 else "block")
  return
 flash_left=.10
 frozen=.055 if data.damage<15 else .085
 source.frozen=frozen
 knockback=source.facing*(150 if data.damage<15 else 300)
 if enemy:
  if stats.pressure(data.pressure): break_posture()
 else:
  stats.health=maxf(0,stats.health-data.damage)
 if state!="Stagger":
  state="Hurt"
  timer=0
 resolved.emit("hit")
 if stats.health<=0:
  state="Defeated"
  resolved.emit("down")
func break_posture() -> void:
 state="Stagger"
 timer=0
 resolved.emit("break")

class_name Fighter
extends CharacterBody2D
signal resolved(kind: String)
signal swung(heavy: bool)
@export var enemy: bool = false
@export var charge_threshold: float = 0.28
@export var jump_speed: float = 780.0
@export var rise_gravity: float = 1650.0
@export var fall_gravity: float = 2350.0
var charge_time: float = 0.0
var charging: bool = false
var pending_strikes: Array[AttackData] = []
var light_step: int = 0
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
var hit_targets: Array[int] = []
var visual_time: float = 0.0
var swing_index: int = 0
var combo_gap: float = 0.0
var swing_sound_played: bool = false
var last_hit_heavy: bool = false
var last_hit_direction: float = 1.0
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
 sprite.sprite_frames = preload("res://resources/MartialHero3.tres")
 sprite.position = Vector2(-15,-57)
 sprite.scale = Vector2(3,3)
 if enemy: sprite.modulate = Color(.95,.65,.55)
 sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 sprite.speed_scale=0.0 # Only the combat clock advances frames.
 add_child(sprite)
# Capture edges before hitstop, so brief clicks are not lost between physics ticks.
func _input(event: InputEvent) -> void:
 if enemy or not enabled or state in ["Hurt","Stagger","Defeated"]: return
 if event.is_action_pressed("strike") and not event.is_echo():
  charging=true
  charge_time=0
  if state!="Attack": update_visual(0.0)
 if event.is_action_released("strike") and charging:
  charging=false
  var request: AttackData=preload("res://resources/Heavy.tres") if charge_time>=charge_threshold else preload("res://resources/Light.tres")
  if queued_attack==null: queued_attack=request
  elif pending_strikes.size()<1: pending_strikes.append(request)
  buffer_left=.55
 if event.is_action_pressed("guard"):
  guard_age=0
  charging=false
  queued_attack=null
  pending_strikes.clear()
 if event.is_action_pressed("jump"): jump_buffer=.12
 if event.is_action_released("jump") and velocity.y < -300:
  velocity.y=-300
 if event.is_action_pressed("dodge"): dodge_buffer=.12
func reset_inputs() -> void:
 pending_strikes.clear()
 light_step=0
 charging=false
 charge_time=0
 queued_attack=null
 buffer_left=0
 jump_buffer=0
 dodge_buffer=0
 guard_age=99
func start_attack(data: AttackData) -> void:
 if state in ["Attack", "Stagger", "Hurt", "Defeated", "Dodge"]: return
 if combo_gap>.45:
  swing_index=0
  light_step=0
 if not enemy and data==preload("res://resources/Light.tres"):
  light_step=light_step%3+1
  if light_step==2: data=preload("res://resources/Light2.tres")
  elif light_step==3: data=preload("res://resources/Light3.tres")
 elif not enemy: light_step=0
 swing_index+=1
 combo_gap=0
 swing_sound_played=false
 attack = data
 state = "Attack"
 timer = 0.0
 struck = false
 hit_targets.clear()
 # Aim within nearby engagement range; distant targets do not flip the player.
 if enemy or absf(target.position.x-position.x)<220:
  facing=1.0 if target.position.x>=position.x else -1.0
func consume_strike() -> AttackData:
 var next: AttackData=queued_attack
 queued_attack=pending_strikes.pop_front() if not pending_strikes.is_empty() else null
 buffer_left=.55 if queued_attack!=null else 0.0
 return next
func _physics_process(dt: float) -> void:
 if not enabled:
  reset_inputs()
  return
 if frozen > 0:
  var stopped: float=minf(frozen,dt)
  frozen-=stopped
  dt-=stopped
  if dt<=0: return
 if state!="Attack": combo_gap+=dt
 guard_age+=dt
 if charging: charge_time+=dt
 buffer_left=maxf(0,buffer_left-dt)
 if buffer_left<=0:
  queued_attack=null
  pending_strikes.clear()
 jump_buffer=maxf(0,jump_buffer-dt)
 dodge_buffer=maxf(0,dodge_buffer-dt)
 flash_left=maxf(0,flash_left-dt)
 coyote=.10 if is_on_floor() else maxf(0,coyote-dt)
 if not enemy and state not in ["Hurt","Stagger","Defeated","Dodge"]:
  var active_end: float = attack.windup+attack.active if state=="Attack" else 0.0
  # Defensive actions win over a queued strike; no extra swing after cancelling.
  if dodge_buffer>0 and cooldown<=0 and (state!="Attack" or timer>=active_end+attack.dodge_after):
   var axis: float=Input.get_axis("left","right")
   if axis!=0: facing=signf(axis)
   state="Dodge"
   timer=0
   dodge_buffer=0
   invincible=.20
   cooldown=.43
   charging=false
   queued_attack=null
   pending_strikes.clear()
   light_step=0
   buffer_left=0
  elif state=="Attack" and timer>=active_end+attack.guard_after and Input.is_action_pressed("guard"):
   state="Guard"
   queued_attack=null
   pending_strikes.clear()
   light_step=0
   buffer_left=0
  elif state=="Attack" and timer>=active_end+attack.combo_after and buffer_left>0 and queued_attack!=null:
   var next: AttackData=consume_strike()
   state="Recovery"
   start_attack(next)
 invincible = maxf(0, invincible-dt)
 cooldown -= dt
 timer += dt
 if state != "Stagger": stats.recover(dt)
 velocity.x = 0
 if state == "Defeated": return
 if state in ["Hurt", "Stagger", "Dodge"]:
  if state == "Dodge": velocity.x = facing * lerpf(850,380,clampf(timer/.20,0,1))
  if timer > (2.8 if state == "Stagger" else (.20 if state=="Dodge" else .18)):
   if state == "Stagger": stats.posture = 25
   state = "Recovery"
   timer = 0
 elif state == "Attack":
  if not swing_sound_played and timer>=attack.windup:
   swing_sound_played=true
   swung.emit(attack.damage>=15)
  if not enemy:
   if timer>=attack.windup and timer<attack.windup+attack.active:
    # Approach only until sword distance; repeated hits never push through the dummy.
    var gap: float=(target.position.x-position.x)*facing
    if gap>82:
     velocity.x=facing*minf((gap-82)/maxf(dt,.001),240 if attack.damage<15 else 340)
   elif timer>=attack.windup+attack.active:
    velocity.x=Input.get_axis("left","right")*210
  if timer >= attack.windup and timer < attack.windup+attack.active:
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
    var victim: Area2D=result.collider
    var id: int=victim.get_instance_id()
    if victim == target.hurtbox and not hit_targets.has(id):
     hit_targets.append(id)
     struck=true
     target.receive(self, attack)
  if timer >= attack.windup + attack.active + attack.recovery:
   state = "Recovery"
   timer = 0
   if enemy: cooldown = .32
   if combo_left > 0:
    combo_left -= 1
    start_attack(preload("res://resources/Combo.tres"))
 elif enemy: ai_step()
 else: player_step(dt)
 velocity.x += knockback
 knockback=move_toward(knockback,0,1800*dt)
 velocity.y += (rise_gravity if velocity.y<0 else fall_gravity) * dt
 move_and_slide()
 position.x = clampf(position.x, 90, 1190)
 update_visual(dt)
func update_visual(dt: float) -> void:
 visual_time+=dt
 sprite.flip_h=facing<0
 sprite.position.x=-15*facing
 var anim: String="idle"
 if absf(velocity.x)>1: anim="run"
 if not is_on_floor(): anim="jump" if velocity.y<0 else "fall"
 if state=="Attack":
  if not enemy and light_step>0: anim=["attack","attack2","skill"][light_step-1]
  else: anim=("attack" if swing_index%2==1 else "attack2") if attack.damage<15 else "skill"
 if state in ["Hurt","Stagger"]: anim="hurt"
 if state=="Guard" or (charging and state!="Attack"): anim="attack"
 if sprite.animation!=anim:
  sprite.animation=anim
  visual_time=0
 var count_: int=sprite.sprite_frames.get_frame_count(anim)
 var frame_: int=0
 if state=="Attack":
  if timer<attack.windup: frame_=mini(1,int(timer/maxf(.01,attack.windup)*2))
  elif timer<attack.windup+attack.active:
   frame_=2+mini(1,int((timer-attack.windup)/maxf(.01,attack.active)*2))
  else:
   frame_=4+mini(count_-5,int((timer-attack.windup-attack.active)/maxf(.01,attack.recovery)*(count_-4)))
 elif state=="Guard": frame_=1
 elif charging:
  frame_=1 if charge_time>=charge_threshold else 0
 elif sprite.sprite_frames.get_animation_loop(anim):
  frame_=int(visual_time*sprite.sprite_frames.get_animation_speed(anim))%count_
 else: frame_=mini(count_-1,int(visual_time*sprite.sprite_frames.get_animation_speed(anim)))
 sprite.frame=clampi(frame_,0,count_-1)
 sprite.self_modulate=Color(3,3,3) if flash_left>0 else (Color(1.4,1.2,.8) if charging and charge_time>=charge_threshold else Color.WHITE)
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
  velocity.y=-jump_speed
  jump_buffer=0
  coyote=0
  jumped=true
 if stage>=1 and buffer_left>0 and queued_attack!=null and state!="Guard":
  var next: AttackData=consume_strike()
  start_attack(next)
func ai_step() -> void:
 facing=signf(target.position.x-position.x)
 if stage<2:
  state="Guard" if stage==1 else "Idle"
  return
 if cooldown>0:
  state="Guard" if cooldown<.22 else "Recovery"
  return
 if absf(target.position.x-position.x)>125:
  state="Approach"
  velocity.x=facing*200
 elif cooldown<=0:
  ai_cycle+=1
  var data: AttackData = preload("res://resources/Slash.tres")
  if stage==4:
   if ai_cycle%3==1: data=preload("res://resources/Thrust.tres")
   if ai_cycle%3==2:
    data=preload("res://resources/Combo.tres")
    combo_left=2
  start_attack(data)
func receive(source: Fighter, data: AttackData) -> void:
 if invincible>0 or state in ["Defeated","Stagger"]: return
 last_hit_heavy=data.damage>=15
 last_hit_direction=source.facing
 var front: bool = (source.position.x-position.x)*facing>=0
 if state=="Guard" and front:
  if not enemy and guard_age <= stats.parry_window:
   source.state="Recovery"
   source.timer=0
   source.cooldown=.7
   source.combo_left=0
   if source.stats.pressure(stats.parry_pressure): source.break_posture()
   frozen=.07
   source.frozen=.07
   source.update_visual(0.0)
   update_visual(0.0)
   resolved.emit("parry")
  else:
   if stats.pressure(data.pressure): break_posture()
   frozen=.035
   source.frozen=.035
   resolved.emit("hit" if enemy and stage==1 else "block")
  return
 flash_left=.10
 frozen=data.hitstop
 source.frozen=frozen
 knockback=source.facing*data.knockback_force
 charging=false
 queued_attack=null
 pending_strikes.clear()
 light_step=0
 buffer_left=0
 update_visual(0.0)
 if enemy:
  if stats.pressure(data.pressure): break_posture()
 else:
  stats.health=maxf(0,stats.health-data.damage)
 if state!="Stagger":
  state="Hurt"
  timer=0
 update_visual(0.0)
 resolved.emit("hit")
 if stats.health<=0:
  state="Defeated"
  resolved.emit("down")
func break_posture() -> void:
 state="Stagger"
 timer=0
 reset_inputs()
 resolved.emit("break")

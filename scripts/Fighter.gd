class_name Fighter
extends CharacterBody2D
signal resolved(kind: String)
@export var enemy: bool = false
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
 sprite.sprite_frames = preload("res://resources/Swordsman.tres")
 sprite.position.y = -77
 sprite.scale = Vector2(.8,.8)
 if enemy: sprite.modulate = Color(.95,.65,.55)
 add_child(sprite)
func start_attack(data: AttackData) -> void:
 if state in ["Attack", "Stagger", "Hurt", "Defeated", "Dodge"]: return
 attack = data
 state = "Attack"
 timer = 0.0
 struck = false
 facing = signf(target.position.x-position.x)
 if facing == 0: facing = 1
func _physics_process(dt: float) -> void:
 if frozen > 0:
  frozen -= dt
  return
 if not enabled: return
 invincible = maxf(0, invincible-dt)
 cooldown -= dt
 timer += dt
 if state != "Stagger": stats.recover(dt)
 velocity.x = 0
 if state == "Defeated": return
 if state in ["Hurt", "Stagger", "Dodge"]:
  if state == "Dodge": velocity.x = facing * 560
  if timer > (2.8 if state == "Stagger" else .35):
   if state == "Stagger": stats.posture = 25
   state = "Recovery"
   timer = 0
 elif state == "Attack":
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
 velocity.y += 1500 * dt
 move_and_slide()
 position.x = clampf(position.x, 90, 1190)
 sprite.flip_h = facing < 0
 var anim := "idle"
 if absf(velocity.x)>1: anim="run"
 if not is_on_floor(): anim="jump"
 if state=="Attack": anim="attack" if attack.damage<15 else "skill"
 if state in ["Hurt","Stagger"]: anim="hurt"
 sprite.play(anim)
 if state=="Guard":
  sprite.play("attack")
  sprite.pause()
  sprite.frame=3
 sprite.self_modulate = Color(3,2,1) if state=="Attack" and timer<attack.windup else Color.WHITE
func player_step(dt: float) -> void:
 var axis := Input.get_axis("left","right")
 if Input.is_action_just_pressed("guard"): guard_age = 0
 else: guard_age += dt
 if Input.is_action_pressed("guard"):
  state="Guard"
  return
 state="Idle"
 velocity.x=axis*290
 moved += absf(velocity.x)*dt
 if axis != 0: facing=signf(axis)
 if Input.is_action_just_pressed("jump") and is_on_floor():
  velocity.y=-580
  jumped=true
 if Input.is_action_just_pressed("dodge") and cooldown<=0:
  state="Dodge"
  timer=0
  invincible=.3
  cooldown=.6
 if stage>=1:
  if Input.is_action_just_pressed("light"): start_attack(preload("res://resources/Light.tres"))
  if Input.is_action_just_pressed("heavy"): start_attack(preload("res://resources/Heavy.tres"))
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
   resolved.emit("hit" if enemy and stage==1 else "block")
  return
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

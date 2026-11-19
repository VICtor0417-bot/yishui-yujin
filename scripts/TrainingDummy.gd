extends Fighter
var hits: int = 0
var total_damage: float = 0
var recoil: float = 0
var recoil_speed: float = 0
func _ready() -> void:
 super._ready()
 sprite.hide()
 enemy=true
 state="Idle"
func _physics_process(dt: float) -> void:
 if not enabled: return
 recoil_speed+=(-recoil*160-recoil_speed*17)*dt
 recoil+=recoil_speed*dt
 flash_left=maxf(0,flash_left-dt)
 queue_redraw()
func receive(source: Fighter, data: AttackData) -> void:
 hits+=1
 total_damage+=data.damage
 last_hit_heavy=data.damage>=15
 last_hit_direction=source.facing
 recoil_speed=clampf(recoil_speed+source.facing*(3.8 if last_hit_heavy else 2.2),-5,5)
 source.frozen=data.hitstop
 flash_left=.09
 resolved.emit("hit")
 queue_redraw()
func _draw() -> void:
 draw_rect(Rect2(-43,-10,86,10),Color("514033"))
 draw_set_transform(Vector2.ZERO,recoil)
 var wood: Color=Color("e2bc80") if flash_left>0 else Color("9f7046")
 draw_rect(Rect2(-14,-130,28,125),wood)
 draw_rect(Rect2(-53,-88,106,15),Color("765339"))
 draw_rect(Rect2(-25,-115,50,70),wood)
 for y in range(-110,-44,9): draw_line(Vector2(-25,y),Vector2(25,y),Color("d3b282"),3)
 draw_circle(Vector2(0,-80),17,Color("633c30"))
 draw_circle(Vector2(0,-80),11,Color("b98a52"))
 draw_circle(Vector2(0,-80),4,Color("633c30"))
 draw_set_transform(Vector2.ZERO)

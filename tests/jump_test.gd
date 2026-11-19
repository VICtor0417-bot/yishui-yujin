extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var a=load("res://scenes/CombatArena.tscn").instantiate()
 root.add_child(a)
 for i in range(30): await physics_frame
 var p: Fighter=a.player
 var heights: Array[float]=[]
 for short_press in [false,true]:
  var floor_y: float=p.position.y
  p.jump_buffer=.12
  var top: float=floor_y
  for i in range(65):
   if short_press and i==5:
    var ev:=InputEventKey.new()
    ev.physical_keycode=KEY_SPACE
    ev.pressed=false
    p._input(ev)
   await physics_frame
   top=minf(top,p.position.y)
  heights.append(floor_y-top)
 print("Full jump height=",heights[0]," short jump height=",heights[1])
 var ok: bool=heights[0]>170 and heights[0]<195 and heights[1]>55 and heights[1]<130 and p.is_on_floor()
 print("PASS variable jump height and landing" if ok else "FAIL jump")
 a.queue_free()
 await process_frame
 quit(0 if ok else 1)

extends SceneTree
func _initialize():
 call_deferred("check")
func check():
 var w=load("res://main.tscn").instantiate()
 root.add_child(w)
 await process_frame
 for k in 5:
  w.viewpoint(k)
  assert(w.valid(w.pos))
  await process_frame
  assert(w.pos.is_finite())
 w.viewpoint(2)
 await process_frame
 for key in [KEY_E,KEY_T,KEY_T,KEY_R,KEY_R,KEY_Y,KEY_H,KEY_M,KEY_SPACE]:
  var e=InputEventKey.new()
  e.physical_keycode=key
  e.pressed=true
  w._input(e)
  await process_frame
 assert(w.discovered and w.clock==2 and w.grown and w.cycle)
 for x in range(16,42):
  assert(w.valid(Vector3(x,0,4)))
 for z in range(-50,31):
  assert(w.valid(Vector3(w.path(z),0,z)))
 w.grown=false
 assert(not w.valid(Vector3(w.bank(4),0,4)))
 for z in range(-50,31):
  assert(w.valid(Vector3(w.path(z),0,z)))
 print("PASS: views, input, path, bridge")
 quit()

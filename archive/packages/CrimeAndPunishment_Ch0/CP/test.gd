extends SceneTree
var g
var branch
func _initialize():
 run.call_deferred()
func clear_text():
 for j in 35:
  if g.mode=="talk":
   if g.FACE.get_string_size(g.lines[0].split("|")[-1],HORIZONTAL_ALIGNMENT_LEFT,-1,25).x > 1070: print("OVERFLOW ",g.lines[0])
   g.advance()
  elif g.mode=="choice":
   g.cursor = (branch>>["door","water","pawn","end"].find(g.choice))&1
   g.advance()
  else: return
func reach(spot):
 var dest = g.SPOTS[g.stage][spot][0]*g.WIDTH[g.stage]
 for j in 450:
  if absf(g.x-dest)<9: break
  g.move_player(signf(dest-g.x),.02)
  clear_text()
 assert(g.nearest()==spot)
 g.advance()
 clear_text()
func run():
 for i in 16:
  branch=i
  g=load("res://main.tscn").instantiate()
  root.add_child(g)
  g.advance()
  clear_text()
  reach(4)
  assert(g.stage==0)
  for k in [0,1,2,3,4,1,1,2,1,2,0,2,1,0]:
   reach(k)
   await process_frame
  assert(g.mode=="finish")
  assert(g.honest==((i&1)==0) and g.counted==((i&2)==0) and g.memory==((i&4)!=0))
  print("PASS ",i)
  g.free()
 await create_timer(.5).timeout
 quit()

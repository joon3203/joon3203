extends SceneTree
var g
func _initialize():call_deferred("run")
func run():
 g=load("res://uruk.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.testing=true
 await process_frame
 g.start(false)
 var visits={}
 var ticks=0
 var deaths=0
 while ticks<90000:
  ticks+=1
  if ticks%100==0 or g.state!="play":
   g.queue_redraw()
   await process_frame
  if g.state=="dead":
   print("DEATH ",g.ch," ",g.part)
   deaths+=1
   if deaths>5:break
   g.next()
  elif g.state=="end":
   print("END ",ticks/60.,"s ",visits.size()," areas")
   break
  elif g.state=="story":g.next()
  elif g.state=="gift":
   g.sel=1 if g.ch%3!=1 else 0
   g.next()
  elif g.state=="play":
   if not visits.has([g.ch,g.part]):
    visits[[g.ch,g.part]]=1
    print("Area ",g.ch," ",g.part)
   var d=1
   var attack=false
   if g.mobs.size():
    var m=g.mobs[0]
    for other in g.mobs:
     if absf(other.x-g.x)<absf(m.x-g.x):m=other
    var dx=m.x-g.x
    d=signi(roundi(dx))
    if absf(dx)<67:
     attack=true
     if absf(dx)<45 and d==g.face:d=0
     if g.power==100:g.burst()
    if m.mode=="warn" and m.timer<.08 and absf(dx)<116:g.roll()
   else:
    if g.x>g.limit-100:g.next();continue
    for a in g.spikes:
     if a-g.x>60 and a-g.x<89:g.buffer=.1
   g.step(1./60.,d,attack)
 print(g.state," ",g.x," ",g.y)
 var result=g.state=="end" and visits.size()==24
 g.free()
 quit(0 if result else 1)

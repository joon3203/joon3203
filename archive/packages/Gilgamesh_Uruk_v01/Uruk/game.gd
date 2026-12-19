extends Node2D
const E=preload("res://epic.gd")
const BG=[preload("res://57f3.png"),preload("res://814d.png")]
const HERO=preload("res://ba50.png")
const MOB=preload("res://c251.png")
const FONT=preload("res://Uruk.otf")
const GOLD=Color("ffcf65")
const LIT=Color("fff4ce")
const BLUE=Color("58ebee")
const RED=Color("ff5948")
const INK=Color("10132b")
const G=297.
const FILE="user://uruk_v1.cfg"
const FOES=[[6,1,6],[1,7,4],[5,1,4],[7,2,5],[6,3,1],[4,6,8],[7,5,4],[8,6,7]]
const THEMES=["af5937","81413d","ab5253","32604d","673151","353764","216694","263966"]
const BONUS=["생명   + 24","주먹의 힘   + 3","태양의 기운   + 6"]
var state="title"
var ch=0
var part=0
var notes=0
var perks=[0,0,0]
var hp=120
var power=0
var x=80.
var y=G
var vy=0.
var face=1
var cam=0.
var limit=2000.
var walk=false
var t=0.
var hit=0.
var dodge=0.
var lock=0.
var cooldown=0.
var swing=0.
var chain=0
var chain_time=0.
var flash=0.
var shake=0.
var stop=0.
var buddy=0.
var bx=25.
var palside=1
var friend_hit=0.
var mobs=[]
var waves=[]
var motes=[]
var ledges=[]
var spikes=[]
var text=[]
var then=""
var sel=0
var previous=""
var progress=0
var ceiling=0.
var relic=Vector2.ZERO
var rush=false
var elapsed=0.
var best=0.
var shots=[]
var stage_fx=0.
var sound=true
var dry=false
var testing=false
var music=AudioStreamPlayer.new()
var msg=""
var delay=0.
var saved=false
var journal=0
var title_cursor=0
var hurt=0.
var since=0.
var buffer=0.
var audio={"hit":preload("res://hit.wav"),"dash":preload("res://dash.wav"),"get":preload("res://get.wav"),"boom":preload("res://boom.wav")}
func _ready():
 dry=DisplayServer.get_name()=="headless"
 add_child(music)
 saved=FileAccess.file_exists(FILE)
 if FileAccess.file_exists("user://rush.txt"):best=float(FileAccess.get_file_as_string("user://rush.txt"))
 if not dry: score(0)
func score(n):
 if dry:return
 music.stream=[preload("res://city.wav"),preload("res://wood.wav"),preload("res://night.wav")][n]
 music.volume_db=-14
 if not music.finished.is_connected(loop_music):music.finished.connect(loop_music)
 music.play()
func loop_music():
 music.play()
func sfx(id,rate=1.):
 if dry:return
 var a=AudioStreamPlayer.new()
 add_child(a)
 a.stream=audio[id]
 a.volume_db=-10
 a.pitch_scale=rate
 a.finished.connect(a.queue_free)
 a.play()
func save_game():
 if testing or rush:return
 var c=ConfigFile.new()
 c.set_value("epic","path",[ch,part,notes,perks])
 saved=c.save(FILE)==OK
func start(resume):
 rush=false
 ch=0
 part=0
 notes=0
 perks=[0,0,0]
 if resume:
  var c=ConfigFile.new()
  if c.load(FILE)==OK:
   var v=c.get_value("epic","path")
   if v is Array and v.size()==4:
    ch=v[0]
    part=v[1]
    notes=v[2]
    perks=v[3]
 load_area()
func life():return 120+24*perks[0]
func ally():return ch in [1,2,3,4]
func found():return (notes & (1<<ch))!=0
func tell(a,action="play"):
 text=a.duplicate()
 state="story"
 then=action
func gauntlet():
 rush=true
 elapsed=0
 ch=0
 part=2
 notes=0
 perks=[2,3,1]
 hp=life()
 load_area()
func load_area():
 shots.clear()
 stage_fx=1.8
 if ch==8:
  ch=7
  part=2
  ending()
  return
 state="play"
 hp=mini(life(),hp+35) if rush else life()
 power=30
 x=76.
 bx=12.
 cam=0
 face=1
 y=G
 vy=0
 for k in ["hit","dodge","lock","cooldown","swing","chain_time","flash","shake","stop","buddy","friend_hit","delay","hurt","since","buffer"]:set(k,0.)
 chain=0
 walk=false
 mobs.clear()
 motes.clear()
 waves.clear()
 ledges.clear()
 spikes.clear()
 progress=0
 ceiling=0
 limit=940 if part==2 else 2120+ch*86+part*270
 if part==2:
  spawn(E.BOSS[ch],645,true)
  ceiling=limit
  if not rush:tell(E.BEFORE[ch])
 else:
  var offset=(ch*3+part)%5
  for i in 3+part:
   var pos=335+i*(limit-630)/(2+part)
   waves.append(pos)
   var n=55+((i+offset)%3)*17
   ledges.append(Vector3(pos-50,n,115))
   if i<2+part and ch+part>0:spikes.append(pos+220)
  relic=Vector2(0,0)
  if part==1:
   var l=ledges[1+ch%2]
   ledges.append(Vector3(l.x+127,l.y+66,103))
   relic=Vector2(l.x+177,G-l.y-91)
  ceiling=waves[0]+307
  if part==0:tell(E.OPEN[ch])
 save_game()
 if part==0 or rush or not music.playing:score(0 if ch<2 else (1 if ch<5 else 2))
func ending():
 state="end"
 if not testing:
  var c=ConfigFile.new()
  c.set_value("epic","path",[8,0,notes,perks])
  saved=c.save(FILE)==OK
 score(0)
func spawn(id,pos,boss=false):
 var mh=(220+ch*52+(180 if rush else 0)) if boss else 31+ch*5+part*4
 mobs.append({"id":id,"x":float(pos),"hp":mh,"max":mh,"boss":boss,"mode":"seek","timer":.45+randf()*.35,"dir":-1,"stun":0.,"type":0,"phase":false,"seq":0,"target":0.,"flick":0.})
func notify(s):
 msg=s
 delay=1.7
func next():
 match state:
  "title":
   if saved and title_cursor==1:state="reset"
   else:start(saved)
  "reset":start(false)
  "story":
   text.pop_front()
   if text.is_empty():
    state=then
    if then=="gift":sel=0
    if then=="return":tell(E.END,"credits")
    if then=="credits":ending()
  "gift":
   perks[sel]+=1
   ch+=1
   part=0
   load_area()
  "dead":
   if rush:gauntlet()
   else:load_area()
  "end","pause":state="title";title_cursor=0
  "play":
   if part==1 and not found() and Vector2(x,y-24).distance_to(relic)<47:
    notes|=1<<ch
    hp=life()
    save_game()
    sfx("get")
    tell([E.NOTES[ch][0]+"|"+E.NOTES[ch][1]])
   elif part!=2 and x>limit-110 and progress==waves.size() and mobs.is_empty():
    part+=1
    load_area()
func _unhandled_key_input(e):
 if not e.pressed or e.echo:return
 var k=e.physical_keycode
 if state=="title" and k==KEY_R:
  gauntlet()
  return
 if k==KEY_M:
  sound=not sound
  AudioServer.set_bus_mute(0,not sound)
 if k==KEY_ESCAPE:
  if state=="reset":state="title"
  elif state=="pause" or state=="book":state=previous
  elif state in ["play","story","gift","dead"]:
   previous=state
   state="pause"
  return
 if k==KEY_TAB and not rush and state in ["play","book","end"]:
  if state=="book":state=previous
  else:
   previous=state
   state="book"
   journal=ch
  return
 var d=int(k in [KEY_D,KEY_RIGHT,KEY_DOWN,KEY_S])-int(k in [KEY_A,KEY_LEFT,KEY_UP,KEY_W])
 if state=="gift":sel=posmod(sel+d,3)
 if state=="book":journal=posmod(journal+d,8)
 if state=="title" and saved:title_cursor=posmod(title_cursor+d,2)
 if state=="play":
  if k in [KEY_W,KEY_UP,KEY_SPACE]:buffer=.14
  if k==KEY_J and stop<=0:punch()
  if k in [KEY_K,KEY_SHIFT]:roll()
  if k==KEY_L:burst()
  if k in [KEY_E,KEY_ENTER]:next()
 elif k in [KEY_ENTER,KEY_E,KEY_SPACE] and (state!="pause" or k==KEY_ENTER):next()
func floor_at(px,py):
 for l in ledges:
  if px>=l.x and px<=l.x+l.z and absf(py-(G-l.y))<1:return true
 return py>=G-.1
func roll():
 if cooldown>0:return
 dodge=.2
 cooldown=.72
 hit=maxf(hit,.26)
 swing=0
 lock=0
 sfx("dash")
func spark(px,py,col,num):
 for i in num:
  motes.append([Vector2(px,py),Vector2(randf_range(-155,155),randf_range(-180,20)),randf_range(.14,.5),col])
func damage(m,n):
 m.hp-=n
 m.flick=.11
 if not m.boss and m.mode=="seek":m.stun=.18
 spark(m.x,G-37,GOLD,9)
 if m.hp<=0:
  spark(m.x,G-44,BLUE,22)
  hp=mini(life(),hp+7)
  mobs.erase(m)
func punch():
 if lock>0 or dodge>0:return
 chain=chain%3+1 if chain_time>0 else 1
 chain_time=.66
 swing=.24
 lock=.39 if chain==3 else .255
 sfx("dash",1.5)
 var connected=false
 for m in mobs.duplicate():
  var dx=(m.x-x)*face
  if dx>=-27 and dx< (111 if m.boss else 84) and y>G-(105 if m.boss else 72):
   damage(m,(14+perks[1]*3)*(2 if chain==3 else 1))
   connected=true
 if connected:
  stop=.043
  shake=3 if chain==3 else 1.5
  power=mini(100,power+13+perks[2]*6)
  sfx("hit",randf_range(.91,1.14))
func burst():
 if power<100:
  notify("태양의 기운이 부족하다")
  return
 power=0
 flash=.43
 shake=6
 hit=.65
 sfx("boom")
 for m in mobs.duplicate():
  if absf(m.x-x)<245:damage(m,67+perks[1]*6)
func wound(n):
 if hit>0:return
 hp-=n
 hit=1.
 hurt=.24
 shake=5
 sfx("hit",.58)
 spark(x,y-35,RED,12)
 if hp<=0:state="dead"
func enemy(m,dt):
 m.timer-=dt
 m.flick-=dt
 m.stun-=dt
 if m.stun>0:return
 var dx=x-m.x
 var dist=absf(dx)
 var rage=m.boss and m.hp<m.max*.5
 var speed=1.26 if rage else 1.
 if rage and not m.phase:
  m.phase=true
  m.mode="rest"
  m.timer=.88
  m.flick=.31
  sfx("boom",.8)
  shake=6
  notify(["들판의 분노","포효","불비","뿌리의 감옥","황소의 돌진","독침 폭풍","허물 벗기","왕의 악몽"][ch])
  spark(m.x,G-58,RED,35)
  special(m)
 if m.mode=="seek":
  m.dir=1 if dx>0 else -1
  if dist>56:m.x+=m.dir*dt*(88+m.id*4+ch*3)*speed
  if m.timer<=0 and (dist<81 or m.boss or m.id in [4,5,7]):
   m.type=([0,1,1,1,2,2,0,2,3][m.id]+m.seq)%4 if m.boss else (2 if m.id in [4,5,7] else 0)
   m.seq+=1
   m.mode="warn"
   m.timer=(.78 if m.boss else .72)/speed
   m.target=x
 elif m.mode=="warn" and m.timer<=0:
  m.mode="strike"
  m.timer=.33 if m.type==1 else .19
  if m.boss:
   sfx("boom",1.44)
   if rage and m.seq%2==0:special(m)
 elif m.mode=="strike":
  var contact=false
  match m.type:
   0:contact=dist<(117 if m.boss else 86) and y>G-78
   1:
    m.x=clampf(m.x+m.dir*dt*610,38,limit-38)
    contact=dist<55 and y>G-65
   2:contact=absf(x-m.target)<54
   3:contact=y>G-16
  if contact:wound(24+ch if m.boss else 12+ch)
  if m.timer<=0:
   m.mode="rest"
   m.timer=(.63 if m.boss else .84)/speed
 elif m.mode=="rest" and m.timer<=0:
  m.mode="seek"
  m.timer=.23
func special(m):
 match ch:
  0,1,4:
   for i in range(ch%3+2):shots.append([Vector2(m.x,G-17),Vector2(m.dir*(142+i*56),0),.36+i*.18,3.6])
  2,3,5:
   for i in 5:
    var px=clampf(x+(i-2)*91,18,limit-18)
    shots.append([Vector2(px,15),Vector2(0,207+i*13),.2+i*.12,1.6])
  6,7:
   for i in 6:shots.append([Vector2(x+(-265 if i%2 else 265),G-18-49*(i%2)),Vector2(218 if i%2 else -218,0),.45+i*.24,2.6])
func step(dt,d,attack):
 if rush:elapsed+=dt
 if stop>0:
  stop-=dt
  return
 for k in ["hit","dodge","lock","cooldown","swing","chain_time","flash","buddy","friend_hit","delay","hurt","buffer"]:set(k,maxf(0,get(k)-dt))
 since+=dt
 stage_fx-=dt
 for orb in shots.duplicate():
  orb[2]-=dt
  if orb[2]>0:continue
  orb[0]+=orb[1]*dt
  orb[3]-=dt
  if absf(orb[0].x-x)<21 and absf(orb[0].y-y+31)<35:
   wound(14)
   shots.erase(orb)
  elif orb[3]<0 or orb[0].y>G:shots.erase(orb)
 if state!="play":return
 shake=maxf(0,shake-23*dt)
 if d and dodge<=0:face=d
 walk=d!=0
 if buffer>0 and floor_at(x,y):
  vy=-445
  buffer=0
  sfx("dash",1.25)
 x=clampf(x+dt*(face*650 if dodge>0 else d*(113 if swing>0 else 210)),28,minf(limit-26,ceiling))
 var old=y
 vy+=940*dt
 y+=vy*dt
 for l in ledges:
  if x>=l.x and x<=l.x+l.z and old<=G-l.y and y>=G-l.y and vy>=0:y=G-l.y;vy=0
 if y>=G:y=G;vy=0
 cam=lerpf(cam,clampf(x-280,0,limit-640),1-exp(-7*dt))
 for spike in spikes:
  if absf(x-spike)<27 and y>G-15:wound(10)
 if state!="play":return
 if part!=2 and mobs.is_empty() and progress<waves.size() and x>=waves[progress]-148:
  var p=waves[progress]
  for i in 1+int(progress>0 or ch>0)+int(ch>3 and progress%2==1):
   spawn(FOES[ch][(progress+i+part)%3],p+70+i*85)
  progress+=1
 if attack:punch()
 if ally():
  var goal=x-65*face
  if mobs.size()>0:goal=mobs[0].x-49*signf(mobs[0].x-bx)
  palside=1 if goal>=bx else -1
  bx=move_toward(bx,clampf(goal,25,limit-28),dt*181)
  if mobs.size()>0 and absf(mobs[0].x-bx)<68 and buddy<=0:
   palside=1 if mobs[0].x>bx else -1
   damage(mobs[0],10+ch)
   buddy=1.55
   friend_hit=.22
   sfx("hit",1.34)
 for m in mobs:enemy(m,dt)
 if state!="play":return
 if mobs.is_empty():
  if part==2:
   sfx("get")
   if rush:
    if ch<7:
     ch+=1
     load_area()
    else:
     state="end"
     if best==0 or best>elapsed:
      best=elapsed
      if not testing:
       var out=FileAccess.open("user://rush.txt",FileAccess.WRITE)
       if out:out.store_string(str(best))
   else:tell(E.CLOSE[ch],"gift" if ch<7 else "return")
  else:
   ceiling=waves[progress]+307 if progress<waves.size() else limit
 for p in motes.duplicate():
  p[0]+=p[1]*dt
  p[1].y+=550*dt
  p[2]-=dt
  if p[2]<=0:motes.erase(p)
func _process(dt):
 if state!="pause":t+=dt
 if state=="title":rush=false
 if state=="play":
  var d=int(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
  step(minf(dt,.033),d,Input.is_physical_key_pressed(KEY_J))
 queue_redraw()

const CUT=[Rect2(32,0,345,388),Rect2(399,43,426,346),Rect2(831,0,423,379),Rect2(0,426,454,332),Rect2(398,400,428,378),Rect2(827,382,427,406),Rect2(0,783,396,447),Rect2(397,796,414,435),Rect2(815,788,439,466)]
const FEET=[303,303,303,303,612,595,611,611,927,919,926,925,1240,1209,1239,1242]
func box(a,b,w,h,c):
 draw_rect(Rect2(round(a),round(b),round(w),round(h)),c)
func panel(a,b,w,h):
 box(a-2,b-2,w+4,h+4,INK)
 box(a,b,w,h,Color("bf8950"))
 box(a+1,b+1,w-2,h-2,Color("10162bf9"))
 for i in [a,a+w-4]:
  for j in [b,b+h-4]:box(i,j,4,4,GOLD)
func label(s,a,b,size=14,c=LIT,center=false):
 if center:a-=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5
 var p=Vector2(round(a),round(b))
 draw_string(FONT,p+Vector2(1,2),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,INK)
 draw_string(FONT,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)
func bar(a,b,w,v,c,h=5):
 box(a-1,b-1,w+2,h+2,INK)
 box(a,b,w,h,Color("3a2943"))
 box(a,b,w*clampf(v,0,1),h,c)
 box(a,b,w*clampf(v,0,1),1,c.lightened(.48))
func diamond(a,b,c):
 for i in range(-5,6):
  box(a-5+abs(i),b+i,11-abs(i)*2,1,c)
func vista(n,u):
 var src=Rect2(2,[2,316,630,943][n%4],1250,308)
 draw_texture_rect_region(BG[int(n/4)],Rect2(-round(u*580),0,1220,301),src)
 for i in 38:
  var px=fposmod(i*94.3+t*(8+i%5*3)-u*788,642)
  var py=fposmod(i*67.-t*7+sin(i+t)*6,299)
  box(px,py,2,2,Color(1,.94,.65,.46+.36*sin(t*3+i)))
func paving(n,u):
 var tone=Color(THEMES[n])
 box(0,G,640,64,INK)
 for j in 4:
  for i in 14:
   var a=56*i-56-fposmod(u+j%2*28,56)
   var b=G+j*16
   var c=tone.darkened(j*.17+.07*posmod(i+floori(u/56)+j,3))
   box(a,b,55,15,c)
   box(a,b,55,2,c.lightened(.22))
   box(a+6,b+6,8,2,c.darkened(.18))
   box(a+41,b+10,6,2,c.darkened(.2))
 box(0,294,640,4,tone.lightened(.51))
 box(0,298,640,2,GOLD)
 box(0,310,640,2,INK)
 for i in 11:
  var a=i*68-fposmod(u,68)
  box(a-25,320,51,3,tone.lightened(.18))
  diamond(a,322,INK)
  box(a-2,320,5,5,GOLD)
func scenery():
 for i in 7:
  var px=roundf(i*455+220-cam*.85)
  if px< -80 or px>720:continue
  var col=Color(THEMES[ch]).darkened(.35)
  var top=160+(i*37+ch*23)%67
  box(px-10,top,21,134,col)
  box(px-8,top,4,134,col.lightened(.32))
  for j in [top,top+7,275,285]:
   box(px-15,j,31,6,INK)
   box(px-15,j,31,2,GOLD)
  for j in 5:
   box(px-10+j*4,top-14+sin(t*7+j)*4,4,18,Color("fa5832"))
   box(px-10+j*4,top-7+sin(t*9+j)*3,4,9,GOLD)
  for j in 6:
   box(px+13+j*4,top+9+sin(t*5+j*.5)*2,4,48-j*3,Color("992947"))
   box(px+13+j*4,top+10+sin(t*5+j*.5)*2,4,3,GOLD)
 for l in ledges:
  var a=l.x-cam
  var b=G-l.y
  box(a,b,l.z,12,INK)
  box(a,b,l.z,3,GOLD)
  box(a+3,b+4,l.z-6,6,Color(THEMES[ch]))
  for i in 4:box(a+7+i*25,b+6,11,2,GOLD)
 if part==1 and not found():
  var a=relic.x-cam
  var b=relic.y+sin(t*3)*4
  diamond(a,b,BLUE)
  box(a-8,b-10,16,20,INK)
  box(a-6,b-8,12,16,GOLD)
  for i in 3:box(a-4,b-5+i*4,7,2,INK)
  if absf(x-relic.x)<82:label("E  점토판",a,b-18,12,GOLD,true)
 for p in spikes:
  for i in 5:
   for j in 5:box(p-cam-24+i*10+j,G-j*4-4,10-j*2,4,RED.lightened(j*.16))
 if part<2 and progress==waves.size() and mobs.is_empty():
  var a=limit-cam-64
  for i in 4:box(a-29+i*5,190+i*4,58-i*10,105-i*4,Color(.04,.1,.23,.38))
  box(a-32,187,64,5,GOLD)
  for i in [a-31,a+25]:box(i,192,6,102,INK);box(i,192,2,102,GOLD)
  label("E  다음 길",a,177,13,GOLD,true)
func shadow(a,w):
 box(a-w,294,w*2,5,Color(0,0,0,.52))
 box(a-w*.7,292,w*1.4,8,Color(0,0,0,.35))
func unit(id,a,b,h,dir,col):
 var r=CUT[id]
 var w=round(h*r.size.x/r.size.y)
 draw_set_transform(Vector2(round(a),round(b)),0,Vector2(dir,1))
 if id==3 or id==4:
  # The two silhouettes on row two share a diagonal cell boundary.
  var path=[[0,426],[454,426],[454,574],[400,654],[400,758],[0,758]] if id==3 else [[458,400],[826,400],[826,778],[398,778],[398,662],[458,575]]
  var uv=PackedVector2Array()
  var pts=PackedVector2Array()
  for pair in path:
   var q=Vector2(pair[0],pair[1])
   uv.append(q/Vector2(1254,1254))
   pts.append((q-r.position)/r.size*Vector2(w,h)+Vector2(-floor(w*.5),-h))
  draw_colored_polygon(pts,col,uv,MOB)
 else:
  draw_texture_rect_region(MOB,Rect2(-floor(w*.5),-h,w,h),r,col)
 draw_set_transform(Vector2.ZERO)
func king(a,b,id,dir,h,col):
 var r=Rect2([7,323,637,946,0,320,637,947,8,317,628,945,10,313,605,945][id],[0,320,632,940][int(id/4)], [300,298,294,297,307,304,296,300,295,300,305,305,287,286,334,309][id],0)
 r.size.y=FEET[id]-r.position.y
 var w=round(h*r.size.x/300.)
 draw_set_transform(Vector2(round(a),round(b)),0,Vector2(dir,1))
 draw_texture_rect_region(HERO,Rect2(-floor(w*.5)-5,-round(h*r.size.y/300),w,round(h*r.size.y/300)),r,col)
 draw_set_transform(Vector2.ZERO)
func opponent(m):
 var a=m.x-cam
 var h=[81,82,142,115,104,115,90,110,128][m.id] if m.boss else [61,49,76,61,49,51,64,57,66][m.id]
 var wind=m.mode=="warn"
 var action=m.mode=="strike"
 var b=G-(15+sin(t*7)*8 if m.id==5 else 0)
 if wind or action:
  var left=[a-(117 if m.boss else 86),a-50+minf(m.dir*202,0),m.target-cam-54,0][m.type]
  var span=[234 if m.boss else 172,302,108,640][m.type]
  var depth=[78,65,277,16][m.type]
  box(left,G-depth,span,depth,Color(1,.14,.06,.52 if action else .17))
  box(left,G-4,span,4,LIT if action else RED)
  if wind:label("!",a,b-h-20,22,RED,true)
 shadow(a,h*.37)
 unit(m.id,a+(m.dir*12 if action else 0),b,h+round(sin(t*6)*2)-(6 if wind else 0),m.dir,Color(2,2,2) if m.flick>0 else (Color(1,.57,.53) if wind else Color.WHITE))
 if not m.boss:bar(a-21,b-h-12,42,float(m.hp)/m.max,RED,4)
func world():
 var u=cam/(limit-640)
 vista(ch,u)
 scenery()
 paving(ch,cam)
 if ally():
  shadow(bx-cam,20)
  unit(0,bx-cam+friend_hit*54*palside,G,65+round(2*sin(t*8)),palside,Color(.76,1,.96))
  diamond(bx-cam,217,BLUE)
 for m in mobs:opponent(m)
 for orb in shots:
  var p=orb[0]-Vector2(cam,0)
  if orb[2]>0:
   if orb[1].y>0:box(p.x-2,0,4,G,Color(1,.25,.1,.5))
   diamond(p.x,p.y,RED)
  else:
   for i in 5:diamond(p.x-orb[1].x*.018*i,p.y-orb[1].y*.018*i,Color(1,.22,.13,1-i*.19))
   diamond(p.x,p.y,LIT)
 var f=int(t*5)%4
 if walk:f=4+int(t*13)%4
 if absf(vy)>10:f=13
 if swing>0:f=8+clampi(int((.24-swing)*18),0,3)
 if dodge>0:f=14
 if hurt>0:f=15
 var a=x-cam
 shadow(a,22)
 if dodge>0:
  for i in 3:king(a-face*(i+1)*19,y,14,face,73,Color(.32,1,1,.4-i*.1))
 king(a,y,f,face,73,Color(1,1,1,.5) if hit>0 and int(t*16)%2==0 else Color.WHITE)
 if swing>0:
  for i in 22:
   var angle=-.97+i*.081
   box(a+face*(cos(angle)*65-2),y-40+sin(angle)*45,4,3 if chain<3 else 6,GOLD if i%3 else LIT)
 if flash>0:
  draw_arc(Vector2(a,y-36),(.44-flash)*565,0,TAU,48,GOLD,4)
  box(0,0,640,360,Color(1,.78,.2,flash*.6))
 for p in motes:box(p[0].x-cam,p[0].y,4,4,p[3])
 if shake>0:box(0,0,640,360,Color(1,.8,.6,.018*shake))
func hud():
 panel(12,12,194,49)
 label("길가메시     %d / %d"%[maxi(hp,0),life()],21,28,12)
 bar(21,33,175,float(hp)/life(),RED,7)
 bar(21,44,139,power*.01,GOLD)
 bar(165,44,31,1-cooldown/.72,BLUE)
 if power==100:label("L   태양 폭발",24,79,13,GOLD)
 panel(450,12,178,49)
 label("%02d    %s"%[ch+1,E.NAMES[ch]],539,32,14,GOLD,true)
 label(("연전   %.1f 초"%elapsed) if rush else ["첫길","깊은 길","결전"][part]+"    /    "+("기록 발견" if found() else "기록 미발견"),539,51,11,LIT,true)
 if part==2 and mobs.size()>0:
  label(E.TITLES[ch],320,28,15,LIT,true)
  bar(225,39,190,float(mobs[0].hp)/mobs[0].max,RED,8)
 elif part!=2:
  bar(226,29,188,x/limit,GOLD,3)
  for a in waves:diamond(226+a/limit*188,30,BLUE if a<x else LIT)
  label("남은 적  %d"%mobs.size() if mobs else "오른쪽으로 진행  >",320,53,12,LIT,true)
 if delay>0:label(msg,320,109,14,GOLD,true)
 elif stage_fx>0 and part==2:label("붉은 범위가 빛날 때 회피",320,89,13,GOLD,true)
 elif part!=2 and mobs.size()>0 and x>ceiling-50:label("뒤의 적을 처치하세요",320,94,14,RED,true)
 label("J  연타       K  회피       L  폭발       승리 시 생명 35 회복" if rush else "A D  이동     SPACE  점프     J  연타     K  회피     L  폭발     E  조사     TAB  기록",320,345,12,LIT,true)
func menu():
 vista(0,.5)
 paving(0,t*5)
 box(0,0,640,360,Color(.06,.04,.16,.23))
 for i in 70:box(i*6,0,6,360,Color(.02,.04,.15,.88-i*.012))
 shadow(493,81)
 king(493,297,int(t*4)%4,-1,198,Color.WHITE)
 label("T H E    E P I C    O F",52,75,12,GOLD)
 label("길가메시",47,143,58,LIT)
 box(53,163,221,2,GOLD)
 diamond(284,164,GOLD)
 label("우 루 크 의   성 벽",52,196,21,GOLD)
 if saved:
  label((">  " if title_cursor==0 else "    ")+"이어하기",53,242,16,BLUE if title_cursor==0 else LIT)
  label((">  " if title_cursor==1 else "    ")+"새 여정",53,270,16,BLUE if title_cursor==1 else LIT)
 else:label("ENTER    여정을 시작한다",53,254,16,BLUE)
 label("R    보스 연전",53,302,14,GOLD)
 label("여덟 장의 서사시     /     M   소리     ESC   메뉴",320,344,13,LIT,true)
func _draw():
 if state in ["title","reset"]:
  menu()
  if state=="reset":
   panel(87,122,466,110)
   label("기존 여정을 덮어쓸까요?",320,166,19,GOLD,true)
   label("ENTER   새 여정      ESC   취소",320,205,14,LIT,true)
  return
 if state=="end" or (state=="book" and previous=="end"):
  vista(0,.5)
  paving(0,0)
  box(0,0,640,360,Color(.03,.07,.18,.67))
  label("여덟 번의 승리" if rush else "우루크로 돌아오다",320,139,34,GOLD,true)
  label(("기록  %.1f초    /    최고  %.1f초"%[elapsed,best]) if rush else "여덟 장의 끝     /     점토판  %d개"%count_notes(),320,195,17,LIT,true)
  label("ENTER   표제 화면" if rush else "TAB  기록 읽기      ENTER  표제 화면",320,287,13,BLUE,true)
 else:
  world()
  if state=="play":hud()
 if state=="story":
  panel(12,225,616,122)
  var a=text[0].split("|")
  label(a[0],32,255,16,GOLD)
  label("%02d   /   %s"%[ch+1,E.NAMES[ch]],442,254,13,BLUE)
  draw_multiline_string(FONT,Vector2(32,285),a[1],HORIZONTAL_ALIGNMENT_LEFT,576,15,3,LIT,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
  label("SPACE   계속",521,336,12,GOLD)
 elif state in ["gift","dead","pause","book"]:
  box(0,0,640,360,Color(0,0,.12,.59))
  panel(44,70,552,220)
  if state=="gift":
   label("신들의 축복",320,121,24,GOLD,true)
   for i in 3:
    var a=156+i*164
    if sel==i:panel(a-75,146,150,53)
    label(BONUS[i],a,179,15,BLUE if sel==i else LIT,true)
   label("A  D   선택       ENTER   다음 장",320,254,14,LIT,true)
  if state=="dead":
   label("왕이 쓰러졌다",320,142,26,GOLD,true)
   label("붉은 범위를 벗어나거나 K로 공격을 통과하세요.",320,189,15,LIT,true)
   label("ENTER   연전 처음부터" if rush else "ENTER   이 구간 다시 도전",320,248,14,BLUE,true)
  if state=="pause":
   label("여정 일시 정지",320,117,22,GOLD,true)
   label("금색은 태양의 기운, 청록색은 회피 대기 시간입니다.",320,159,15,LIT,true)
   label(("연전은 중간 저장 없음   /   M  소리 " if rush else "구간 시작 시 자동 저장   /   M  소리 ")+("켜짐" if sound else "꺼짐"),320,198,14,LIT,true)
   label("ESC   계속       ENTER   표제 화면",320,251,14,BLUE,true)
  if state=="book":
   var read=(notes&(1<<journal))!=0
   label("점토판   %02d     /     %s"%[journal+1,E.NAMES[journal]],320,115,19,GOLD,true)
   label(E.NOTES[journal][0] if read else "미발견",320,155,16,BLUE,true)
   draw_multiline_string(FONT,Vector2(77,192),E.NOTES[journal][1] if read else "각 장의 깊은 길에서 높은 발판을 찾아보세요.",HORIZONTAL_ALIGNMENT_CENTER,486,15,3,LIT,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
   label("A  D   넘기기       TAB   닫기",320,257,13,GOLD,true)
func count_notes():
 var n=0
 for i in 8:n+=(notes>>i)&1
 return n

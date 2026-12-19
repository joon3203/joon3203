extends Node3D
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
var stage=Node3D.new()
var before=Node3D.new()
var after=Node3D.new()
var wheel=Node3D.new()
var rig=Node3D.new()
var cam=Camera3D.new()
var sun=DirectionalLight3D.new()
var env=Environment.new()
var st=SurfaceTool.new()
var target
var obstacles=[]
var parts=[]
var pos=Vector3(-5,0,23)
var yaw=-.37
var pitch=-.39
var stride=0.
var jump=0.
var vy=0.
var grown=true
var clock=0
var elapsed=0.
var cycle=false
var hud=CanvasLayer.new()
var title=Label.new()
var hint=Label.new()
var keys=Label.new()
var discovered=false
var auto=false
var frame=0
var shot=false
var sounds=[]
var step=0.
var grassmat
var blocked=false
func r(a,b):return randf_range(a,b)
func bank(z):return 23.+6.*sin(z*.065)+3.*cos(z*.115)
func path(z):return 6.*sin(z*.091)+4.+smoothstep(5.,45.,z)*1.2
func ground(x,z):
 var v=1.4+0.55*sin(x*.19+z*.09)+.24*cos(z*.33-x*.14)
 v+=18.*smoothstep(6.,31.,z)+6.*smoothstep(24.,53.,-x)
 v+=5.*smoothstep(8.,35.,x-32.)+3.*smoothstep(26.,55.,-z)
 v+=smoothstep(26.,60.,abs(x))*(sin(z*.12)*2.+sin(x*.25)*1.1)
 v=lerpf(v,1.35,(1.-smoothstep(11.,19.,abs(z+2.)))*(1.-smoothstep(10.,16.,abs(x-3.))))
 return lerpf(-1.2,v,smoothstep(5.,10.,abs(x-bank(z))))
func g(x,z):return Vector3(x,ground(x,z),z)
func start(n):
 target=n
 st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
func vert(a,c):
 st.set_color(c.srgb_to_linear() if target!=null else c)
 st.add_vertex(a)
func tri(a,b,c,col):
 vert(a,col)
 vert(b,col)
 vert(c,col)
func quad(a,b,c,d,col):
 tri(a,b,c,col)
 tri(a,c,d,col)
func finish(kind=0):
 var mesh=MeshInstance3D.new()
 st.generate_normals()
 mesh.mesh=st.commit()
 if kind==0 or kind==4:
  var m=StandardMaterial3D.new()
  m.vertex_color_use_as_albedo=true
  m.cull_mode=BaseMaterial3D.CULL_DISABLED
  if kind==4:m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  mesh.material_override=m
 else:
  var m=ShaderMaterial.new()
  m.shader=load("res://wind.gdshader")
  m.set_shader_parameter("kind",kind)
  mesh.material_override=m
  if kind==1:grassmat=m
 if kind!=0:mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 else:mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
 target.add_child(mesh)
 return mesh
func rod(p,q,a,b,col,sides=7):
 var u=(q-p).normalized()
 var l=u.cross(X if abs(u.x)<.8 else Z).normalized()
 var f=l.cross(u)
 for i in sides:
  var t=TAU*i/sides
  var h=t+TAU/sides
  var j=l*cos(t)+f*sin(t)
  var k=l*cos(h)+f*sin(h)
  quad(p+j*a,p+k*a,q+k*b,q+j*b,col)
  tri(q,q+j*b,q+k*b,col)
  tri(p,p+k*a,p+j*a,col)
func box(p,x,y,z,c):
 var a=X*x*.5
 var b=UP*y*.5
 var d=Z*z*.5
 for l in [[a,b,d],[d,a,b],[b,d,a]]:
  var u=l[0]
  var v=l[1]
  var w=l[2]
  for s in [-1,1]:
   var h=p+w*s
   quad(h-u-v,h+u-v,h+u+v,h-u+v,c)
func lump(p,w,h,c):
 var a=p-UP*h*.47
 var b=p+UP*h*.16
 var d=p+UP*h*.62
 rod(a,b,w*.65,w,c,7)
 rod(b,d,w,w*.36,c,7)
func tree(p,s,pine):
 rod(p-UP,p+UP*s*3.7,s*.29,s*.14,Color("664333"))
 if pine:
  for j in 3:
   rod(p+UP*s*(1.3+j*1.24),p+UP*s*(4.7+j*1.3),s*(1.65-.32*j),.02,[Color("195949"),Color("287153"),Color("498849")][j],8)
 else:
  var c=[Color("80ab36"),Color("a4bd3c"),Color("418a46"),Color("e1a43d")].pick_random()
  for i in 6:
   var dir=Vector3(sin(i*2.4)*1.4,3.8+r(-.5,.7),cos(i*2.4)*1.4)*s
   rod(p+UP*s*1.4,p+dir,.15*s,.09*s,Color("64402b"))
   lump(p+dir,1.7*s,2.6*s,c.darkened(r(0,.22)))
  lump(p+UP*5.1*s,1.95*s,2.5*s,c)
func make_land():
 start(stage)
 for x in range(-85,86):
  for z in range(-96,81):
   var d=abs(x-path(z))
   var c=Color("9abf43").lerp(Color("5aa650"),.5+.3*sin(x*.22)+.2*cos(z*.32))
   c=c.lerp(Color("e3c17d"),1.-smoothstep(1.,2.3,d+r(-.35,.35)))
   if abs(bank(z)-x)<8:c=Color("e0c885")
   quad(g(x,z),g(x+1,z),g(x+1,z+1),g(x,z+1),c.darkened(r(0,.038)))
 finish()
 start(stage)
 for i in 110:
  var t=i*2.4
  var l=r(118,212)
  var h=r(30,65)
  var p=Vector3(sin(t)*l,-18,cos(t)*l)
  var w=r(22,57)
  var c=Color("507d86").lerp(Color("7689a0"),randf())
  rod(p,p+UP*h,w,w*.27,c,8)
  rod(p+UP*h,p+UP*h*1.22,w*.27,.2,Color("d6e6dd") if h>51 else c,8)
 for i in 180:
  var x=r(-78,79)
  var z=r(-82,65)
  if abs(x)<52 and z> -85:continue
  var p=g(x,z)
  var w=r(4,13)
  var h=r(5,23)
  rod(p-UP*10,p+UP*h,w,w*.72,Color("65766a").darkened(randf()*.17))
  rod(p+UP*h,p+UP*(h+.65),w*.74,w*.72,Color("779849"))
 # Basalt shelf and ancient aqueduct
 for i in range(-9,10):
  var p=Vector3(22+i*4,-4,-68+sin(i)*1.2)
  var h=32.+cos(i)*1.6+abs(i)*sin(i*2.)
  rod(p,p+UP*h,5.,4.4,Color("657570").darkened(r(0,.26)))
  rod(p+UP*h,p+UP*(h+.55),4.6,4.5,Color("88ad51"))
 for i in range(-14,15):
  var p=Vector3(i*4,0,-73)
  rod(p,p+UP*27,6,4.5,Color("506e6c"))
 for i in range(-7,6):
  var p=Vector3(22+i*9,27,-69)
  var c=Color("d9c7a1")
  box(p-UP*5,2,36,3,c)
  box(p+UP*12,3.8,2,4,c)
  if i!=-5 and i!=3 and i!=5:box(p+UP*14+X*4,9.2,1.7,4,c)
  box(p+UP*14,2.7,2.5,4.6,c)
  if i in [-4,3]:
   box(p+UP*18,2,8,2,c)
   rod(p+UP*22,p+UP*26,2.,0.,Color("459693"))
 for i in 370:
  var x=r(-68,70)
  var z=r(-59,62)
  if (z< -28 and x> -6 and x<38) or abs(x-path(z))<4 or abs(x-bank(z))<8 or (z> -22 and abs(x)<19) or (x< -18 and x> -34) or abs(z-4)<3:continue
  tree(g(x,z),r(.6,1.6),randf()<.66)
 for p in [Vector3(-8,0,45),Vector3(12,0,44),Vector3(-14,0,33),Vector3(18,0,30),Vector3(-6,0,-6),Vector3(10,0,-15)]:
  tree(g(p.x,p.z),1.34,false)
 for i in 350:
  var z=r(-60,60)
  var x=bank(z)+[-1,1].pick_random()*r(5.2,8.3)
  lump(g(x,z),r(.4,1.7),r(.65,2.4),Color("818c78"))
 # west passage
 for i in 8:
  var z=-25+i*3
  for x in [-32,-21]:
   lump(g(x,z)+UP*2,4.,10.,Color("586565"))
  lump(g(-26,z)+UP*7,7.,4.,Color("677768"))
 finish()
 start(stage)
 for i in 17000:
  var x=r(-40,43)
  var z=r(-57,60)
  if i<6000:
   x=r(-13,15)
   z=r(26,44)
  if abs(x-path(z))<r(1.,2.1) or abs(x-bank(z))<8.5:continue
  var p=g(x,z)-UP*.07
  var c=Color("72ae35").lerp(Color("cfda42"),randf())
  var h=r(.14,.43)*(.53 if z>27 and abs(x+5)<6 else 1.)
  var flower=randf()<.08
  for j in 3:
   var v=Vector3(randf()-.5,0,randf()-.5)
   var u=p+v*.52
   var a=c.darkened(.25)
   a.a=0.
   vert(u-v*.22,a)
   vert(u+v*.22,a)
   vert(u+v*.4+UP*h,c)
  if flower:
   var f=p+UP*h*.94
   quad(f-X*.07,f+UP*.11,f+X*.07,f-UP*.06,[Color("fffad5"),Color("ffbd22"),Color("fffbee"),Color("f97941")].pick_random())
 finish(1)
 start(stage)
 for z in range(-70,79):
  var a=Vector3(bank(z),0,z)
  var b=Vector3(bank(z+1),0,z+1)
  for i in range(-10,10):
   quad(a+X*i,a+X*(i+1),b+X*(i+1),b+X*i,Color("31bcbb") if abs(i)<5 else Color("7cdad0"))
 finish(2)
 start(stage)
 for i in 45:
  var p=Vector3(14+i*.28,-1,-58+r(-.3,.4))
  rod(p,p+UP*30-Z*5,.42,.46,Color("effffc").lerp(Color("75d9ef"),randf()),5)
  lump(p+UP*r(1,2.7)+Z*r(0,4),1.8,2.2,Color("e6ffff"))
 finish(3)
var wood=Color("79422a")
var red=Color("c64c27")
var cream=Color("fff0bd")
func house(p,s):
 var c=p+UP*1.4*s
 box(c,5*s,3.8*s,4*s,cream)
 for side in [-1,1]:
  for k in [-1,1]:
   box(c+Vector3(side*2.48,0,k*2)*s,.21*s,4*s,.21*s,wood)
  box(c+Vector3(0,.06,side*2.02)*s,1*s,2.65*s,.15,wood)
  for j in [-1,1]:
   var u=c+Vector3(j*1.48,.4,side*2.08)*s
   box(u,1*s,1.32*s,.12,wood)
   box(u+Z*side*.07,.78*s,1.04*s,.1,Color("ffb932"))
  var top=p+UP*5.6*s
  var a=p+Vector3(3.15*side,2.85,0)*s
  quad(top-Z*2.65*s,a-Z*2.65*s,a+Z*2.65*s,top+Z*2.65*s,red)
  rod(top+Z*side*2.6*s,a+Z*side*2.6*s,.135*s,.135*s,wood)
  tri(top+Z*side*2*s,p+Vector3(-2.5,3,side*2)*s,p+Vector3(2.5,3,side*2)*s,cream)
  for j in 8:
   var b=top.lerp(a,j/8.)+UP*.06
   rod(b-Z*2.65*s,b+Z*2.65*s,.09*s,.09*s,red.darkened(.17))
 box(p+Vector3(1.55,4.5,-.9)*s,.77*s,3*s,.74*s,Color("957362"))
 obstacles.append([p,3.1*s])
func settlement():
 start(after)
 house(Vector3(-3,1.35,5),1.)
 house(Vector3(8,1.35,-5),1.26)
 house(g(-7,-10),.83)
 house(g(12,6),.8)
 for j in 8:
  box(Vector3(-10+j*.85,1.63,-2),.62,.48,7,Color("e5b73a"))
 var cx=bank(4)
 for j in 48:
  var p=Vector3(cx-12+j*.5,2,4)
  box(p,.48,.25,3.6,wood.lightened(r(0,.17)))
  for s in [-1,1]:
   if j%5==0:box(p+Z*s*1.65,.24,3.2,.24,wood)
   box(p+UP*1.12+Z*s*1.65,.51,.13,.14,wood)
 var q=Vector3(bank(-6)-5,3,-6)
 rod(q-X*6,q+X, .35,.35,wood)
 finish()
 after.add_child(wheel)
 wheel.position=q
 start(wheel)
 for i in 16:
  var u=Vector3(0,sin(i*PI/8),cos(i*PI/8))
  var v=Vector3(0,sin((i+1)*PI/8),cos((i+1)*PI/8))
  for s in [-1,1]:
   var a=X*s*.83
   rod(a,a+u*3.4,.13,.13,wood)
   rod(a+u*3.3,a+v*3.3,.22,.22,wood)
  quad(u*3.9-X,u*3.9+X,u*3.03+X,u*3.03-X,red)
 finish()
 start(before)
 for x in [-4,9]:
  var p=Vector3(x,1.35,2)
  rod(p,p+UP*3,2.,.15,cream,5)
  rod(p,p+UP*3.7,.1,.1,wood)
 finish()
 start(stage)
 for i in 11:
  var z=42-i*9
  var p=g(path(z)-2.3,z)
  rod(p,p+UP*2.45,.085,.065,wood)
  tri(p+UP*2.42,p+UP*1.7,p+UP*1.96+X*.92,red)
 for i in [-1,1]:
  var p=g(6+i*2,-49)
  box(p+UP*2,1,5,1,cream)
  box(p+UP*4.5,1.5,.5,1.5,wood)
 finish()
func player():
 start(rig)
 rod(UP*.73,UP*1.42,.41,.24,Color("1f4856"))
 rod(UP*1.32,UP*1.51,.34,.27,red)
 lump(UP*1.61,.225,.44,Color("aa6140"))
 rod(UP*1.7,UP*1.79,.48,.46,Color("c68943"),16)
 rod(UP*1.79,UP*1.98,.37,.14,Color("edb961"),16)
 box(Vector3(0,1.09,.31),.46,.49,.25,wood)
 rod(Vector3(-.3,1.33,.37),Vector3(.3,1.33,.37),.095,.095,cream)
 quad(Vector3(-.2,1.4,.25),Vector3(-.04,1.4,.27),Vector3(-.38,.78,.64),Vector3(-.55,.81,.61),red)
 finish()
 for j in 4:
  var part=Node3D.new()
  rig.add_child(part)
  part.position=Vector3((1 if j%2 else -1)*(.14 if j<2 else .31),.85 if j<2 else 1.33,0)
  parts.append(part)
  start(part)
  rod(Vector3.ZERO,-UP*(.74 if j<2 else .56),.12,.084,Color("293444") if j<2 else Color("385468"))
  box(Vector3(0,-.74 if j<2 else -.57,-.04),.19,.2,.32 if j<2 else .17,wood)
  finish()
func light(t):
 var a=sin(t*TAU)*.5+.5
 var b=pow(1.-abs(a*2.-1.),3.)
 var sky=env.sky.sky_material
 sky.sky_top_color=Color("142148").lerp(Color("2186cf"),a)
 var horizon=Color("405779").lerp(Color("ffe0ac"),b).lerp(Color("c2ede9"),a*a)
 sky.sky_horizon_color=horizon
 sky.ground_horizon_color=horizon
 env.fog_light_color=horizon
 env.ambient_light_color=Color("6077b1").lerp(Color("d4edff"),a)
 env.ambient_light_energy=.29+a*.14
 sun.light_energy=.09+.56*a
 sun.light_color=Color("a8c6ff").lerp(Color("ff9c48"),b).lerp(Color("fff1cf"),a*a)
 sun.rotation_degrees=Vector3(-16-35*a,-42,0)
func _ready():
 get_tree().auto_accept_quit=false
 seed(118)
 for n in [stage,before,after,rig,cam,sun,hud]:add_child(n)
 env.background_mode=Environment.BG_SKY
 env.sky=Sky.new()
 env.sky.sky_material=ProceduralSkyMaterial.new()
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.fog_enabled=true
 env.fog_density=.005
 env.fog_sky_affect=.1
 env.fog_light_energy=1.
 cam.environment=env
 cam.fov=62
 sun.shadow_enabled=true
 sun.directional_shadow_max_distance=70
 light(.25)
 make_land()
 settlement()
 player()
 clouds()
 var f=SystemFont.new()
 f.font_names=PackedStringArray(["Apple SD Gothic Neo","Malgun Gothic","Noto Sans CJK KR","sans-serif"])
 for l in [title,hint,keys]:
  hud.add_child(l)
  l.add_theme_font_override("font",f)
  l.add_theme_font_size_override("font_size",18 if l!=title else 24)
  l.add_theme_constant_override("outline_size",6)
  l.add_theme_color_override("font_outline_color",Color(0.05,.13,.14,.74))
 title.position=Vector2(40,31)
 keys.position=Vector2(40,657)
 hint.position=Vector2(0,581)
 hint.size.x=1280
 hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 keys.text="WASD  이동     Shift  달리기     Space  도약     R  정착 전후     T  시간     Y  순환     1 – 5  전망대     H  화면 숨김     Esc  커서"
 shot="--shots" in OS.get_cmdline_user_args()
 if not shot:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 setup_audio()
func viewpoint(i):
 pos=[Vector3(-5,0,23),Vector3(3,0,15),Vector3(6,0,-47),Vector3(-26,0,-10),Vector3(43,0,6)][i]
 yaw=[-.37,-.26,-.61,-.12,1.44][i]
 pitch=[-.39,-.14,.16,-.09,-.14][i]
 vy=0.
 jump=0.
func _input(e):
 if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  yaw-=e.relative.x*.003
  pitch=clamp(pitch-e.relative.y*.0026,-1.12,.93)
 if e is InputEventMouseButton and e.pressed:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 if e is InputEventKey and e.pressed and not e.echo:
  match e.physical_keycode:
   KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
   KEY_R:grown=not grown
   KEY_H:hud.visible=not hud.visible
   KEY_T:
    cycle=false
    clock=(clock+1)%3
    light([.25,.5,.75][clock])
   KEY_Y:cycle=not cycle
   KEY_SPACE:
    if jump==0:vy=5.6
   KEY_E:
    if pos.distance_to(g(6,-49))<5:discovered=true
   KEY_M:AudioServer.set_bus_mute(0,not AudioServer.is_bus_mute(0))
   KEY_Q:close_game()
  if e.physical_keycode>=KEY_1 and e.physical_keycode<=KEY_5:viewpoint(e.physical_keycode-KEY_1)
func floor_y(p):
 if grown and abs(p.z-4)<1.64 and abs(p.x-bank(4))<12:return 2.13
 return ground(p.x,p.z)
func valid(p):
 if abs(p.x)>52 or p.z>64 or p.z< -55 or floor_y(p)<.18:return false
 if grown:
  for o in obstacles:
   if Vector2(p.x-o[0].x,p.z-o[0].z).length()<o[1]:return false
 return true
func held(k):return float(Input.is_physical_key_pressed(k))
func _process(dt):
 frame+=1
 dt=min(dt,.05)
 elapsed+=dt
 if shot and frame<=10:
  hud.visible=false
  if frame%2==0:
   var i=int(frame/2)-1
   get_viewport().get_texture().get_image().save_png("user://vista%d.png"%i)
   if i==4:close_game()
   if i==0:grown=false
   if i==1:
    grown=true
    viewpoint(1)
   if i==2:viewpoint(2)
   if i==3:
    viewpoint(0)
    light(.5)
 if cycle:light(.25+elapsed/100.)
 after.visible=grown
 before.visible=not grown
 wheel.rotate_x(dt*.47)
 if not valid(pos):viewpoint(0)
 var d=Vector3(held(KEY_D)-held(KEY_A),0,held(KEY_S)-held(KEY_W)).normalized().rotated(UP,yaw)
 var speed=6.4 if held(KEY_SHIFT) else 3.8
 for v in [X*d.x,Z*d.z]:
  var p=pos+v*dt*speed
  if valid(p):pos=p
 vy-=18*dt
 jump=max(0.,jump+vy*dt)
 if jump==0:vy=0.
 pos.y=floor_y(pos)+jump
 rig.position=pos
 if d.length()>0:
  rig.rotation.y=atan2(-d.x,-d.z)
  stride+=dt*speed*2.6
 for i in 4:parts[i].rotation.x=sin(stride)*.57*[-1,1,1,-1][i]*d.length() if jump==0 else .42*(1 if i%2 else -1)
 cam.rotation=Vector3(pitch,yaw,0)
 var eye=pos+UP*(1.48+3.2*smoothstep(16.,23.,pos.z))
 cam.position=eye+cam.basis.z*6.8 + cam.basis.x*1.85
 cam.position.y=max(cam.position.y,floor_y(cam.position)+.45)
 camera_guard(eye)
 title.text="F R O N T I E R    /    첫 물길      ·      "+("정착 후" if grown else "첫날")+"     ◇   연출 미리보기"
 hint.text=""
 if pos.distance_to(g(6,-49))<5:hint.text="E   수로 측량" if not discovered else "낙차  28 m     ·     하류의 수차까지 물길이 이어진다"
 elif pos.z>21:hint.text="주홍 깃발을 따라 폭포까지 걸어가세요"
 elif abs(pos.x-bank(pos.z))<10:hint.text="남쪽 나루에서 건너세요    ·    5  동쪽 전망대"
 update_audio(dt,d.length())
func setup_audio():
 for s in ["wind","river","step","mill"]:
  var a=AudioStreamPlayer.new()
  add_child(a)
  a.stream=load("res://"+s+".wav")
  a.volume_db=-16
  sounds.append(a)
  if s!="step":
   a.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
   a.stream.loop_end=a.stream.get_length()*a.stream.mix_rate
   if DisplayServer.get_name()!="headless" and not shot:a.play()
func update_audio(dt,movement):
 sounds[1].volume_db=-8-min(37.,abs(bank(pos.z)-pos.x)*1.4)+smoothstep(25.,52.,-pos.z)*5.
 sounds[3].volume_db=-12-min(58.,pos.distance_to(wheel.position)*1.7) if grown else -80
 step-=dt
 if step<0 and movement>0 and jump==0:
  sounds[2].pitch_scale=r(.8,1.1)
  sounds[2].play()
  step=.26 if held(KEY_SHIFT) else .4
func _exit_tree():
 for a in sounds:
  a.stop()
  a.stream=null
func camera_guard(eye):
 var to=cam.position
 if grown:
  for i in range(2,21):
   var p=eye.lerp(to,i*.05)
   for o in obstacles:
    if p.y<o[0].y+5.6 and abs(p.x-o[0].x)<o[1]+.18 and abs(p.z-o[0].z)<o[1]*.85:
     cam.position=eye.lerp(to,max(.12,(i-1)*.05))
     return
func clouds():
 seed(912)
 start(stage)
 for j in 22:
  var p=Vector3(r(-130,120),r(47,68),r(-129,-97))
  for i in 5:
   lump(p+Vector3(i*4,r(-1.,1.),0),r(6.,10.),r(4.,10.),Color("fffbe4"))
 finish()
func _notification(what):
 if what==NOTIFICATION_WM_CLOSE_REQUEST:close_game()
func close_game():
 set_process(false)
 for a in sounds:a.stop()
 await get_tree().create_timer(.18).timeout
 get_tree().quit()

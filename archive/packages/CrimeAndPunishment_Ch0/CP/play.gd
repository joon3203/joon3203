extends Node2D

const ART = [preload("res://c9db.png"), preload("res://c24e.png"), preload("res://c14d.png"), preload("res://0bb6.png"), preload("res://c14d.png")]
const WALK = preload("res://5538.png")
const STILL = preload("res://idle.png")
const FACE = preload("res://Serif.otf")
const GOLD = Color("efc886")
const PAPER = Color("fff2d9")
const PLACES = ["다락방","계단참","운하를 따라","알료나 이바노브나의 집","돌아오는 길"]
const WIDTH = [1550.,1620.,2050.,1520.,2050.]
const HEIGHT = [529.,530.,341.,572.,341.]
const SPOTS = [
 [[.12,"소파"],[.35,"창문"],[.54,"원고"],[.70,"은시계"],[.90,"계단으로"]],
 [[.54,"집주인의 문"],[.93,"거리로"]],
 [[.17,"가로등"],[.51,"난간"],[.92,"초인종을 당긴다"]],
 [[.12,"현관"],[.35,"성상 앞의 촛불"],[.62,"시계를 내민다"]],
 [[.08,"골목으로"],[.51,"난간"],[.87,"주머니"]]]
var stage = 0
var x = 420.
var cam = 0.
var t = 0.
var phase = 0.
var direction = 1
var walking = false
var mode = "title"
var lines = []
var after = ""
var choice = ""
var cursor = 0
var watch = false
var honest = false
var sold = false
var counted = false
var memory = false
var fade = 0.
var sound_on = true
var music: AudioStreamPlayer
var paused = false
var clock = 0.
var fx = {"boot":preload("res://boot.wav"),"tick":preload("res://tick.wav"),"bell":preload("res://bell.wav")}

func _ready():
 sound_on = not AudioServer.is_bus_mute(0)
 if DisplayServer.get_name()=="headless":

  return
 music = AudioStreamPlayer.new()
 add_child(music)
 music.stream = preload("res://dusk.wav")
 music.volume_db = -14
 music.finished.connect(music.play.bind(0.0))
 music.play()

func play(id,db,pitch=1.0):
 if DisplayServer.get_name()=="headless": return
 var p = AudioStreamPlayer.new()
 add_child(p)
 p.stream = fx[id]
 p.volume_db = db
 p.pitch_scale = pitch
 p.finished.connect(p.queue_free)
 p.play()

func enter(n):
 stage = n
 x = [250.,144.,124.,170.,1870.][n]
 direction = -1 if n == 4 else 1
 cam = clampf(x-640,0,WIDTH[n]-1280)
 fade = 1.
 mode = "walk"
 walking = false
 if n == 0:
  talk(["칠월 초. 저녁이 되어도 벽은 뜨거웠다.","오늘은 꼭 나가야 한다. 그 여자가 부엌에 없는 틈을 타서.","그런데 뭘 맡기지? 어제까지만 해도 책이 한 권은 있었는데."])
 if n == 3:
  play("bell",-13)
  talk(["문 안쪽에서 쇠사슬이 풀렸다.","알료나|누구시더라?","로지온|지난달에 반지를 맡긴 학생입니다. 라스콜니코프.","알료나|학생이라. ……들어오세요."])
 if n == 4:
  talk(["밖은 아직 환했다. 그게 무엇보다도 뜻밖이었다.","방금까지 옆에 있던 사람이 사라진 것처럼 왼쪽이 허전했다."])

func talk(a,next=""):
 mode = "talk"
 lines = a.duplicate()
 after = next
 walking = false

func ask(id):
 mode = "choice"
 choice = id
 cursor = 0
 walking = false

func options():
 match choice:
  "door": return ["먼저 인사한다","발뒤꿈치를 들고 지나간다"]
  "water": return ["몇 걸음인지 계속 센다","물에 비친 창문을 본다"]
  "pawn": return ["네 루블은 주셔야죠.","아버지 물건입니다."]
  _: return ["한 루블 십오 코페이카.","그 여자의 손도 떨리고 있었다."]

func decide():
 match choice:
  "door":
   honest = cursor == 0
   if honest:
    talk(["로지온|프라스코비야 파블로브나, 방세는 이달 안에……","집주인|학생, 문 좀 받쳐 줘요. 양손이 다 젖어서.","그는 문을 잡았다. 여자가 대야를 안고 지나갔다.","준비해 둔 말이 열두 마디나 남았다."])
   else:
    talk(["물이 출렁였다. 누군가 대야를 바닥에 내려놓았다.","저 손으로 내 방문을 두드릴 때는 어찌나 힘이 좋은지.","아무도 그를 부르지 않았다."])
  "water":
   counted = cursor == 0
   if counted:
    talk(["삼백육십오. 딱 절반이다.","저 집까지의 거리를 내가 왜 이토록 정확히 알아야 하지?"])
   else:
    talk(["건너편 창 하나에 식구들이 모여 앉았다. 수프를 뜨는 팔이 보였다.","배 한 척이 지나가자 식구들이 모두 길어졌다."])
  "pawn":
   memory = cursor == 1
   sold = true
   var a = ["로지온|아버지 물건입니다." if memory else "로지온|네 루블은 주셔야죠.","알료나|그럼 더더욱 찾아가셔야겠네." if memory else "알료나|새것도 그 돈이면 사겠구먼.","알료나|한 루블 반. 이자는 선불이에요. 싫으면 도로 가져가고.","그녀는 시계를 돌려주려 손을 내밀었다.","로지온|……주십시오.","알료나|시계 이자 십오 코페이카, 지난번 반지 이자 이십.","알료나|자, 한 루블 십오 코페이카. 세어 봐요.","손톱 아래 밀가루가 하얗게 끼어 있었다.","로지온|아주머니는 늘 이렇게 혼자 계십니까?","알료나|그건 왜 묻지요?","그는 동전을 세는 척했다. 이번에는 두 번이나 틀렸다."]
   talk(a)
  "end":
   var a = ["돈은 정확했다. 그래서 더는 셀 것이 없었다." if cursor == 0 else "그녀의 손이 떨린 건 늙어서였을까. 내 손은?"]
   if honest: a.append("대야를 든 여자가 생각났다. 그때 나는 시키는 대로 문을 잡아 주었다.")
   if memory: a.append("아버지는 시간을 물으면 늘 시계를 내 귀에 먼저 대 주셨다.")
   a.append("나는 그 집에 시계를 맡기러 갔던가." )
   a.append("그렇다면 어째서, 시계를 꺼내기도 전에 돌아갈 길부터 재어 보았을까.")
   talk(a,"finish")

func nearest():
 var best = -1
 var dist = 130.
 for i in SPOTS[stage].size():
  var d = absf(SPOTS[stage][i][0]*WIDTH[stage]-x)
  if d < dist:
   dist = d
   best = i
 return best

var passed = false
var river = false

func interact():
 var k = nearest()
 if k < 0: return
 match stage*10+k:
  0: talk(["소파 한쪽이 꺼졌다. 누웠을 때 무릎이 닿는 자리다.","두 발만 더 뻗을 수 있다면 생각도 좀 달라질까."])
  1: talk(["창턱의 제라늄은 집주인의 것이다.","물을 주지 않은 지 사흘째인데, 나보다 안색이 좋다."])
  2: talk(["원고|비범한 사람은 자기 양심에 허락할 수 있다……","여기서 펜을 너무 세게 눌렀다. 다음 장에도 ‘허락’이 찍혀 있다."])
  3:
   if watch: talk(["안주머니에서 초침이 뛴다."])
   else:
    watch = true
    talk(["은으로 된 납작한 회중시계. 뒷면에 지구본이 새겨져 있다.","아버지가 남긴 거라곤 이것뿐이다.","태엽을 두 바퀴 감아 안주머니에 넣었다."])
  4:
   if watch: enter(1)
   else: talk(["빈손으로 그 집 문을 두드릴 셈인가. 책상 위를 다시 보자."])
  10: talk(["문 안에서 비누 냄새가 난다."])
  11: enter(2)
  20: talk(["아직 대낮 같은데 벌써 불을 켜 놓았다.","불 켜는 사람도 저녁을 일찍 먹고 싶은 모양이다."])
  21: talk(["쇠 난간이 손바닥에 달라붙을 만큼 뜨거웠다."])
  22: talk(["칠백삼십. 지난번과 한 걸음도 다르지 않다." if counted else "세지 않으려고 했는데, 마지막 수가 저절로 떠올랐다. 칠백삼십.","사 층. 가느다란 종소리가 꼭 양철 쪼가리 같았다."],"visit")
  30:
   if sold: enter(4)
   else: talk(["여기까지 와서 돌아설 건가."])
  31: talk(["성상 앞에 불이 켜져 있다. 마룻바닥에는 먼지 한 톨 없다.","이렇게 닦으려면 하루에 몇 번을 무릎 꿇어야 할까."])
  32:
   if sold: talk(["알료나|더 볼일 있어요?"])
   else: talk(["노파는 시계를 귀에 가져갔다. 둘이서 잠깐 같은 소리를 들었다.","알료나|얼마를 원하시나?"],"pawn")
  40: talk(["그는 골목 어귀에서 멈추었다. 방에 돌아가면 무엇이 먼저 생각날까."],"end")
  41: talk(["물 위엔 불빛뿐이었다. 저녁을 먹던 사람들은 벌써 일어났을까."])
  42: talk(["동전이 서로 부딪힌다. 한 손으로 꽉 쥐면 조용해진다."])

func advance():
 match mode:
  "title": enter(0)
  "walk": interact()
  "choice": decide()
  "finish": get_tree().reload_current_scene()
  "talk":
   lines.pop_front()
   if lines.is_empty():
    match after:
     "": mode = "walk"
     "visit": enter(3)
     "finish": mode = "finish"
     _: ask(after)

func _unhandled_key_input(e):
 if not e.pressed or e.echo: return
 var key = e.physical_keycode
 if key == KEY_M:
  sound_on = not sound_on
  AudioServer.set_bus_mute(0,not sound_on)
 if key == KEY_ESCAPE: paused = not paused
 if paused:
  if key == KEY_R: get_tree().reload_current_scene()
  return
 if mode == "choice" and key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S,KEY_LEFT,KEY_RIGHT]:
  cursor = 1-cursor
  play("tick",-24)
 if key in [KEY_SPACE,KEY_ENTER,KEY_E]: advance()

func move_player(d,dt):
 walking = d != 0
 if not walking: return
 direction = d
 var old = x
 x = clampf(x+d*dt*HEIGHT[stage]*.78,100,WIDTH[stage]*(.64 if stage==3 else .95))
 walking = x != old
 var prev = int(phase/4)
 phase += absf(x-old)*8/HEIGHT[stage]
 if prev != int(phase/4): play("boot",-13,randf_range(.83,1.08))
 if stage==1 and not passed and x>=710:
  passed = true
  talk(["부엌문이 열려 있다. 하필이면 오늘.","집주인|거기 누구예요?"],"door")
 if stage==2 and not river and x>=1025:
  river = true
  talk(["삼백육십삼, 삼백육십사……","난간 너머에서 아이가 웃었다."],"water")

func _process(dt):
 if not paused:
  t += dt
  fade = maxf(0,fade-dt*1.9)
  if watch and not sold:
   clock -= dt
   if clock <= 0:
    play("tick",-26,1.1 if int(t)%2 else .89)
    clock = 1.
  if mode=="walk":
   move_player(int(Input.is_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)),dt)
  cam = lerpf(cam,clampf(x-640,0,WIDTH[stage]-1280),1-exp(-6*dt))
 queue_redraw()

func ink(s,px,py,size=22,c=PAPER,center=false):
 var pos = Vector2(px,py)
 if center: pos.x -= FACE.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5
 draw_string(FACE,pos+Vector2(1,2),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(0,0,0,.83))
 draw_string(FACE,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func shade(y,h,a,b):
 draw_polygon(PackedVector2Array([Vector2(0,y),Vector2(1280,y),Vector2(1280,y+h),Vector2(0,y+h)]),PackedColorArray([Color(.035,.028,.023,a),Color(.035,.028,.023,a),Color(.035,.028,.023,b),Color(.035,.028,.023,b)]))

func actor(px,py,h):
 draw_set_transform(Vector2(px,py),0,Vector2(h/460.,h/460.*.09))
 for i in 12: draw_circle(Vector2(0,0),155-i*11,Color(0,0,0,.09))
 draw_set_transform(Vector2(px,py),0,Vector2(direction,1))
 var tint = Color(.82,.78,.75) if stage!=4 else Color(.5,.52,.67)
 if walking:
  var idx = int(phase)%8
  var scale_factor = h/482.
  draw_texture_rect_region(WALK,Rect2(-192*scale_factor,-489*scale_factor,384*scale_factor,512*scale_factor),Rect2(idx%4*384,floori(idx/4.)*512,384,512),tint)
 else:
  var s = (h+sin(t*2)*1.55)/1480.
  draw_texture_rect(STILL,Rect2(-497*s,-1501*s,1024*s,1536*s),false,tint)
 draw_set_transform(Vector2.ZERO)

func objective():
 match stage:
  0: return "방을 나선다   →" if watch else "책상에서 은시계를 찾는다   →"
  1: return "거리에 나간다   →"
  2: return "%03d   /   730   걸음     →" % clampi(roundi((x-124)/1762.*730),0,730)
  3: return "←   현관으로 돌아간다" if sold else "노파에게 다가간다   →"
  _: return "←   골목으로 돌아간다"

func _draw():
 var w = WIDTH[stage]
 var h = w*.5625
 var y = 623-h*.88
 var tint = Color(.53,.56,.74) if stage==4 else Color.WHITE
 draw_texture_rect(ART[stage],Rect2(-cam,y,w,h),false,tint)
 if stage==0 and watch:
  # Cover the watch with a sliver of the same desk.
  draw_texture_rect_region(ART[0],Rect2(.682*w-cam,y+h*.49,.065*w,h*.036),Rect2(1064,461,55,34))
 for i in 72:
  var p = Vector2(fposmod(i*91.35+t*(5+i%9)-cam*(1.15+i%4*.22),1290),fposmod(i*131.6-t*5+sin(t+i)*9,700))
  draw_circle(p,.65+i%3*.39,Color(1,.83,.54,.23+.19*sin(t+i)))
 actor(x-cam,623,HEIGHT[stage])
 shade(0,142,.76,0)
 shade(552,168,0,.84)
 if mode=="title" or mode=="finish":
  shade(0,720,.6,.87)
  ink("Ф. М. ДОСТОЕВСКИЙ",640,156,18,GOLD,true)
  ink("죄 와 벌" if mode=="title" else "칠백삼십 걸음",640,302,78,PAPER,true)
  draw_line(Vector2(552,350),Vector2(728,350),GOLD,1)
  ink("서장     ·     관처럼 좁은 방" if mode=="title" else "서 장    끝",640,413,26,PAPER,true)
  ink("ENTER     "+("시작하기" if mode=="title" else "처음으로"),640,594,19,Color(1,.84,.59,.82+.17*sin(t*3)),true)
  ink("상트페테르부르크     /     7월",640,666,16,PAPER,true)
 else:
  ink("0%d    /    %s"%[stage+1,PLACES[stage]],43,52,19,GOLD)
  if mode=="walk":
   var obj = objective()
   ink(obj,1235-FACE.get_string_size(obj,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x,52,19)
   var k = nearest()
   for i in SPOTS[stage].size():
    var a = SPOTS[stage][i][0]*w-cam
    if k != i:
     draw_circle(Vector2(a,579),7,Color(0,0,0,.6))
     draw_circle(Vector2(a,579),3,GOLD)
   if k>=0:
    var label = SPOTS[stage][k][1]
    if stage==3 and k==0 and sold: label = "밖으로 나간다"
    if stage==3 and k==2 and sold: label = "노파"
    if stage==0 and k==3 and watch: label = "안주머니"
    var u = clampf(x-cam,178,1102)
    draw_rect(Rect2(u-155,529,310,54),Color(.06,.04,.03,.9))
    ink("E    ·    "+label,u,565,21,GOLD,true)
   ink("A   D    걷기         E    조사         ESC    메뉴",640,689,17,PAPER,true)
  elif mode=="talk":
   shade(355,170,0,.92)
   shade(525,195,.92,1)
   var parts = lines[0].split("|")
   ink(parts[0] if parts.size()>1 else "로지온   /   독백",104,547,19,GOLD)
   draw_line(Vector2(104,568),Vector2(1176,568),Color(.91,.73,.46,.43))
   ink(parts[-1],104,619,25)
   ink("SPACE    계속   ›",1035,682,16,GOLD)
  elif mode=="choice":
   shade(297,423,0,1)
   for i in 2:
    var c = GOLD if cursor==i else PAPER
    if cursor==i: draw_rect(Rect2(275,478+i*64,730,59),Color(.24,.16,.09,.9))
    ink(("›    " if cursor==i else "")+options()[i],640,516+i*64,23,c,true)
   ink("↑  ↓    선택          ENTER    결정",640,672,17,GOLD,true)
 if fade>0: shade(0,720,fade,fade)
 if paused:
  shade(0,720,.89,.93)
  ink("잠시 멈춤",640,260,42,PAPER,true)
  ink("ESC    돌아가기       R    처음부터       M    소리 "+("켜짐" if sound_on else "꺼짐"),640,380,21,GOLD,true)
  ink("←  →    이동       E    조사       SPACE    대화 진행       ↑  ↓    선택",640,470,18,PAPER,true)

extends Node2D
const PlayerScript = preload("res://scripts/player.gd")
const WorldScript = preload("res://scripts/world.gd")
const SAVE := "user://deokamri_v07.json"
var story_stage: int = 0
var cine_kind: String = "choice"
var story_dialogues: Dictionary = {}
var cine_caption: Label
var player: CharacterBody2D
var world: Node2D
var camera: Camera2D
var ui: Control
var dialogue: Panel
var book: Panel
var choice_panel: Panel
var portrait: TextureRect
var speaker: Label
var words: RichTextLabel
var objective: Label
var hint: Label
var toast: Label
var book_body: RichTextLabel
var options: Array[Button] = []
var phase: String = "explore"
var spoken: bool = false
var inspected: bool = false
var decision: int = -1
var trust: int = 0
var evidence: Array = []
var lines: Array = []
var line_index: int = 0
var after_talk: String = ""
var reveal: float = 0
var toast_time: float = 0
var cine_time: float = 0
var bars: Array[ColorRect] = []
var cam_x: float = 0
var font: Font
var qa_mode: bool = false
var qa_clock: float = 0.0
var choice_texts: Array[String] = ["정식 징발 절차와 유예를 요구한다.","한언석에게 대체 수레를 요청한다.","연화와 가족부터 안전한 곳으로 보낸다.","이름과 사정을 빠짐없이 기록한다."]
var reactions: Array[String] = ["유예를 요구하자 군사들의 시선이 강윤에게 모였다. 연화는 그 틈에 외양간 문을 붙잡았다.","군사 하나가 빈 수레를 알아보러 갔다. 명령은 아직 바뀌지 않았다. 오탁은 고삐를 놓지 않았다.","연화를 길 안쪽으로 데려다 주었다. 아이는 외양간을 돌아보며 할아버지를 기다렸다.","오탁과 연화의 이름을 적었다. 빼앗기는 것은 소 한 마리가 아니라 다음 해의 농사였다."]
func _ready() -> void:
	story_dialogues=JSON.parse_string(FileAccess.get_file_as_string("res://data/deokamri_story.json"))
	font = load("res://fonts/Korean.otf") if ResourceLoader.exists("res://fonts/Korean.otf") else ThemeDB.fallback_font
	world = Node2D.new()
	world.set_script(WorldScript)
	add_child(world)
	var floor_body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size=Vector2(2400,160)
	shape.shape=rect
	floor_body.position=Vector2(1200,640)
	floor_body.add_child(shape)
	add_child(floor_body)
	player=CharacterBody2D.new()
	player.set_script(PlayerScript)
	player.position=Vector2(450,560)
	add_child(player)
	camera=Camera2D.new()
	camera.position=Vector2(640,360)
	add_child(camera)
	build_ui()
	var audio := AudioStreamPlayer.new()
	audio.stream=load("res://audio/ambience.wav")
	audio.volume_db=-26
	add_child(audio)
	audio.play()
	qa_mode = "--qa" in OS.get_cmdline_user_args()
	if qa_mode: run_qa()
func panel(pos: Vector2, size: Vector2, paper: bool=false) -> Panel:
	var p:=Panel.new()
	p.position=pos
	p.size=size
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("d6c19b") if paper else Color("151b1def")
	style.border_color=Color("8e7650")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.shadow_color=Color(0,0,0,0.5)
	style.shadow_size=12
	p.add_theme_stylebox_override("panel",style)
	ui.add_child(p)
	return p
func label(parent: Node, text: String, pos: Vector2, size: int=20, color: Color=Color("e8ddc9")) -> Label:
	var l:=Label.new()
	l.text=text
	l.position=pos
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l
func rich(parent: Node, pos: Vector2, size: Vector2, color: Color=Color("e8ddc9")) -> RichTextLabel:
	var r:=RichTextLabel.new()
	r.position=pos
	r.size=size
	r.add_theme_font_override("normal_font",font)
	r.add_theme_font_size_override("normal_font_size",21)
	r.add_theme_color_override("default_color",color)
	r.add_theme_constant_override("line_separation",9)
	r.scroll_active=false
	parent.add_child(r)
	return r
func button(parent: Node, text: String, pos: Vector2, size: Vector2, callback: Callable) -> Button:
	var b:=Button.new()
	b.text=text
	b.position=pos
	b.size=size
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed","focus"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("302b22") if state=="normal" else Color("635138")
		style.border_color=Color("b79a65")
		style.set_border_width_all(1)
		b.add_theme_stylebox_override(state,style)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b
func build_ui() -> void:
	var layer:=CanvasLayer.new()
	add_child(layer)
	ui=Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	var header:=panel(Vector2(32,28),Vector2(390,92))
	header.name="Header"
	label(header,"亡國의 帳簿",Vector2(18,10),14,Color("b69d72"))
	label(header,"덕암리  ·  누렁이의 주인",Vector2(18,35),23)
	var quest:=panel(Vector2(858,28),Vector2(390,92))
	quest.name="Quest"
	label(quest,"1388년  ·  해 질 무렵",Vector2(18,10),15,Color("b69d72"))
	objective=label(quest,"오탁에게 말을 걸어 사정을 듣는다",Vector2(18,40),18)
	var footer:=panel(Vector2(32,659),Vector2(1216,37))
	footer.name="Footer"
	label(footer,"A D / ← → 이동    Shift 달리기    Space 도약    Q 회피    S 낮추기    E 조사 / 대화    J 장부    F5 저장    F9 불러오기",Vector2(13,8),15)
	hint=label(ui,"",Vector2(535,595),20,Color("f5d496"))
	toast=label(ui,"",Vector2(44,620),17,Color("e6c78d"))
	dialogue=panel(Vector2(40,532),Vector2(1200,176))
	portrait=TextureRect.new()
	portrait.position=Vector2(12,12)
	portrait.size=Vector2(140,150)
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dialogue.add_child(portrait)
	speaker=label(dialogue,"",Vector2(185,15),22,Color("d6b779"))
	words=rich(dialogue,Vector2(185,52),Vector2(970,88))
	button(dialogue,"계속  ↵",Vector2(1030,136),Vector2(145,32),advance)
	dialogue.hide()
	choice_panel=panel(Vector2(290,330),Vector2(700,312))
	label(choice_panel,"누렁이를 데려가려는 군사들 앞에서",Vector2(22,17),22)
	label(choice_panel,"선택은 행동과 기록에 남습니다.",Vector2(22,50),16,Color("bca98b"))
	for i in range(4):
		options.append(button(choice_panel,str(i+1)+"  "+choice_texts[i],Vector2(20,87+i*52),Vector2(660,43),choose.bind(i)))
	choice_panel.hide()
	book=panel(Vector2(155,110),Vector2(970,505),true)
	label(book,"덕암리 현장록",Vector2(35,25),28,Color("3b3025"))
	label(book,"軍籍 밖의 사람들",Vector2(35,69),17,Color("69553e"))
	var seam:=ColorRect.new()
	seam.color=Color("a68a60")
	seam.position=Vector2(458,20)
	seam.size=Vector2(3,465)
	book.add_child(seam)
	label(book,"확보한 흔적",Vector2(35,132),22,Color("3b3025"))
	var specimen:=TextureRect.new()
	specimen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	specimen.texture=load("res://art/cow_fixed.png")
	specimen.position=Vector2(85,175)
	specimen.size=Vector2(280,120)
	specimen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	specimen.size=Vector2(280,120)
	specimen.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	specimen.name="Specimen"
	book.add_child(specimen)
	specimen.set_deferred("size",Vector2(280,120))
	label(book,"나의 기록",Vector2(495,25),24,Color("3b3025"))
	label(book,"긴 기록은 마우스 휠로 읽습니다",Vector2(495,421),14,Color("69553e"))
	book_body=rich(book,Vector2(495,82),Vector2(435,335),Color("3b3025"))
	button(book,"장부를 덮는다  ·  J / Esc",Vector2(584,445),Vector2(345,39),toggle_book)
	book.hide()
	cine_caption=label(ui,"",Vector2(110,610),22,Color("e8ddc9"))
	cine_caption.hide()
	for y in [0,650]:
		var bar:=ColorRect.new()
		bar.position=Vector2(0,y)
		bar.size=Vector2(1280,70)
		bar.color=Color.BLACK
		bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ui.add_child(bar)
		bar.hide()
		bars.append(bar)
func _process(dt: float) -> void:
	if qa_mode:
		qa_clock += dt
		if qa_clock > 0.15:
			qa_clock = 0
			var f := FileAccess.open("res://qa/live_state.json",FileAccess.WRITE)
			f.store_string(JSON.stringify({"stage":story_stage,"phase":phase,"x":player.position.x,"y":player.position.y,"grounded":player.is_on_floor(),"animation":player.state,"frame":player.sprite.frame,"spoken":spoken,"inspected":inspected,"decision":decision,"trust":trust,"evidence":evidence,"line":line_index,"chars":words.visible_characters}))
	cam_x=lerpf(cam_x,clampf(player.position.x-530,0,1120),minf(dt*5,1))
	camera.position.x=cam_x+640
	world.position.x=cam_x
	world.camera_x=cam_x
	world.story_stage=story_stage
	player.locked=phase!="explore"
	ui.get_node("Footer").visible=phase=="explore"
	ui.get_node("Header").visible=phase!="cinematic"
	ui.get_node("Quest").visible=phase=="explore"
	camera.zoom=camera.zoom.lerp(Vector2.ONE*(1.045 if phase=="cinematic" else 1.0),minf(dt*2,1))
	if phase=="talk":
		reveal+=dt*32
		words.visible_characters=int(reveal)
	if phase=="cinematic":
		cine_time+=dt
		if cine_kind=="choice" and cine_time>2.2:
			end_cinematic()
			start_talk([["강윤",reactions[decision]]],"complete")
		elif cine_kind=="incident":
			world.incident_time=cine_time
			cine_caption.text="나라가 위태로운 것은 압니다. 그런데 저희 집도 위태롭습니다." if cine_time<2.5 else ("때리지 마십시오!" if cine_time<4.0 else "…")
			if cine_time>7.0:
				story_stage=1
				end_cinematic()
				start_talk(story_lines("line_set_01"),"story_saved")
		elif cine_kind=="departure":
			world.departure_time=cine_time
			cine_caption.text="누렁이는 몇 번이나 뒤를 돌아보았다." if cine_time<4 else "할아버지도 없는데. 누렁이까지 없으면 우리 집은 누가 지켜요?"
			if cine_time>8:
				story_stage=3
				end_cinematic()
				start_talk(story_lines("line_set_02"),"story_saved")
	toast_time=maxf(0,toast_time-dt)
	toast.visible=toast_time>0
	hint.visible=phase=="explore"
	hint.text=""
	if absf(player.position.x-755)<95: hint.text="[ E ]  오탁과 대화"
	elif absf(player.position.x-1030)<110: hint.text="[ E ]  누렁이와 고삐 조사"
	elif absf(player.position.x-1150)<65: hint.text="[ E ]  연화와 대화"
	elif absf(player.position.x-1385)<90: hint.text="[ E ]  징발 군사"
	if decision>=0:
		match story_stage:
			0: objective.text="징발 군사에게 다가간다 →"
			1: objective.text="동쪽 길목에서 별장에게 호소한다 →"
			2: objective.text="외양간으로 돌아가 연화를 만난다 ←"
			3: objective.text="오탁이 있던 자리에서 기록한다 ←"
			4: objective.text="덕암리 종료 · J로 두 기록 비교"
		if story_stage==1 and absf(player.position.x-2180)<110: hint.text="[ E ] 별장에게 소의 징발 중지를 요청"
		if story_stage>=1 and absf(player.position.x-755)<95: hint.text="[ E ] 오탁의 이름을 기록"
		if story_stage>=2 and absf(player.position.x-1030)<110: hint.text="[ E ] 외양간에 남은 가족"
	elif inspected and spoken: objective.text="오탁에게 돌아가 행동을 결정한다"
	elif spoken: objective.text="외양간의 누렁이를 조사한다  →"
	else: objective.text="오탁에게 말을 걸어 사정을 듣는다 →"
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	var k: int=event.physical_keycode
	if k==KEY_F5 and phase=="explore": save_game(); return
	if k==KEY_F9 and phase=="explore": load_game(); return
	if k in [KEY_J,KEY_ESCAPE] and phase in ["book","explore"]: toggle_book(); return
	if phase=="choice":
		if k>=KEY_1 and k<=KEY_4: choose(k-KEY_1)
		return
	if phase=="talk" and k in [KEY_E,KEY_ENTER,KEY_SPACE]: advance(); return
	if phase=="explore" and k==KEY_E: interact()
func interact() -> void:
	if decision>=0 and interact_story(): return
	if absf(player.position.x-755)<95:
		if spoken and inspected and decision<0: show_choices(); return
		if decision>=0:
			start_talk(story_lines("line_set_03")); return
		spoken=true
		start_talk(story_lines("line_set_04"))
	elif absf(player.position.x-1030)<110:
		inspected=true
		if not evidence.has("누렁이의 고삐"): evidence.append("누렁이의 고삐")
		player.trigger("interact",1.2)
		start_talk(story_lines("line_set_05"))
	elif absf(player.position.x-1150)<65:
		start_talk(story_lines("line_set_06"))
	elif absf(player.position.x-1385)<90:
		start_talk(story_lines("line_set_07"))
func start_talk(items: Array, after: String="") -> void:
	lines=items
	line_index=0
	after_talk=after
	phase="talk"
	dialogue.show()
	show_line()
func show_line() -> void:
	speaker.text=lines[line_index][0]
	words.text=lines[line_index][1]
	reveal=0
	words.visible_characters=0
	var key: String="otak_worried" if speaker.text=="오탁" else "gang_worried"
	var path: String="res://art/"+key+".png"
	portrait.texture=load(path) if ResourceLoader.exists(path) else null
	portrait.visible=speaker.text in ["오탁","강윤"]
func advance() -> void:
	if phase!="talk": return
	if words.visible_characters!=-1 and words.visible_characters<words.get_total_character_count(): reveal=10000; words.visible_characters=-1; return
	line_index+=1
	if line_index<lines.size(): show_line(); return
	dialogue.hide()
	phase="explore"
	if after_talk=="story_saved": save_game()
	if after_talk=="complete":
		player.trigger("write",1.3)
		save_game()
		message("덕암리의 기록을 장부에 남겼습니다.  [J] 확인")
func show_choices() -> void:
	phase="choice"
	choice_panel.show()
	options[0].grab_focus()
func choose(index: int) -> void:
	if phase!="choice": return
	decision=index
	trust=2 if index==2 else 1
	var choice_trace: String=["절차 요구 · 유예 확답 없음","대체 수레 요청 · 명령 유지","가족 보호 · 연화와 대화","현장 기록 · 목격과 보고 구분"][index]
	if not evidence.has(choice_trace): evidence.append(choice_trace)
	choice_panel.hide()
	phase="cinematic"
	cine_time=0
	cine_kind="choice"
	player.trigger("fear",2.2)
	for bar in bars: bar.show()
func toggle_book() -> void:
	if phase=="book": book.hide(); phase="explore"; return
	if phase!="explore": return
	phase="book"
	book.show()
	book.get_node("Specimen").visible=inspected
	for child in book.get_children():
		if child.has_meta("evidence"): child.queue_free()
	var e:=rich(book,Vector2(35,310),Vector2(390,155),Color("4c3d2b"))
	e.set_meta("evidence",true)
	e.text="01  누렁이의 고삐\n손때가 묻고 닳은 밧줄.\n한 가족의 다음 봄이었다." if inspected else "아직 발견한 흔적이 없다.\n외양간에서 누렁이를 살펴보자."
	book_body.text="오탁. 덕암리의 농민.\n며느리와 손녀 연화가 있음.\n\n" if spoken else "먼저 마을 사람들의 말을 듣자.\n"
	if decision>=0: book_body.text+="내가 한 일\n"+choice_texts[decision]+"\n\n"+reactions[decision]
	else: book_body.text+="아직 내 행동을 결정하지 않았다."
	if story_stage>=1:
		book_body.text="공식 보고\n징발 과정에서 농민이 저항하다 넘어져 사망.\n\n내가 본 일\n군사가 오탁을 밀쳤다. 외양간 옆 돌에 머리를 부딪힌 뒤 숨졌다.\n\n오탁. 농민. 며느리와 여덟 살 손녀 연화가 남음."
	if story_stage>=3: book_body.text+="\n누렁이는 군량 수레에 매여 징발됨."
	if story_stage==4: book_body.text+="\n\n기록 완료 · 원인과 책임을 생략하지 않는다."
	if story_stage>=1 and decision>=0: book_body.text+="\n\n내가 택한 행동\n"+choice_texts[decision]
	book_body.scroll_active=true
func message(text: String) -> void:
	toast.text=text
	toast_time=4
func save_game() -> void:
	var content: Dictionary={"version":1,"story_stage":story_stage,"x":player.position.x,"spoken":spoken,"inspected":inspected,"decision":decision,"trust":trust,"evidence":evidence}
	var file:=FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
	if file==null: message("저장 실패: 파일을 열 수 없습니다."); return
	file.store_string(JSON.stringify(content))
	file.close()
	var err: Error=DirAccess.rename_absolute(SAVE+".tmp",SAVE)
	message("기록과 위치를 저장했습니다." if err==OK else "저장 실패: 파일 교체 오류")
func load_game() -> void:
	if not FileAccess.file_exists(SAVE): message("저장된 기록이 없습니다."); return
	var data: Variant=JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not data is Dictionary or data.get("version",0)!=1: message("저장 파일을 읽을 수 없습니다."); return
	player.position=Vector2(clampf(float(data.get("x",450)),55,2345),560)
	player.velocity=Vector2.ZERO
	spoken=bool(data.get("spoken",false))
	inspected=bool(data.get("inspected",false))
	decision=clampi(int(data.get("decision",-1)),-1,3)
	trust=int(data.get("trust",0))
	story_stage=clampi(int(data.get("story_stage",0)),0,4)
	world.incident_time=8.0 if story_stage>=1 else 0.0
	world.departure_time=8.0 if story_stage>=3 else 0.0
	evidence=data.get("evidence",[])
	message("위치와 장부 기록을 불러왔습니다.")
func run_qa() -> void:
	# QA sends input through the same engine Input pipeline and saves real viewport pixels.
	await get_tree().create_timer(1).timeout
	print("QA_READY floor=",player.is_on_floor()," y=",player.position.y)

func end_cinematic() -> void:
	for bar in bars: bar.hide()
	cine_caption.hide()

func begin_story_cinematic(kind: String) -> void:
	cine_kind=kind
	cine_time=0
	phase="cinematic"
	cine_caption.show()
	for bar in bars: bar.show()
	player.trigger("fear",8.0)

func interact_story() -> bool:
	var x: float=player.position.x
	if story_stage==0 and absf(x-1385)<90:
		player.position.x=865
		begin_story_cinematic("incident")
		return true
	if story_stage==1 and absf(x-2180)<110:
		story_stage=2
		start_talk(story_lines("line_set_08"),"story_saved")
		return true
	if story_stage==2 and absf(x-1030)<110:
		begin_story_cinematic("departure")
		return true
	if story_stage>=1 and absf(x-755)<95:
		if story_stage==3:
			story_stage=4
			if not evidence.has("오탁의 죽음 · 직접 목격"): evidence.append("오탁의 죽음 · 직접 목격")
			player.trigger("write",1.5)
			start_talk(story_lines("line_set_09"),"story_saved")
		else:
			start_talk(story_lines("line_set_10"))
		return true
	if story_stage>=1 and absf(x-1385)<90:
		start_talk(story_lines("line_set_11"))
		return true
	if story_stage>=3 and absf(x-1030)<110:
		start_talk(story_lines("line_set_12"))
		return true
	return false

func story_lines(key: String) -> Array:
	return story_dialogues.get(key,[])

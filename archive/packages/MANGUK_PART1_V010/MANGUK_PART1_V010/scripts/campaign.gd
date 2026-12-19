extends "res://scripts/village.gd"
const CampaignWorld=preload("res://scripts/campaign_world.gd")
const CAMPAIGN_SAVE="user://campaign_v09.json"
var portraits: Dictionary={}
var chapter_tint: CanvasModulate
var scene_label: Label
var chapters: Array=[]
var chapter: int=0
var step: int=0
var unlocked: int=0
var event: Dictionary={}
var journal: Array=[]
var decisions: Dictionary={}
var relations: Dictionary={}
var pending_effect: String=""
var target_x: float=500
var dialogue_pages: Array[String]=[]
var page_index: int=0
var journal_index: int=0
var book_list: RichTextLabel
var book_prev: Button
var book_next: Button
var menu: Panel
var end_panel: Panel
var menu_buttons: Array[Button]=[]
var entry_speaker: String=""
var hazard_nodes: Array[Node]=[]
var arrows: Array[float]=[]
var arrow_clock: float=0
var encounter_clock: float=0
var encounter_hits: int=0
var hit_cooldown: float=0
var transition_time: float=0
var playtime: float=0
var caption: Label
var progress_label: Label
var flow_log: Array=[]
func _ready() -> void:
	super._ready()
	world.queue_free()
	world=Node2D.new()
	world.set_script(CampaignWorld)
	add_child(world)
	move_child(world,0)
	var payload: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign.json"))
	chapters=payload.chapters
	if "--qa-fast" in OS.get_cmdline_user_args(): Engine.time_scale=2.0
	player.position=Vector2(300,560)
	get_window().title="MANGUK · 망국의 장부 · 미술 개정판 0.10"
	build_refinement()
	for c in ui.get_node("Header").get_children():
		if c is Label and c.position.y>20: c.text="제1부 · 회군"
	ui.get_node("Footer").get_child(0).text="A D 이동   Shift 달리기   Space 도약   Q 회피   S 낮추기   E 조사/대화   J 장부   F5 저장   F9 불러오기   Esc 메뉴"
	book.get_node("Specimen").hide()
	for child in book.get_children():
		if child is Label and child.position.x<450:
			if child.position.y==25:child.text="제1부 · 두 권의 장부"
			if child.position.y==132:child.hide()
	book_list=rich(book,Vector2(35,120),Vector2(390,290),Color("4c3d2b"))
	book_list.scroll_active=true
	book_prev=button(book,"← 이전 기록",Vector2(35,445),Vector2(170,39),browse_record.bind(-1))
	book_next=button(book,"다음 기록 →",Vector2(225,445),Vector2(170,39),browse_record.bind(1))
	caption=label(ui,"",Vector2(72,148),25,Color("dfc695"))
	progress_label=label(ui,"",Vector2(50,124),15,Color("bca98b"))
	menu=panel(Vector2(285,125),Vector2(710,505))
	label(menu,"망국의 장부",Vector2(35,20),36,Color("e0c28b"))
	label(menu,"제1부 · 회군  /  미술 개정판 0.10",Vector2(35,75),20)
	button(menu,"처음부터",Vector2(35,130),Vector2(195,45),new_campaign)
	button(menu,"저장 이어하기",Vector2(255,130),Vector2(195,45),load_game)
	button(menu,"돌아가기",Vector2(475,130),Vector2(195,45),close_menu)
	label(menu,"해금된 화부터 다시 시작 · 이전 선택은 해당 화부터 다시 기록",Vector2(35,195),16)
	for i in range(10):
		var b:=button(menu,str(i+1)+"화 · "+str(chapters[i].title),Vector2(35+(i%2)*335,233+int(i/2)*48),Vector2(310,40),select_chapter.bind(i))
		b.add_theme_font_size_override("font_size",16)
		menu_buttons.append(b)
	end_panel=panel(Vector2(310,170),Vector2(660,380))
	label(end_panel,"제1부 끝 · 망국의 장부",Vector2(40,40),31)
	label(end_panel,"그들의 이름은 장부에 남았다.\n강윤 — 현재 생존.",Vector2(40,108),23)
	button(end_panel,"마지막 장부 읽기",Vector2(40,230),Vector2(275,48),ending_book)
	button(end_panel,"화 선택 / 다시 시작",Vector2(345,230),Vector2(275,48),show_menu)
	end_panel.hide()
	phase="menu"
	refresh_menu()
func new_campaign() -> void:
	chapter=0;step=0;unlocked=0;journal=[];evidence=[];decisions={};relations={};playtime=0
	menu.hide();end_panel.hide();enter_chapter()
func refresh_menu() -> void:
	for i in range(10): menu_buttons[i].disabled=i>unlocked
func show_menu() -> void:
	if phase not in ["menu","ending"]: pending_effect=phase
	phase="menu";menu.show();end_panel.hide();refresh_menu()
func close_menu() -> void:
	menu.hide()
	if event.is_empty(): new_campaign()
	elif step>=chapters[chapter].steps.size(): phase="ending";end_panel.show()
	else: phase=pending_effect if pending_effect!="" else "explore"
func select_chapter(index: int) -> void:
	if index>unlocked: return
	chapter=index;step=0
	journal=journal.filter(func(r):return int(r.chapter)<chapter)
	for key in decisions.keys():
		if int(str(key).substr(2,2))>=chapter+1: decisions.erase(key)
	evidence=[]
	for ci in range(chapter):
		for item in chapters[ci].steps:
			if item.type=="investigate" and not evidence.has(item.get("evidence",item.title)):evidence.append(item.get("evidence",item.title))
	relations={}
	for d in decisions.values():relations[d.effect]=int(relations.get(d.effect,0))+1
	menu.hide();end_panel.hide();enter_chapter()
func enter_chapter() -> void:
	clear_hazards()
	world.region=chapters[chapter].location
	world.chapter_no=chapter+1
	world.story_stage=0;world.incident_time=0;world.departure_time=0
	if chapter==2:
		for si in range(mini(step,chapters[chapter].steps.size())):
			var prior_text: String=chapters[chapter].steps[si].get("text","")
			if prior_text.contains("머리가 외양간"):world.incident_time=8;world.story_stage=1
			if prior_text.contains("수레에 매여 끌려"):world.story_stage=3
	player.position=Vector2(250,560);player.velocity=Vector2.ZERO
	cam_x=0
	caption.text="제%d화. %s"%[chapter+1,chapters[chapter].title]
	unlocked=maxi(unlocked,chapter)
	begin_step()
func begin_step() -> void:
	clear_hazards()
	dialogue.hide();choice_panel.hide();book.hide()
	for bar in bars: bar.hide()
	event=chapters[chapter].steps[mini(step,chapters[chapter].steps.size()-1)]
	world.region=event.get("region",chapters[chapter].location)
	world.period=event.get("period","저녁")
	world.raining=world.region in ["camp","detention"] and chapter<2
	scene_label.text=event.get("place","")+" · "+event.get("period","")
	chapter_tint.color=Color("8394b3") if world.period=="밤" else Color("e4edf0") if chapter<2 else Color.WHITE
	if step>=chapters[chapter].steps.size():
		world.npc=""
		if chapter==9:
			phase="ending";world.marker_kind="";end_panel.show();save_game();return
		phase="exit";target_x=2200;world.marker_x=target_x;world.marker_kind="exit";world.npc="";return
	target_x=float(event.x)
	world.marker_x=target_x;world.marker_kind=event.type;world.npc=event.get("who","")
	if chapter==2:
		var txt: String=event.get("text","")
		if txt.contains("머리가 외양간"): world.incident_time=8;world.story_stage=1
		if txt.contains("수레에 매여 끌려"): world.story_stage=3
	match event.type:
		"cutscene","narrate":
			phase="transition";transition_time=0
			if event.get("continuous",false):open_event_text();return
			caption.text=("같은 시각 · "+event.get("place","") if event.get("observer",false) else "제%d화 · %s"%[chapter+1,chapters[chapter].title])
			for bar in bars: bar.show()
		"choice": show_choices()
		"encounter": begin_encounter()
		_: phase="explore"
func _process(dt: float) -> void:
	if not is_instance_valid(world) or chapters.is_empty(): return
	playtime+=dt
	var focus_x: float=target_x if event.get("observer",false) else player.position.x
	cam_x=lerpf(cam_x,clampf(focus_x-530,0,1120),minf(dt*5,1))
	camera.position.x=cam_x+640;world.position.x=cam_x;world.camera_x=cam_x;world.player_x=player.position.x
	player.locked=phase not in ["explore","exit","encounter"]
	player.visible=not event.get("observer",false) or phase in ["menu","ending","book","exit"]
	camera.zoom=Vector2.ONE # Preserve the same floor and pixel grid during dialogue.
	ui.get_node("Footer").visible=phase in ["explore","exit","encounter"]
	ui.get_node("Header").visible=phase in ["explore","exit","encounter"]
	ui.get_node("Quest").visible=phase in ["explore","exit","encounter"]
	caption.visible=phase=="transition"
	progress_label.visible=phase in ["explore","exit","encounter"]
	progress_label.text="제%d화 · %s"%[chapter+1,chapters[chapter].title]
	hint.visible=phase in ["explore","exit","encounter"]
	hint.text=""
	if phase=="explore":
		var target_name: String=event.get("title",event.get("who","기록"))
		objective.text=target_name+ (" →" if target_x>player.position.x else " ←")
		if absf(player.position.x-target_x)<100: hint.text="[ E ] "+target_name
	elif phase=="exit":
		objective.text="다음 여정 · "+str(chapters[mini(chapter+1,9)].title)+" →"
		if absf(player.position.x-target_x)<100: hint.text="[ E ] 다음 화로"
	elif phase=="encounter": update_encounter(dt)
	if phase=="talk":
		reveal+=dt*38;words.visible_characters=int(reveal)
	if phase=="transition":
		transition_time+=dt
		world.scene_dark=sin(minf(transition_time,1.2)/1.2*PI)*0.6
		if transition_time>=1.2:
			world.scene_dark=0
			for bar in bars: bar.hide()
			open_event_text()
	toast_time=maxf(0,toast_time-dt);toast.visible=toast_time>0
	if qa_mode:
		qa_clock+=dt
		if qa_clock>0.12:
			qa_clock=0
			var f:=FileAccess.open("res://qa/campaign_live.json",FileAccess.WRITE)
			f.store_string(JSON.stringify({"chapter":chapter+1,"step":step,"id":event.get("id",""),"type":event.get("type",""),"phase":phase,"x":player.position.x,"y":player.position.y,"grounded":player.is_on_floor(),"animation":player.state,"target":target_x,"page":page_index,"pages":dialogue_pages.size(),"chars":words.visible_characters,"journal":journal.size(),"evidence":evidence.size(),"decisions":decisions.size(),"unlocked":unlocked+1,"hits":encounter_hits}))
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	var k: int=e.physical_keycode
	if k==KEY_ESCAPE:
		if phase=="book": toggle_book()
		elif phase=="menu": close_menu()
		elif phase!="transition": show_menu()
		return
	if k==KEY_F5 and phase not in ["menu","transition","book"]: save_game();return
	if k==KEY_F9: load_game();return
	if phase=="book" and k in [KEY_LEFT,KEY_RIGHT]:browse_record(-1 if k==KEY_LEFT else 1);return
	if k==KEY_J and phase in ["book","explore","exit","ending"]:toggle_book();return
	if phase=="choice" and k>=KEY_1 and k<=KEY_4: choose(k-KEY_1);return
	if phase=="talk" and k in [KEY_E,KEY_ENTER,KEY_SPACE]:advance();return
	if k==KEY_E and phase in ["explore","exit"]:interact()
func interact() -> void:
	if absf(player.position.x-target_x)>100: return
	if phase=="exit": chapter+=1;step=0;enter_chapter();save_game();return
	if event.type=="investigate":
		var ev: String=event.get("evidence",event.title)
		if not evidence.has(ev):evidence.append(ev)
		player.trigger("interact",0.7)
	if event.type=="record":
		var id: String=event.id
		if not journal.any(func(r):return r.id==id):journal.append({"id":id,"chapter":chapter,"title":event.title,"official":event.official,"personal":event.personal})
		player.trigger("write",1.0)
	open_event_text()
func open_event_text(text_override: String="",who_override: String="") -> void:
	var text: String=text_override if text_override!="" else event.get("text","")
	if event.type=="record" and text_override=="":text="공식 기록\n"+str(event.official)+"\n\n개인 기록\n"+str(event.personal)
	entry_speaker=who_override if who_override!="" else event.get("who",event.get("title","기록"))
	# Dialogue staging: preserve a clear gap instead of overlapping the speaker.
	if entry_speaker in ["손도익","한언석","유서련","유정현","정무생","오탁","연화"] and absf(player.position.x-target_x)<85:
		var side: float=-1.0 if player.position.x<=target_x else 1.0
		player.position.x=clampf(target_x+side*85,55,2345)
		player.facing=-side
	dialogue_pages=[]
	while text.length()>110:
		var end: int=text.rfind(". ",110)
		if end<45:end=text.rfind(" ",110)
		if end<45:end=110
		else:end+=1
		dialogue_pages.append(text.left(end).strip_edges());text=text.substr(end).strip_edges()
	dialogue_pages.append(text)
	page_index=0;phase="talk";dialogue.show();show_campaign_page()
func show_campaign_page() -> void:
	speaker.text=entry_speaker+(" · 마음속 기록" if event.get("voice","")=="thought" else "")
	if dialogue_pages.size()>1:speaker.text+="  ·  %d/%d"%[page_index+1,dialogue_pages.size()]
	words.text=dialogue_pages[page_index];words.visible_characters=0;reveal=0
	portrait.visible=portraits.has(entry_speaker) or entry_speaker=="오탁"
	if portraits.has(entry_speaker):portrait.texture=portraits[entry_speaker]
	elif entry_speaker=="오탁":portrait.texture=load("res://art/otak_worried.png")
	var left: float=196 if portrait.visible else 38
	speaker.position.x=left;words.position.x=left;words.size.x=1162-left
	if event.get("voice","")=="thought":words.add_theme_color_override("default_color",Color("c4cdd2"))
	else:words.add_theme_color_override("default_color",Color("e8ddc9"))

func advance() -> void:
	if phase!="talk":return
	if words.visible_characters>=0 and words.visible_characters<words.get_total_character_count():reveal=10000;words.visible_characters=-1;return
	page_index+=1
	if page_index<dialogue_pages.size():show_campaign_page();return
	dialogue.hide();finish_step()
func finish_step() -> void:
	flow_log.append({"chapter":chapter+1,"step":step,"id":event.id})
	if qa_mode:
		var f:=FileAccess.open("res://qa/campaign_flow.json",FileAccess.WRITE);f.store_string(JSON.stringify(flow_log))
	step+=1;begin_step();save_game()
func show_choices() -> void:
	phase="choice";choice_panel.show()
	choice_panel.get_child(0).text="어떻게 행동할 것인가"
	choice_panel.get_child(1).text=event.text
	choice_panel.get_child(1).add_theme_font_size_override("font_size",14)
	for i in range(options.size()):
		options[i].visible=i<event.options.size()
		if i<event.options.size(): options[i].text=str(i+1)+"  "+str(event.options[i])
	options[0].grab_focus()
func choose(index: int) -> void:
	if phase!="choice" or index>=event.options.size():return
	decisions[event.id]={"index":index,"action":event.options[index],"effect":event.effects[index]}
	var effect: String=event.effects[index]
	relations[effect]=int(relations.get(effect,0))+1
	choice_panel.hide()
	open_event_text(event.reactions[index],"강윤")
func begin_encounter() -> void:
	phase="encounter";encounter_clock=0;hit_cooldown=0;encounter_hits=0;arrows=[];arrow_clock=0
	player.position=Vector2(430,560);player.velocity=Vector2.ZERO
	world.danger=event.get("kind","")!="escort";target_x=1900;world.marker_x=1900
	if event.get("kind","")=="escort":
		player.position.x=760;target_x=1140;world.marker_x=target_x;return
	for x in world.obstacle_positions:
		var b:=StaticBody2D.new();var c:=CollisionShape2D.new();var r:=RectangleShape2D.new()
		r.size=Vector2(40,38);c.shape=r;b.position=Vector2(x,541);b.add_child(c);add_child(b);hazard_nodes.append(b)
func clear_hazards() -> void:
	for n in hazard_nodes: n.queue_free()
	hazard_nodes=[]
	if is_instance_valid(world):world.danger=false;world.arrows.clear()
func update_encounter(dt: float) -> void:
	encounter_clock+=dt;hit_cooldown=maxf(0,hit_cooldown-dt)
	objective.text=event.get("title","동쪽으로 이동")+" →"
	hint.text="Shift 달리기 · Space 넘기 · S 낮추기 / Q 회피"
	if event.get("kind","")=="escort":hint.text="연화와 가족이 있는 외양간 안쪽으로 이동"
	elif event.get("kind","")=="defend":
		arrow_clock+=dt
		if arrow_clock>2.4:
			arrow_clock=0;arrows.append(player.position.x+430)
		for i in range(arrows.size()-1,-1,-1):
			var before: float=arrows[i];arrows[i]-=dt*480
			if before>=player.position.x-18 and arrows[i]<=player.position.x+18 and player.position.y>535 and player.state not in ["crouch","dodge"] and hit_cooldown==0:
				encounter_hits+=1;hit_cooldown=1.0;player.trigger("hurt",0.25)
				message("화살을 보며 몸을 낮추거나 회피하십시오.")
			if arrows[i]<player.position.x-650:arrows.remove_at(i)
	world.arrows=arrows

	if encounter_hits>=4:
		player.position=Vector2(430,560);player.velocity=Vector2.ZERO;encounter_hits=0;encounter_clock=0;message("안전한 지점에서 다시 시도합니다.")
	if player.position.x>target_x-50:
		clear_hazards();open_event_text()
func toggle_book() -> void:
	if phase=="book":
		book.hide();phase=pending_effect
		if phase=="ending":end_panel.show()
		return
	if phase not in ["explore","exit","ending"]:return
	pending_effect=phase;phase="book";end_panel.hide();book.show();journal_index=maxi(0,journal.size()-1);render_book()
func ending_book() -> void:
	phase="ending";toggle_book()
func browse_record(delta: int) -> void:
	journal_index=clampi(journal_index+delta,0,maxi(0,journal.size()-1));render_book()
func render_book() -> void:
	book.get_node("Specimen").hide()
	book_list.text="발견한 증거  %d\n\n"%evidence.size()+"\n".join(evidence)
	book_list.text+="\n\n선택한 행동\n"
	for d in decisions.values():book_list.text+="• "+str(d.action)+"\n"
	book_body.scroll_active=true
	if journal.is_empty():book_body.text="아직 개인 장부에 기록을 남기지 않았다.\n\n현장을 조사하고 기록 지점에서 E를 누른다.";return
	var r: Dictionary=journal[journal_index]
	book_body.text="%d / %d · 제%d화\n%s\n\n공식 기록\n%s\n\n개인 기록\n%s"%[journal_index+1,journal.size(),r.chapter+1,r.title,r.official,r.personal]
	book_body.scroll_to_line(0)
func save_game() -> void:
	if chapters.is_empty():return
	var data: Dictionary={"version":2,"event_id":event.get("id",""),"finished":step>=chapters[chapter].steps.size(),"chapter":chapter,"step":step,"unlocked":unlocked,"journal":journal,"evidence":evidence,"decisions":decisions,"relations":relations,"x":player.position.x,"playtime":playtime}
	var f:=FileAccess.open(CAMPAIGN_SAVE+".tmp",FileAccess.WRITE)
	if f==null:message("저장 실패");return
	f.store_string(JSON.stringify(data));f.close()
	if DirAccess.rename_absolute(CAMPAIGN_SAVE+".tmp",CAMPAIGN_SAVE)!=OK:message("저장 파일 교체 실패")
func load_game() -> void:
	if not FileAccess.file_exists(CAMPAIGN_SAVE):message("캠페인 저장이 없습니다.");return
	var d: Variant=JSON.parse_string(FileAccess.get_file_as_string(CAMPAIGN_SAVE))
	if not d is Dictionary or int(d.get("version",0)) not in [1,2]:message("저장 형식이 올바르지 않습니다.");return
	if not d.get("journal") is Array or not d.get("evidence") is Array or not d.get("decisions") is Dictionary:message("저장 기록을 읽을 수 없습니다.");return
	chapter=clampi(int(d.get("chapter",0)),0,9);step=clampi(int(d.get("step",0)),0,chapters[chapter].steps.size())
	# Stable IDs preserve v0.9 saves despite restored dialogue and reordered beats.
	if int(d.version)==1:
		var old_ids: Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/v09_step_ids.json"))
		var old_step: int=int(d.get("step",0))
		if old_step>=old_ids[chapter].size():step=chapters[chapter].steps.size()
		else:
			for si in range(chapters[chapter].steps.size()):
				if chapters[chapter].steps[si].id==old_ids[chapter][old_step]:step=si;break
	elif d.get("finished",false):step=chapters[chapter].steps.size()
	else:
		for si in range(chapters[chapter].steps.size()):
			if chapters[chapter].steps[si].id==d.get("event_id",""):step=si;break
	unlocked=clampi(int(d.get("unlocked",chapter)),chapter,9)
	journal=d.journal;evidence=d.evidence;evidence.erase("유정현의 승인과 자백")
	var renamed_evidence: Dictionary={"봉쇄된 집의 봉인":"유가 봉쇄 보고","불탄 군량 문서":"서책 반출 전언 · 미확인"}
	for i in range(evidence.size()):
		if renamed_evidence.has(evidence[i]):evidence[i]=renamed_evidence[evidence[i]]
	decisions=d.decisions;relations=d.get("relations",{});playtime=float(d.get("playtime",0))
	menu.hide();end_panel.hide();enter_chapter()
	if phase in ["explore","exit"]:player.position.x=clampf(float(d.get("x",250)),55,2345)
	message("제%d화의 진행과 장부를 불러왔습니다."%[chapter+1])

func build_refinement() -> void:
	chapter_tint=CanvasModulate.new();add_child(chapter_tint)
	var atlas: Texture2D=load("res://art/portraits_v10.png")
	var names: Array=["강윤","손도익","한언석","유서련","유정현","정무생"]
	for i in range(names.size()):
		var face:=AtlasTexture.new();face.atlas=atlas
		face.region=Rect2((i%3)*512,int(i/3)*512,512,512)
		portraits[names[i]]=face
	portrait.position=Vector2(12,10);portrait.size=Vector2(156,156)
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var header: Panel=ui.get_node("Header")
	header.size=Vector2(342,84)
	var quest: Panel=ui.get_node("Quest")
	quest.position=Vector2(820,28);quest.size=Vector2(428,92)
	scene_label=quest.get_child(0)
	objective.size=Vector2(390,42);objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	objective.add_theme_font_size_override("font_size",16)
	objective.position.y=37
	var decoration:=Node2D.new();decoration.set_script(load("res://scripts/paper.gd"));book.add_child(decoration);book.move_child(decoration,0)
	for p in [dialogue,choice_panel,header,quest]:
		var style:=StyleBoxFlat.new();style.bg_color=Color("101719f5");style.border_color=Color("756044")
		style.set_border_width_all(1);style.border_width_top=2;style.shadow_size=10;style.shadow_color=Color(0,0,0,0.4)
		p.add_theme_stylebox_override("panel",style)

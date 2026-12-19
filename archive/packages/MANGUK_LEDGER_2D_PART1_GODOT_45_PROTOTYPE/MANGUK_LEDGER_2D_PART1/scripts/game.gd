extends Node2D
## 《망국의 장부》 제1부 — story-first 2D side-scrolling prototype.
## No combat grind. Evidence, testimony, book entries, and short contextual action.

const VIEW_W: float = 1280.0
const VIEW_H: float = 720.0
const WORLD_W: float = 1810.0
const SAVE_FILE: String = "user://manguk_part1_save.json"
const BG_KEYS: Array[String] = ["camp", "river", "village", "detention", "forest", "fortress", "infirmary", "courtyard", "archive", "capital"]
const GOLD: Color = Color(0.84,0.70,0.48,1)
const PAPER: Color = Color(0.92,0.87,0.75,1)
const WHITE: Color = Color(0.96,0.95,0.90,1)
const FAINT: Color = Color(0.64,0.68,0.66,1)
const RED: Color = Color(0.76,0.34,0.31,1)
const DARK: Color = Color(0.05,0.08,0.11,1)

var font: Font
var heading_font: Font
var content: Dictionary = {}
var chapters: Array = []
var backgrounds: Dictionary = {}
var sprites: Dictionary = {}
var talk_panel: Texture2D
var ox_sprite: Texture2D
var rain_audio: AudioStreamPlayer
var music_audio: AudioStreamPlayer
var chapter_idx: int = 0
var step_idx: int = 0
var player_x: float = 165.0
var facing: float = 1.0
var walking: bool = false
var cam_x: float = 0.0
var walk_phase: float = 0.0
var t: float = 0.0
var mode: String = "title"
var previous_mode: String = "play"
var current_step: Dictionary = {}
var pages: Array[String] = []
var page_idx: int = 0
var selected: int = 0
var decisions: Dictionary = {}
var discovered: Array[String] = []
var records: Array[Dictionary] = []
var action_index: int = 0
var action_error: int = 0
var played_seconds: float = 0.0
var journal_tab: int = 0
var notice: String = ""
var notice_t: float = 0.0
var deduction_feedback: String = ""
var chapter_card_t: float = 0.0
var saved_ever: bool = false
var active_character: String = ""

func _ready() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Noto Sans CJK KR", "Apple SD Gothic Neo", "Nanum Gothic", "Malgun Gothic", "Arial"])
	font = f
	var hf := SystemFont.new()
	hf.font_names = PackedStringArray(["Nanum Myeongjo", "Noto Serif CJK KR", "Noto Sans CJK KR", "Malgun Gothic"])
	heading_font = hf
	var file: FileAccess = FileAccess.open("res://data/story.json", FileAccess.READ)
	if file == null:
		push_error("story.json not found")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("story.json invalid")
		return
	content = parsed
	chapters = content.get("chapters", [])
	for key in BG_KEYS:
		backgrounds[key] = load("res://art/backgrounds/%s.jpg" % key)
	for character_name in ["gang", "doik", "jeong", "han", "seo", "yu", "otak", "yeonhwa", "guard", "envoy"]:
		for j in range(4):
			sprites["%s_%d" % [character_name,j]] = load("res://art/characters/%s_%d.png" % [character_name,j])
	talk_panel = load("res://art/ui/dialogue.png")
	ox_sprite = load("res://art/props/nureongi.png")
	rain_audio = AudioStreamPlayer.new()
	add_child(rain_audio)
	rain_audio.volume_db = -20.0
	var rain_stream: AudioStreamWAV = load("res://audio/rain.wav")
	rain_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	rain_audio.stream = rain_stream
	rain_audio.play()
	music_audio = AudioStreamPlayer.new()
	add_child(music_audio)
	music_audio.volume_db = -23.0
	var theme_stream: AudioStreamWAV = load("res://audio/theme.wav")
	theme_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	music_audio.stream = theme_stream
	music_audio.play()
	saved_ever = FileAccess.file_exists(SAVE_FILE)
	set_process(true)
	queue_redraw()

func chapter() -> Dictionary:
	if chapters.is_empty():
		return {}
	return chapters[clampi(chapter_idx,0,chapters.size()-1)]

func all_steps() -> Array:
	return chapter().get("steps", [])

func reset_game() -> void:
	chapter_idx = 0
	step_idx = 0
	player_x = 165.0
	cam_x = 0.0
	decisions.clear()
	discovered.clear()
	records.clear()
	played_seconds = 0.0
	chapter_card_t = 2.7
	mode = "play"
	process_step()
	write_save()

func resume_game() -> void:
	if not FileAccess.file_exists(SAVE_FILE):
		reset_game()
		return
	var file: FileAccess = FileAccess.open(SAVE_FILE, FileAccess.READ)
	if file == null:
		reset_game()
		return
	var val: Variant = JSON.parse_string(file.get_as_text())
	if typeof(val) != TYPE_DICTIONARY:
		reset_game()
		return
	var data: Dictionary = val
	chapter_idx = clampi(int(data.get("chapter",0)),0,chapters.size()-1)
	step_idx = clampi(int(data.get("step",0)),0,all_steps().size())
	player_x = clampf(float(data.get("x",165.0)),70.0,WORLD_W-70.0)
	decisions = data.get("decisions",{})
	discovered.clear()
	for item in data.get("discovered",[]):
		discovered.append(str(item))
	records.clear()
	for rec in data.get("records",[]):
		if typeof(rec) == TYPE_DICTIONARY:
			records.append(rec)
	played_seconds = float(data.get("seconds",0.0))
	mode = "play"
	chapter_card_t = 1.5
	process_step()

func write_save() -> void:
	if mode == "title":
		return
	var data: Dictionary = {"chapter":chapter_idx,"step":step_idx,"x":player_x,"decisions":decisions,"discovered":discovered,"records":records,"seconds":played_seconds,"version":1}
	var file: FileAccess = FileAccess.open(SAVE_FILE,FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data))
		saved_ever = true

func process_step() -> void:
	if chapter().is_empty():
		return
	if step_idx >= all_steps().size():
		chapter_idx += 1
		if chapter_idx >= chapters.size():
			chapter_idx = chapters.size()-1
			mode = "ending"
			write_save()
			return
		step_idx = 0
		player_x = 165.0
		cam_x = 0.0
		chapter_card_t = 3.0
		write_save()
	current_step = all_steps()[step_idx]
	var stype: String = str(current_step.get("type","narrate"))
	active_character = str(current_step.get("portrait", ""))
	page_idx = 0
	selected = 0
	match stype:
		"narrate", "talk", "cutscene":
			mode = "dialogue"
			pages = paginate(str(current_step.get("text", "")),1020.0,4,25)
		"investigate":
			mode = "play"
			notice = "발견할 대상: %s  ·  E 조사" % current_step.get("title", "")
			notice_t = 2.8
		"choice", "deduce":
			mode = "choice"
			deduction_feedback = ""
		"record":
			mode = "record"
		"action":
			mode = "action"
			action_index = 0
			action_error = 0
		_:
			mode = "dialogue"
			pages = [str(current_step.get("text", ""))]
	write_save()

func paginate(source: String, max_width: float, max_lines: int, font_size: int) -> Array[String]:
	var result: Array[String] = []
	var lines: Array[String] = []
	var line: String = ""
	for part in source.split("\n"):
		for c in part:
			var test: String = line + c
			if font.get_string_size(test,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > max_width and not line.is_empty():
				lines.append(line)
				line = c
			else:
				line = test
		if not line.is_empty():
			lines.append(line)
			line = ""
	if not line.is_empty():
		lines.append(line)
	var current: Array[String] = []
	for ln in lines:
		current.append(ln)
		if current.size() >= max_lines:
			result.append("\n".join(PackedStringArray(current)))
			current.clear()
	if not current.is_empty():
		result.append("\n".join(PackedStringArray(current)))
	if result.is_empty():
		result.append(source)
	return result

func close_dialogue() -> void:
	if page_idx + 1 < pages.size():
		page_idx += 1
		return
	if current_step.get("type","") == "investigate":
		var ev: String = str(current_step.get("evidence",""))
		if not discovered.has(ev):
			discovered.append(ev)
			notice = "증거 확보 · " + ev
			notice_t = 3.0
	step_idx += 1
	process_step()

func perform_investigation() -> void:
	if current_step.get("type","") != "investigate":
		return
	if absf(player_x-float(current_step.get("x",500))) > 115.0:
		return
	mode = "dialogue"
	active_character = ""
	pages = paginate(str(current_step.get("text", "")),1020.0,4,25)
	page_idx = 0

func answer_choice(ix: int) -> void:
	var opts: Array = current_step.get("options", [])
	if ix < 0 or ix >= opts.size():
		return
	if current_step.get("type","") == "deduce":
		if ix != int(current_step.get("correct",0)):
			deduction_feedback = "다시 추론해 보자. 주장과 증거가 정확히 일치하는가?"
			selected = ix
			return
		deduction_feedback = ""
		var reason: String = str(current_step.get("reason",""))
		current_step = {"type":"deduction_result","who":"추론의 결론","text":reason}
		pages = paginate(reason,1020.0,4,25)
		page_idx = 0
		mode = "dialogue"
		return
	var flags: Array = current_step.get("flags",[])
	var key: String = "chapter_%02d_step_%03d" % [chapter_idx+1,step_idx]
	decisions[key] = {"value":str(opts[ix]),"flag":str(flags[ix]) if ix<flags.size() else ""}
	step_idx += 1
	process_step()

func answer_record(ix: int) -> void:
	var entry: Dictionary = {"chapter":chapter_idx+1,"title":str(current_step.get("title","")),"official":str(current_step.get("official","")),"personal":str(current_step.get("personal","")),"focus":"official" if ix==0 else "personal"}
	records.append(entry)
	step_idx += 1
	process_step()

func handle_action_key(keycode: int) -> void:
	var expected: Array = current_step.get("keys", [])
	if action_index >= expected.size():
		return
	var pressed: String = ""
	if keycode == KEY_LEFT or keycode == KEY_A:
		pressed = "left"
	elif keycode == KEY_RIGHT or keycode == KEY_D:
		pressed = "right"
	elif keycode == KEY_SPACE:
		pressed = "space"
	if pressed.is_empty():
		return
	if pressed == str(expected[action_index]):
		action_index += 1
		if action_index >= expected.size():
			current_step = {"type":"action_result","who":"서술","text":str(current_step.get("text",""))}
			pages = paginate(str(current_step["text"]),1020.0,4,25)
			page_idx = 0
			mode = "dialogue"
		else:
			notice = "움직임 성공 · %d / %d" % [action_index,expected.size()]
			notice_t = 1.3
	else:
		action_error += 1
		action_index = 0
		notice = "동작을 놓쳤다. 다시 침착하게 움직여라."
		notice_t = 2.0

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey):
		return
	var key: InputEventKey = e
	if not key.pressed or key.echo:
		return
	if mode == "title":
		if key.keycode == KEY_ENTER or key.keycode == KEY_SPACE or key.keycode == KEY_1:
			reset_game()
		elif key.keycode == KEY_2:
			resume_game()
	elif mode == "ending":
		if key.keycode in [KEY_ENTER, KEY_SPACE]:
			mode = "title"
	elif mode == "journal":
		if key.keycode in [KEY_ESCAPE, KEY_J,KEY_TAB]:
			mode = previous_mode
		elif key.keycode in [KEY_LEFT, KEY_A]:
			journal_tab = posmod(journal_tab-1,3)
		elif key.keycode in [KEY_RIGHT, KEY_D]:
			journal_tab = posmod(journal_tab+1,3)
	elif key.keycode in [KEY_J, KEY_TAB] and mode != "action":
		previous_mode = mode
		mode = "journal"
		journal_tab = 0
	elif mode == "dialogue":
		if key.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
			close_dialogue()
	elif mode == "choice":
		if key.keycode == KEY_UP:
			selected = posmod(selected-1,current_step.get("options",[]).size())
		elif key.keycode == KEY_DOWN:
			selected = posmod(selected+1,current_step.get("options",[]).size())
		elif key.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
			answer_choice(key.keycode-KEY_1)
		elif key.keycode in [KEY_ENTER,KEY_SPACE]:
			answer_choice(selected)
	elif mode == "record":
		if key.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
			selected = 1-selected
		elif key.keycode in [KEY_1,KEY_2]:
			answer_record(key.keycode-KEY_1)
		elif key.keycode in [KEY_ENTER,KEY_SPACE]:
			answer_record(selected)
	elif mode == "action":
		handle_action_key(key.keycode)
	elif mode == "play":
		if key.keycode == KEY_E or key.keycode == KEY_ENTER:
			perform_investigation()
		elif key.keycode == KEY_ESCAPE:
			write_save()
			notice = "진행 저장 완료 · J 장부"
			notice_t = 2.0
	queue_redraw()

func _process(delta: float) -> void:
	t += delta
	if mode not in ["title","ending"]:
		played_seconds += delta
	if notice_t > 0.0:
		notice_t -= delta
	if chapter_card_t > 0.0:
		chapter_card_t -= delta
	walking = false
	if mode == "play":
		var direction: float = 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			direction -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			direction += 1.0
		if direction != 0.0:
			walking = true
			facing = 1.0 if direction>0.0 else -1.0
			walk_phase += delta * (13.5 if Input.is_key_pressed(KEY_SHIFT) else 9.0)
			player_x = clampf(player_x + direction * delta * (270.0 if Input.is_key_pressed(KEY_SHIFT) else 165.0),68.0,WORLD_W-85.0)
	cam_x = lerpf(cam_x,clampf(player_x-480.0,0.0,WORLD_W-VIEW_W),minf(1.0,delta*3.5))
	queue_redraw()

func label(text: String, x: float, y: float, fs: int=22, col: Color=WHITE, bold: bool=false) -> void:
	var usefont: Font = heading_font if bold else font
	draw_string(usefont,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)

func paragraph(text: String, x: float, y: float, fs: int=22, col: Color=WHITE, spacing: float=34.0, width: float=1050.0) -> void:
	var pieces: Array[String] = paginate(text,width,100,fs)
	var lines: PackedStringArray = "\n".join(PackedStringArray(pieces)).split("\n")
	for ln in lines:
		label(ln,x,y,fs,col)
		y += spacing

func panel(rect: Rect2,fill: Color=DARK,border: Color=GOLD) -> void:
	draw_rect(rect,fill,true)
	draw_rect(rect,border,false,1.5)

func draw_character(name: String, x: float, y: float, scale: float=0.55, speaking: bool=false) -> void:
	var n: int = int(floor(walk_phase*1.2))%4 if name=="gang" and walking else 0
	var key: String = "%s_%d" % [name,n]
	if not sprites.has(key):
		return
	var tex: Texture2D = sprites[key]
	var w: float = 320.0*scale
	var h: float = 480.0*scale
	var bob: float = sin(t*2.1)*1.8 if speaking else 0.0
	draw_texture_rect(tex,Rect2(x-w*.5,y-h+bob,w,h),false)

func _draw() -> void:
	if chapters.is_empty():
		return
	if mode == "title":
		draw_title()
		return
	if mode == "ending":
		draw_ending()
		return
	var bg_key: String = str(chapter().get("location","camp"))
	var tex: Texture2D = backgrounds.get(bg_key)
	if tex != null:
		draw_texture_rect(tex,Rect2(-cam_x*0.23,0,1460,720),false)
	# scene-specific foreground shadow and drifted fog
	draw_rect(Rect2(0,605,VIEW_W,115),Color(0.06,0.08,0.08,0.26))
	for n in range(10):
		var xx: float = fposmod(float(n*179)+sin(t*.35+n)*28.0-cam_x*.12,1330.0)-30.0
		var yy: float = 560.0+sin(n*17.3+t*.3)*25.0
		draw_circle(Vector2(xx,yy),2.0,Color(0.84,0.69,0.48,0.18))
	# Distinctive living scene objects, not just generic interaction markers.
	if bg_key == "village" and ox_sprite != null:
		draw_texture_rect(ox_sprite,Rect2(1190-cam_x,444,250,181),false)
	if bg_key == "courtyard":
		# Stone well rim is painted into the background; the rope becomes a moving prop.
		draw_line(Vector2(809-cam_x,380),Vector2(809-cam_x+sin(t*.25)*4.0,542),Color(.73,.62,.43,.67),3.0)
	if bg_key in ["detention","forest","fortress"]:
		for torch_x in [310.0,1210.0]:
			var tx: float = torch_x-cam_x*.32
			draw_line(Vector2(tx,505),Vector2(tx,621),Color(.29,.24,.20,.88),7.0)
			draw_circle(Vector2(tx,499),8.0+sin(t*8.0+tx)*2.0,Color(.98,.67,.30,.86))
			draw_circle(Vector2(tx,495),4.0,Color(1.0,.91,.58,.93))
	# characters placed in world space, hidden under menus if desired
	var cast: Array = chapter().get("cast",[])
	var available: Array[float] = [400.0,830.0,1250.0,1510.0]
	for i in range(min(cast.size(),4)):
		var world_x: float = available[i]
		if absf(world_x-player_x) < 95.0:
			world_x += 145.0
		draw_character(str(cast[i]),world_x-cam_x,628.0,.48,false)
	draw_character("gang",player_x-cam_x,630.0,.58,true)
	if bg_key in ["river","camp","detention","forest","fortress","capital"]:
		draw_rain()
	if mode == "play":
		draw_hotspot()
	if mode == "action":
		draw_action_effects()
	draw_game_hud()
	if chapter_card_t > 0.0:
		draw_chapter_card()
	if mode == "dialogue":
		draw_dialogue()
	elif mode == "choice":
		draw_choices()
	elif mode == "record":
		draw_record()
	elif mode == "action":
		draw_action()
	elif mode == "journal":
		draw_journal()
	if notice_t>0.0 and mode not in ["journal","choice","record"]:
		panel(Rect2(377,72,527,44),Color(0.08,0.11,0.13,.86),Color(0.54,0.48,.33,.65))
		label(notice,395,102,18,PAPER)

func draw_title() -> void:
	var tex: Texture2D = backgrounds["camp"]
	draw_texture_rect(tex,Rect2(0,0,1280,720),false)
	draw_rect(Rect2(0,0,1280,720),Color(0.02,0.04,0.06,0.48))
	draw_rect(Rect2(70,128,8,367),Color(0.67,0.30,0.25,1))
	label("亡國의 帳簿",107,188,27,GOLD,true)
	label("망국의 장부",101,288,75,WHITE,true)
	label("제1부  ·  회군",108,346,29,GOLD,true)
	label("누가 기록하고, 누가 잊히는가.",108,414,24,PAPER)
	draw_rect(Rect2(106,452,550,1),Color(0.85,0.7,0.5,.7))
	label("ENTER  새로운 이야기 시작",111,518,24,WHITE)
	label("2  이어하기" if saved_ever else "2  이어하기  ·  저장된 기록 없음",111,559,22,PAPER if saved_ever else FAINT)
	label("A / D 이동  ·  E 조사  ·  J 장부  ·  SPACE 대화",111,645,19,FAINT)
	label("1388년의 역사적 사건에 기반한 허구의 이야기",111,681,17,FAINT)

func draw_game_hud() -> void:
	draw_rect(Rect2(0,0,1280,74),Color(0.04,0.07,0.09,0.83))
	label("亡國의 帳簿",29,34,21,GOLD,true)
	label("제%02d화  %s" % [chapter_idx+1,chapter().get("title","")],235,33,22,PAPER)
	label("%s  |  J 장부" % chapter().get("subtitle",""),840,32,17,FAINT)
	var progress: float = float(step_idx+1)/maxf(1.0,float(all_steps().size()))
	draw_rect(Rect2(0,70,1280*progress,4),GOLD)
	if mode == "play":
		draw_rect(Rect2(22,660,470,38),Color(0.04,0.07,0.09,0.82))
		label("A D 이동     SHIFT 달리기     E 조사     J 장부",37,686,18,PAPER)

func draw_hotspot() -> void:
	if current_step.get("type","") != "investigate":
		return
	var x: float = float(current_step.get("x",550))-cam_x
	var y: float = 465.0+sin(t*2.7)*8.0
	draw_circle(Vector2(x,y),27,Color(0.91,0.72,0.41,.12))
	draw_arc(Vector2(x,y),20,0,TAU,32,GOLD,2.0,true)
	label("?",x-9,y+10,29,WHITE,true)
	var near: bool = absf(player_x-float(current_step.get("x",550)))<115.0
	if near:
		panel(Rect2(clampf(x-178,20,VIEW_W-390),y-99,357,52),Color(.06,.09,.10,.94),GOLD)
		label("E  %s" % current_step.get("title",""),clampf(x-162,30,VIEW_W-377),y-66,19,PAPER)
	else:
		label("조사할 곳 →",clampf(x-50,30,VIEW_W-200),y-57,17,PAPER)

func draw_rain() -> void:
	var count: int = 92 if chapter().get("location","") in ["river","camp","forest"] else 38
	for i in range(count):
		var rx: float = fposmod(float(i*137+31)+t*(150.0+float(i%7)*18.0),1330.0)-30.0
		var ry: float = fposmod(float(i*263)+t*(285.0+float(i%6)*22.0),740.0)-40.0
		draw_line(Vector2(rx,ry),Vector2(rx-8.0,ry+24.0),Color(.72,.81,.83,.22),1.0,true)

func draw_chapter_card() -> void:
	var a: float = minf(0.83,chapter_card_t*.42)
	draw_rect(Rect2(0,110,1280,246),Color(.035,.06,.08,a))
	label("제 %d 화" % (chapter_idx+1),486,191,24,GOLD,true)
	label(str(chapter().get("title","")),390,265,45,WHITE,true)

func draw_dialogue() -> void:
	var cin: bool = current_step.get("type","") == "cutscene"
	if cin:
		draw_rect(Rect2(0,73,1280,63),Color(.018,.03,.045,.91))
		draw_rect(Rect2(0,700,1280,20),Color(.018,.03,.045,.95))
	draw_texture_rect(talk_panel,Rect2(0,0,1280,720),false)
	var who: String = str(current_step.get("who", "서술"))
	label(who,95,513,24,GOLD,true)
	if active_character != "" and sprites.has("%s_0"%active_character):
		# talking head from full sprite to ensure recognizable portrait
		var port: Texture2D = sprites["%s_0" % active_character]
		draw_texture_rect_region(port,Rect2(1060,347,144,148),Rect2(90,70,140,166))
	var para: String = pages[clampi(page_idx,0,pages.size()-1)] if not pages.is_empty() else ""
	var y: float = 548.0
	for line in para.split("\n"):
		label(line,97,y,24,WHITE)
		y += 34.0
	label("SPACE · 계속   %d / %d" % [page_idx+1,pages.size()],998,670,18,FAINT)

func draw_choices() -> void:
	draw_rect(Rect2(0,0,1280,720),Color(0.02,0.04,0.07,.60))
	panel(Rect2(155,125,970,495),Color(.06,.09,.11,.96),GOLD)
	label("증거 추론" if current_step.get("type","")=="deduce" else "선택의 무게",205,193,30,GOLD,true)
	var question: String = str(current_step.get("text",""))
	paragraph(question,205,245,24,WHITE,36,850)
	var opts: Array = current_step.get("options",[])
	for i in range(opts.size()):
		var y: float = 304.0+i*82.0
		var focused: bool = i==selected
		panel(Rect2(198,y,870,67),Color(.25,.19,.13,.95) if focused else Color(.10,.13,.14,.94),GOLD if focused else Color(.4,.43,.4,.4))
		label("%d" % (i+1),220,y+43,21,GOLD)
		label(str(opts[i]),266,y+43,21,WHITE)
	if current_step.get("type","")=="deduce" and deduction_feedback != "":
		label(deduction_feedback,206,586,17,RED)
	else:
		label("↑↓ 선택 · ENTER 확정 · 숫자 1~3 바로 선택",206,588,18,FAINT)

func draw_record() -> void:
	draw_rect(Rect2(0,0,1280,720),Color(.02,.03,.04,.64))
	panel(Rect2(107,99,1066,555),Color(.11,.11,.10,.98),GOLD)
	label("두 권의 장부",159,159,35,GOLD,true)
	label(str(current_step.get("title","")),162,204,23,PAPER)
	var off: String = str(current_step.get("official",""))
	var own: String = str(current_step.get("personal",""))
	panel(Rect2(150,232,470,297),Color(.18,.19,.18,.96) if selected != 0 else Color(.26,.22,.17,.97),GOLD if selected==0 else Color(.38,.38,.34,.75))
	panel(Rect2(654,232,469,297),Color(.18,.19,.18,.96) if selected != 1 else Color(.26,.22,.17,.97),GOLD if selected==1 else Color(.38,.38,.34,.75))
	label("① 공식 장부",175,279,27,GOLD,true)
	paragraph(off,175,320,21,PAPER,33,410)
	label("② 개인 장부",680,279,27,GOLD,true)
	paragraph(own,680,320,21,PAPER,31,405)
	label("두 기록 모두 보존된다. 어떤 기록을 먼저 펼칠지 선택한다.",161,580,20,FAINT)
	label("← → 선택 · ENTER 확정",161,622,19,WHITE)

func draw_action_effects() -> void:
	var pulse: float = 0.5+0.5*sin(t*9.0)
	var xx: float = 820+sin(t*2.5)*110.0
	draw_arc(Vector2(xx,409),78,-1.3,1.0,30,Color(1.0,.75,.45,.47+pulse*.42),6.0,true)
	for i in range(12):
		var a: float = float(i)*TAU/12+t*.6
		var px: float = xx+cos(a)*95.0
		var py: float = 409+sin(a)*45.0
		draw_circle(Vector2(px,py),2.3,Color(1.0,.72,.45,pulse*.8))

func draw_action() -> void:
	draw_rect(Rect2(0,0,1280,720),Color(.05,.04,.04,.35))
	panel(Rect2(179,117,922,244),Color(.09,.10,.12,.95),RED)
	label("긴박한 순간",218,171,25,GOLD,true)
	label(str(current_step.get("title","")),218,220,27,WHITE,true)
	var seq: Array = current_step.get("keys",[])
	for i in range(seq.size()):
		var key: String = str(seq[i])
		var key_label: String = "←" if key=="left" else ("→" if key=="right" else "SPACE")
		var color: Color = Color(.27,.48,.36,.90) if i<action_index else (Color(.42,.31,.19,.95) if i==action_index else Color(.14,.17,.19,.95))
		draw_rect(Rect2(215+i*132,258,119,67),color)
		label(key_label,234+i*132,303,23,WHITE)
	label("명령된 순서대로 눌러라 · 실패해도 다시 시도할 수 있다",217,353,19,PAPER)

func draw_journal() -> void:
	draw_rect(Rect2(0,0,1280,720),Color(.015,.025,.03,.91))
	panel(Rect2(65,67,1150,593),Color(.11,.12,.115,.98),GOLD)
	label("비밀 장부",109,125,41,GOLD,true)
	label("← → 항목 변경    J / ESC 닫기",845,122,19,FAINT)
	var titles: Array[String] = ["발견한 증거", "기록한 사람들", "시대의 배경"]
	for i in range(3):
		var x: float = 115.0+i*344.0
		draw_rect(Rect2(x,154,319,45),Color(.3,.25,.18,.92) if journal_tab==i else Color(.17,.19,.17,.6))
		label(titles[i],x+24,185,22,PAPER)
	draw_line(Vector2(112,217),Vector2(1167,217),Color(.72,.59,.4,.7),2)
	if journal_tab == 0:
		label("확인한 단서  ·  %d개" % discovered.size(),115,261,24,GOLD)
		var start: int = maxi(0,discovered.size()-11)
		for i in range(start,discovered.size()):
			label("◆  %s" % discovered[i],129,309+(i-start)*27,18,PAPER)
	elif journal_tab == 1:
		label("두 장부의 대조",115,261,24,GOLD)
		var start: int = maxi(0,records.size()-4)
		for i in range(start,records.size()):
			var r: Dictionary = records[i]
			var y: float = 300+(i-start)*77
			label("제%d화 · %s" % [r.get("chapter",0),r.get("title","")],129,y,21,PAPER)
			var txt: String = str(r.get("personal",""))
			if txt.length()>60:
				txt = txt.substr(0,60)+"…"
			label(txt,142,y+30,17,FAINT)
	else:
		label("시대 배경  ·  역사와 허구의 경계",115,259,23,GOLD)
		var arr: Array = chapter().get("archive",[])
		for i in range(arr.size()):
			var lines: Array[String] = paginate(str(arr[i]),989,3,20)
			var y: float = 309+i*99
			for line in lines[0].split("\n"):
				label(line,128,y,19,PAPER)
				y+=27
		label("이 작품의 인물, 대화, 군량 비리 사건은 소설적 창작이다.",128,611,18,FAINT)
	label("제%d화 / 10   ·   진행 %d / %d   ·   기록 %d개" % [chapter_idx+1,step_idx+1,all_steps().size(),records.size()],118,640,17,FAINT)

func draw_ending() -> void:
	draw_texture_rect(backgrounds["capital"],Rect2(0,0,1280,720),false)
	draw_rect(Rect2(0,0,1280,720),Color(.02,.03,.05,.70))
	label("망국의 장부",394,222,72,WHITE,true)
	label("제1부  ·  회군  ·  끝",449,296,29,GOLD,true)
	label("그들은 숫자로 사라졌으나, 누군가는 이름으로 기억했다.",255,399,25,PAPER)
	label("발견한 기록  %d개" % discovered.size(),438,474,23,GOLD)
	label("선택한 기록  %d개" % records.size(),438,520,23,GOLD)
	label("ENTER  처음 화면으로 돌아가기",420,618,20,FAINT)

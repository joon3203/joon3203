extends Node2D
## 《망국의 장부》 - CINEMATIC 2D / new runtime
## One actual playable scene pipeline: exploration / cinematics / testimony / consequences / record / restrained action.
## Deliberately no quiz/question-answer minigame. Decisions alter responses and records, never rewrite fixed history.

const W: float = 1280.0
const H: float = 720.0
const WORLD_WIDTH: float = 2600.0
const FLOOR: float = 594.0
const SAVE_PATH: String = "user://manguk_cinematic_save.json"
const GOLD: Color = Color("e6c18a")
const PALE: Color = Color("f3ecdf")
const GREY: Color = Color("b4bac0")
const INK: Color = Color("070b11")
const RED: Color = Color("ac554b")

var body_font: Font
var serif_font: Font
var chapters: Array = []
var world_art: Dictionary = {}
var portraits: Dictionary = {}
var hero_sheets: Dictionary = {}
var figures: Dictionary = {}
var shots: Dictionary = {}
var title_image: Texture2D
var paper_texture: Texture2D
var skin_ui: Dictionary = {}
var rain_player: AudioStreamPlayer
var tone_player: AudioStreamPlayer

var mode: String = "title"
var old_mode: String = "explore"
var chapter: int = 0
var step: int = 0
var title_index: int = 0
var chapter_select_index: int = 0
var choice_index: int = 0
var note_index: int = 0
var player_x: float = 210.0
var cam_x: float = 0.0
var facing: int = 1
var time_elapsed: float = 0.0
var play_seconds: float = 0.0
var anim_clock: float = 0.0
var moving: bool = false
var sprinting: bool = false
var hover_x: float = 0.0
var jump_offset: float = 0.0
var jump_velocity: float = 0.0
var roll_timer: float = 0.0
var target_x: float = 850.0
var target_name: String = ""
var current_text: String = ""
var current_speaker: String = ""
var current_portrait: String = ""
var current_shot: String = ""
var message: String = ""
var message_time: float = 0.0
var fade: float = 0.0
var rain: Array[Vector3] = []
var discovered: Array[String] = []
var diary: Array[Dictionary] = []
var decisions: Dictionary = {}
var fates: Dictionary = {}
var trust: Dictionary = {"손도익":0,"유서련":0,"연화":0}
var loaded_save: bool = false
var has_ending: bool = false
var combat_hits: int = 0
var combat_needed: int = 2
var combat_health: int = 4
var combat_clock: float = 0.0
var combat_guard: float = 0.0
var combat_dodge: float = 0.0
var combat_flash: float = 0.0
var combat_cooldown: float = 0.0
var journal_page: int = 0
var blip: float = 0.0
var saved_location: String = ""

func _ready() -> void:
	var f: SystemFont = SystemFont.new()
	f.font_names = PackedStringArray(["Apple SD Gothic Neo", "NanumSquare", "Noto Sans CJK KR", "Malgun Gothic", "sans-serif"])
	body_font = f
	var sf: SystemFont = SystemFont.new()
	sf.font_names = PackedStringArray(["Nanum Myeongjo", "Noto Serif CJK KR", "AppleMyungjo", "Noto Sans CJK KR"])
	serif_font = sf
	var file: FileAccess = FileAccess.open("res://data/part1.json", FileAccess.READ)
	if file == null:
		push_error("Missing game story data: data/part1.json")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Could not read story JSON")
		return
	chapters = parsed.get("chapters", [])
	for loc in ["camp", "river", "village", "detention", "forest", "fortress", "infirmary", "courtyard", "archive", "capital"]:
		world_art[loc] = load("res://art/world/%s.jpg" % loc)
	for name in ["gang", "doik", "jeong", "han", "guard", "seo", "yu", "otak", "yeonhwa"]:
		portraits[name] = load("res://art/actors/portrait_%s.jpg" % name)
	for name in ["doik", "jeong", "guard", "seo", "otak"]:
		figures[name] = load("res://art/actors/%s_new.png" % name)
	for act in ["idle", "walk", "run", "interact", "crouch"]:
		hero_sheets[act] = load("res://art/actors/hero_%s.png" % act)
	for name in ["oath", "village", "battle", "evidence", "testimony", "ledger", "tragedy", "sorrow", "capital", "river"]:
		shots[name] = load("res://art/cutscenes/%s.jpg" % name)
	title_image = load("res://art/ui/title.jpg")
	paper_texture = load("res://art/ui/parchment.png")
	for panel_name in ["dialogue_panel", "choice_panel", "choice_option", "journal_panel", "record_panel", "evidence_panel"]:
		skin_ui[panel_name] = load("res://art/ui/%s.png" % panel_name)
	rain_player = AudioStreamPlayer.new()
	add_child(rain_player)
	var rainfall: AudioStreamWAV = load("res://audio/rain.wav")
	if rainfall != null:
		rainfall.loop_mode = AudioStreamWAV.LOOP_FORWARD
		rain_player.stream = rainfall
		rain_player.volume_db = -19.0
		rain_player.play()
	tone_player = AudioStreamPlayer.new()
	add_child(tone_player)
	var tone: AudioStreamWAV = load("res://audio/ambience.wav")
	if tone != null:
		tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tone_player.stream = tone
		tone_player.volume_db = -27.0
		tone_player.play()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 8762
	for i in range(140):
		rain.append(Vector3(rng.randf_range(0.0, W), rng.randf_range(0.0, H), rng.randf_range(210.0, 440.0)))
	loaded_save = FileAccess.file_exists(SAVE_PATH)
	queue_redraw()

func _process(delta: float) -> void:
	time_elapsed += delta
	anim_clock += delta
	blip = maxf(0.0, blip - delta)
	fade = maxf(0.0, fade - delta * 1.6)
	message_time = maxf(0.0, message_time - delta)
	combat_flash = maxf(0.0, combat_flash - delta * 3.0)
	if mode != "title" and mode != "chapters" and mode != "ending":
		play_seconds += delta
	if mode == "explore":
		var direction: float = 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): direction -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): direction += 1.0
		moving = absf(direction) > 0.01
		sprinting = Input.is_key_pressed(KEY_SHIFT) and moving
		if roll_timer > 0.0:
			roll_timer = maxf(0.0, roll_timer - delta)
			player_x = clampf(player_x + float(facing) * 520.0 * delta,100.0,WORLD_WIDTH-95.0)
		if jump_velocity != 0.0 or jump_offset < 0.0:
			jump_offset += jump_velocity * delta
			jump_velocity += 1300.0 * delta
			if jump_offset > 0.0:
				jump_offset = 0.0
				jump_velocity = 0.0
		if moving:
			facing = 1 if direction > 0.0 else -1
			player_x = clampf(player_x + direction * (430.0 if sprinting else 235.0) * delta, 100.0, WORLD_WIDTH - 95.0)
		cam_x = lerpf(cam_x, clampf(player_x - 460.0, 0.0, WORLD_WIDTH - W), minf(1.0, delta * 5.0))
	else:
		moving = false
		sprinting = false
	if mode == "combat":
		combat_clock += delta
		combat_guard = maxf(0.0, combat_guard - delta)
		combat_dodge = maxf(0.0, combat_dodge - delta)
		combat_cooldown = maxf(0.0, combat_cooldown - delta)
		if combat_clock > 2.6:
			combat_clock = 0.0
			if combat_guard < 0.01 and combat_dodge < 0.01:
				combat_health -= 1
				combat_flash = 0.8
				if combat_health <= 0:
					combat_health = 4
					message = "다시 자세를 가다듬었다. 칼을 겨누기보다 틈을 만들어야 한다."
					message_time = 3.0
	if _raining():
		for i in range(rain.size()):
			var part: Vector3 = rain[i]
			part.x -= part.z * delta * 0.23
			part.y += part.z * delta
			if part.y > H + 40.0:
				part.y = -20.0
				part.x = fposmod(part.x + 279.0, W)
			if part.x < -20.0: part.x += W + 40.0
			rain[i] = part
	queue_redraw()

func _raining() -> bool:
	if chapter >= chapters.size(): return false
	return str(chapters[chapter].get("location", "camp")) in ["camp", "river", "detention", "forest", "fortress", "infirmary"]

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT: return
		var p: Vector2 = mouse_event.position
		if mode == "title":
			for i in range(3):
				if Rect2(74.0, 440.0 + 60.0 * i, 316.0, 53.0).has_point(p):
					title_index = i
					_title_confirm()
					return
		if mode == "choice":
			var s: Dictionary = _current_step()
			var options: Array = s.get("options", [])
			for i in range(options.size()):
				if Rect2(625.0, 298.0 + 79.0 * i, 600.0, 68.0).has_point(p):
					choice_index = i
					_choose()
					return
		if mode in ["dialogue", "cutscene", "evidence", "response", "chapter_end", "ending"]:
			_confirm()
			return
	if not (event is InputEventKey): return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo: return
	var k: int = key_event.keycode
	if k == KEY_ESCAPE:
		if mode == "journal":
			mode = old_mode
		elif mode not in ["title", "chapters"]:
			old_mode = mode
			mode = "journal"
		else:
			mode = "title"
		return
	if mode == "title":
		if k in [KEY_UP, KEY_W]: title_index = posmod(title_index - 1, 3)
		if k in [KEY_DOWN, KEY_S]: title_index = posmod(title_index + 1, 3)
		if k in [KEY_ENTER, KEY_SPACE, KEY_E]: _title_confirm()
		return
	if mode == "chapters":
		if k in [KEY_UP, KEY_W]: chapter_select_index = posmod(chapter_select_index - 1, chapters.size())
		if k in [KEY_DOWN, KEY_S]: chapter_select_index = posmod(chapter_select_index + 1, chapters.size())
		if k in [KEY_ENTER, KEY_E, KEY_SPACE]:
			_start_game(chapter_select_index)
		if k == KEY_BACKSPACE: mode = "title"
		return
	if k in [KEY_TAB, KEY_Q] and mode != "combat":
		if mode == "journal":
			mode = old_mode
		else:
			old_mode = mode
			mode = "journal"
		return
	if mode == "journal":
		if k in [KEY_RIGHT, KEY_D]: journal_page = mini(journal_page + 1, 2)
		if k in [KEY_LEFT, KEY_A]: journal_page = maxi(journal_page - 1, 0)
		return
	if mode == "choice":
		var opts: Array = _current_step().get("options", [])
		if opts.size() == 0: return
		if k in [KEY_UP, KEY_W]: choice_index = posmod(choice_index - 1, opts.size())
		if k in [KEY_DOWN, KEY_S]: choice_index = posmod(choice_index + 1, opts.size())
		if k in [KEY_ENTER, KEY_SPACE, KEY_E]: _choose()
		return
	if mode == "combat":
		if k == KEY_K or k == KEY_S:
			combat_guard = 0.65
			if combat_clock > 1.4 and combat_clock < 2.6:
				combat_hits += 1
				combat_clock = 0.0
				combat_flash = 0.28
		elif k in [KEY_SHIFT, KEY_SPACE, KEY_L]:
			combat_dodge = 0.6
			if combat_clock > 1.45:
				combat_hits += 1
				combat_clock = 0.0
		elif k == KEY_J and combat_cooldown <= 0.0:
			combat_cooldown = 0.5
			if combat_clock < 1.7:
				combat_hits += 1
				combat_flash = 0.25
				combat_clock = 0.0
		if combat_hits >= combat_needed:
			mode = "response"
			current_text = str(_current_step().get("text", "위기를 넘겼다."))
			current_speaker = "서술"
			current_shot = "battle"
			fade = 0.7
		return
	if mode == "explore":
		if k == KEY_SPACE and jump_offset >= -0.01 and jump_velocity == 0.0:
			jump_velocity = -515.0
			return
		if k == KEY_K and roll_timer <= 0.0:
			roll_timer = 0.34
			return
		if k in [KEY_E, KEY_ENTER]:
			if absf(player_x - target_x) < 155.0:
				var s: Dictionary = _current_step()
				var evidence: String = str(s.get("evidence", s.get("title", "단서")))
				if not discovered.has(evidence): discovered.append(evidence)
				mode = "evidence"
				current_text = str(s.get("text", ""))
				current_speaker = str(s.get("title", "발견한 단서"))
				message = "증거가 장부에 추가되었다"
				message_time = 2.2
				_save()
			else:
				message = "빛나는 표식 가까이에서 E를 눌러 조사하세요."
				message_time = 2.0
		return
	if k in [KEY_ENTER, KEY_SPACE, KEY_E]: _confirm()

func _title_confirm() -> void:
	if title_index == 0:
		_start_game(0)
	elif title_index == 1:
		if loaded_save:
			_load_save()
		else:
			message = "저장된 이야기가 없습니다. 먼저 첫 장을 열어주세요."
			message_time = 3.0
	else:
		chapter_select_index = 0
		mode = "chapters"

func _start_game(which: int) -> void:
	chapter = clampi(which, 0, chapters.size() - 1)
	step = 0
	player_x = 210.0
	cam_x = 0.0
	fade = 1.2
	has_ending = false
	if which == 0:
		diary.clear()
		discovered.clear()
		decisions.clear()
		fates.clear()
		trust = {"손도익":0,"유서련":0,"연화":0}
		play_seconds = 0.0
	_enter_step()
	_save()

func _current_step() -> Dictionary:
	if chapter < 0 or chapter >= chapters.size(): return {}
	var list: Array = chapters[chapter].get("steps", [])
	if step < 0 or step >= list.size(): return {}
	return list[step]

func _enter_step() -> void:
	if chapter >= chapters.size():
		mode = "ending"
		return
	var chapter_data: Dictionary = chapters[chapter]
	var list: Array = chapter_data.get("steps", [])
	if step >= list.size():
		mode = "chapter_end"
		current_shot = "capital" if chapter >= 5 else "river"
		fade = 1.0
		_save()
		return
	var s: Dictionary = list[step]
	var typ: String = str(s.get("type", "narrate"))
	current_text = str(s.get("text", ""))
	current_speaker = str(s.get("who", "서술"))
	current_portrait = str(s.get("portrait", ""))
	current_shot = _shot_for_scene(s)
	match typ:
		"cutscene":
			mode = "cutscene"
			fade = 0.9
		"narrate", "talk":
			mode = "dialogue"
		"investigate":
			mode = "explore"
			target_name = str(s.get("title", "단서 조사"))
			target_x = clampf(230.0 + float(s.get("x", 750)) * 1.12, 320.0, WORLD_WIDTH - 180.0)
			player_x = clampf(player_x, 160.0, WORLD_WIDTH - 170.0)
			if step == 0: player_x = 210.0
		"choice":
			mode = "choice"
			choice_index = 0
		"record":
			mode = "record"
			current_speaker = str(s.get("title", "장부 기록"))
		"encounter":
			mode = "combat"
			combat_hits = 0
			combat_needed = maxi(2, int(s.get("hits", 2)))
			combat_clock = 0.0
			combat_health = 4
			combat_guard = 0.0
			combat_dodge = 0.0
			combat_cooldown = 0.0
		_:
			mode = "dialogue"
	_save()

func _shot_for_scene(s: Dictionary) -> String:
	var t: String = str(s.get("text", "")) + " " + str(s.get("title", ""))
	if "서련" in t or "아버지" in t or "분이" in t: return "sorrow"
	if "정무생" in t and ("죽" in t or "화살" in t or "구" in t): return "tragedy"
	if "오탁" in t or "연화" in t or "누렁이" in t: return "village"
	if "곡식" in t or "장부" in t or "군량" in t: return "ledger"
	if "성문" in t or "군사" in t or "전투" in t: return "battle"
	if "증언" in t or "진술" in t: return "testimony"
	if chapter == 0: return "river"
	if chapter in [1, 2]: return "village"
	if chapter in [3, 4]: return "battle"
	if chapter >= 6: return "capital"
	return "river"

func _confirm() -> void:
	match mode:
		"dialogue", "cutscene", "evidence", "response":
			_advance()
		"record":
			_write_record()
		"chapter_end":
			chapter += 1
			step = 0
			player_x = 210.0
			cam_x = 0.0
			fade = 1.15
			_enter_step()
		"ending":
			mode = "title"
			title_index = 0

func _advance() -> void:
	step += 1
	_enter_step()

func _choose() -> void:
	var s: Dictionary = _current_step()
	var opts: Array = s.get("options", [])
	if opts.size() == 0:
		_advance()
		return
	choice_index = clampi(choice_index, 0, opts.size() - 1)
	var id: String = "chapter_%d_step_%d" % [chapter, step]
	decisions[id] = {"choice": choice_index, "text": str(opts[choice_index])}
	var effect: Array = s.get("effects", [])
	if choice_index < effect.size():
		var e: String = str(effect[choice_index])
		if e in ["yeonhwa_trust", "memory", "care"]: trust["연화"] = int(trust.get("연화", 0)) + 1
		if e in ["doik_trust", "strategy", "caution"]: trust["손도익"] = int(trust.get("손도익", 0)) + 1
		if e in ["seo_trust", "patience"]: trust["유서련"] = int(trust.get("유서련", 0)) + 1
	# Important: outcomes stay within the established story. No choice revives the dead or rewrites 1388.
	if chapter == 2:
		match choice_index:
			0: fates["연화"] = "강윤의 유예 요청을 들은 이웃이 연화를 기억한다. 이후 가족에게 곡식을 조금씩 나눈다."
			1: fates["연화"] = "강윤이 찾아준 수레 덕에 이웃이 다음 계절의 논갈이를 돕겠다고 약속한다. 오탁을 되돌릴 수는 없다."
			_: fates["연화"] = "연화와 누렁이의 이름이 지워지지 않았다. 누군가 훗날 이 기록을 읽을 수 있을 것이다."
	if chapter == 5:
		match choice_index:
			0: fates["이덕수"] = "군적에 기록을 남기겠다는 말이 억울한 처형을 막았다. 이덕수는 다친 다리를 치료받는다."
			1: fates["이덕수"] = "이웃들의 증언이 목수 이덕수를 살렸다. 마을 사람들은 서로의 이름을 증언하기 시작했다."
			_: fates["이덕수"] = "회군의 명분을 지켜야 한다는 말에 군사가 물러났다. 이덕수는 살아 집으로 돌아갔다."
	if chapter == 9:
		match choice_index:
			0: fates["유서련"] = "서련은 아버지를 구할 방법을 찾기 위해 잠시 조사를 멈춘다. 강윤은 그 선택을 존중한다."
			1: fates["유서련"] = "서련은 아버지의 잘못까지 마주하기로 한다. 강윤과의 거리는 조금 멀어진다."
			_: fates["유서련"] = "서련은 위험한 현장 조사에서 물러나되 확인된 사본을 보관한다."
	var reactions: Array = s.get("reactions", [])
	current_text = str(reactions[choice_index]) if choice_index < reactions.size() else "그 선택은 사람들의 기억에 남았다."
	current_speaker = "선택의 결과"
	current_portrait = ""
	mode = "response"
	_save()

func _write_record() -> void:
	var s: Dictionary = _current_step()
	var entry: Dictionary = {"chapter":chapter+1, "title":str(s.get("title", "기록")), "official":str(s.get("official", "")), "personal":str(s.get("personal", ""))}
	var key: String = "%d:%s" % [chapter+1,entry["title"]]
	var present: bool = false
	for old in diary:
		if "%d:%s" % [int(old.get("chapter",0)),str(old.get("title",""))] == key:
			present = true
	if not present: diary.append(entry)
	message = "장부에 두 개의 기록을 남겼다."
	message_time = 2.7
	_save()
	_advance()

func _save() -> void:
	if mode == "title" or mode == "chapters": return
	var data: Dictionary = {"chapter":chapter,"step":step,"player_x":player_x,"discovered":discovered,"diary":diary,"decisions":decisions,"fates":fates,"trust":trust,"play_seconds":play_seconds}
	var f: FileAccess = FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		loaded_save = true

func _load_save() -> void:
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		message = "저장 데이터가 없습니다."
		message_time = 2.0
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		message = "저장 파일을 읽을 수 없습니다."
		message_time = 2.0
		return
	var d: Dictionary = parsed
	chapter = clampi(int(d.get("chapter",0)),0,chapters.size()-1)
	step = maxi(0,int(d.get("step",0)))
	player_x = float(d.get("player_x",210.0))
	cam_x = clampf(player_x - 460.0,0.0,WORLD_WIDTH-W)
	discovered.clear()
	for entry in d.get("discovered",[]): discovered.append(str(entry))
	diary.clear()
	for entry in d.get("diary",[]): diary.append(entry)
	decisions = d.get("decisions",{})
	fates = d.get("fates",{})
	trust = d.get("trust",{"손도익":0,"유서련":0,"연화":0})
	play_seconds = float(d.get("play_seconds",0.0))
	fade = 0.9
	_enter_step()

# -------------------------- RENDERING -------------------------------------
func _draw() -> void:
	if mode == "title":
		_draw_title()
		_draw_notice()
		return
	if mode == "chapters":
		_draw_chapter_selection()
		return
	if mode == "ending":
		_draw_finale()
		return
	_draw_world()
	if mode in ["dialogue","response"]:
		_draw_dialogue()
	elif mode == "cutscene":
		_draw_cutscene()
	elif mode == "evidence":
		_draw_evidence()
	elif mode == "choice":
		_draw_choice()
	elif mode == "record":
		_draw_record()
	elif mode == "combat":
		_draw_combat()
	elif mode == "journal":
		_draw_journal()
	elif mode == "chapter_end":
		_draw_chapter_end()
	if fade > 0.01:
		draw_rect(Rect2(0,0,W,H),Color(0,0,0,fade*.55))
	_draw_notice()

func _draw_world() -> void:
	var loc: String = str(chapters[chapter].get("location","camp"))
	var back: Texture2D = world_art.get(loc)
	if back != null:
		var source_x: float = clampf(cam_x*.89,0.0,1280.0)
		draw_texture_rect_region(back,Rect2(0,0,W,H),Rect2(source_x,0,W,H))
	# atmospheric lighting & depth masks
	draw_rect(Rect2(0,0,W,100),Color(Color("080d17"),.37))
	draw_rect(Rect2(0,615,W,105),Color(Color("090e12"),.12))
	for i in range(36):
		var bx: float = float(i)*90.0 - cam_x*1.17
		if bx < -70 or bx > 1360: continue
		var by: float = FLOOR + 9.0 + float((i*31)%4)*5.0
		draw_line(Vector2(bx,by),Vector2(bx+18,by-3),Color(0.07,0.10,0.11,0.30),2.0)
	# foreground posts and reeds, dark and subtle
	for i in range(30):
		var xx: float = float(i)*102.0 - cam_x*1.2
		if xx < -30 or xx > 1300: continue
		var yy: float = 597.0 + float((i*13)%13)
		draw_line(Vector2(xx,yy+35),Vector2(xx+5,yy-12),Color(0.07,0.12,0.12,0.34),2.0)
		draw_line(Vector2(xx+5,yy-12),Vector2(xx+12,yy-19),Color(0.20,0.23,0.18,0.27),2.0)
	# spotlight behind object of interest
	if mode == "explore":
		var screen_target: float = target_x - cam_x
		if screen_target > -100.0 and screen_target < 1350.0:
			var b: float = sin(time_elapsed*3.5)*6.0
			draw_circle(Vector2(screen_target,FLOOR-20),44.0,Color(0.98,0.73,0.34,.085))
			draw_arc(Vector2(screen_target,FLOOR-110.0+b),29.0,0.0,TAU,40,Color(1.0,.79,.41,.8),2.5)
			_draw_text("!",Vector2(screen_target-8,FLOOR-98.0+b),29,GOLD,serif_font)
			_draw_text(target_name,Vector2(screen_target-125,FLOOR-168+b),20,PALE,body_font)
	# NPC silhouette reacting / secondary cast scene
	if mode in ["explore", "combat"]:
		var npc_name: String = _npc_for_chapter()
		var npc: Texture2D = figures.get(npc_name)
		if npc != null:
			var npc_x: float = target_x + 180.0 - cam_x
			if mode == "combat": npc_x = 855.0
			if npc_x >= -160.0 and npc_x < W+140.0:
				draw_ellipse(Vector2(npc_x+2,FLOOR+2),65,12,Color(0,0,0,.46))
				draw_texture_rect_region(npc,Rect2(npc_x-86.0,FLOOR-222.0,174,238),Rect2(0,0,96,128),Color(1,1,1,.97))
	# protagonist always actually moves under player control
	var screen_x: float = player_x - cam_x
	if mode == "combat": screen_x = 370.0
	draw_ellipse(Vector2(screen_x,FLOOR+4.0),76.0,15.0,Color(0,0,0,.42))
	var act: String = "idle"
	if moving: act = "run" if sprinting else "walk"
	if mode == "combat" and combat_dodge > 0.0: act = "crouch"
	if roll_timer > 0.0: act = "crouch"
	if mode == "combat" and combat_guard > 0.0: act = "interact"
	var tex: Texture2D = hero_sheets.get(act)
	if tex != null:
		var speed: float = 4.0
		if moving: speed = 10.0 if sprinting else 7.0
		var frame: int = int(anim_clock * speed) % 8
		if facing < 0:
			draw_set_transform(Vector2(screen_x,0),0.0,Vector2(-1.0,1.0))
			draw_texture_rect_region(tex,Rect2(-96.0,FLOOR-240.0+jump_offset,192,256),Rect2(float(frame*96),0,96,128))
			draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
		else:
			draw_texture_rect_region(tex,Rect2(screen_x-96.0,FLOOR-240.0+jump_offset,192,256),Rect2(float(frame*96),0,96,128))
	# rain, cinematic fine white diagonals
	if _raining():
		for p in rain:
			draw_line(Vector2(p.x,p.y),Vector2(p.x-6.0,p.y+19.0),Color(.73,.83,.97,.12),1.0)
	_draw_world_hud()

func draw_ellipse(pos: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(28):
		var a: float = float(i)*TAU/28.0
		pts.append(Vector2(pos.x+cos(a)*rx,pos.y+sin(a)*ry))
	draw_colored_polygon(pts,color)

func _npc_for_chapter() -> String:
	match chapter:
		0: return "doik"
		1: return "jeong"
		2: return "otak"
		3: return "guard"
		4: return "doik"
		5: return "guard"
		6: return "seo"
		7: return "seo"
		8: return "guard"
		_: return "doik"

func _draw_world_hud() -> void:
	if chapter < 0 or chapter >= chapters.size(): return
	var c: Dictionary = chapters[chapter]
	_draw_panel(Rect2(22,19,445,79),Color(.012,.020,.026,.79),Color(GOLD,.30))
	_draw_text("제%d화   %s" % [chapter+1,str(c.get("title",""))],Vector2(44,54),26,PALE,serif_font)
	_draw_text("1388년  ·  %s" % str(c.get("subtitle","고려 말")),Vector2(46,82),14,GOLD,body_font)
	if mode == "explore":
		var distance: float = absf(player_x - target_x)
		if distance < 155.0:
			_draw_panel(Rect2(429,503,421,69),Color(.016,.025,.032,.92),Color(GOLD,.78))
			_draw_text("E  ·  %s 조사하기" % target_name,Vector2(452,546),21,PALE,body_font)
		else:
			_draw_panel(Rect2(22,661,950,38),Color(.010,.018,.025,.58),Color(GOLD,.12))
			_draw_text("A D  이동     Shift  달리기     Space  점프     K  회피     E  조사     Tab  장부",Vector2(36,687),16,Color(.91,.88,.81,.91),body_font)
	else:
		_draw_text("Enter  계속    ·    Tab  장부",Vector2(1019,691),15,Color(.93,.86,.73,.8),body_font)

func _draw_dialogue() -> void:
	_draw_dim(.14)
	_draw_skin("dialogue_panel",Rect2(28,455,1224,238))
	var art: Texture2D = portraits.get(current_portrait)
	if art == null: art = shots.get(current_shot)
	if art != null:
		# Portrait stays inside its own soft framed recess, never obstructing script.
		_draw_panel(Rect2(55,475,175,187),Color(.031,.040,.049,.94),Color(GOLD,.30))
		draw_texture_rect_region(art,Rect2(59,479,167,178),Rect2(20,12,maxf(1.0,art.get_width()-40),maxf(1.0,art.get_height()-25)))
	_draw_text(current_speaker,Vector2(268,506),27,GOLD,serif_font)
	draw_line(Vector2(269,520),Vector2(1199,520),Color(GOLD,.24),1.0)
	_draw_wrapped(current_text,Vector2(270,561),897,25,PALE,body_font,36,3)
	_draw_text("▸  계속",Vector2(1128,661),17,GOLD,body_font)

func _draw_cutscene() -> void:
	var image: Texture2D = shots.get(current_shot)
	if image != null:
		var zoom: float = 1.018 + sin(time_elapsed*.15)*.014
		draw_texture_rect(image,Rect2(W*(1.0-zoom)/2.0, -8.0, W*zoom,H*.83*zoom),false)
	_draw_dim(.19)
	draw_rect(Rect2(0,0,W,68),Color(.012,.015,.027,.98))
	draw_rect(Rect2(0,540,W,180),Color(.012,.017,.026,.94))
	_draw_text("제%d화 · %s" % [chapter+1,str(chapters[chapter].get("title",""))],Vector2(64,42),21,GOLD,serif_font)
	_draw_wrapped(current_text,Vector2(72,575),1132,27,PALE,serif_font,43,3)
	_draw_text("Enter / Space  계속",Vector2(1030,690),17,GOLD,body_font)

func _draw_evidence() -> void:
	_draw_dim(.54)
	_draw_skin("evidence_panel",Rect2(123,104,1034,511))
	_draw_text("발견한 단서",Vector2(170,166),20,GOLD,body_font)
	_draw_text(current_speaker,Vector2(170,216),36,PALE,serif_font)
	draw_line(Vector2(170,243),Vector2(1099,243),Color(GOLD,.35),1.0)
	_draw_wrapped(current_text,Vector2(179,296),893,26,PALE,body_font,40,5)
	_draw_text("▸  장부에 기록함       Enter 계속",Vector2(744,560),20,GOLD,body_font)

func _draw_choice() -> void:
	_draw_dim(.57)
	_draw_skin("choice_panel",Rect2(54,118,1176,542))
	_draw_text("그 말에 어떻게 답할 것인가",Vector2(103,178),28,GOLD,serif_font)
	var s: Dictionary = _current_step()
	_draw_wrapped(str(s.get("text","")),Vector2(104,223),1063,27,PALE,serif_font,39,2)
	# Large character close-up establishes who is affected by this decision.
	var portrait_name: String = current_portrait
	if portrait_name == "": portrait_name = "gang"
	var speaker_art: Texture2D = portraits.get(portrait_name)
	if speaker_art != null:
		_draw_panel(Rect2(105,295,470,260),Color(.034,.036,.040,.97),Color(GOLD,.25))
		draw_texture_rect_region(speaker_art,Rect2(109,299,462,252),Rect2(0,20,speaker_art.get_width(),maxf(1.0,speaker_art.get_height()-30)))
	_draw_text("선택은 남지만, 모든 운명을 바꿀 수는 없다.",Vector2(112,588),17,GREY,serif_font)
	var options: Array = s.get("options",[])
	for i in range(options.size()):
		var chosen: bool = i == choice_index
		var y: float = 298.0 + 79.0 * float(i)
		_draw_skin("choice_option",Rect2(625,y,599,68))
		if chosen:
			draw_rect(Rect2(625,y,5,68),GOLD)
			draw_rect(Rect2(630,y+2,591,64),Color(.54,.39,.19,.19))
			_draw_text("▸",Vector2(651,y+43),25,GOLD,body_font)
		else:
			_draw_text("·",Vector2(650,y+43),24,GREY,body_font)
		_draw_wrapped(str(options[i]),Vector2(688,y+25),502,20,PALE if chosen else GREY,body_font,28,2)
	_draw_text("↑ ↓ 선택     Enter 결정",Vector2(104,620),17,Color(.80,.76,.66,.89),body_font)

func _draw_record() -> void:
	_draw_dim(.66)
	_draw_skin("record_panel",Rect2(103,36,1076,651))
	_draw_text("亡國의 帳簿",Vector2(495,106),29,Color("624a37"),serif_font)
	_draw_text("두 개의 기록",Vector2(490,148),43,Color("403021"),serif_font)
	draw_line(Vector2(639,188),Vector2(639,570),Color("ad8e67"),2.0)
	var s: Dictionary = _current_step()
	_draw_text("官  ·  관청에 남기는 글",Vector2(164,230),25,Color("64452d"),serif_font)
	_draw_text("私  ·  내가 남기는 글",Vector2(688,230),25,Color("64452d"),serif_font)
	_draw_wrapped(str(s.get("official","")),Vector2(168,282),422,24,Color("463527"),serif_font,39,6)
	_draw_wrapped(str(s.get("personal","")),Vector2(696,282),419,24,Color("463527"),serif_font,39,6)
	_draw_text("Enter   기록을 보존한다",Vector2(470,625),22,Color("684728"),body_font)

func _draw_combat() -> void:
	_draw_dim(.20)
	_draw_panel(Rect2(50,118,1180,150),Color(.015,.02,.027,.93),Color(RED,.83))
	_draw_text(str(_current_step().get("title","위기를 넘겨라")),Vector2(78,162),29,PALE,serif_font)
	_draw_wrapped("상대의 칼을 죽이는 데 쓰지 마라. J 밀어내기 · K 막기 · Space 회피. 공격 전 붉은 경고가 나타난다.",Vector2(80,198),1110,19,GREY,body_font,29,2)
	var warning: bool = combat_clock > 1.6
	if warning:
		draw_rect(Rect2(700,273,280,226),Color(RED,.13+sin(time_elapsed*18.0)*.08))
		_draw_text("! 공격 예고 !",Vector2(741,315),26,Color("ffb3a1"),body_font)
	for i in range(combat_needed):
		draw_rect(Rect2(80+i*48,300,32,12),GOLD if i<combat_hits else Color(.25,.28,.32,.85))
	for i in range(4):
		draw_rect(Rect2(80+i*48,341,32,12),Color("c5655a") if i<combat_health else Color(.25,.28,.32,.85))
	_draw_text("진행",Vector2(80,293),16,GREY,body_font)
	_draw_text("기력",Vector2(80,335),16,GREY,body_font)
	if combat_flash>0.0: draw_rect(Rect2(0,0,W,H),Color(.9,.43,.31,combat_flash*.12))

func _draw_chapter_end() -> void:
	_draw_dim(.82)
	_draw_panel(Rect2(244,145,794,416),Color(.025,.027,.035,.96),Color(GOLD,.64))
	_draw_text("제%d화" % (chapter+1),Vector2(588,247),37,GOLD,serif_font)
	_draw_text(str(chapters[chapter].get("title","")),Vector2(421,313),49,PALE,serif_font)
	_draw_text("이번 장면에서 남긴 단서  %d개   ·   기록  %d건" % [discovered.size(),diary.size()],Vector2(398,378),20,GREY,body_font)
	_draw_text("Enter     다음 화로",Vector2(527,476),25,GOLD,body_font)

func _draw_journal() -> void:
	_draw_dim(.76)
	_draw_skin("journal_panel",Rect2(77,29,1129,663))
	_draw_text("망국의 장부",Vector2(500,118),43,Color("493223"),serif_font)
	var tabs: Array[String] = ["사람들의 이름", "수집한 증거", "내가 내린 선택"]
	for i in range(3):
		var x: float = 148.0 + float(i) * 349.0
		if i == journal_page: draw_rect(Rect2(x-6,182,319,3),Color("9e6945"))
		_draw_text(tabs[i],Vector2(x,164),21,Color("743c29") if i == journal_page else Color("85715b"),body_font)
	var rows: Array[String] = []
	if journal_page == 0:
		for record in diary:
			rows.append("제%d화  ·  %s" % [int(record.get("chapter",1)),str(record.get("title",""))])
			rows.append(str(record.get("personal","")))
	elif journal_page == 1:
		for obj in discovered: rows.append("◇  " + obj)
	else:
		for key in decisions:
			var value: Dictionary = decisions[key]
			rows.append("▸  " + str(value.get("text","")))
	if rows.size() == 0: rows.append("아직 적히지 않은 페이지다.")
	var line: int = 0
	for paragraph in rows:
		if line > 10: break
		var parts: Array[String] = _wrapped_lines(paragraph,926,20,body_font)
		for part in parts:
			if line > 10: break
			_draw_text(part,Vector2(160,236+float(line)*34),19,Color("53402d"),body_font)
			line += 1
	_draw_text("← →  페이지 이동       Tab / Esc  닫기",Vector2(670,648),18,Color("78533a"),body_font)

func _draw_title() -> void:
	if title_image != null: draw_texture_rect(title_image,Rect2(0,0,W,H),false)
	# Dark left gradient, no stock UI; the title image remains cinematic.
	for i in range(36):
		var a: float = .83 * (1.0-float(i)/36.0)
		draw_rect(Rect2(float(i)*25.0,0,26,H),Color(.01,.014,.022,a))
	draw_rect(Rect2(0,0,W,75),Color(.02,.02,.03,.25))
	_draw_text("亡國의 帳簿",Vector2(76,150),24,GOLD,serif_font)
	_draw_text("망국의 장부",Vector2(66,256),79,PALE,serif_font)
	_draw_text("기록되지 않은 진실이 역사를 바꾼다.",Vector2(75,309),21,Color("d1c8b5"),body_font)
	_draw_text("1388  ·  THE BOOK OF THE FALLEN",Vector2(79,354),16,Color("c99e69"),body_font)
	var labels: Array[String] = ["새 이야기", "이어하기", "화 선택하기"]
	for i in range(3):
		var chosen: bool = i==title_index
		_draw_panel(Rect2(75,440.0+float(i)*60.0,315,52),Color(.045,.055,.067,.94) if chosen else Color(.019,.027,.038,.83),GOLD if chosen else Color(.5,.5,.5,.22))
		_draw_text(("▸  " if chosen else "    ")+labels[i],Vector2(98,475.0+float(i)*60.0),24,PALE if chosen else GREY,body_font)
	_draw_text("Godot 4.5.1  |  픽셀 시네마틱 개발판",Vector2(79,680),14,Color(.92,.87,.78,.75),body_font)

func _draw_chapter_selection() -> void:
	_draw_title()
	_draw_dim(.84)
	_draw_panel(Rect2(236,58,807,604),Color(.018,.026,.036,.98),Color(GOLD,.75))
	_draw_text("제1부  ·  회군",Vector2(500,113),35,PALE,serif_font)
	for i in range(chapters.size()):
		var y: float = 154.0 + float(i)*45.0
		var chosen: bool = i == chapter_select_index
		if chosen: draw_rect(Rect2(278,y-25,722,41),Color(.45,.31,.16,.34))
		_draw_text(("▸" if chosen else " ")+"  %02d  %s" % [i+1,str(chapters[i].get("title",""))],Vector2(304,y+6),22,GOLD if chosen else PALE,body_font)
	_draw_text("↑ ↓ 이동   ·   Enter 시작    ·    Backspace 돌아가기",Vector2(316,636),17,GREY,body_font)

func _draw_finale() -> void:
	var p: Texture2D = shots.get("capital")
	if p != null: draw_texture_rect(p,Rect2(0,0,W,H),false)
	_draw_dim(.79)
	_draw_text("제1부 끝",Vector2(523,233),42,GOLD,serif_font)
	_draw_text("망국의 장부",Vector2(407,332),77,PALE,serif_font)
	_draw_wrapped("어떤 장부에는 나라가 원하는 이름이 남는다. 다른 장부에는 나라가 잊으려는 사람들이 남는다. 강윤은 아직 살아 있다.",Vector2(260,395),820,26,PALE,serif_font,41,3)
	_draw_text("기록 %d건  ·  조사 %d건  ·  플레이 %d분" % [diary.size(),discovered.size(),int(play_seconds/60)],Vector2(401,543),20,GREY,body_font)
	var outcome: String = str(fates.get("연화", ""))
	if outcome != "": _draw_wrapped(outcome,Vector2(185,583),920,17,GOLD,body_font,26,2)
	_draw_text("Enter 타이틀로",Vector2(544,681),19,GOLD,body_font)

func _draw_skin(name: String, rect: Rect2) -> void:
	var tex: Texture2D = skin_ui.get(name)
	if tex != null:
		draw_texture_rect(tex,rect,false)
	else:
		_draw_panel(rect,Color(.018,.027,.036,.96),Color(GOLD,.66))

func _draw_notice() -> void:
	if message_time <= 0.0: return
	_draw_panel(Rect2(416,17,449,54),Color(.02,.032,.048,.94),Color(GOLD,.64))
	_draw_text(message,Vector2(434,53),17,PALE,body_font)

func _draw_dim(amount: float) -> void:
	draw_rect(Rect2(0,0,W,H),Color(0.012,.017,.026,amount))

func _draw_panel(rect: Rect2, fill: Color, outline: Color) -> void:
	draw_rect(rect,fill)
	draw_rect(rect,outline,false,1.7)
	# carved thin corners
	var p: Vector2 = rect.position
	var s: Vector2 = rect.size
	for c in [Vector2(p.x,p.y),Vector2(p.x+s.x,p.y),Vector2(p.x,p.y+s.y),Vector2(p.x+s.x,p.y+s.y)]:
		draw_circle(c,2.8,outline)

func _draw_text(t: String, at: Vector2, size: int=23, color: Color=PALE, font: Font=null) -> void:
	var use_font: Font = font if font != null else body_font
	draw_string(use_font,at,t,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _wrapped_lines(text: String, max_width: float, font_size: int, font: Font) -> Array[String]:
	var result: Array[String] = []
	var cleaned: String = text.replace("\r", "")
	for paragraph in cleaned.split("\n",true):
		var words: PackedStringArray = paragraph.split(" ",false)
		var line: String = ""
		for word in words:
			var trial: String = word if line == "" else line + " " + word
			if font.get_string_size(trial,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x < max_width or line == "":
				line = trial
			else:
				result.append(line)
				line = word
		if line != "": result.append(line)
		if paragraph == "": result.append("")
	return result

func _draw_wrapped(text: String, top: Vector2, max_width: float, font_size: int, color: Color, font: Font, line_height: int=36, max_lines: int=5) -> void:
	var lines: Array[String] = _wrapped_lines(text,max_width,font_size,font)
	for i in range(mini(max_lines,lines.size())):
		_draw_text(lines[i],Vector2(top.x,top.y+float(i)*line_height),font_size,color,font)

extends Node2D
## 《망국의 장부》 — Pixel Edition vertical slice / Part I story build.
## All narrative decisions are non-test choices. Central historical events stay fixed.

const SW: float = 640.0
const SH: float = 360.0
const WORLD_W: float = 1620.0
const FLOOR_Y: float = 302.0
const SAVE_PATH: String = "user://manguk_pixels_v03.json"
const GOLD: Color = Color("dbad73")
const WHITE: Color = Color("f1e5d2")
const MUTED: Color = Color("a9a8a4")
const RED: Color = Color("df776b")
const BG: Color = Color("0e1521")
const NAMES: Array[String] = ["gang", "doik", "jeong", "han", "seo", "yu", "otak", "yeonhwa", "guard", "envoy"]

var font: Font
var title_font: Font
var chapters: Array = []
var backgrounds: Dictionary = {}
var sprites: Dictionary = {}
var ox: Texture2D
var bg_title: Texture2D
var music: AudioStreamPlayer
var rain_sound: AudioStreamPlayer
var chapter_index: int = 0
var step_index: int = 0
var mode: String = "title"
var last_mode: String = "play"
var current: Dictionary = {}
var player_x: float = 112.0
var camera_x: float = 0.0
var facing: float = 1.0
var time: float = 0.0
var travel_time: float = 0.0
var move_amount: float = 0.0
var is_running: bool = false
var foot_phase: float = 0.0
var jump_y: float = 0.0
var jump_vel: float = 0.0
var attack_timer: float = 0.0
var dodge_timer: float = 0.0
var player_hurt: float = 0.0
var char_anim: String = "idle"
var char_frame: int = 0
var paragraph_pages: Array[String] = []
var page_index: int = 0
var choice_index: int = 0
var after_mode: String = ""
var response_line: String = ""
var discovered: Array[String] = []
var decisions: Dictionary = {}
var attitudes: Dictionary = {}
var fates: Dictionary = {}
var records: Array[Dictionary] = []
var elapsed_seconds: float = 0.0
var journal_tab: int = 0
var saved_available: bool = false
var chapter_splash: float = 0.0
var notice: String = ""
var notice_timer: float = 0.0
var npc_anim_offset: float = 0.0
var flash: float = 0.0
# Encounter state: combat is contextual/nonlethal; four fail-safe retries trigger accessibility bypass.
var enemy_x: float = 0.0
var enemy_hp: int = 2
var player_hp: int = 3
var enemy_clock: float = 0.0
var enemy_attack: float = 0.0
var strike_cooldown: float = 0.0
var failures: int = 0
var enemy_stun: float = 0.0
var target_x: float = 0.0
var completed_ending: bool = false

func _ready() -> void:
	var ff: SystemFont = SystemFont.new()
	ff.font_names = PackedStringArray(["Apple SD Gothic Neo", "NanumSquare", "Noto Sans CJK KR", "Malgun Gothic", "Arial"])
	font = ff
	var hf: SystemFont = SystemFont.new()
	hf.font_names = PackedStringArray(["Nanum Myeongjo", "Noto Serif CJK KR", "Apple SD Gothic Neo", "NanumSquare"])
	title_font = hf
	var file: FileAccess = FileAccess.open("res://data/story.json", FileAccess.READ)
	if file == null:
		push_error("Missing data/story.json")
		return
	var json_data: Variant = JSON.parse_string(file.get_as_text())
	if typeof(json_data) != TYPE_DICTIONARY:
		push_error("Invalid story JSON")
		return
	chapters = json_data.get("chapters", [])
	for loc in ["camp", "river", "village", "detention", "forest", "fortress", "infirmary", "courtyard", "archive", "capital"]:
		backgrounds[loc] = load("res://art/backgrounds/%s.png" % loc)
	bg_title = load("res://art/backgrounds/title.png")
	for person in NAMES:
		for state in ["idle", "walk", "run", "jump", "interact", "slash", "hurt", "crouch"]:
			sprites["%s_%s" % [person, state]] = load("res://art/characters/%s_%s.png" % [person, state])
	ox = load("res://art/props/ox.png")
	music = AudioStreamPlayer.new()
	add_child(music)
	var wave: AudioStreamWAV = load("res://audio/theme.wav")
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	music.stream = wave
	music.volume_db = -24.0
	music.play()
	rain_sound = AudioStreamPlayer.new()
	add_child(rain_sound)
	var rain: AudioStreamWAV = load("res://audio/rain.wav")
	rain.loop_mode = AudioStreamWAV.LOOP_FORWARD
	rain_sound.stream = rain
	rain_sound.volume_db = -23.0
	rain_sound.play()
	saved_available = FileAccess.file_exists(SAVE_PATH)
	queue_redraw()

func chapter() -> Dictionary:
	if chapters.is_empty():
		return {}
	return chapters[clampi(chapter_index, 0, chapters.size()-1)]

func steps() -> Array:
	return chapter().get("steps", [])

func save_game() -> void:
	if mode == "title" or chapters.is_empty():
		return
	var data: Dictionary = {"version":3, "chapter":chapter_index, "step":step_index,
		"x":player_x, "decisions":decisions, "attitudes":attitudes,
		"discovered":discovered, "records":records, "fates":fates, "time":elapsed_seconds}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data))
		saved_available = true

func start_new() -> void:
	chapter_index = 0
	step_index = 0
	player_x = 112.0
	camera_x = 0.0
	decisions.clear()
	attitudes.clear()
	fates.clear()
	discovered.clear()
	records.clear()
	elapsed_seconds = 0.0
	completed_ending = false
	chapter_splash = 2.2
	advance_to_current()

func load_game() -> void:
	if not saved_available:
		start_new()
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		start_new()
		return
	var content: Variant = JSON.parse_string(file.get_as_text())
	if typeof(content) != TYPE_DICTIONARY:
		start_new()
		return
	var data: Dictionary = content
	chapter_index = clampi(int(data.get("chapter", 0)), 0, maxi(0, chapters.size()-1))
	step_index = clampi(int(data.get("step", 0)), 0, steps().size())
	player_x = clampf(float(data.get("x", 112)), 50.0, WORLD_W - 60.0)
	decisions = data.get("decisions", {})
	attitudes = data.get("attitudes", {})
	fates = data.get("fates", {})
	discovered.clear()
	for e in data.get("discovered", []):
		discovered.append(str(e))
	records.clear()
	for e in data.get("records", []):
		if typeof(e) == TYPE_DICTIONARY:
			records.append(e)
	elapsed_seconds = float(data.get("time", 0))
	chapter_splash = 1.0
	advance_to_current()

func advance_to_current() -> void:
	if chapters.is_empty():
		return
	if step_index >= steps().size():
		chapter_index += 1
		step_index = 0
		player_x = 112.0
		camera_x = 0.0
		chapter_splash = 2.5
		if chapter_index >= chapters.size():
			chapter_index = chapters.size()-1
			mode = "ending"
			completed_ending = true
			save_game()
			return
	current = steps()[step_index].duplicate(true)
	if step_index == 0 and str(current.get("type","")) in ["cutscene","narrate"]:
		var interlude: String = fate_interlude()
		if not interlude.is_empty():
			current["text"] = str(current.get("text",""))+"\n"+interlude
	choice_index = 0
	page_index = 0
	response_line = ""
	var kind: String = str(current.get("type", "talk"))
	match kind:
		"talk", "narrate", "cutscene":
			mode = "dialogue"
			paragraph_pages = paginate(str(current.get("text", "")), 555.0, 3, 14)
		"investigate":
			mode = "play"
			var location_x: float = float(current.get("x", 600))
			notice = "조사할 곳으로 이동: %s" % str(current.get("title", "단서"))
			notice_timer = 2.5
			# The player remains where they stood. The target pointer always shows direction.
			if absf(location_x-player_x) < 70.0:
				notice_timer = 1.5
		"choice":
			mode = "choice"
		"record":
			mode = "record"
		"encounter":
			prepare_encounter()
		_:
			mode = "dialogue"
			paragraph_pages = paginate(str(current.get("text", "")), 555.0, 3, 14)
	save_game()

func fate_interlude() -> String:
	# Canonical chronology remains fixed; consequences live in the margins of history.
	if chapter_index == 3 and fates.has("yeonhwa"):
		return "덕암리에서 떠난 뒤에도 연화의 소식은 남았다. " + str(fates["yeonhwa"])
	if chapter_index == 6 and fates.has("carpenter"):
		return "사람들이 구해낸 목수 이덕수는 도성에 살아 있었다. " + str(fates["carpenter"])
	if chapter_index == 9 and fates.has("seo"):
		return "서련은 자신에게 남은 선택을 오래 생각했다. " + str(fates["seo"])
	return ""

func set_small_fate(idx: int) -> void:
	var c: int = chapter_index + 1
	if c == 3:
		var aftermath: Array[String] = [
			"강윤이 남긴 징발 유예 청원서는 후일 연화 가족의 피해 기록을 증명하는 데 쓰였다.",
			"대체 수레에 관한 제안 덕분에 마을 사람들이 서로의 짐을 나누어 실을 길이 열렸다.",
			"연화의 이름과 누렁이의 사연을 적은 장부는 가족이 토지를 잃지 않았음을 증언했다."]
		fates["yeonhwa"] = aftermath[idx]
	elif c == 6:
		var help: Array[String] = [
			"그의 이름이 군적에 남아 다시 끌려가지 않도록 기록이 보호막이 되었다.",
			"이웃들의 증언 덕에 그는 다친 다리를 치료할 도움을 받았다.",
			"그는 목숨을 건졌지만 군사들을 여전히 두려워했다. 강윤은 그 공포도 기억했다."]
		fates["carpenter"] = help[idx]
	elif c == 10 and current.has("text") and str(current.get("text","")).contains("서련"):
		var ways: Array[String] = [
			"강윤은 그녀에게 이 일을 멈출 권리가 있다는 사실을 먼저 알려주었다.",
			"강윤은 진실을 추적하자고 했으나, 그녀가 가족을 택할 가능성을 받아들여야 했다.",
			"서련은 남을 것인지 떠날 것인지 스스로 결정하기로 했다."]
		fates["seo"] = ways[idx]

func paginate(value: String, width: float, max_lines: int, size: int) -> Array[String]:
	var fragments: Array[String] = []
	var line: String = ""
	for section in value.split("\n"):
		for c in section:
			var next_line: String = line + c
			if font.get_string_size(next_line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and not line.is_empty():
				fragments.append(line)
				line = c
			else:
				line = next_line
		if not line.is_empty():
			fragments.append(line)
			line = ""
	if not line.is_empty():
		fragments.append(line)
	var result: Array[String] = []
	var piece: Array[String] = []
	for f in fragments:
		piece.append(f)
		if piece.size() >= max_lines:
			result.append("\n".join(PackedStringArray(piece)))
			piece.clear()
	if not piece.is_empty():
		result.append("\n".join(PackedStringArray(piece)))
	if result.is_empty():
		result.append(value)
	return result

func next_dialogue() -> void:
	if page_index+1 < paragraph_pages.size():
		page_index += 1
		return
	if mode == "reaction":
		mode = after_mode
		step_index += 1
		advance_to_current()
		return
	if str(current.get("type", "")) == "investigate":
		var ev: String = str(current.get("evidence", ""))
		if not ev.is_empty() and not discovered.has(ev):
			discovered.append(ev)
			notice = "새로운 단서가 장부에 기록되었다: %s" % ev
			notice_timer = 3.5
	step_index += 1
	advance_to_current()

func inspect() -> void:
	if str(current.get("type", "")) != "investigate":
		return
	var tx: float = float(current.get("x", 500))
	if absf(player_x-tx)>69.0:
		notice = "조사할 대상에 더 가까이 다가가자."
		notice_timer = 2.0
		return
	mode = "dialogue"
	paragraph_pages = paginate(str(current.get("text", "")), 555.0, 3, 14)
	page_index = 0
	attack_timer = 0.45  # brief reach animation when exploring

func make_choice(idx: int) -> void:
	var options: Array = current.get("options", [])
	if idx < 0 or idx >= options.size():
		return
	var key: String = "%02d_%03d" % [chapter_index+1,step_index]
	var flags: Array = current.get("effects", [])
	var flag: String = str(flags[idx]) if idx < flags.size() else "choice"
	decisions[key] = {"index":idx,"text":str(options[idx]),"flag":flag}
	attitudes[flag] = int(attitudes.get(flag, 0)) + 1
	set_small_fate(idx)
	var reactions: Array = current.get("reactions", [])
	response_line = str(reactions[idx]) if idx < reactions.size() else "강윤은 자신이 선택한 길의 결과를 아직 알지 못했다."
	# No correct/incorrect and no change to the canonical timeline of the story.
	mode = "reaction"
	after_mode = "play"
	paragraph_pages = paginate(response_line, 555.0, 3, 14)
	page_index = 0
	save_game()

func make_record(idx: int) -> void:
	var entry: Dictionary = {"chapter":chapter_index+1,"title":str(current.get("title", "")),
		"official":str(current.get("official", "")),"personal":str(current.get("personal", "")),
		"priority":"official" if idx == 0 else "personal"}
	records.append(entry)
	response_line = "공식 명부는 군영에 남았다. 그러나 강윤은 다른 책에도 이름을 적었다. 두 기록 가운데 하나만으로는 한 사람을 설명할 수 없었다."
	mode = "reaction"
	after_mode = "play"
	paragraph_pages = paginate(response_line, 555.0, 3, 14)
	page_index = 0
	save_game()

func prepare_encounter() -> void:
	mode = "action"
	player_x = clampf(player_x, 135.0, WORLD_W-380.0)
	enemy_x = player_x + 158.0
	target_x = minf(WORLD_W-90.0, player_x+325.0)
	enemy_hp = int(current.get("hits", 2))
	player_hp = 3
	enemy_attack = 0.0
	enemy_clock = 0.0
	enemy_stun = 0.0
	strike_cooldown = 0.0
	jump_y = 0.0
	jump_vel = 0.0
	attack_timer = 0.0
	dodge_timer = 0.0
	failures = 0
	notice = "K 밀어내기 · SPACE 회피 · F 막기 · A D 이동"
	notice_timer = 4.0

func encounter_finished() -> void:
	mode = "dialogue"
	paragraph_pages = paginate(str(current.get("text", "가까스로 위기를 넘겼다.")),555.0,3,14)
	page_index = 0
	enemy_hp = 0
	flash = 0.5

func strike() -> void:
	if mode != "action" or strike_cooldown>0.0:
		return
	strike_cooldown = 0.46
	attack_timer = 0.36
	if absf(enemy_x-player_x) < 86.0 and enemy_stun <= 0.0:
		enemy_hp -= 1
		enemy_stun = 0.7
		flash = 0.12
		if enemy_hp <= 0:
			encounter_finished()

func dodge() -> void:
	if dodge_timer > 0.0:
		return
	dodge_timer = 0.46
	player_x = clampf(player_x - facing*34.0,60.0,WORLD_W-60.0)
	if mode == "action":
		notice = "몸을 낮춰 공격을 피했다."
		notice_timer = 0.8
	elif jump_y == 0.0:
		jump_vel = -225.0

func guard() -> void:
	if mode != "action":
		return
	if enemy_attack > 0.0 and enemy_attack < 0.48 and absf(enemy_x-player_x) < 89.0:
		enemy_hp -= 1
		enemy_stun = 0.9
		enemy_attack = 0.0
		notice = "상대의 팔을 밀어냈다."
		notice_timer = 1.3
		if enemy_hp <= 0:
			encounter_finished()
	else:
		dodge_timer = 0.24

func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey):
		return
	var e: InputEventKey = ev
	if not e.pressed or e.echo:
		return
	if mode == "title":
		if e.keycode in [KEY_ENTER,KEY_SPACE,KEY_1]: start_new()
		elif e.keycode == KEY_2: load_game()
	elif mode == "ending":
		if e.keycode in [KEY_ENTER,KEY_SPACE]: mode = "title"
	elif mode == "journal":
		if e.keycode in [KEY_J,KEY_TAB,KEY_ESCAPE]: mode = last_mode
		elif e.keycode in [KEY_LEFT,KEY_A]: journal_tab = posmod(journal_tab-1,3)
		elif e.keycode in [KEY_RIGHT,KEY_D]: journal_tab = posmod(journal_tab+1,3)
	elif e.keycode in [KEY_J,KEY_TAB] and mode != "action":
		last_mode = mode
		mode = "journal"
	elif mode in ["dialogue","reaction"]:
		if e.keycode in [KEY_E,KEY_ENTER,KEY_SPACE]: next_dialogue()
	elif mode == "choice":
		var count: int = current.get("options", []).size()
		if e.keycode in [KEY_UP,KEY_W]: choice_index = posmod(choice_index-1,count)
		elif e.keycode in [KEY_DOWN,KEY_S]: choice_index = posmod(choice_index+1,count)
		elif e.keycode >= KEY_1 and e.keycode <= KEY_3: make_choice(e.keycode-KEY_1)
		elif e.keycode in [KEY_ENTER,KEY_SPACE]: make_choice(choice_index)
	elif mode == "record":
		if e.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]: choice_index = 1 - choice_index
		elif e.keycode in [KEY_1,KEY_2]: make_record(e.keycode-KEY_1)
		elif e.keycode in [KEY_ENTER,KEY_SPACE]: make_record(choice_index)
	elif mode == "play":
		if e.keycode in [KEY_E,KEY_ENTER]: inspect()
		elif e.keycode == KEY_SPACE: dodge()
		elif e.keycode == KEY_ESCAPE:
			save_game()
			notice = "저장 완료"
			notice_timer = 1.2
	elif mode == "action":
		if e.keycode == KEY_K: strike()
		elif e.keycode == KEY_SPACE: dodge()
		elif e.keycode == KEY_F: guard()
		elif e.keycode == KEY_R and failures >= 3: encounter_finished()
	queue_redraw()

func _process(delta: float) -> void:
	time += delta
	if mode not in ["title","ending"]:
		elapsed_seconds += delta
	if notice_timer > 0.0: notice_timer -= delta
	if chapter_splash > 0.0: chapter_splash -= delta
	if flash > 0.0: flash -= delta
	if attack_timer > 0.0: attack_timer -= delta
	if dodge_timer > 0.0: dodge_timer -= delta
	if player_hurt > 0.0: player_hurt -= delta
	if strike_cooldown > 0.0: strike_cooldown -= delta
	is_running = Input.is_key_pressed(KEY_SHIFT)
	move_amount = 0.0
	if mode in ["play", "action"]:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move_amount -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move_amount += 1.0
		if move_amount != 0.0:
			facing = move_amount
			var speed: float = 148.0 if is_running else 93.0
			player_x = clampf(player_x+move_amount*speed*delta,48.0,WORLD_W-48.0)
			foot_phase += delta*(12.0 if is_running else 8.0)
		if jump_vel != 0.0 or jump_y < 0.0:
			jump_vel += delta*700.0
			jump_y = minf(0.0,jump_y+jump_vel*delta)
			if jump_y >= 0.0:
				jump_y = 0.0
				jump_vel = 0.0
	if mode == "action":
		update_encounter(delta)
	char_anim = "idle"
	if mode in ["play", "action"]:
		if move_amount != 0.0: char_anim = "run" if is_running else "walk"
		if jump_y < 0.0: char_anim = "jump"
		if dodge_timer > 0.0: char_anim = "crouch"
		if attack_timer > 0.0: char_anim = ("interact" if str(current.get("kind","")) == "chase" else "slash") if mode=="action" else "interact"
		if player_hurt > 0.0: char_anim = "hurt"
	var fps: float = 8.0 if char_anim in ["walk", "run", "slash"] else 4.0
	char_frame = int(floor(time*fps))
	var target_camera: float = clampf(player_x-220.0,0.0,WORLD_W-SW)
	camera_x = lerpf(camera_x, target_camera, minf(1.0,delta*6.0))
	queue_redraw()

func update_encounter(delta: float) -> void:
	if mode != "action": return
	if enemy_stun > 0.0:
		enemy_stun -= delta
		return
	var distance: float = absf(enemy_x-player_x)
	if str(current.get("kind", "defend")) == "chase" and player_x >= target_x:
		encounter_finished()
		return
	if distance > 68.0:
		enemy_x += signf(player_x-enemy_x)*delta*54.0
	else:
		enemy_clock += delta
		if enemy_clock > 1.0 and enemy_attack <= 0.0:
			enemy_attack = 0.72
			enemy_clock = 0.0
	if enemy_attack > 0.0:
		var before: float = enemy_attack
		enemy_attack = maxf(0.0, enemy_attack-delta)
		if before > 0.25 and enemy_attack <= 0.25 and distance < 78.0 and dodge_timer<=0.0:
			player_hp -= 1
			player_hurt = 0.3
			flash = 0.18
			if player_hp <= 0:
				failures += 1
				player_hp = 3
				enemy_hp = int(current.get("hits", 2))
				enemy_x = player_x+150
				enemy_clock = 0.0
				enemy_attack = 0.0
				notice = "다시 시도 · 회피하거나 공격을 막으세요" + (" · R 장면 넘기기" if failures >= 3 else "")
				notice_timer = 3.0

func draw_label(text: String, x: float, y: float, size: int=13, color: Color=WHITE, serif: bool=false) -> void:
	var f: Font = title_font if serif else font
	draw_string(f,Vector2(roundf(x),roundf(y)),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func rectangle(x: float,y: float,w: float,h: float,fill: Color, border: Color=Color.TRANSPARENT) -> void:
	draw_rect(Rect2(roundf(x),roundf(y),w,h),fill,true)
	if border.a > 0.0: draw_rect(Rect2(roundf(x)+0.5,roundf(y)+0.5,w-1,h-1),border,false,1.0)

func line_block(text: String,x: float,y: float,w: float,size: int=13,spacing: float=21.0,color: Color=WHITE) -> void:
	var chunks: Array[String] = paginate(text,w,100,size)
	for block in chunks:
		for s in block.split("\n"):
			draw_label(s,x,y,size,color)
			y += spacing

func draw_actor(person: String, world_x: float, ground: float, anim: String="idle", phase: int=0, dir: float=1.0) -> void:
	var key: String = "%s_%s" % [person,anim]
	if not sprites.has(key): return
	var tex: Texture2D = sprites[key]
	var count: int = int(tex.get_width()/64)
	var frame: int = posmod(phase,count)
	var x: float = roundf(world_x - camera_x)
	if x < -90.0 or x > 730.0: return
	var yy: float = roundf(ground-88.0)
	draw_set_transform(Vector2(x,yy),0.0,Vector2(-1.0,1.0) if dir < 0.0 else Vector2.ONE)
	draw_texture_rect_region(tex,Rect2(-32,0,64,88),Rect2(frame*64,0,64,88))
	draw_set_transform(Vector2.ZERO)

func draw_world() -> void:
	var key: String = str(chapter().get("location", "camp"))
	var tex: Texture2D = backgrounds.get(key)
	if tex != null:
		draw_texture_rect(tex,Rect2(-roundf(camera_x*.65),0,1280,360),false)
	# near-ground details are separate pixel art primitives to strengthen depth
	for i in range(65):
		var px: float = fposmod(float(i*79+21)-camera_x*.92,700.0)-30.0
		var py: float = 291.0+float((i*37)%54)
		var tone: Color = Color("26333a") if i%3==0 else Color("45463e")
		draw_line(Vector2(px,py),Vector2(px+2.0,py-3.0),tone,1.0)
	if key == "village":
		if ox != null:
			draw_texture(ox,Vector2(roundf(1082.0-camera_x),224.0))
	elif key == "courtyard":
		draw_line(Vector2(594.0-camera_x,223),Vector2(589.0-camera_x+sin(time)*2,271),Color("a89177"),1.0)
	var cast: Array = chapter().get("cast",[])
	var positions: Array[float] = [328.0,744.0,1100.0,1420.0]
	for i in range(mini(cast.size(),4)):
		var cx: float = positions[i]
		if absf(cx-player_x) < 58.0: cx += 90.0
		draw_actor(str(cast[i]),cx,FLOOR_Y,"idle",int(time*3+i*3),-1.0)
	if mode == "action":
		draw_actor("guard",enemy_x,FLOOR_Y,"slash" if enemy_attack>0.0 else "walk",int(time*8),-1.0)
		if enemy_attack > 0.0:
			draw_arc(Vector2(enemy_x-camera_x,FLOOR_Y-44),33.0,-0.9,0.2,12,RED,2.0)
	# Hero's floor shadow, dust, independent pixel animation state
	var sx: float = player_x-camera_x
	draw_ellipse_shadow(sx,FLOOR_Y)
	draw_actor("gang",player_x,FLOOR_Y+jump_y,char_anim,char_frame,facing)
	if move_amount != 0.0 and mode in ["play","action"] and int(foot_phase)%2==0:
		for k in range(3):
			var dx: float = sx-8.0*facing+float(k*3)
			draw_rect(Rect2(dx,299+float(k%2)*2,2,1),Color("b19a78",0.62))
	if attack_timer>0.0 and mode=="action":
		draw_arc(Vector2(sx+facing*28,FLOOR_Y-45),28.0,-1.3,1.1,17,Color("ffe8b3",0.75),2.0)
	if key in ["camp","river","detention","forest","fortress","capital"]:
		draw_rain()
	if flash > 0:
		draw_rect(Rect2(0,0,SW,SH),Color(1.0,0.8,0.7,flash*.37))

func draw_ellipse_shadow(x: float,y: float) -> void:
	draw_circle(Vector2(x,y-1.0),13.0,Color("141922",0.48))
	draw_rect(Rect2(x-23.0,y-2.0,46.0,3.0),Color("141922",0.36))

func draw_rain() -> void:
	for i in range(46):
		var x: float = fposmod(float(i*137)+time*83.0,680.0)-30.0
		var y: float = fposmod(float(i*113)+time*166.0,370.0)-12.0
		draw_line(Vector2(x,y),Vector2(x-3.0,y+10.0),Color("c0c5ce",0.26),1.0)

func draw_hud() -> void:
	rectangle(0,0,640,33,Color("101723",0.92))
	draw_label("亡國의 帳簿",15,21,13,GOLD,true)
	draw_label("제%02d화  %s" % [chapter_index+1,str(chapter().get("title",""))],174,21,12,WHITE)
	draw_label("J 장부",560,21,11,MUTED)
	draw_rect(Rect2(0,31,SW*float(step_index+1)/maxf(1.0,float(steps().size())),2),GOLD)
	if mode in ["play","action"]:
		rectangle(12,333,616,20,Color("101723",0.9),Color("6f675c",0.75))
		var help: String = "A D 이동  SHIFT 달리기  SPACE 점프  E 조사  J 장부" if mode=="play" else "K 공격·밀기  F 방어  SPACE 회피  A D 이동  SHIFT 달리기"
		draw_label(help,22,347,11,WHITE)
	if chapter_splash > 0.0 and mode not in ["choice","record","journal"]:
		rectangle(170,70,300,77,Color("121923",minf(.94,chapter_splash*.64)),Color("b68b62",0.7))
		draw_label("제 %02d 화" % [chapter_index+1],277,102,14,GOLD,true)
		draw_label(str(chapter().get("title","")),240,130,18,WHITE,true)
	if notice_timer > 0.0 and mode not in ["choice","record","journal"]:
		rectangle(52,45,536,28,Color("151e2a",0.91),Color("ad926b",0.65))
		draw_label(notice,62,63,11,WHITE)

func draw_hotspot() -> void:
	if str(current.get("type",""))!="investigate": return
	var tx: float = float(current.get("x",500.0))
	var x: float = tx-camera_x
	if x < -10 or x > 650:
		var pointer: String = "◀  " if tx < player_x else "▶  "
		draw_label(pointer+str(current.get("title","")),33 if tx<player_x else 420,87,13,GOLD)
		return
	var y: float = 229.0+sin(time*2.0)*2.0
	draw_arc(Vector2(x,y),15.0,0,TAU,20,GOLD,1.0)
	draw_label("?",x-4.0,y+4,13,WHITE,true)
	if absf(tx-player_x) < 69.0:
		rectangle(clampf(x-84.0,8.0,443.0),190,188,28,Color("151b25",0.96),GOLD)
		draw_label("E  " + str(current.get("title","조사")),clampf(x-74.0,18.0,453.0),209,11,WHITE)

func draw_dialogue() -> void:
	var is_cin: bool = str(current.get("type",""))=="cutscene"
	if is_cin:
		rectangle(0,33,640,27,Color("0a101a",0.93))
		rectangle(0,215,640,25,Color("0a101a",0.93))
	rectangle(12,236,616,112,Color("0d1621",0.96),Color("987a5a",0.85))
	var who: String = str(current.get("who","서술")) if mode=="dialogue" else "기록의 여파"
	rectangle(23,246,115,21,Color("2c2b2a",0.96))
	draw_label(who,32,261,13,GOLD,true)
	var page: String = paragraph_pages[clampi(page_index,0,paragraph_pages.size()-1)] if not paragraph_pages.is_empty() else ""
	var y: float = 283.0
	for s in page.split("\n"):
		draw_label(s,30,y,13,WHITE)
		y += 18.0
	draw_label("SPACE  ·  %d/%d" % [page_index+1,paragraph_pages.size()],520,338,10,MUTED)
	var person: String = str(current.get("portrait","")) if mode!="reaction" else ""
	if not person.is_empty() and sprites.has("%s_idle" % person):
		# Show the same pixel sprite asset used in world — no painted character mismatch.
		var tex: Texture2D = sprites["%s_idle" % person]
		draw_texture_rect_region(tex,Rect2(545,152,64,88),Rect2(0,0,64,88))

func draw_choice() -> void:
	rectangle(0,0,640,360,Color("0a1019",0.82))
	rectangle(49,62,542,260,Color("131a25",0.98),GOLD)
	draw_label("어떤 선택을 할 것인가",69,95,19,GOLD,true)
	var title: String = str(current.get("text",""))
	var title_line: Array[String] = paginate(title,495,3,13)
	var yy: float = 122.0
	for s in title_line[0].split("\n"):
		draw_label(s,68,yy,13,WHITE)
		yy += 18.0
	var opts: Array = current.get("options",[])
	for i in range(opts.size()):
		var y: float = 162.0+i*44.0
		var highlight: bool = i==choice_index
		rectangle(67,y,505,39,Color("483a31",0.96) if highlight else Color("202a34",0.96),GOLD if highlight else Color("4e5761",0.83))
		var text_opts: Array[String] = paginate(str(opts[i]),471,2,12)
		var txt: String = text_opts[0]
		var part_lines: PackedStringArray = txt.split("\n")
		for jj in range(mini(part_lines.size(),2)):
			draw_label(("▶ " if highlight else "  ") + part_lines[jj],77,y+15+jj*15,12,WHITE)
	draw_label("정답은 없다. 사람들은 당신이 내린 결정에 반응한다.",70,309,10,MUTED)

func draw_record() -> void:
	rectangle(0,0,640,360,Color("0a1019",0.79))
	rectangle(36,37,568,287,Color("151b22",0.98),GOLD)
	draw_label("두 권의 장부",59,70,23,GOLD,true)
	draw_label(str(current.get("title","")),62,93,12,WHITE)
	for i in range(2):
		var x: float = 58.0+i*274.0
		rectangle(x,108,250,161,Color("4e3f30") if choice_index==i else Color("303034"),GOLD if choice_index==i else Color("797066"))
		draw_label("① 공식 기록" if i==0 else "② 개인의 기록",x+12,133,15,GOLD,true)
		var key: String = "official" if i==0 else "personal"
		var txts: Array[String] = paginate(str(current.get(key,"")),216,6,12)
		var y: float = 155.0
		for line in txts[0].split("\n"):
			draw_label(line,x+11,y,12,WHITE)
			y += 17.0
	draw_label("두 장부는 모두 남는다. 무엇을 먼저 적을지 결정한다.",65,298,11,MUTED)

func draw_action_ui() -> void:
	if mode!="action": return
	rectangle(17,45,606,38,Color("101723",0.94),Color("c38a69",0.8))
	draw_label(str(current.get("title","위험한 순간")),28,62,13,WHITE,true)
	draw_label("강윤 " + "■".repeat(player_hp) + "□".repeat(3-player_hp),28,78,10,GOLD)
	draw_label("상대 " + "■".repeat(enemy_hp),235,78,10,RED)
	if failures>=3:
		draw_label("R · 장면 넘기기",433,78,10,GOLD)

func draw_journal() -> void:
	rectangle(0,0,640,360,Color("0c111a",0.95))
	rectangle(28,21,584,315,Color("27252a",0.99),GOLD)
	draw_label("비밀 장부",48,53,23,GOLD,true)
	draw_label("← → 항목   J 닫기",459,50,11,MUTED)
	var tabs: Array[String] = ["증거", "사람", "선택"]
	for i in range(3):
		rectangle(47+i*186,67,173,29,Color("64503b") if i==journal_tab else Color("34363a"),GOLD if i==journal_tab else Color("565052"))
		draw_label(tabs[i],63+i*186,87,13,WHITE)
	if journal_tab==0:
		draw_label("확인한 단서  %d" % discovered.size(),49,124,14,GOLD)
		var start: int = maxi(0,discovered.size()-10)
		for i in range(start,discovered.size()):
			draw_label("· " + discovered[i],53,147+(i-start)*16,12,WHITE)
	elif journal_tab==1:
		draw_label("강윤이 기록한 이름  %d" % records.size(),49,124,14,GOLD)
		var start: int = maxi(0,records.size()-9)
		for i in range(start,records.size()):
			var entry: Dictionary = records[i]
			draw_label("· 제%d화  %s" % [int(entry.get("chapter",0)),str(entry.get("title",""))],53,147+(i-start)*18,12,WHITE)
	else:
		draw_label("당신의 판단  %d건" % decisions.size(),49,124,14,GOLD)
		var keys: Array = decisions.keys()
		var start: int = maxi(0,keys.size()-8)
		for i in range(start,keys.size()):
			var entry: Dictionary = decisions[keys[i]]
			var txt: String = str(entry.get("text",""))
			if txt.length()>47: txt = txt.substr(0,47)+"…"
			draw_label("· "+txt,51,147+(i-start)*20,11,WHITE)
	draw_label("사람이 살아 있었다는 증거를 남긴다.",50,316,12,MUTED)

func draw_title() -> void:
	draw_texture_rect(bg_title,Rect2(0,0,640,360),false)
	rectangle(0,0,640,360,Color("0a111d",0.60))
	rectangle(31,65,4,215,Color("bb6b5d"))
	draw_label("亡國의 帳簿",55,104,20,GOLD,true)
	draw_label("망국의 장부",49,165,40,WHITE,true)
	draw_label("제1부  ·  회군",55,195,19,GOLD,true)
	draw_label("역사는 모든 사람의 이름을 기억하지 않는다.",55,226,13,WHITE)
	draw_label("ENTER  처음부터",55,281,15,WHITE)
	draw_label("2  이어하기" if saved_available else "2  이어하기 (저장 없음)",55,305,13,WHITE if saved_available else MUTED)
	draw_label("픽셀 아트 · 횡스크롤 · 선택과 기록",55,338,11,MUTED)

func draw_ending() -> void:
	rectangle(0,0,640,360,Color("0e1521"))
	draw_label("제1부  끝",249,117,26,GOLD,true)
	draw_label("망국의 장부",206,164,31,WHITE,true)
	draw_label("왕조의 끝이 아니라, 기록의 시작이었다.",148,209,15,WHITE)
	draw_label("남긴 단서 %d개   ·   선택 %d개   ·   기록 %d건" % [discovered.size(),decisions.size(),records.size()],161,254,12,MUTED)
	draw_label("ENTER  제목 화면으로",225,320,12,GOLD)

func _draw() -> void:
	if chapters.is_empty():
		return
	if mode=="title":
		draw_title()
		return
	if mode=="ending":
		draw_ending()
		return
	draw_world()
	if mode=="play": draw_hotspot()
	draw_hud()
	if mode in ["dialogue","reaction"]: draw_dialogue()
	elif mode=="choice": draw_choice()
	elif mode=="record": draw_record()
	elif mode=="action": draw_action_ui()
	elif mode=="journal": draw_journal()

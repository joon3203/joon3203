extends Node2D
## 《망국의 장부》 — 1~8장 v0.4 narrative expansion. Godot 4.x.
const W: float = 640.0
const H: float = 360.0
const GROUND: float = 302.0
const SAVE_PATH: String = "user://manguk_save.json"
const PAPER: Color = Color("e9d9b8")
const GOLD: Color = Color("d7ad75")
const MUTED: Color = Color("a7a8a5")
const NIGHT: Color = Color("0a111b")

var font: Font
var scenes: Dictionary = {}
var portraits: Dictionary = {}
var portraits_left: Dictionary = {}
var ambience: AudioStreamPlayer
var score: AudioStreamPlayer

var stage: String = "title"
var phase: int = 0
var flags: Dictionary = {}
var evidence: Dictionary = {}
var official_record: String = ""
var player_x: float = 147.0
var facing: int = 1
var player_moving: bool = false
var scroll: float = 0.0
var tick: float = 0.0
var walk_clock: float = 0.0
var jump_y: float = 0.0
var jump_speed: float = 0.0
var flood_time: float = 40.0
var flood_hurts: int = 0
var hazard_cooldown: float = 0.0
var intro_seen: bool = false
var ledger_open: bool = false
var journal_tab: int = 0
var pause_open: bool = false
var dialogue_open: bool = false
var dialogue_who: String = ""
var dialogue_lines: Array = []
var dialogue_cursor: int = 0
var dialogue_choices: Array = []
var dialogue_event: String = ""
var notification: String = ""
var notification_timer: float = 0.0
var saved_hint_timer: float = 0.0
var ox_x: float = 1250.0
var cinematic_index: int = 0
var chapter_title: String = "제1장 · 강물은 북쪽으로 흐르지 않았다"

func _ready() -> void:
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["Apple SD Gothic Neo", "Noto Sans CJK KR", "Nanum Gothic", "Malgun Gothic", "UnDotum"])
	font = system_font
	for scene_name in ["tent", "camp", "river", "flood", "dawn", "road", "village", "village_night", "homestead", "march_camp"]:
		scenes[scene_name] = load("res://assets/backgrounds/%s.png" % scene_name)
	for name in ["gang", "doik", "jeong", "han", "yubaek", "soldier", "otak", "widow", "yeonhwa", "courier"]:
		portraits[name] = load("res://assets/characters/%s.png" % name)
		portraits_left[name] = load("res://assets/characters/%s_left.png" % name)
	portraits["ox"] = load("res://assets/characters/ox.png")
	ambience = AudioStreamPlayer.new()
	add_child(ambience)
	ambience.volume_db = -15.0
	var rain_stream: AudioStreamWAV = load("res://assets/audio/rain.wav")
	rain_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	ambience.stream = rain_stream
	ambience.play()
	update_ambience()
	score = AudioStreamPlayer.new()
	add_child(score)
	score.volume_db = -20.0
	start_music("theme")
	set_process(true)
	queue_redraw()

func start_music(name: String) -> void:
	var song: AudioStreamWAV = load("res://assets/audio/%s.wav" % name)
	song.loop_mode = AudioStreamWAV.LOOP_FORWARD
	score.stop()
	score.stream = song
	score.play()

func new_game() -> void:
	stage = "tent"
	update_ambience()
	phase = 0
	flags = {}
	evidence = {}
	official_record = ""
	player_x = 150.0
	ox_x = 1250.0
	facing = 1
	player_moving = false
	walk_clock = 0.0
	jump_y = 0.0
	jump_speed = 0.0
	flood_time = 40.0
	flood_hurts = 0
	hazard_cooldown = 0.0
	scroll = 0.0
	intro_seen = true
	start_music("theme")
	ledger_open = false
	pause_open = false
	show_dialogue("강윤", [
		"우왕 십사년, 오월. 위화도의 군막은 밤새 비에 젖었다.",
		"내 일은 군사들의 이름을 적는 것이다. 살아 있는 자와 사라진 자를 구분하는 일.",
		"손도익이 밖에서 부르는군. 오늘은 무슨 소란이려나."
	])
	autosave()

func _process(delta: float) -> void:
	tick += delta
	if notification_timer > 0.0:
		notification_timer -= delta
	if saved_hint_timer > 0.0:
		saved_hint_timer -= delta
	if stage not in ["title", "ending", "interlude"] and not dialogue_open and not ledger_open and not pause_open:
		var direction: float = 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): direction -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): direction += 1.0
		player_moving = direction != 0.0
		if player_moving:
			facing = 1 if direction > 0.0 else -1
			walk_clock += delta * (12.0 if Input.is_key_pressed(KEY_SHIFT) else 8.0)
		var speed: float = 165.0 if Input.is_key_pressed(KEY_SHIFT) else 112.0
		var previous_x: float = player_x
		player_x = clampf(player_x + direction * speed * delta, 32.0, world_width() - 32.0)
		if stage == "flood":
			flood_time -= delta
			if jump_y < 0.0 or jump_speed < 0.0:
				jump_y += jump_speed * delta
				jump_speed += 670.0 * delta
				if jump_y > 0.0:
					jump_y = 0.0
					jump_speed = 0.0
			hazard_cooldown = maxf(0.0, hazard_cooldown - delta)
			for obstacle_x in [350.0, 505.0, 655.0]:
				# Swept collision: a low frame rate must not skip a narrow log.
				var crossed_log: bool = (previous_x <= obstacle_x + 16.0 and player_x >= obstacle_x - 16.0)
				if direction > 0.0 and crossed_log and jump_y > -21.0 and hazard_cooldown <= 0.0:
					player_x = maxf(40.0, obstacle_x - 43.0)
					hazard_cooldown = 0.20
					flood_hurts += 1
					alert("미끄러운 통나무에 부딪혔다! SPACE로 넘자.")
			if flood_time <= 0.0:
				flood_time = 40.0
				player_x = 100.0
				flood_hurts += 1
				show_dialogue("손도익", ["물살이 너무 거세! 다시 들어가자. 이번엔 더 빨리 움직여야 한다!"])
		if stage == "village" and phase == 15 and bool(flags.get("ox_leading", false)):
			# Bugfix: the ox must not stop forever if the player walks too far ahead.
			# A larger gap makes the ox catch up, while it keeps a visible lead-rope.
			var lead_gap: float = player_x - ox_x
			if lead_gap > 78.0:
				var ox_speed: float = 85.0 if lead_gap < 135.0 else (145.0 if lead_gap < 230.0 else 185.0)
				ox_x = move_toward(ox_x, player_x - 78.0, ox_speed * delta)
		if stage == "village_night" and phase == 16:
			# The confrontation progresses when the player reaches the farmer, not on a blind timer.
			if player_x > 1010.0 and not flags.has("night_seen"):
				flags["night_seen"] = true
				show_dialogue("강윤", ["횃불 너머로 오탁이 보인다. 자신이 길렀던 소의 고삐를 풀고 있다.", "경비병이 창을 들고 다가간다. 이대로 두면 큰일이 날 것 같다."])
		if stage == "camp" and phase == 6 and player_x > 470.0 and not flags.has("alarm"):
			flags["alarm"] = true
			show_dialogue("전령", ["강둑이 무너졌다! 부상병을 태운 수레가 진창에 빠졌다!", "손도익이 도움을 청한다. 군영 중앙으로 뛰어가야 한다."])
			autosave()
	else:
		# Dialogues, menus, and pauses must freeze the walk animation.
		player_moving = false
	var max_scroll: float = maxf(0.0, world_width() - W)
	scroll = lerpf(scroll, clampf(player_x - 315.0, 0.0, max_scroll), minf(1.0, delta * 6.0))
	queue_redraw()

func world_width() -> float:
	match stage:
		"tent": return 780.0
		"camp": return 1760.0
		"river": return 1100.0
		"flood": return 1050.0
		"road": return 1780.0
		"village", "village_night": return 1900.0
		"homestead": return 1020.0
		"march_camp": return 1150.0
		"capital_gate", "capital_street", "infirmary", "archive", "sealed_house", "hideout": return 1550.0
		_: return 640.0

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey): return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo: return
	var key: int = kev.keycode
	if stage == "title":
		if key == KEY_ENTER or key == KEY_SPACE or key == KEY_1:
			new_game()
		elif key == KEY_2:
			load_save()
		return
	if stage == "interlude":
		if key == KEY_F5:
			autosave()
		elif key == KEY_ENTER or key == KEY_SPACE or key == KEY_E:
			trigger("chapter2_start")
		return
	if stage == "ending":
		if key == KEY_ENTER or key == KEY_SPACE or key == KEY_E:
			trigger("chapter4_start")
			pause_open = false
			ledger_open = false
			start_music("theme")
		return
	# Save also while speaking, including pending moral choices.
	# The dialogue snapshot is restored on resume instead of getting silently discarded.
	if key == KEY_F5:
		autosave()
		alert("대화와 현재 기록을 함께 저장했다.")
		return
	if dialogue_open:
		if not dialogue_choices.is_empty() and dialogue_cursor >= dialogue_lines.size() - 1:
			var chosen_index: int = -1
			if key >= KEY_1 and key <= KEY_3:
				chosen_index = key - KEY_1
			if key == KEY_UP or key == KEY_W:
				flags["choice_cursor"] = maxi(0, int(flags.get("choice_cursor", 0)) - 1)
			if key == KEY_DOWN or key == KEY_S:
				flags["choice_cursor"] = mini(dialogue_choices.size() - 1, int(flags.get("choice_cursor", 0)) + 1)
			# SPACE only advances ordinary dialogue. It must not silently confirm
			# an irreversible moral choice when the choice panel first appears.
			if key == KEY_ENTER or key == KEY_E:
				chosen_index = int(flags.get("choice_cursor", 0))
			if chosen_index >= 0 and chosen_index < dialogue_choices.size():
				var event_name: String = str(dialogue_choices[chosen_index]["event"])
				close_dialogue()
				trigger(event_name)
		elif key == KEY_E or key == KEY_SPACE or key == KEY_ENTER:
			advance_dialogue()
		return
	if pause_open:
		if key == KEY_ESCAPE: pause_open = false
		if key == KEY_1:
			pause_open = false
			autosave()
		if key == KEY_2:
			pause_open = false
			stage = "title"
		return
	if ledger_open:
		if key == KEY_TAB or key == KEY_ESCAPE or key == KEY_E:
			ledger_open = false
		elif key == KEY_LEFT or key == KEY_A:
			journal_tab = maxi(0, journal_tab - 1)
		elif key == KEY_RIGHT or key == KEY_D:
			journal_tab = mini(3, journal_tab + 1)
		return
	if key == KEY_ESCAPE:
		pause_open = true
	elif key == KEY_TAB:
		ledger_open = true
	elif key == KEY_Q:
		facing *= -1 # Q turns the player without moving; orientation persists while idle.
	elif key == KEY_F5:
		autosave()
		alert("기록을 저장했다.")
	elif key == KEY_E or key == KEY_ENTER:
		interact()
	elif key == KEY_SPACE and stage == "flood" and jump_y == 0.0:
		jump_speed = -305.0
		jump_y = -1.0

func show_dialogue(who: String, lines: Array, opts: Array = [], afterward: String = "") -> void:
	dialogue_open = true
	dialogue_who = who
	dialogue_lines = lines
	dialogue_cursor = 0
	dialogue_choices = opts
	dialogue_event = afterward
	flags["choice_cursor"] = 0

func close_dialogue() -> void:
	dialogue_open = false
	dialogue_choices = []
	dialogue_lines = []
	dialogue_cursor = 0
	dialogue_event = ""

func advance_dialogue() -> void:
	if dialogue_cursor < dialogue_lines.size() - 1:
		dialogue_cursor += 1
	else:
		var final_event: String = dialogue_event
		close_dialogue()
		if final_event != "": trigger(final_event)

func alert(message: String) -> void:
	notification = message
	notification_timer = 3.5

func update_ambience() -> void:
	if ambience != null:
		ambience.volume_db = -29.0 if stage in ["homestead", "tent", "march_camp"] else -15.0

func set_stage(next_stage: String, start_x: float) -> void:
	stage = next_stage
	update_ambience()
	player_x = clampf(start_x, 32.0, world_width() - 32.0)
	player_moving = false
	scroll = clampf(player_x - 315.0, 0.0, maxf(0.0, world_width() - W))
	autosave()

func get_hotspots() -> Array:
	var items: Array = []
	match stage:
		"tent":
			items = [
				{"x": 105.0, "name": "군사 장부", "event": "ledger"},
				{"x": 320.0, "name": "손도익", "event": "doik"},
				{"x": 698.0, "name": "군영으로 나가기", "event": "exit_tent"}
			]
		"camp":
			items = [
				{"x": 76.0, "name": "강윤의 군막", "event": "enter_tent"},
				{"x": 245.0, "name": "군량관", "event": "ration"},
				{"x": 560.0, "name": "정무생", "event": "jeong"},
				{"x": 930.0, "name": "부상병", "event": "wounded"},
				{"x": 1190.0, "name": "한언석 별장", "event": "han"},
				{"x": 1640.0, "name": "강가로 가는 길", "event": "enter_river"}
			]
			if phase >= 8 and phase <= 10:
				items.append({"x": 425.0, "name": "손도익 · 출발 준비", "event": "doik"})
			if flags.has("alarm") and phase == 6:
				items.append({"x": 810.0, "name": "강둑 구조 현장", "event": "start_flood"})
		"river":
			items = [
				{"x": 75.0, "name": "군영으로 돌아가기", "event": "exit_river"},
				{"x": 302.0, "name": "붉은 매듭", "event": "knot"},
				{"x": 438.0, "name": "발견된 시신", "event": "corpse"},
				{"x": 568.0, "name": "젖은 강둑", "event": "footprints"},
				{"x": 786.0, "name": "유백", "event": "yubaek"}
			]
		"flood":
			items = [{"x": 840.0, "name": "수레의 밧줄 풀기", "event": "finish_flood"}]
		"road":
			if phase == 11:
				items = [
					{"x": 390.0, "name": "손도익 · 돌아가는 길", "event": "road_doik"},
					{"x": 910.0, "name": "정무생 · 귀향 이야기", "event": "road_jeong"},
					{"x": 1690.0, "name": "덕암리로 들어가기", "event": "enter_village"}
				]
			elif phase == 18:
				items = [
					{"x": 1300.0, "name": "정무생 · 오탁의 이름", "event": "remember_jeong"},
					{"x": 770.0, "name": "손도익 · 돌아오지 않는 자", "event": "remember_doik"},
					{"x": 75.0, "name": "행군 중 숙영지", "event": "return_marchcamp"}
				]
		"village":
			items = [
				{"x": 230.0, "name": "한언석 · 징발 명령", "event": "village_han"},
				{"x": 600.0, "name": "농부 오탁", "event": "village_otak"},
				{"x": 920.0, "name": "연화 · 누렁이", "event": "village_child"},
				{"x": ox_x, "name": "황소 누렁이", "event": "village_ox"},
				{"x": 1775.0, "name": "마을 어귀", "event": "village_exit"}
			]
		"village_night":
			items = [
				{"x": 1050.0, "name": "오탁과 창 든 군사", "event": "night_otak"},
				{"x": 440.0, "name": "손도익 · 소란을 듣다", "event": "night_doik"}
			]
		"homestead":
			items = [
				{"x": 170.0, "name": "덮인 멍석", "event": "body"},
				{"x": 405.0, "name": "오탁의 며느리", "event": "widow"},
				{"x": 655.0, "name": "연화", "event": "child_grief"},
				{"x": 806.0, "name": "곡식 자루", "event": "grain"},
				{"x": 973.0, "name": "마을을 떠나기", "event": "leave_home"}
			]
		"march_camp":
			items = [
				{"x": 300.0, "name": "개인 장부 · 덕암리 사건", "event": "otak_ledger"},
				{"x": 770.0, "name": "한언석 별장 · 새 문서", "event": "han_accusation"}
			]
	if stage in ["capital_gate", "capital_street", "infirmary", "archive", "sealed_house", "hideout"]:
		items = extended_hotspots()
	return items

func closest_hotspot() -> Dictionary:
	var closest: Dictionary = {}
	var distance: float = 67.0
	for obj in get_hotspots():
		var d: float = absf(player_x - float(obj["x"]))
		if d < distance:
			distance = d
			closest = obj
	return closest

func interact() -> void:
	var closest: Dictionary = closest_hotspot()
	if closest.is_empty():
		alert("상호작용할 수 있는 대상이 없다.")
	else:
		trigger(str(closest["event"]))

func evidence_count() -> int:
	var total: int = 0
	for k in evidence.keys():
		if bool(evidence[k]): total += 1
	return total

func clue(id: String, message: String) -> void:
	if not evidence.has(id):
		evidence[id] = true
		alert("개인 장부에 새 단서를 기록했다. TAB으로 확인")
		if phase == 2 and evidence.has("witness") and evidence_count() >= 2:
			phase = 3
			alert("신원과 단서를 확보했다. 한언석에게 보고하자.")
		elif phase == 2 and evidence_count() >= 2 and not evidence.has("witness"):
			alert("아직 시신의 이름을 모른다. 유백의 증언을 들어보자.")
		autosave()
	show_dialogue("강윤", [message])

func trigger(action: String) -> void:
	match action:
		"ledger":
			if phase == 5:
				show_dialogue("강윤", ["도익은 박주언이 강으로 향하는 모습을 보았다고 했다. 상관이 요구하는 기록과 내가 아는 사실은 다르다."], [
					{"label": "사망, 경위 미상", "event": "record_unknown"},
					{"label": "무단 이탈 중 사망", "event": "record_desertion"},
					{"label": "추가 조사 요청서를 남긴다", "event": "record_inquiry"}
				])
			else:
				ledger_open = true
		"doik":
			if phase == 9 and flags.has("march_opinion"):
				show_dialogue("손도익", ["네 생각을 들었으니 더 묻지 않으마. 이제 함께 살아 돌아가자."])
			elif phase == 9:
				flags["ch2_doik"] = true
				show_dialogue("손도익", ["드디어 개경으로 돌아간다! 가는 길에 술이라도 구해볼까?", "하지만 왕께서 명하신 진군을 거역한 셈이야. 너는 어떻게 생각하느냐?"], [
					{"label": "왕명보다 사람의 목숨이 먼저다", "event": "march_lives"},
					{"label": "왕명을 거스르는 것은 두렵다", "event": "march_fear"}
				])
			elif phase == 0:
				show_dialogue("손도익", ["아직도 글씨만 쓰느냐? 자, 달걀 하나 가져왔다.", "닭이 낳았겠지. 어디서 구했는지는 묻지 마라.", "이곳에서 살아나가면 술은 네가 사라. 그것만 약속해라."], [
					{"label": "달걀을 반으로 나누어 준다", "event": "egg_share"},
					{"label": "도익에게 전부 먹으라고 한다", "event": "egg_give"}
				])
			elif phase == 4:
				show_dialogue("손도익", ["윤아. 박주언이 강을 건너려던 밤, 내가 그놈을 만났다.", "겁에 질린 아이를 붙잡을 수 없어서 보내주었다. 비명이 들렸지만 구하지 못했다.", "나를 나쁜 놈이라 생각하지 않았으면 좋겠다."], [
					{"label": "네가 죽인 게 아니다", "event": "confess_comfort"},
					{"label": "그 사실도 장부에 남겨야 한다", "event": "confess_truth"}
				])
			elif phase >= 5:
				show_dialogue("손도익", ["살아 돌아가자. 훗날 우리가 어떤 곳에 있더라도 서로를 잊지 말자."])
			else:
				show_dialogue("손도익", ["장부를 쓰느라 저녁도 놓치겠다. 내가 없으면 누가 널 챙기겠느냐."])
		"egg_share", "egg_give":
			phase = 1
			flags["egg"] = action
			show_dialogue("강윤", ["우리는 좁은 군막에서 달걀을 나누었다. 밖의 비는 여전히 그치지 않았다.", "군영을 돌아보자. 정무생이 편지를 부탁하려 한다던데."])
			autosave()
		"exit_tent": set_stage("camp", 112.0)
		"enter_tent":
			if phase >= 8:
				show_dialogue("강윤", ["돌아가는 군대에 필요한 것은 군막의 서류보다 출발 명부다. 한언석을 찾아가자."])
			else:
				set_stage("tent", 648.0)
		"enter_river":
			if phase < 2:
				show_dialogue("경계병", ["강가에 시신이 떠올랐다고 합니다. 그러나 조사 명령 없이 그곳에 오래 머물러서는 안 됩니다."])
			else:
				set_stage("river", 100.0)
		"exit_river": set_stage("camp", 1580.0)
		"ration":
			if phase == 9 and not flags.has("ch2_ration"):
				show_dialogue("군량관", ["젊은 병사와 노병이 말린 곡식을 훔쳤다. 배가 고파서 그랬다고 한다.", "한언석은 군율을 어길 수 없다며 곤장 다섯 대씩을 명했다. 대신 제 몫의 밥을 두 사람에게 주었다."], [
					{"label": "벌을 받은 병사에게 물을 가져다준다", "event": "ration_help"},
					{"label": "가혹하다고 생각하지만 지나친다", "event": "ration_walk"}
				])
			elif phase == 9:
				show_dialogue("군량관", ["어린놈도 늙은놈도 모두 배가 고프지. 그러나 군량은 늘 부족하다."])
			else:
				show_dialogue("군량관", ["부상병과 병자에게 줄 죽도 부족하다. 내가 더 주고 싶지 않아서 안 주는 것 같으냐?", "위화도에서 떠내려가는 것 중에 곡식 자루도 있었지. 비는 그런 것을 가리지 않는다."])
		"wounded":
			show_dialogue("부상병", ["다리가 성치 않아 집으로 돌아갈 수 있을지 모르겠소.", "고향에 누이 하나가 있는데, 내가 사라지면 누가 걔에게 설명해 주겠소?"])
		"jeong":
			if phase == 9:
				flags["ch2_jeong"] = true
				show_dialogue("정무생", ["강 서리, 이제 편지를 보내지 않아도 되겠구려. 내가 직접 가서 읽어줄 수 있으니.", "분이에게 말하겠소. 아버지가 전쟁에 나갔지만 아무도 죽이지 않고 돌아왔다고."], [], "ch2_jeong_done")
			elif not flags.has("letter"):
				show_dialogue("정무생", ["강 서리. 아내 복녀와 여섯 살 딸 분이에게 편지를 보내려 하오.", "내가 글을 모르니 좀 적어주시오. 아주 잘 지내고 있다고 써주시오."], [
					{"label": "가족 이야기를 더 듣는다", "event": "letter_details"},
					{"label": "바로 편지를 적어준다", "event": "letter_write"}
				])
			else:
				show_dialogue("정무생", ["내가 돌아가면 먼저 집 앞 개울을 보러 갈 것이오.", "사람을 죽이지 않고 전쟁에서 돌아왔다는 것도 딸에게 자랑할 만한 일 아니겠소?"])
		"letter_details":
			show_dialogue("정무생", ["분이는 여섯 살이오. 내가 돌아가면 짚신을 새로 만들어 주기로 약속했지.", "복녀는 나보다 네 살 어리오. 내가 술을 마시고 늦게 들어가면 대문을 잠가버리곤 했소.", "그런데도 그 사람이 있어 집이 집 같았소."], [
					{"label": "그 말까지 편지에 적는다", "event": "letter_write"}
			])
		"letter_write":
			flags["letter"] = true
			show_dialogue("강윤", ["여보, 나는 잘 지내고 있소. 비는 많이 오지만 별 탈은 없소.", "분이는 잘 지내오? 돌아가면 짚신을 만들어 주겠소.", "정무생은 완성된 종이를 오래 바라보았다. 글을 읽지 못하는 사람의 얼굴이 환해졌다."])
			alert("기록 추가 · 정무생의 편지")
			autosave()
		"han":
			if phase == 8:
				phase = 9
				show_dialogue("한언석", ["요동으로 향했던 창끝을 개경으로 돌린다. 돌아갈 자들의 명부를 다시 작성해야 하네.", "도익과 정무생을 만나 출발 준비를 확인하게. 돌아갈 수 있다는 말이 모두에게 같은 뜻은 아닐 걸세."])
				autosave()
			elif phase == 9:
				show_dialogue("한언석", ["먼저 병사들과 이야기하고 돌아오게. 떠나기 전에 알아야 할 사정이 있겠지."])
			elif phase == 10:
				show_dialogue("한언석", ["출발 전에 기록을 정리하겠네. 박주언을 무단 이탈자로 남기면 우리 군영의 무질서를 자인하는 셈이지.", "그자의 기록을 '사망, 경위 미상'으로 바로잡게. 지금은 그 편이 나와 자네 모두에게 좋네."], [
					{"label": "공식 명부의 기록을 고친다", "event": "revise_record"},
					{"label": "고치는 이유가 달라졌다고 항의한다", "event": "resist_revision"}
				])
			elif phase == 0:
				show_dialogue("한언석", ["강윤. 아직도 군막에 틀어박혀 있느냐? 손도익이 널 찾더라."])
			elif phase == 1:
				show_dialogue("한언석", ["강 서리. 강가에서 젊은 군사의 시신이 나왔다.", "소속과 이름이 밝혀지지 않았다. 그대를 보내니 확인해 보고하라.", "사실을 밝히되 군영의 질서까지 흔들어서는 안 된다."], [], "han_assign")
			elif phase == 2:
				show_dialogue("한언석", ["아직 알아낸 것이 부족하군. 강가에서 다른 증거를 찾아보게."])
			elif phase == 3:
				show_dialogue("한언석", ["박주언. 평산 출신, 열아홉. 시신에서 발견된 단서들이로군.", "강을 건너려던 자라는 증언이 있다. 그런 자가 계속 늘어나면 군대가 무너질 걸세.", "그대의 기록을 검토하겠다. 사인을 단정하지 않은 것만은 잘한 일이다."], [], "han_report")
			elif phase == 7:
				show_dialogue("한언석", ["부상병을 살려냈다더군. 수고했네.", "장수들께서 군사를 돌리기로 하셨다. 왕께서 허락하신 회군은 아니지만, 이제 길을 바꾼다.", "강 서리, 돌아가는 군사의 이름을 하나도 빠짐없이 적게."], [], "ending")
			else:
				show_dialogue("한언석", ["군영을 유지하는 일이 얼마나 많은 희생을 요구하는지, 나도 알고 있네.", "내가 자네에게 없는 사실을 만들어내라 한 적은 없지 않나."])
		"han_assign":
			phase = 2
			alert("새 임무 · 강가에서 시신의 신원을 조사하라")
			autosave()
		"knot": clue("knot", "강가의 풀 사이에 작은 붉은 매듭이 있다. 누군가 정성껏 여러 번 꼬아 만든 물건이다.")
		"corpse": clue("corpse", "젊은 군사의 시신이다. 오른쪽 관자놀이에 깊은 상처가 있고 신분을 알리는 물건은 없다.")
		"footprints": clue("footprints", "진창의 발자국 몇 개가 강으로 이어진다. 수면에 가까운 흙이 무너져 있다. 발자국의 주인은 알 수 없다.")
		"yubaek":
			if not evidence.has("witness"):
				clue("witness", "유백은 말한다. '이름은 박주언, 열아홉입니다. 집에는 어머니와 누이동생이 있어요. 배를 찾고 있었어요.'")
			else:
				show_dialogue("유백", ["주언이는 겁이 많았을 뿐이에요. 나쁜 사람이 아니었어요.", "어떻게 죽었는지 알려주세요. 그저 도망치다 죽었다고만 하지 말고요."])
		"han_report":
			phase = 4
			flags["night"] = true
			show_dialogue("강윤", ["박주언의 사인이 밝혀진 것은 아니다. 그런데 모든 이는 이미 답을 정해 놓은 듯하다.", "손도익과 이야기해야겠다. 그가 아직 하지 않은 말이 있을지도 모른다."])
			autosave()
		"confess_comfort", "confess_truth":
			phase = 5
			flags["doik_response"] = action
			show_dialogue("손도익", ["네가 나를 위하여 거짓말하지 않았으면 좋겠다. 하지만 내 이름이 기록되는 것도 두렵다.", "윤아, 너는 정말 나를 믿느냐?"], [], "after_confess")
			autosave()
		"after_confess":
			show_dialogue("강윤", ["군막 안 장부로 돌아가야 한다. 이번에는 내 손으로 문장을 선택해야 한다."])
		"record_unknown", "record_desertion", "record_inquiry":
			official_record = {"record_unknown":"사망 · 경위 미상", "record_desertion":"무단 이탈 중 사망", "record_inquiry":"사망 · 추가 조사 요청"}[action]
			show_dialogue("강윤", ["공식 장부에 '%s'라고 적었다." % official_record, "그러나 손도익에 대한 증언은 따로 남겨야 하는가?"], [
				{"label": "개인 장부에 증언을 보존한다", "event": "private_keep"},
				{"label": "친구를 위해 증언을 태운다", "event": "private_burn"}
			])
		"private_keep", "private_burn":
			flags["private"] = action
			phase = 6
			show_dialogue("강윤", ["먹이 마르는 것을 지켜보았다. 어떤 글자는 너무 쉽게 지워진다.", "아직 내가 옳은 일을 했다고는 생각할 수 없었다."], [], "after_record")
			autosave()
		"after_record":
			alert("저장 완료 · 군영 중앙에서 새로운 사건을 확인하라")
		"start_flood":
			flood_time = 40.0
			flood_hurts = 0
			jump_y = 0.0
			jump_speed = 0.0
			set_stage("flood", 100.0)
			show_dialogue("손도익", ["물이 밀려온다! 저쪽 수레에 부상병이 갇혔다!", "SHIFT로 달리고 SPACE로 무너진 나무를 뛰어넘어라. 수레 옆에서 E로 밧줄을 풀어!"])
			autosave()
		"finish_flood":
			phase = 7
			flags["rescue_time"] = roundi(40.0 - flood_time)
			set_stage("camp", 895.0)
			show_dialogue("손도익", ["살렸다! 네가 밧줄을 풀어주지 않았으면 저 사람들은 죽었을 거야.", "이제 한언석 별장께 보고하러 가자. 무언가 큰 명령이 내려올 모양이다."])
			autosave()
		"ending":
			phase = 8
			flags["chapter1_complete"] = true
			set_stage("interlude", 315.0)
			start_music("dawn")
		"chapter2_start":
			phase = 8
			set_stage("camp", 112.0)
			start_music("theme")
			show_dialogue("강윤", ["제2장. 돌아갈 곳이 있는 사람들.", "군대는 남쪽으로 돌아서지만, 어느 누구도 무엇이 기다리는지는 알지 못한다.", "한언석에게 출발 명부에 관한 명령을 받자."])
		"ch2_jeong_done":
			check_march_ready()
		"march_lives", "march_fear":
			flags["march_opinion"] = action
			show_dialogue("손도익", ["그래. 어느 쪽이 옳았는지는 훗날 알게 될지도 모르지.", "하지만 난 지금 네가 살아 있다는 사실이 좋아."], [], "ch2_doik_done")
			autosave()
		"ch2_doik_done":
			check_march_ready()
		"ration_help", "ration_walk":
			flags["ch2_ration"] = true
			flags["ration_stance"] = action
			show_dialogue("강윤", ["노병은 젊은 병사의 벌까지 자기가 맞겠다고 했다.", "누군가를 살리기 위해 규칙을 어기고, 규칙을 지키기 위해 누군가를 때린다."], [], "ch2_ration_done")
		"ch2_ration_done":
			check_march_ready()
		"revise_record", "resist_revision":
			flags["revised_record"] = action
			if action == "revise_record":
				official_record = "사망 · 경위 미상"
			show_dialogue("강윤", ["나는 군영 명부의 글자를 바라보았다. 어제는 틀리다고 여겼던 기록을 오늘은 쓰라고 한다.", "사실은 변하지 않았다. 다만 기록을 요구하는 사람들의 목적이 달라졌다."], [], "march_depart")
		"march_depart":
			phase = 11
			set_stage("road", 110.0)
			show_dialogue("한언석", ["이제 행군한다. 수레가 뒤처지지 않도록 살피게.", "군대가 남쪽으로 향한다고 곧바로 모두가 집으로 가는 것은 아니다."])
		"road_doik":
			show_dialogue("손도익", ["어제는 왕명을 따랐고 오늘은 장수를 따르는구나.", "네가 내 이름을 쓰는 장부에는 적어도 살아 있는 사람으로 남고 싶다."])
		"road_jeong":
			if flags.has("jeong_hope"):
				show_dialogue("정무생", ["집 앞의 작은 개울이 그립소. 우리 돌아가면 꼭 그 이야기를 합시다."])
				return
			show_dialogue("정무생", ["아내 복녀와 딸 분이가 기다리는 집은 아직 멀었소.", "개경에 도착하면 우리 같은 군사들도 돌려보내 주겠지요?"], [
				{"label": "그렇게 되길 바랍니다", "event": "road_jeong_hope"},
				{"label": "아직 약속할 수 없습니다", "event": "road_jeong_doubt"}
			])
		"road_jeong_hope", "road_jeong_doubt":
			flags["jeong_hope"] = action
			show_dialogue("정무생", ["집 앞의 조그만 개울이 무척 그립구려. 사람은 돌아갈 곳이 있어야 사는 모양이오."])
			autosave()
		"enter_village":
			if phase == 11:
				phase = 12
				set_stage("village", 140.0)
				show_dialogue("강윤", ["제3장. 돌아가는 군대.", "행렬이 덕암리라는 작은 마을에 닿았다. 문들이 닫히고 아이들은 숨었다.", "수레를 끌 말이 쓰러졌다. 한언석은 마을에서 소를 구하라고 한다."])
		"village_otak":
			if phase == 12:
				show_dialogue("오탁", ["저 소는 제 아들이 사 왔습니다. 아들은 이미 세상을 떠났고, 저 소가 우리 식구의 농사를 돕습니다.", "그 소가 없으면 며느리와 손녀는 겨울을 넘기기 힘듭니다."], [
					{"label": "별장에게 다시 청하겠습니다", "event": "promise_ask"},
					{"label": "값을 치르도록 기록하겠습니다", "event": "promise_document"}
				])
			elif phase >= 13:
				show_dialogue("오탁", ["우리 집은 올가을을 넘겨야 내년 봄을 맞습니다.", "나라가 우리 집의 농사도 지어줍니까?"])
		"promise_ask", "promise_document":
			flags["promise"] = action
			phase = 13
			show_dialogue("강윤", ["이 집에서 소 한 마리는 곧 가족의 생계다. 한언석에게 가서 상황을 말해보자."])
			autosave()
		"village_child":
			if flags.has("child_answer"):
				show_dialogue("연화", ["아저씨는 아까 했던 말을 기억하죠? 누렁이에게도 꼭 전해 주세요."])
				return
			show_dialogue("연화", ["누렁이는 뭘 잘못했어요?", "아저씨, 누렁이를 어디로 데려갈 거예요?"], [
				{"label": "곧 돌아올 거야", "event": "child_lie"},
				{"label": "미안해. 데려가야 해", "event": "child_truth"}
			])
		"child_lie", "child_truth":
			flags["child_answer"] = action
			show_dialogue("강윤", ["어린 연화는 내 표정을 한참 바라본 뒤 소의 목을 다시 끌어안았다."])
			autosave()
		"village_han":
			if phase == 12:
				show_dialogue("한언석", ["황소를 찾았는가? 오탁이란 사람이 소를 길렀다더군. 사정을 들어보게."])
			elif phase == 13:
				show_dialogue("한언석", ["아픈 군사들을 수레에서 내려놓을 텐가? 그러지 못한다면 소가 필요하네.", "나는 자네에게 그 사람을 미워하라고 한 적이 없어. 값을 적고 징발하게."], [
					{"label": "명령에 따르고 보상문서를 쓴다", "event": "requisition_accept"},
					{"label": "한 번 더 반대한다", "event": "requisition_protest"}
				])
			else:
				show_dialogue("한언석", ["수레와 부상병을 살리는 일이 급하다. 황소를 마을 어귀로 데려오게."])
		"requisition_accept", "requisition_protest":
			flags["requisition_attitude"] = action
			phase = 14
			show_dialogue("강윤", ["징발 문서에 황소 한 마리, 값을 훗날 치른다고 적었다.", "오탁은 종이를 접어 품속에 넣었다. 그 종이로 소를 돌려받을 수 있는지는 나도 알지 못한다."], [], "requisition_done")
			autosave()
		"requisition_done":
			alert("기록 추가 · 덕암리 황소 한 마리 / 누렁이를 이끌어라")
		"village_ox":
			if phase < 14:
				show_dialogue("강윤", ["아이가 황소를 '누렁이'라고 부른다. 아직 이 소를 데려갈 수는 없다."])
			elif phase == 14:
				phase = 15
				flags["ox_leading"] = true
				show_dialogue("연화", ["싫어요! 누렁이 데려가지 마세요!", "할아버지는 누렁이가 일을 하러 가는 거랬어요. 그런데 언제 돌아오는지는 아무도 말해주지 않아요."], [], "ox_follow")
				autosave()
			else:
				show_dialogue("강윤", ["고삐를 잡고 천천히 오른쪽 마을 어귀로 가야 한다. 멀어지면 소가 뒤처진다."])
		"ox_follow":
			alert("누렁이를 이끌어 마을 오른쪽 끝으로 이동하자")
		"village_exit":
			if phase == 15 and ox_x >= 1550.0 and player_x - ox_x <= 225.0:
				phase = 16
				flags["ox_delivered"] = true
				set_stage("village_night", 440.0)
				show_dialogue("강윤", ["밤이 되었다. 끌고 온 누렁이는 군영에 묶였고, 낯선 마을은 쥐 죽은 듯 조용하다.", "그런데 멀리에서 소란이 들린다. 무슨 일이 생긴 걸까?"], [], "night_entered")
			elif phase == 15:
				alert("누렁이가 다가오도록 잠시 멈추자. 소는 이제 뒤처져도 따라온다.")
			elif phase < 15:
				alert("마을을 떠나기 전에 오탁과 소에 관한 일을 마쳐야 한다.")
		"night_entered":
			autosave()
		"night_doik":
			show_dialogue("손도익", ["누군가 소를 풀어가려 한다더라. 강윤, 창 든 군사들이 몰리고 있어.", "괜히 다치지 않게 서둘러 막아야 한다."])
		"night_otak":
			if phase == 16:
				show_dialogue("오탁", ["소를 돌려주시오. 제 손녀가 울다가 지쳐 잠들어도 그 소를 찾습니다.", "군사 나리, 우리 식구는 그 소가 없으면 살아갈 수가 없습니다!"], [
					{"label": "오탁에게 달려들어 창에서 떼어낸다", "event": "night_intervene"},
					{"label": "군사들에게 물러서라고 외친다", "event": "night_call"},
					{"label": "도익에게 말려 달라 청한다", "event": "night_doik_help"}
				])
		"night_intervene", "night_call", "night_doik_help":
			flags["night_decision"] = action
			var detail: String = "나는 오탁에게 달려들었지만 진흙에 미끄러졌다." if action == "night_intervene" else "비켜서라 외쳤으나 군사들의 고함에 묻혔다." if action == "night_call" else "도익이 몸을 날렸으나 한 걸음 늦었다."
			show_dialogue("강윤", [detail, "오탁이 창대를 붙잡았다. 경비병이 몸을 뒤로 젖히는 순간 창끝이 번쩍였다.", "오탁은 옆구리를 움켜쥐고 쓰러졌다. 누군가 의원을 부르라 외쳤다."], [], "otak_death")
		"otak_death":
			phase = 17
			flags["otak_dead"] = true
			set_stage("homestead", 95.0)
			show_dialogue("강윤", ["이튿날 아침. 우리는 오탁의 시신과 위로 곡식을 그의 집으로 옮겼다.", "그가 마지막으로 부르던 이름은 연화였다. 문 앞에서 며느리가 우리를 맞았다."])
		"body":
			show_dialogue("강윤", ["멍석 아래로 오탁의 발이 보인다.", "그는 어젯밤까지 살아 있었다. 자신의 소를 돌려 달라고 했을 뿐이었다."])
		"widow":
			if not flags.has("widow_answer"):
				show_dialogue("오탁의 며느리", ["아버님은 왜 죽으셨습니까? 누가 죽였습니까?", "아버님을 보내고 곡식 한 자루를 주시면, 제가 고마워해야 합니까?"], [
					{"label": "군사와 다투다 창에 찔렸습니다", "event": "widow_truth"},
					{"label": "사고였습니다. 죄송합니다", "event": "widow_evasion"}
				])
			else:
				show_dialogue("오탁의 며느리", ["아버님을 돌려줄 수 없다면 이제 그만 가십시오."])
		"widow_truth", "widow_evasion":
			flags["widow_answer"] = action
			show_dialogue("오탁의 며느리", ["그곳에는 사람이 있었습니까, 아니면 기록할 이름들만 있었습니까?", "가십시오. 더는 당신들을 보지 않겠습니다."], [], "home_check")
			autosave()
		"child_grief":
			if not flags.has("child_grief"):
				flags["child_grief"] = true
				show_dialogue("연화", ["할아버지는 자요?", "... 누렁이는 언제 와요?"], [], "home_check")
				autosave()
			else:
				show_dialogue("강윤", ["연화는 더는 묻지 않는다. 그 침묵은 울음보다 견디기 어렵다."])
		"grain":
			if not flags.has("grain"):
				show_dialogue("정무생", ["군영에서 내어준 곡식에 내 몫도 조금 보태었소.", "저 집에 내려놓으면 되겠소?"], [
					{"label": "처마 밑에 두고 간다", "event": "grain_leave"},
					{"label": "며느리의 뜻을 물은 뒤 놓는다", "event": "grain_ask"}
				])
			else:
				show_dialogue("강윤", ["곡식으로 오탁을 돌려줄 수는 없다."])
		"grain_leave", "grain_ask":
			flags["grain"] = action
			show_dialogue("강윤", ["정무생이 곡식 자루를 처마 아래에 내려놓았다.", "이것은 위로일까, 아니면 말없이 죄를 덮는 일일까."], [], "home_check")
			autosave()
		"home_check":
			if flags.has("widow_answer") and flags.has("child_grief") and flags.has("grain"):
				phase = 18
				alert("유족에게 인사를 마쳤다. 오른쪽 문을 통해 마을을 떠나자.")
				autosave()
		"leave_home":
			if phase < 18:
				show_dialogue("강윤", ["오탁의 며느리, 연화, 곡식 자루가 남아 있다. 아직 돌아설 수 없다."])
			else:
				set_stage("road", 1570.0)
				show_dialogue("강윤", ["귀환 행렬이 다시 움직였다. 나는 오탁의 얼굴을 자꾸만 떠올렸다.", "군영으로 돌아가는 길에 정무생과 도익이 나를 기다린다."])
		"remember_jeong":
			flags["remember_jeong"] = true
			show_dialogue("정무생", ["저 농부의 이름이 무엇이었소?", "오탁... 내가 기억하겠소. 우리 같은 사람들은 죽으면 이름이 남지 않으니.", "살아 있는 동안은 기억하겠소."], [], "remember_check")
		"remember_doik":
			flags["remember_doik"] = true
			show_dialogue("손도익", ["네가 잘못한 것은 없다고 말하고 싶다. 나도 그렇게 믿고 싶다.", "박주언 때 네가 나를 지켰다. 훗날 네게 일이 생기면 나도 반드시 널 지킬 것이다."], [], "remember_check")
		"remember_check":
			if flags.has("remember_jeong") and flags.has("remember_doik"):
				alert("다시 군영으로 가자. 길의 왼쪽 끝에 숙영지가 있다.")
			autosave()
		"return_marchcamp":
			if flags.has("remember_jeong") and flags.has("remember_doik"):
				phase = 19
				set_stage("march_camp", 125.0)
				show_dialogue("강윤", ["군영은 오늘도 문서와 등잔으로 가득하다. 나는 공적인 장부와 따로 보관한 작은 종이를 펼쳤다.", "오탁의 손녀 이름을 여기에도 남겨야 할까?"], [], "march_camp_enter")
			else:
				show_dialogue("강윤", ["정무생과 도익에게 할 말이 남아 있다. 두 사람을 먼저 만나자."])
		"march_camp_enter":
			autosave()
		"otak_ledger":
			if phase == 19:
				show_dialogue("강윤", ["공식 보고서에는 '군영 물자 탈취 중 군사와 충돌해 사망'이라고 쓰여 있다.", "그러나 오탁에게는 며느리와 손녀가 있었다. 황소의 이름은 누렁이였다."], [
					{"label": "개인 장부에 그 사실을 남긴다", "event": "otak_keep"},
					{"label": "공식 보고서만 남긴다", "event": "otak_omit"}
				])
			else:
				show_dialogue("강윤", ["이 종이는 평범한 종이 한 장이다. 그러나 누군가에게는 유일한 기록일 수 있다."])
		"otak_keep", "otak_omit":
			flags["otak_record"] = action
			phase = 20
			show_dialogue("강윤", ["먹이 마르기를 기다렸다. 내가 남긴 것이 훗날 누구에게 읽힐지는 알 수 없다.", "한언석에게 새 명령을 받으러 가자."])
			autosave()
		"han_accusation":
			if phase == 19:
				show_dialogue("한언석", ["새로 정리할 문서가 있다네. 자네 장부를 먼저 마치고 오게."])
			elif phase == 20:
				show_dialogue("한언석", ["왕명을 따르겠다며 회군을 반대한 자들이 있다네. 사실을 확인해야겠지.", "이 명단을 보게. 회군에 불복할 뜻을 드러낸 혐의가 적혀 있네."], [], "accusation_reveal")
		"accusation_reveal":
			phase = 21
			flags["chapter3_complete"] = true
			autosave()
			set_stage("ending", 315.0)
			start_music("dawn")
		_:
			if action.begins_with("ext_") or action == "chapter4_start":
				extended_trigger(action)

func check_march_ready() -> void:
	if flags.has("ch2_jeong") and flags.has("ch2_doik") and flags.has("ch2_ration") and phase == 9:
		phase = 10
		alert("출발 준비 완료 · 한언석에게 보고하자")
		autosave()

func autosave() -> void:
	if stage == "title": return
	var saved_flags: Dictionary = flags.duplicate(true)
	saved_flags.erase("choice_cursor") # UI-only state must not persist.
	var dialogue_snapshot: Dictionary = {"open": dialogue_open}
	if dialogue_open:
		dialogue_snapshot["who"] = dialogue_who
		dialogue_snapshot["lines"] = dialogue_lines.duplicate(true)
		dialogue_snapshot["cursor"] = dialogue_cursor
		dialogue_snapshot["choices"] = dialogue_choices.duplicate(true)
		dialogue_snapshot["event"] = dialogue_event
		dialogue_snapshot["choice_cursor"] = int(flags.get("choice_cursor", 0))
	var data: Dictionary = {
		"save_version": 32, "stage": stage, "phase": phase, "flags": saved_flags,
		"evidence": evidence, "record": official_record, "x": player_x,
		"ox_x": ox_x, "facing": facing, "intro": intro_seen,
		"flood_time": flood_time, "flood_hurts": flood_hurts,
		"dialogue": dialogue_snapshot
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()
		saved_hint_timer = 2.0

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		alert("저장된 기록이 없다. ENTER로 새로 시작할 수 있다.")
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		alert("저장 파일을 읽을 수 없다. 새 게임을 시작해 보자.")
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (data is Dictionary):
		alert("저장 데이터가 손상되었다. 새 게임을 시작해야 한다.")
		return
	phase = clampi(int(data.get("phase", 0)), 0, 49)
	flags = data.get("flags", {}) if data.get("flags", {}) is Dictionary else {}
	evidence = data.get("evidence", {}) if data.get("evidence", {}) is Dictionary else {}
	# Old v0.3.1 saves could advance the identity quest without speaking to Yu-baek.
	# Return only that unfinished investigation to phase 2; preserve later chapters.
	if int(data.get("save_version", 31)) < 32 and phase == 3 and not evidence.has("witness"):
		phase = 2
	official_record = str(data.get("record", ""))
	stage = str(data.get("stage", "tent"))
	player_x = float(data.get("x", 150.0))
	ox_x = clampf(float(data.get("ox_x", 1250.0)), 1250.0, 1820.0)
	facing = -1 if int(data.get("facing", 1)) < 0 else 1
	flood_time = clampf(float(data.get("flood_time", 40.0)), 5.0, 40.0)
	flood_hurts = maxi(0, int(data.get("flood_hurts", 0)))
	jump_y = 0.0
	jump_speed = 0.0
	hazard_cooldown = 0.8
	player_moving = false
	if stage not in ["tent", "camp", "river", "flood", "interlude", "road", "village", "village_night", "homestead", "march_camp", "capital_gate", "capital_street", "infirmary", "archive", "sealed_house", "hideout", "ending"]:
		stage = "tent"
		player_x = 140.0
	player_x = clampf(player_x, 32.0, world_width() - 32.0)
	scroll = clampf(player_x - 315.0, 0.0, maxf(0.0, world_width() - W))
	intro_seen = true
	ledger_open = false
	pause_open = false
	close_dialogue()
	update_ambience()
	if phase == 21:
		stage = "ending"
		start_music("dawn")
		return
	if stage == "interlude":
		# An interlude uses its own input handler, not an invisible dialogue.
		start_music("dawn")
		return
	start_music("theme")
	var saved_dialogue: Variant = data.get("dialogue", {})
	if saved_dialogue is Dictionary and bool(saved_dialogue.get("open", false)):
		var old_lines: Variant = saved_dialogue.get("lines", [])
		var old_choices: Variant = saved_dialogue.get("choices", [])
		if old_lines is Array and not old_lines.is_empty() and old_choices is Array:
			show_dialogue(str(saved_dialogue.get("who", "강윤")), old_lines, old_choices, str(saved_dialogue.get("event", "")))
			dialogue_cursor = clampi(int(saved_dialogue.get("cursor", 0)), 0, dialogue_lines.size() - 1)
			flags["choice_cursor"] = clampi(int(saved_dialogue.get("choice_cursor", 0)), 0, maxi(0, dialogue_choices.size() - 1))
			return
	if stage == "flood":
		show_dialogue("손도익", ["급류 현장으로 돌아왔다. SHIFT로 달리고 SPACE로 뛰어 수레를 구조하자."])
	else:
		show_dialogue("강윤", ["낡은 장부를 다시 펼쳤다. 멈춰 있던 이야기가 이어진다."])

func draw_text(text: String, x: float, y: float, size: int = 15, ink: Color = PAPER) -> void:
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)

func draw_centered(text: String, x: float, y: float, size: int = 17, ink: Color = PAPER) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_text(text, x - width * 0.5, y, size, ink)

func draw_wrapped(text: String, x: float, y: float, width: float, size: int = 16, ink: Color = PAPER, max_lines: int = 4) -> void:
	var current: String = ""
	var count: int = 0
	for word in text.split(" ", false):
		var candidate: String = word if current.is_empty() else current + " " + word
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and not current.is_empty():
			draw_text(current, x, y + count * (size + 6), size, ink)
			count += 1
			current = word
			if count >= max_lines: return
		else:
			current = candidate
	if not current.is_empty() and count < max_lines:
		draw_text(current, x, y + count * (size + 6), size, ink)

func bg_panel(rect: Rect2, fill: Color, outline: Color = Color("7e796f")) -> void:
	draw_rect(rect, fill)
	draw_rect(rect, outline, false, 1.0)

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), NIGHT)
	if stage == "title":
		draw_background("dawn", 260.0)
		draw_rect(Rect2(0, 0, W, H), Color(0.055, 0.075, 0.11, 0.57))
		draw_rain()
		draw_rect(Rect2(0, 0, W, 5), Color("d0a878"))
		draw_centered("亡國의 帳簿", 320.0, 118.0, 37, Color("efdfbf"))
		draw_centered("망국의 장부", 320.0, 165.0, 31, Color("f2e3c9"))
		draw_centered("비 내리는 위화도  ·  1~8장", 320.0, 201.0, 17, GOLD)
		bg_panel(Rect2(180, 241, 280, 73), Color(.06, .09, .12, .86), Color(.63,.56,.43))
		draw_centered("ENTER / 1   새로운 이야기", 320.0, 266.0, 15)
		draw_centered("2   저장된 이야기 이어하기", 320.0, 295.0, 14, MUTED)
		draw_centered("1388 · 고려 우왕 14년", 320.0, 337.0, 12, MUTED)
		if notification_timer > 0.0: draw_notification()
		return
	if stage == "interlude":
		draw_background("dawn", 300.0 + sin(tick * .09) * 24.0)
		draw_rect(Rect2(0, 0, W, H), Color(.02,.04,.08,.52))
		draw_centered("제1장 끝", 320.0, 83.0, 22, GOLD)
		draw_centered("강물은 북쪽으로 흐르지 않았다", 320.0, 127.0, 23, PAPER)
		draw_centered("돌아가는 길에도 사람은 죽을 수 있다.", 320.0, 181.0, 16, PAPER)
		draw_centered("다음: 제2장  돌아갈 곳이 있는 사람들", 320.0, 242.0, 16, GOLD)
		draw_centered("ENTER   이야기를 계속한다", 320.0, 310.0, 15)
		return
	if stage == "ending":
		draw_background("march_camp", 240.0 + sin(tick * .08) * 27.0)
		draw_rect(Rect2(0, 0, W, H), Color(.025,.035,.045,.69))
		draw_centered("제3장 끝  ·  돌아가는 군대", 320.0, 70.0, 22, GOLD)
		draw_centered("회군에 불복할 뜻을 드러낸 혐의", 320.0, 115.0, 19, PAPER)
		draw_centered("정무생 · 상주목 소속 · 사십이 세", 320.0, 151.0, 19, Color("efc3af"))
		bg_panel(Rect2(83, 181, 474, 110), Color(.05,.07,.08,.91), Color(.62,.48,.37))
		draw_centered("장부는 누구를 살리는가", 320.0, 213.0, 17, GOLD)
		var drec: String = "오탁의 이름과 연화를 개인 장부에 남겼다" if flags.get("otak_record", "") == "otak_keep" else "오탁의 공식 사망 기록만 남겼다"
		draw_centered(drec, 320.0, 244.0, 13, PAPER)
		draw_centered("아직 살아 있는 이름을, 이제 심문하라 한다.", 320.0, 270.0, 13, MUTED)
		draw_centered("ENTER  제4장으로 계속", 320.0, 338.0, 13)
		return

	draw_background(stage if not stage in ["capital_gate", "capital_street", "infirmary", "archive", "sealed_house", "hideout"] else {"capital_gate":"road", "capital_street":"village", "infirmary":"homestead", "archive":"march_camp", "sealed_house":"village_night", "hideout":"tent"}[stage], scroll)
	if stage in ["capital_gate", "capital_street", "infirmary", "archive", "sealed_house", "hideout", "ending"]:
		draw_capital_atmosphere()
	if stage == "flood":
		draw_flood_elements()
	else:
		draw_lights()
	draw_actors()
	if stage not in ["homestead", "tent", "march_camp", "infirmary", "archive", "hideout", "ending"]: draw_rain()
	# Bugfix: nighttime tint only in genuinely dark scenes, not every scene
	# after chapter 1 (which made daytime village/road unnaturally dark).
	if stage == "village_night" or (stage in ["camp", "tent"] and phase >= 4 and phase <= 7):
		draw_rect(Rect2(0, 0, W, H), Color(.04,.07,.12,.13))
	draw_foreground()
	draw_hud()
	if not dialogue_open and not ledger_open and not pause_open:
		draw_hotspot_hint()
	if stage == "flood" and not dialogue_open:
		draw_flood_timer()
	if notification_timer > 0.0 and not dialogue_open:
		draw_notification()
	if saved_hint_timer > 0.0:
		draw_text("● 자동 저장", 540, 344, 10, Color(.72,.80,.72,.75))
	if ledger_open: draw_ledger()
	if pause_open: draw_pause()
	if dialogue_open: draw_dialogue()

func draw_background(name: String, x_offset: float) -> void:
	var bg: Texture2D = scenes[name]
	var w: float = float(bg.get_width())
	var crop_x: float = clampf(x_offset, 0.0, maxf(0.0, w - W))
	draw_texture_rect_region(bg, Rect2(0.0, 0.0, W, H), Rect2(crop_x, 0.0, W, H))

func draw_rain() -> void:
	for i in range(116):
		var sx: float = fposmod(float(i * 79) + tick * (58.0 + float(i % 5) * 19.0), W + 60.0) - 20.0
		var sy: float = fposmod(float(i * 43) + tick * (165.0 + float(i % 7) * 13.0), H + 60.0) - 30.0
		var alpha: float = 0.12 + float(i % 3) * 0.055
		draw_line(Vector2(sx, sy), Vector2(sx - 4.0, sy + 10.0 + float(i % 5)), Color(.64,.76,.83,alpha), 1.0)

func draw_lights() -> void:
	var torches: Array = []
	if stage == "tent": torches = [120.0, 520.0]
	if stage == "camp": torches = [160.0, 430.0, 675.0, 920.0, 1170.0, 1450.0]
	if stage == "river": torches = [134.0]
	for wx in torches:
		var sx: float = float(wx) - scroll
		if sx < -70.0 or sx > 710.0: continue
		var glow: float = 0.9 + sin(tick * 7.0 + sx) * 0.1
		var yy: float = 238.0 if stage == "tent" else 255.0
		for j in range(5, 0, -1):
			draw_circle(Vector2(sx, yy), float(j) * 11.0 * glow, Color(1.0, .54, .22, .012))
		draw_circle(Vector2(sx, yy), 2.5, Color(1.0,.68,.35,.84))

func draw_actors() -> void:
	match stage:
		"tent":
			actor("doik", 320.0, GROUND)
		"camp":
			actor("soldier", 245.0, GROUND)
			if phase >= 8 and phase <= 10:
				actor("doik", 425.0, GROUND)
			actor("jeong", 560.0, GROUND)
			actor("soldier", 930.0, GROUND)
			actor("han", 1190.0, GROUND)
			actor("soldier", 1350.0, GROUND)
			actor("soldier", 1480.0, GROUND)
		"river":
			actor("yubaek", 786.0, GROUND)
			var cx: float = 438.0 - scroll
			draw_rect(Rect2(cx - 18.0, 293.0, 39.0, 7.0), Color("464b49"))
			draw_rect(Rect2(cx - 16.0, 285.0, 31.0, 7.0), Color("777a75"))
			draw_circle(Vector2(cx + 19.0, 288.0), 6.0, Color("90766a"))
			draw_line(Vector2(302.0 - scroll, 293.0), Vector2(306.0 - scroll, 294.0), Color("b44b49"), 3.0)
		"flood":
			actor("doik", 824.0, GROUND)
		"road":
			if phase == 11:
				actor("doik", 390.0, GROUND)
				actor("jeong", 910.0, GROUND)
			else:
				actor("doik", 770.0, GROUND)
				actor("jeong", 1300.0, GROUND)
			for wx in [550.0, 1170.0]:
				actor("soldier", wx, GROUND)
		"village":
			actor("han", 230.0, GROUND)
			actor("otak", 600.0, GROUND)
			actor("yeonhwa", 920.0, GROUND)
			draw_ox(ox_x)
			if phase == 15 and bool(flags.get("ox_leading", false)) and absf(player_x - ox_x) < 220.0:
				# A visible lead-rope turns the requisition into a physical action.
				draw_line(Vector2(ox_x + 48.0 - scroll, GROUND - 36.0), Vector2(player_x - scroll - 9.0, GROUND - 33.0), Color("bb9c74"), 1.5)
		"village_night":
			actor("doik", 440.0, GROUND)
			actor("soldier", 990.0, GROUND)
			actor("otak", 1050.0, GROUND)
			draw_ox(1160.0)
		"homestead":
			actor("widow", 405.0, GROUND)
			actor("yeonhwa", 655.0, GROUND)
			actor("jeong", 806.0, GROUND)
		"march_camp":
			actor("han", 770.0, GROUND)
			actor("doik", 945.0, GROUND)
	if stage == "capital_gate":
		actor("doik", 380.0, GROUND)
		actor("soldier", 890.0, GROUND)
		actor("han", 1320.0, GROUND)
	elif stage == "capital_street":
		actor("soldier", 430.0, GROUND)
		actor("widow", 810.0, GROUND)
		actor("doik", 1160.0, GROUND)
	elif stage == "infirmary":
		actor("widow", 410.0, GROUND)
		actor("soldier", 870.0, GROUND)
	elif stage == "archive":
		actor("han", 310.0, GROUND)
		actor("soldier", 850.0, GROUND)
	elif stage == "sealed_house":
		actor("widow", 670.0, GROUND)
		actor("soldier", 1240.0, GROUND)
	elif stage == "hideout":
		actor("doik", 360.0, GROUND)
		actor("widow", 880.0, GROUND)
	actor("gang", player_x, GROUND + jump_y, true)

func draw_ox(wx: float) -> void:
	var sx: float = wx - scroll
	if sx < -125.0 or sx > W + 125.0: return
	var frame: int = (int(tick * 4.0) % 5) if stage == "village" and phase == 15 else 0
	var tex: Texture2D = portraits["ox"]
	draw_ellipse_shadow(Vector2(sx, GROUND - 1.0), 51.0, 4.0)
	draw_texture_rect_region(tex, Rect2(sx - 60.0, GROUND - 80.0, 120.0, 80.0), Rect2(float(frame * 120), 0.0, 120.0, 80.0))

func actor(name: String, wx: float, feet_y: float, moving: bool = false) -> void:
	var sx: float = wx - scroll
	if sx < -64.0 or sx > W + 64.0: return
	# Pre-flipped sprite sheets make orientation reliable in Godot 4 CanvasItem.draw().
	# Player looks in the last direction pressed; NPCs turn to face the player.
	var orientation: int = facing if moving else (-1 if player_x < wx else 1)
	var sprite: Texture2D = portraits_left[name] if orientation < 0 else portraits[name]
	var frame: int = 0
	if moving and player_moving:
		frame = 1 + (int(walk_clock) % 4)
	draw_ellipse_shadow(Vector2(sx, GROUND - 1.0), 19.0, 4.0)
	draw_texture_rect_region(sprite, Rect2(sx - 24.0, feet_y - 80.0, 48.0, 80.0), Rect2(float(frame * 48), 0.0, 48.0, 80.0))

func draw_ellipse_shadow(pos: Vector2, rx: float, ry: float) -> void:
	# Thin, layered pixel-ground shadow.
	for i in range(4):
		var factor: float = 1.0 - float(i) * .16
		draw_rect(Rect2(pos.x - rx * factor, pos.y - ry + float(i), rx * 2.0 * factor, 1.5), Color(.03,.07,.07,.13))

func draw_flood_elements() -> void:
	for wx in [350.0, 505.0, 655.0]:
		var xx: float = wx - scroll
		if xx < -45.0 or xx > 680.0: continue
		draw_line(Vector2(xx - 19.0, 302.0), Vector2(xx + 9.0, 285.0), Color("3e362f"), 9.0)
		draw_line(Vector2(xx - 19.0, 299.0), Vector2(xx + 7.0, 283.0), Color("a18b69"), 2.0)
	var vx: float = 832.0 - scroll
	# Flooded cart and trapped soldier.
	draw_rect(Rect2(vx - 41.0, 255.0, 74.0, 23.0), Color("5b4836"))
	draw_rect(Rect2(vx - 35.0, 251.0, 63.0, 7.0), Color("9e7550"))
	for dx in [-24.0, 22.0]:
		draw_circle(Vector2(vx + dx, 283.0), 10.0, Color("332f2b"))
		draw_circle(Vector2(vx + dx, 283.0), 4.0, Color("776d5c"))
	# Moving flood water across bottom of screen.
	for i in range(21):
		var yy: float = 303.0 + float(i) * 3.0
		var alpha: float = .17 + float(i) * .009
		draw_line(Vector2(0, yy), Vector2(640, yy), Color(.11,.33,.39,alpha), 2.0)
	for i in range(22):
		var sx: float = fposmod(float(i * 51) + tick * 92.0, W)
		var sy: float = 307.0 + float(i * 17 % 42)
		draw_line(Vector2(sx,sy), Vector2(sx + 24.0,sy), Color(.45,.66,.69,.24), 1.0)

func draw_foreground() -> void:
	# Letterbox and ground mist; no imported shaders needed.
	for i in range(9):
		var aa: float = 0.026 * (1.0 - float(i) / 9.0)
		draw_rect(Rect2(0, float(i * 4), W, 4.0), Color(.02,.04,.06,aa))
		draw_rect(Rect2(0, H - float((i + 1) * 4), W, 4.0), Color(.02,.04,.06,aa))
	for i in range(5):
		var y: float = 298.0 + float(i * 5)
		draw_line(Vector2(0.0, y), Vector2(W, y), Color(.42,.54,.55,.018 + .003 * float(i)), 2.0)

func objective() -> String:
	match phase:
		0: return "손도익과 이야기하자"
		1: return "군영을 둘러보고 한언석을 찾아가자"
		2: return "강가에서 시신과 단서를 조사하자"
		3: return "한언석에게 조사 결과를 보고하자"
		4: return "군막에서 손도익의 이야기를 듣자"
		5: return "군막의 장부에 사망 기록을 작성하자"
		6: return "강둑의 사고 현장에 가자"
		7: return "한언석에게 구조 결과를 보고하자"
		8: return "회군 · 한언석에게 출발 명령을 받자"
		9: return "도익·정무생과 대화하고 군량관을 살펴보자"
		10: return "한언석과 박주언의 기록을 다시 검토하자"
		11: return "남쪽으로 행군해 덕암리에 도착하자"
		12: return "덕암리 농부 오탁의 사정을 들어보자"
		13: return "소 징발 문제를 한언석에게 상의하자"
		14: return "연화와 누렁이에게 가자"
		15: return "누렁이를 천천히 마을 어귀로 이끌자"
		16: return "군영의 소란을 확인하자"
		17: return "오탁의 유족에게 시신과 위로를 전하자"
		18: return "행군길의 도익과 정무생을 만나자"
		19: return "숙영지에서 개인 장부를 기록하자"
		20: return "한언석에게 새로운 문서를 받자"
		22: return "정무생의 혐의 문서를 조사하자"
		23: return "도익에게 명부의 진실을 묻자"
		24: return "한언석에게 정무생의 진술을 제출하자"
		25: return "개경으로 향하는 길을 따라가자"
		26: return "성문 앞에서 전투를 목격하자"
		27: return "도익과 전쟁에 관해 이야기하자"
		28: return "성문 근처 부상자를 구조하자"
		29: return "도성으로 들어가자"
		30: return "개경 거리의 민간인을 조사하자"
		31: return "도익과 함께 관청으로 가자"
		32: return "의약소에서 부상자 이름을 확인하자"
		33: return "유서련과 살아남은 자의 기록을 논하자"
		34: return "도익의 상처를 돌보고 이야기를 듣자"
		35: return "도성의 문에서 전투의 대가를 확인하자"
		36: return "관청으로 돌아가 명부를 정리하자"
		37: return "유정현의 신원과 혐의를 조사하자"
		38: return "유서련에게 아버지의 생사를 전하자"
		39: return "군량 장부의 이상을 검토하자"
		40: return "봉쇄된 유정현의 집으로 가자"
		41: return "서련과 장부의 위치를 조사하자"
		42: return "우물과 서고를 조사하자"
		43: return "군량 장부의 숫자를 대조하자"
		44: return "추격자를 피해 도익과 합류하자"
		45: return "숨은 곳에서 세 사람의 증언을 맞춰보자"
		46: return "붉은 숫자에 숨은 단서를 추리하자"
		47: return "서련과 도익에게 앞으로의 계획을 듣자"
		48: return "강윤의 개인 장부에 진실을 기록하자"
		49: return "제8장 완료 · 다음 이야기를 기다린다"
		_: return "기록되어야 할 이름들"

func chapter_label() -> String:
	if phase <= 7: return "제1장  |  위화도"
	if phase <= 11: return "제2장  |  돌아갈 곳"
	if phase <= 21: return "제3장  |  돌아가는 군대"
	if phase <= 26: return "제4장  |  정무생의 이름"
	if phase <= 31: return "제5장  |  성벽 아래"
	if phase <= 36: return "제6장  |  도성의 문"
	if phase <= 42: return "제7장  |  패자의 딸"
	return "제8장  |  없는 곡식"

func draw_hud() -> void:
	bg_panel(Rect2(12, 10, 424, 44), Color(.06,.09,.11,.81), Color(.38,.36,.32,.69))
	draw_text(chapter_label(), 22, 28, 12, GOLD)
	draw_text(objective(), 22, 46, 13, PAPER)
	draw_rect(Rect2(524, 10, 104, 31), Color(.06,.09,.11,.8))
	draw_text("TAB 장부   ESC", 531, 30, 11, MUTED)
	if stage == "flood":
		draw_text("SHIFT 달리기   SPACE 점프", 395, 65, 11, Color(.89,.82,.68))
	if stage == "village" and phase == 15:
		draw_text("누렁이와 거리 %d   ·   오른쪽 마을 어귀로 이동" % maxi(0, roundi(player_x - ox_x)), 25, 76, 12, Color(.96,.82,.59))

func draw_hotspot_hint() -> void:
	var obj: Dictionary = closest_hotspot()
	if obj.is_empty():
		draw_text("A/D 이동·방향 전환    Q 제자리 돌아보기    E 대화    TAB 장부", 17, 346, 11, Color(.76,.76,.74,.7))
		return
	var tx: float = clampf(float(obj["x"]) - scroll, 83.0, 558.0)
	var label: String = str(obj["name"])
	var width: float = minf(265.0, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 66.0)
	bg_panel(Rect2(tx - width * .5, 200.0, width, 31.0), Color(.04,.08,.10,.88), Color(.54,.50,.41))
	draw_centered("[E] " + label, tx, 221.0, 14, GOLD)
	draw_line(Vector2(tx, 231), Vector2(tx, 241), Color(.72,.64,.48,.70), 1.0)

func draw_dialogue() -> void:
	var with_choices: bool = not dialogue_choices.is_empty() and dialogue_cursor == dialogue_lines.size() - 1
	var top: float = 159.0 if with_choices else 219.0
	draw_rect(Rect2(0.0, top - 5.0, W, H - top + 5.0), Color(.025,.045,.055,.48))
	bg_panel(Rect2(24.0, top, 592.0, H - top - 10.0), Color(.045,.075,.085,.96), Color(.62,.52,.39))
	draw_rect(Rect2(25.0, top + 1.0, 4.0, H - top - 12.0), Color("b88b59"))
	draw_text(dialogue_who, 44.0, top + 25.0, 16, GOLD)
	var text_line: String = str(dialogue_lines[dialogue_cursor])
	draw_wrapped(text_line, 44.0, top + 52.0, 536.0, 15, PAPER, 3)
	if with_choices:
		for i in range(dialogue_choices.size()):
			var yy: float = 272.0 + float(i) * 23.0
			var selected: bool = i == int(flags.get("choice_cursor", 0))
			if selected:
				draw_rect(Rect2(42.0, yy - 15.0, 546.0, 22.0), Color(.34,.29,.20,.78))
			var label: String = str(dialogue_choices[i]["label"])
			draw_text("%d. %s" % [i + 1, label], 51.0, yy, 13, GOLD if selected else PAPER)
		draw_text("↑/↓ 선택 · ENTER/E 확인 · SPACE는 선택하지 않음", 43.0, 344.0, 10, MUTED)
	else:
		draw_text("E / ENTER  계속    %d / %d" % [dialogue_cursor + 1, dialogue_lines.size()], 435.0, 335.0, 11, MUTED)

func draw_notification() -> void:
	bg_panel(Rect2(81, 68, 479, 30), Color(.07,.10,.11,.88), Color(.48,.43,.34,.8))
	draw_centered(notification, 320.0, 89.0, 13, PAPER)

func draw_flood_timer() -> void:
	bg_panel(Rect2(207, 71, 226, 30), Color(.08,.10,.12,.86), Color(.7,.41,.33))
	draw_centered("급류가 밀려온다   %02d초" % ceili(flood_time), 320.0, 93.0, 16, Color("f1c9a8"))

func draw_ledger() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(.018,.025,.031,.83))
	bg_panel(Rect2(45, 22, 550, 319), Color("d6c7a9"), Color("7b6651"))
	draw_rect(Rect2(63, 37, 3, 291), Color("9c8060"))
	draw_text("姜潤의 장부", 85, 60, 24, Color("3e342b"))
	draw_text("1388년 · 위화도", 400, 59, 12, Color("665645"))
	draw_line(Vector2(84, 71), Vector2(569, 71), Color("ad9b80"), 1.0)
	var tab_titles: Array = ["공식 기록", "개인 기록", "징발·사고", "인물과 선택"]
	draw_text("◀   " + str(tab_titles[journal_tab]) + "   ▶", 84, 91, 16, Color("75533b"))
	if journal_tab == 0:
		if evidence.has("witness") or phase >= 3:
			draw_text("박주언    19세    평산", 87, 121, 15, Color("3b3027"))
		else:
			draw_text("이름을 알 수 없는 병사", 87, 121, 15, Color("3b3027"))
		draw_wrapped("사망 기록 : " + ("조사 중" if official_record == "" else official_record), 87, 146, 450, 14, Color("493d32"))
		draw_line(Vector2(86, 163), Vector2(566, 163), Color("b5a58c"), 1)
		draw_text("정무생    42세    상주목", 87, 190, 15, Color("3b3027"))
		draw_wrapped("아내 복녀, 딸 분이. 귀향을 기다림." if flags.has("letter") else "군영 소속. 가족에 관한 정보 미확인.", 87, 214, 440, 13, Color("493d32"))
		draw_line(Vector2(86, 231), Vector2(566, 231), Color("b5a58c"), 1)
		draw_text("조사 상태   %d건의 단서" % evidence_count(), 87, 253, 15, Color("3b3027"))
		draw_wrapped(objective(), 87, 276, 455, 13, Color("493d32"))
	elif journal_tab == 1:
		var yy: float = 119.0
		for item in [
			["knot", "붉은 매듭 · 누군가 손에 쥐어 준 것"],
			["corpse", "오른쪽 관자놀이의 깊은 상처"],
			["footprints", "강으로 이어진 진창의 흔적"],
			["witness", "유백의 증언 · 박주언, 평산 출신"]
		]:
			if evidence.has(item[0]):
				draw_text("• " + str(item[1]), 87, yy, 13, Color("3d332d"))
				yy += 27.0
		if flags.has("letter"):
			draw_text("• 정무생에게 써준 가족 편지", 87, yy, 13, Color("3d332d"))
			yy += 27.0
		if flags.has("private"):
			var t: String = "도익의 증언을 장부에 남김" if flags.get("private") == "private_keep" else "도익의 증언을 불태움"
			draw_text("• " + t, 87, yy, 13, Color("874341"))
			yy += 26.0
		if yy < 146.0:
			draw_text("아직 장부에 남긴 것이 많지 않다.", 87, 133, 14, Color("645547"))
	elif journal_tab == 2:
		draw_text("덕암리 · 오탁 · 황소 한 마리" if phase >= 12 else "아직 확인하지 않은 징발 기록", 87, 124, 16, Color("40342b"))
		draw_line(Vector2(87, 133), Vector2(565, 133), Color("b6a188"), 1)
		draw_wrapped("오탁의 황소를 군영에 징발함. 보상은 추후 지급." if phase >= 14 else "징발과 보상 기록은 아직 없다.", 87, 154, 472, 13, Color("4c4032"))
		draw_wrapped("오탁은 소를 되찾으려다 군사와 충돌해 사망." if flags.has("otak_dead") else "사망 기록 없음", 87, 194, 472, 13, Color("8a4941"))
		var ox_record_text: String = "아직 마을의 기록을 확인하지 않았다."
		if phase >= 12:
			ox_record_text = "개인 기록: 연화는 황소를 누렁이라 불렀다." if flags.get("otak_record", "") == "otak_keep" else "공식 문서에는 연화와 누렁이의 이름이 남지 않는다."
		draw_wrapped(ox_record_text, 87, 236, 470, 13, Color("4c4032"))
		draw_wrapped("아직 소를 돌려주지는 못했다." if phase >= 14 else "덕암리에서 벌어질 일을 알지 못한다.", 87, 277, 460, 12, Color("6d5849"))
	elif journal_tab == 3:
		draw_text("인물들과 남겨진 말", 87, 121, 16, Color("40342b"))
		var y: float = 152.0
		var people_notes: Array = ["손도익 · 살아서 돌아가자는 약속"]
		if flags.has("letter") or phase >= 9:
			people_notes.append("정무생 · 아내 복녀와 딸 분이가 기다린다")
		if evidence.has("witness") or phase >= 3:
			people_notes.append("박주언 · 평산 출신, 열아홉")
		if phase >= 12:
			people_notes.append("오탁 · 덕암리의 농부")
			people_notes.append("연화 · 누렁이를 기다리는 아이")
		for item in people_notes:
			draw_text("• " + str(item), 87, y, 13, Color("4c4032"))
			y += 29.0
	draw_text("← / → 쪽 넘기기      TAB 닫기", 85, 322, 13, Color("806b51"))

func draw_pause() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(.02,.04,.06,.78))
	bg_panel(Rect2(160, 97, 320, 175), Color(.07,.11,.13,.98), Color(.57,.49,.38))
	draw_centered("일시 정지", 320, 135, 23, GOLD)
	draw_centered("ESC  계속하기", 320, 172, 15)
	draw_centered("1   기록 저장", 320, 205, 15)
	draw_centered("2   제목 화면", 320, 238, 15)

# Chapters 4–8: additional explorable areas, paced investigations and cinematic panels.
func extended_hotspots() -> Array:
	var points: Array = []
	match stage:
		"capital_gate":
			points = [{"x":380.0,"name":"손도익","event":"ext_doik"},{"x":890.0,"name":"성문 앞의 부상병","event":"ext_wounded"},{"x":1320.0,"name":"한언석","event":"ext_han"}]
		"capital_street":
			points = [{"x":430.0,"name":"도성 수비병","event":"ext_guard"},{"x":810.0,"name":"목수와 아이","event":"ext_civilian"},{"x":1160.0,"name":"손도익","event":"ext_street_doik"}]
		"infirmary":
			points = [{"x":1200.0,"name":"관청으로 돌아가기","event":"ext_back_archive"},{"x":410.0,"name":"유서련 · 의약소","event":"ext_seoryeon"},{"x":870.0,"name":"부상병의 군적패","event":"ext_injured"}]
		"archive":
			points = [{"x":310.0,"name":"한언석 · 관청","event":"ext_archive_han"},{"x":850.0,"name":"역당 관련자 명부","event":"ext_list"}]
		"sealed_house":
			points = [{"x":340.0,"name":"봉쇄된 대문","event":"ext_door"},{"x":670.0,"name":"유서련 · 서고","event":"ext_shelf"},{"x":1030.0,"name":"뒤뜰의 우물","event":"ext_well"},{"x":1240.0,"name":"검은 옷의 사내","event":"ext_shadow"}]
		"hideout":
			points = [{"x":360.0,"name":"손도익","event":"ext_hide_doik"},{"x":620.0,"name":"가짜 장부의 붉은 숫자","event":"ext_numbers"},{"x":880.0,"name":"유서련","event":"ext_hide_seoryeon"},{"x":1260.0,"name":"개인 장부","event":"ext_final_ledger"}]
	return points

func extended_trigger(action: String) -> void:
	match action:
		"chapter4_start":
			phase = 22
			set_stage("capital_gate", 120.0)
			start_music("theme")
			show_dialogue("강윤", ["제4장 · 정무생의 이름. 회군 불복 혐의 문서에 정무생의 이름이 적혀 있다.", "그는 돌아갈 집이 있다고 했다. 이 혐의가 사실인지 확인해야 한다."], [], "ext_autosave")
		"ext_doik":
			if phase == 23 or phase == 27:
				show_dialogue("손도익", ["정무생은 돌아갈 집이 있었다. 우리는 그 사람의 이름을 기록했지만 그를 지키지는 못했지.", "이제 개경이 보인다. 저 성벽 안의 사람들도 우리와 같은 말을 쓰는데, 우리가 그들과 싸우는구나."], [{"label":"명령이라도 사람을 죽일 수는 없다","event":"ext_mercy"},{"label":"우선 살아남아야 한다","event":"ext_survive"}])
			else: show_dialogue("손도익", ["우리가 어디까지 갈 수 있을까. 명령보다 두려운 건 익숙해지는 일이야."])
		"ext_mercy", "ext_survive":
			flags["doik_ethics"] = action
			if phase == 23: phase = 24
			elif phase == 27: phase = 28
			show_dialogue("손도익", ["네가 무엇을 믿든 나는 기억하겠다. 오늘 우리가 누구에게 창을 겨누었는지."], [], "ext_autosave")
		"ext_han":
			if phase == 22:
				phase = 23
				show_dialogue("한언석", ["정무생이 회군에 불복했다는 진술이 올라왔네. 그러나 그는 가족에게 돌아갈 날만 세던 사람이었지.", "증언과 명령을 다시 확인하게. 도익도 그를 잘 알았을 걸세."], [], "ext_autosave")
			elif phase == 24:
				phase = 25
				show_dialogue("한언석", ["그의 혐의에는 확인되지 않은 진술이 많군. 정정 의견을 첨부하겠네.", "하지만 그것으로 이미 죽은 사람을 되돌릴 수는 없지. 개경으로 진군한다."], [], "ext_cine4")
			elif phase == 25:
				phase = 26
				show_dialogue("강윤", ["멀리 개경의 성벽이 보인다. 아버지는 나라를 움직이는 자들이 저 안에 있다고 했다.", "나라를 움직이는 사람들이 나라를 죽일 수도 있을까."], [], "ext_cine5")
			elif phase == 28:
				phase = 29
				show_dialogue("한언석", ["부상병을 의약소로 옮겼네. 이제 도성 안의 질서를 확인하러 가게."], [], "ext_to_street")
			else: show_dialogue("한언석", ["사실을 적게. 그러나 기록이 모든 것을 말해주지는 않네."])
		"ext_wounded":
			if phase == 26:
				phase = 27
				show_dialogue("강윤", ["화살이 날아왔다. 어느 편이 먼저 쏘았는지는 알 수 없었다.", "나는 '아군 일부 전진'이라 적었다. 그러나 쓰러진 군사의 비명은 그 문장에 없었다."], [], "ext_autosave")
			elif phase == 28:
				show_dialogue("부상병", ["나는 도성의 군사요. 살려주시오. 어머니가 기다립니다."], [{"label":"상처를 묶고 후송한다","event":"ext_rescue"},{"label":"의약소에 사람을 보내고 곁을 지킨다","event":"ext_call_medic"}])
			else: show_dialogue("강윤", ["부서진 창과 젖은 군복이 땅에 널려 있다."])
		"ext_rescue", "ext_call_medic":
			flags["wounded_rescue"] = action
			show_dialogue("강윤", ["그의 이름을 물었다. 죽기 전이 아니라 살아 있는 동안 적고 싶었다."], [], "ext_han_after_rescue")
		"ext_han_after_rescue":
			phase = 28
			alert("한언석에게 구조 결과를 보고하자")
			autosave()
		"ext_to_street":
			set_stage("capital_street", 120.0)
			show_dialogue("강윤", ["성문 안으로 들어왔다. 승리의 함성 뒤에서 누군가는 잃어버린 가족을 찾고 있었다."])
		"ext_guard":
			show_dialogue("도성 수비병", ["우리는 왕명을 따랐을 뿐입니다. 그게 죄입니까?"], [{"label":"혐의가 아니라 진술로 기록한다","event":"ext_guard_fair"},{"label":"군관의 판단에 맡긴다","event":"ext_guard_defer"}])
		"ext_guard_fair", "ext_guard_defer":
			flags["guard_record"] = action
			show_dialogue("강윤", ["어제의 충신이 오늘의 역적이 되었다. 그러나 사람의 얼굴은 바뀌지 않았다."], [], "ext_autosave")
		"ext_civilian":
			if phase == 29 or phase == 30:
				phase = 30
				show_dialogue("목수 이덕수", ["다친 군사가 문을 두드렸습니다. 누구의 편인지 몰랐습니다. 사람이 죽어가기에 열어주었을 뿐입니다."], [{"label":"확인되지 않은 혐의로 기록하지 않는다","event":"ext_release"},{"label":"군관에게 추가 조사를 요구한다","event":"ext_inquiry"}])
			else: show_dialogue("강윤", ["아이가 아버지의 옷자락을 붙잡고 있다."])
		"ext_release", "ext_inquiry":
			flags["civilian_choice"] = action
			phase = 31
			show_dialogue("강윤", ["아이는 아버지를 끌어안았다. 오늘은 누군가를 살렸다. 그것이 내일도 가능할지는 모른다."], [], "ext_autosave")
		"ext_street_doik":
			if phase == 31:
				phase = 32
				set_stage("infirmary", 105.0)
				show_dialogue("손도익", ["한 사람을 살려주었는데 다른 군사가 쏘아 죽였다. 내가 무엇을 할 수 있는지 모르겠다.", "절의 의약소에 가자. 아직 살아 있는 사람들이 있다."], [], "ext_cine6")
			else: show_dialogue("손도익", ["오늘은 끝이 아니다. 살아남은 사람에게도 내일이 있지."])
		"ext_injured":
			if phase == 32:
				phase = 33
				show_dialogue("강윤", ["군적패에는 김칠복이라 적혀 있었다. 팔 하나를 잃었지만 살아남았다.", "공식 장부에는 '생존'이라고만 적힐 것이다. 그 뒤의 삶은 어디에 적어야 할까."], [], "ext_autosave")
			else: show_dialogue("강윤", ["이름이 없는 시신도 있다. 마지막에 어머니를 불렀다고 한다."])
		"ext_seoryeon":
			if phase == 33:
				show_dialogue("유서련", ["죽은 사람만 기록하십니까? 살아남은 사람도 예전처럼 살 수는 없을 텐데요.", "아버지는 숫자가 사람을 죽인다고 하셨습니다."], [{"label":"살아남은 이들의 이후도 적겠다","event":"ext_living"},{"label":"공식 기록과 개인 기록을 나누겠다","event":"ext_private"}])
			elif phase == 34:
				phase = 35
				show_dialogue("유서련", ["도익의 상처를 씻었습니다. 아프면 아프다고 말해도 되는 거예요.", "부상자에게 먹일 쌀이 부족합니다. 오늘도 숫자는 사람을 따라오네요."], [], "ext_cine6b")
			elif phase == 38:
				phase = 39
				show_dialogue("유서련", ["아버지가 살아 계시군요. 감사합니다.", "아버지는 군량 장부를 따로 만드셨습니다. 보고된 수량과 실제 수량이 달랐습니다.", "그것이 사실인지 확인하려면 원본과 운반 기록을 대조해야 합니다."], [], "ext_autosave")
			else: show_dialogue("유서련", ["제가 여기 있었다는 사실만이라도 남으면 좋겠습니다."])
		"ext_living", "ext_private":
			flags["survivor_record"] = action
			phase = 34
			show_dialogue("강윤", ["생존. 그 한 글자는 끝이 아니라 시작일 수도 있다."], [], "ext_autosave")
		"ext_archive_han":
			if phase == 35:
				phase = 36
				show_dialogue("한언석", ["최영 장군이 붙잡혔네. 새로운 시대가 오겠지.", "그렇지 않으면 우리가 저지른 일들을 어떻게 견디겠나."], [], "ext_cine7")
			elif phase == 36:
				phase = 37
				show_dialogue("한언석", ["역당 관련자 명부를 정리하게. 어제의 충신을 오늘 역적으로 적는 일이지.", "그 안에 유정현이라는 전직 판관이 있네."], [], "ext_autosave")
			elif phase == 39:
				phase = 40
				show_dialogue("한언석", ["군량 장부의 원본은 압수되었을 것이네. 유정현의 집은 봉쇄되어 있지.", "그 여인과 가까이 지내지 말게. 잘못하지 않아도 위험해지는 사람들이 있네."], [], "ext_house")
			else: show_dialogue("한언석", ["자네가 적는 글을 읽는 사람들이 많아질 걸세. 조심하게."])
		"ext_list":
			if phase == 37:
				phase = 38
				show_dialogue("유정현", ["버들 유, 바를 정, 어질 현. 이름을 잘 적게. 사람을 죽이는 데 쓰일 수도 있으니.", "나는 조정의 명령으로 군량을 보냈네. 그 문서들은 빼앗겼지."], [], "ext_infirmary")
			else: show_dialogue("강윤", ["왕명을 따랐다는 진술이 '역당'이라는 제목 아래 적혀 있다."])
		"ext_door":
			show_dialogue("강윤", ["봉쇄된 문이다. 관청의 문서 확인을 구실로 들어왔지만 오래 머물 수는 없다."])
		"ext_shelf":
			if phase == 40:
				phase = 41
				show_dialogue("유서련", ["아버지는 서고의 책을 주제별로 나누셨습니다. 하지만 압수당해 책장이 텅 비었군요.", "어릴 때는 저 감나무를 타고 지붕으로 들어갔습니다."], [], "ext_autosave")
			else: show_dialogue("강윤", ["책장의 번호만 남았다. 경전, 역사, 법률, 의학, 산학."])
		"ext_well":
			if phase == 41:
				phase = 42
				show_dialogue("유서련", ["아버지는 매달 우물의 깊이를 재셨습니다. 저 매듭은 원래 없었는데…….", "기름 먹인 천으로 싼 상자가 올라옵니다. 안에 장부가 있습니다."], [], "ext_autosave")
			elif phase == 42:
				phase = 43
				show_dialogue("강윤", ["팔백 석이라 보고된 창고에는 삼백이십 석. 다른 창고는 아예 '무'라고 적혔다.", "이 수치만으로는 누가 거짓말을 했는지 알 수 없다. 운반 기록과 대조해야 한다."], [], "ext_autosave")
			else: show_dialogue("강윤", ["깊은 우물의 물결에 등불이 흔들린다."])
		"ext_shadow":
			if phase == 43:
				phase = 44
				show_dialogue("검은 옷의 사내", ["장부를 주십시오. 말과 글의 차이를 모르시면 곤란하지요.", "유 낭자도 함께 가셔야겠습니다."], [{"label":"서련과 담을 넘어 도망친다","event":"ext_escape"},{"label":"군적 문서를 내세워 시간을 번다","event":"ext_delay"}])
			else: show_dialogue("강윤", ["담장 밖에 낯선 발소리가 들린다."])
		"ext_escape", "ext_delay":
			flags["escape_choice"] = action
			phase = 45
			set_stage("hideout", 120.0)
			show_dialogue("손도익", ["또 무슨 짓을 하고 있느냐? 설명은 나중에 듣겠다. 천천히 걸어라. 뛰면 수상해 보인다.", "이번에는 내가 어디까지 도울지 정하겠다. 사람을 죽여야 한다면 그만두겠어."], [], "ext_cine8")
		"ext_hide_doik":
			if phase == 45:
				phase = 46
				show_dialogue("손도익", ["가짜 장부라면서 왜 진짜처럼 정확한 숫자가 있지?", "붉은 숫자보다 그 숫자가 놓인 순서를 보아야 하는 것 아니냐?"], [], "ext_autosave")
			else: show_dialogue("손도익", ["너를 따라가다 죽고 싶지는 않다. 그래도 네가 틀렸다고는 생각하지 않는다."])
		"ext_numbers":
			if phase == 46:
				show_dialogue("강윤", ["공식 수량과 붉은 수량은 서로 다른 기록이다. 붉은 표시는 숫자뿐 아니라 위치를 가리킬지도 모른다."], [{"label":"창고의 순서와 책장 번호를 비교한다","event":"ext_code_shelf"},{"label":"군량 수량을 모두 합산해 본다","event":"ext_code_sum"}])
			else: show_dialogue("강윤", ["장부의 숫자는 아직 결론이 아니라 질문이다."])
		"ext_code_shelf", "ext_code_sum":
			flags["cipher_hypothesis"] = action
			phase = 47
			show_dialogue("강윤", ["가설을 적었다. 확신할 수는 없다. 압수된 책들과 실제 운반 장부를 대조해야 한다."], [], "ext_autosave")
		"ext_hide_seoryeon":
			if phase == 47:
				phase = 48
				show_dialogue("유서련", ["아버지는 나라가 어지러워질 때마다 《삼국사기》의 신라 말기 기록을 읽으셨습니다.", "우리가 찾는 것이 원본의 위치인지, 누군가의 이름인지는 아직 모르겠습니다."], [], "ext_autosave")
			else: show_dialogue("유서련", ["숫자가 사람을 죽인다면, 숫자를 바로잡는 일로 누군가를 살릴 수 있을까요?"])
		"ext_final_ledger":
			if phase == 48:
				show_dialogue("강윤", ["정무생, 오탁, 박주언, 그리고 아직 살아 있는 사람들.", "오늘의 일을 어떤 말로 남길까?"], [{"label":"의혹과 불확실성을 모두 기록한다","event":"ext_record_careful"},{"label":"사람들의 증언을 먼저 기록한다","event":"ext_record_people"}])
			else: show_dialogue("강윤", ["장부는 결코 중립적인 종이 한 장이 아니다."])
		"ext_record_careful", "ext_record_people":
			flags["chapter8_record"] = action
			phase = 49
			show_dialogue("강윤", ["등잔불 아래에서 장부를 덮었다. 원본은 아직 발견되지 않았다.", "그리고 내가 찾는 장부에 내 이름이 적혀 있다는 사실도, 나는 아직 알지 못했다.", "제8장 끝 · 현재 제작된 이야기의 마지막입니다."], [], "ext_finale")
		"ext_autosave": autosave()
		"ext_cine4":
			set_stage("capital_gate", 105.0)
			show_dialogue("강윤", ["제4장 끝 · 정무생의 혐의는 아직 완전히 풀리지 않았다.", "제5장 · 성벽 아래. 비에 젖은 행군이 개경에 다다른다."], [], "ext_autosave")
		"ext_cine5": autosave()
		"ext_cine6": autosave()
		"ext_cine6b":
			set_stage("archive", 1020.0)
			show_dialogue("강윤", ["제6장 · 도성의 문. 전쟁은 도성 안에서도 계속되었다."], [], "ext_autosave")
		"ext_cine7":
			set_stage("archive", 115.0)
			show_dialogue("강윤", ["제7장 · 패자의 딸. 최영이 붙잡혔고, 승리한 사람들은 역당의 이름을 적기 시작했다."], [], "ext_autosave")
		"ext_back_archive":
			if phase >= 39:
				set_stage("archive", 130.0)
				show_dialogue("강윤", ["관청의 군량 기록을 확인하러 돌아왔다."])
			else: show_dialogue("강윤", ["아직 의약소에서 확인할 것이 남았다."])
		"ext_infirmary":
			set_stage("infirmary", 120.0)
			show_dialogue("강윤", ["유정현은 살아 있었다. 그 사실을 유서련에게 전해야 한다."], [], "ext_autosave")
		"ext_house":
			set_stage("sealed_house", 130.0)
			show_dialogue("강윤", ["제8장 · 없는 곡식. 봉쇄된 집에 들어왔다. 누군가 이미 서고를 뒤져놓았다."], [], "ext_autosave")
		"ext_cine8": autosave()
		"ext_finale": autosave()

func draw_capital_atmosphere() -> void:
	# Layered silhouettes and changing illumination create a distinct urban cinematic look.
	var dusk: bool = stage in ["capital_gate", "sealed_house"]
	var overlay: Color = Color(.10, .07, .10, .30) if dusk else Color(.07, .10, .13, .17)
	draw_rect(Rect2(0, 0, W, 238), overlay)
	for i in range(9):
		var sx: float = fposmod(float(i * 113) - scroll * .23, 810.0) - 60.0
		var roof_y: float = 193.0 + float(i % 3) * 11.0
		draw_rect(Rect2(sx, roof_y, 83.0, 54.0), Color(.09,.13,.17,.52))
		draw_colored_polygon(PackedVector2Array([Vector2(sx - 12.0, roof_y), Vector2(sx + 43.0, roof_y - 23.0), Vector2(sx + 96.0, roof_y)]), Color(.07,.10,.13,.68))
	if stage == "capital_gate":
		draw_rect(Rect2(510.0 - scroll * .15, 90.0, 82.0, 151.0), Color(.12,.13,.16,.75))
		draw_rect(Rect2(524.0 - scroll * .15, 157.0, 54.0, 84.0), Color(.035,.04,.06,.8))
	if stage == "sealed_house":
		draw_rect(Rect2(190.0 - scroll * .3, 156.0, 66.0, 87.0), Color(.12,.07,.07,.77))
		draw_text("封", 218.0 - scroll * .3, 199.0, 25, Color(.91,.57,.47))
	if stage in ["archive", "hideout", "infirmary"]:
		for i in range(4):
			var lx: float = 80.0 + float(i) * 170.0
			draw_circle(Vector2(lx, 120.0), 36.0 + 3.0 * sin(tick * 2.0 + i), Color(1.0,.62,.27,.045))

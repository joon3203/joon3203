extends Node2D
## 《망국의 장부》 — playable prologue. Built for Godot 4.x.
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

func _ready() -> void:
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["Apple SD Gothic Neo", "Noto Sans CJK KR", "Nanum Gothic", "Malgun Gothic", "UnDotum"])
	font = system_font
	for scene_name in ["tent", "camp", "river", "flood", "dawn"]:
		scenes[scene_name] = load("res://assets/backgrounds/%s.png" % scene_name)
	for name in ["gang", "doik", "jeong", "han", "yubaek", "soldier"]:
		portraits[name] = load("res://assets/characters/%s.png" % name)
		portraits_left[name] = load("res://assets/characters/%s_left.png" % name)
	ambience = AudioStreamPlayer.new()
	add_child(ambience)
	ambience.volume_db = -15.0
	var rain_stream: AudioStreamWAV = load("res://assets/audio/rain.wav")
	rain_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	ambience.stream = rain_stream
	ambience.play()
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
	phase = 0
	flags = {}
	evidence = {}
	official_record = ""
	player_x = 150.0
	facing = 1
	player_moving = false
	scroll = 0.0
	intro_seen = true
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
	if stage != "title" and stage != "ending" and not dialogue_open and not ledger_open and not pause_open:
		var direction: float = 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): direction -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): direction += 1.0
		player_moving = direction != 0.0
		if player_moving:
			facing = 1 if direction > 0.0 else -1
			walk_clock += delta * (12.0 if Input.is_key_pressed(KEY_SHIFT) else 8.0)
		var speed: float = 165.0 if Input.is_key_pressed(KEY_SHIFT) else 112.0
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
				if absf(player_x - obstacle_x) < 16.0 and jump_y > -21.0 and hazard_cooldown <= 0.0:
					player_x = maxf(40.0, player_x - 43.0)
					hazard_cooldown = 1.2
					flood_hurts += 1
					alert("미끄러운 통나무에 부딪혔다! SPACE로 넘자.")
			if flood_time <= 0.0:
				flood_time = 40.0
				player_x = 100.0
				flood_hurts += 1
				show_dialogue("손도익", ["물살이 너무 거세! 다시 들어가자. 이번엔 더 빨리 움직여야 한다!"])
		if stage == "camp" and phase == 6 and player_x > 470.0 and not flags.has("alarm"):
			flags["alarm"] = true
			show_dialogue("전령", ["강둑이 무너졌다! 부상병을 태운 수레가 진창에 빠졌다!", "손도익이 도움을 청한다. 군영 중앙으로 뛰어가야 한다."])
	var max_scroll: float = maxf(0.0, world_width() - W)
	scroll = lerpf(scroll, clampf(player_x - 315.0, 0.0, max_scroll), minf(1.0, delta * 6.0))
	queue_redraw()

func world_width() -> float:
	match stage:
		"tent": return 780.0
		"camp": return 1760.0
		"river": return 1100.0
		"flood": return 1050.0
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
	if stage == "ending":
		if key == KEY_ENTER or key == KEY_SPACE or key == KEY_E:
			stage = "title"
			pause_open = false
			ledger_open = false
			start_music("theme")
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
			if key == KEY_ENTER or key == KEY_SPACE or key == KEY_E:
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
			journal_tab = 0
		elif key == KEY_RIGHT or key == KEY_D:
			journal_tab = 1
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

func set_stage(next_stage: String, start_x: float) -> void:
	stage = next_stage
	player_x = start_x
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
		if phase == 2 and evidence_count() >= 2:
			phase = 3
			alert("조사 기록이 모였다. 한언석에게 보고하자.")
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
			if phase == 0:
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
		"enter_tent": set_stage("tent", 648.0)
		"enter_river":
			if phase < 2:
				show_dialogue("경계병", ["강가에 시신이 떠올랐다고 합니다. 그러나 조사 명령 없이 그곳에 오래 머물러서는 안 됩니다."])
			else:
				set_stage("river", 100.0)
		"exit_river": set_stage("camp", 1580.0)
		"ration":
			show_dialogue("군량관", ["부상병과 병자에게 줄 죽도 부족하다. 내가 더 주고 싶지 않아서 안 주는 것 같으냐?", "위화도에서 떠내려가는 것 중에 곡식 자루도 있었지. 비는 그런 것을 가리지 않는다."])
		"wounded":
			show_dialogue("부상병", ["다리가 성치 않아 집으로 돌아갈 수 있을지 모르겠소.", "고향에 누이 하나가 있는데, 내가 사라지면 누가 걔에게 설명해 주겠소?"])
		"jeong":
			if not flags.has("letter"):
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
			if phase == 0:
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
			set_stage("flood", 100.0)
			flood_time = 40.0
			flood_hurts = 0
			jump_y = 0.0
			jump_speed = 0.0
			show_dialogue("손도익", ["물이 밀려온다! 저쪽 수레에 부상병이 갇혔다!", "SHIFT로 달리고 SPACE로 무너진 나무를 뛰어넘어라. 수레 옆에서 E로 밧줄을 풀어!"])
		"finish_flood":
			phase = 7
			flags["rescue_time"] = roundi(40.0 - flood_time)
			set_stage("camp", 895.0)
			show_dialogue("손도익", ["살렸다! 네가 밧줄을 풀어주지 않았으면 저 사람들은 죽었을 거야.", "이제 한언석 별장께 보고하러 가자. 무언가 큰 명령이 내려올 모양이다."])
			autosave()
		"ending":
			phase = 8
			autosave()
			set_stage("ending", 315.0)
			start_music("dawn")
		_:
			pass

func autosave() -> void:
	if stage == "title" or stage == "ending": return
	var data: Dictionary = {
		"stage": stage, "phase": phase, "flags": flags, "evidence": evidence,
		"record": official_record, "x": player_x, "facing": facing, "intro": intro_seen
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
	if f == null: return
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (data is Dictionary): return
	phase = int(data.get("phase", 0))
	flags = data.get("flags", {})
	evidence = data.get("evidence", {})
	official_record = str(data.get("record", ""))
	stage = str(data.get("stage", "tent"))
	player_x = float(data.get("x", 150.0))
	facing = -1 if int(data.get("facing", 1)) < 0 else 1
	player_moving = false
	if stage not in ["tent", "camp", "river", "flood"]:
		stage = "tent"
		player_x = 140.0
	intro_seen = true
	ledger_open = false
	pause_open = false
	close_dialogue()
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
		draw_centered("비 내리는 위화도", 320.0, 201.0, 17, GOLD)
		bg_panel(Rect2(180, 241, 280, 73), Color(.06, .09, .12, .86), Color(.63,.56,.43))
		draw_centered("ENTER / 1   새로운 이야기", 320.0, 266.0, 15)
		draw_centered("2   저장된 이야기 이어하기", 320.0, 295.0, 14, MUTED)
		draw_centered("1388 · 고려 우왕 14년", 320.0, 337.0, 12, MUTED)
		if notification_timer > 0.0: draw_notification()
		return
	if stage == "ending":
		draw_background("dawn", 280.0 + sin(tick * .08) * 42.0)
		draw_rect(Rect2(0, 0, W, H), Color(.055,.067,.074,.30))
		draw_rect(Rect2(0, 0, W, 79), Color(.06,.07,.09,.63))
		draw_centered("제1부 · 비 내리는 위화도", 320.0, 41.0, 24, PAPER)
		draw_centered("그들은 북쪽으로 가지 않았다.", 320.0, 90.0, 19, Color("f0dfc5"))
		draw_centered("그렇다고 모두가 집으로 돌아간 것도 아니었다.", 320.0, 123.0, 16, PAPER)
		bg_panel(Rect2(77, 222, 486, 108), Color(.07,.09,.11,.83), Color(.53,.47,.37))
		draw_centered("강윤의 기록", 320.0, 247.0, 16, GOLD)
		draw_centered(official_record, 320.0, 274.0, 15)
		var private_str: String = "개인 증언 보존" if flags.get("private", "") == "private_keep" else "친구의 증언 소각"
		draw_centered(private_str + " · 구조 시도 %d초" % int(flags.get("rescue_time", 0)), 320.0, 301.0, 13, MUTED)
		draw_centered("ENTER   첫 화면으로", 320.0, 347.0, 13)
		return

	draw_background(stage, scroll)
	if stage == "flood":
		draw_flood_elements()
	else:
		draw_lights()
	draw_actors()
	draw_rain()
	if phase >= 4 and stage != "flood":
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
	actor("gang", player_x, GROUND + jump_y, true)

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
		6: return "군영 중앙의 구조 현장으로 가자"
		7: return "한언석에게 구조 결과를 보고하자"
		_: return "군사들이 돌아가기 시작했다"

func draw_hud() -> void:
	bg_panel(Rect2(12, 10, 424, 44), Color(.06,.09,.11,.81), Color(.38,.36,.32,.69))
	draw_text("제1부  |  위화도", 22, 28, 12, GOLD)
	draw_text(objective(), 22, 46, 13, PAPER)
	draw_rect(Rect2(524, 10, 104, 31), Color(.06,.09,.11,.8))
	draw_text("TAB 장부   ESC", 531, 30, 11, MUTED)
	if stage == "flood":
		draw_text("SHIFT 달리기   SPACE 점프", 395, 65, 11, Color(.89,.82,.68))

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
	draw_text("◀  공식 기록" if journal_tab == 0 else "개인 기록  ▶", 84, 91, 16, Color("75533b"))
	if journal_tab == 0:
		draw_text("박주언    19세    평산", 87, 121, 15, Color("3b3027"))
		draw_wrapped("사망 기록 : " + ("조사 중" if official_record == "" else official_record), 87, 146, 450, 14, Color("493d32"))
		draw_line(Vector2(86, 163), Vector2(566, 163), Color("b5a58c"), 1)
		draw_text("정무생    42세    상주목", 87, 190, 15, Color("3b3027"))
		draw_wrapped("아내 복녀, 딸 분이. 귀향을 기다림." if flags.has("letter") else "군영 소속. 가족에 관한 정보 미확인.", 87, 214, 440, 13, Color("493d32"))
		draw_line(Vector2(86, 231), Vector2(566, 231), Color("b5a58c"), 1)
		draw_text("조사 상태   %d건의 단서" % evidence_count(), 87, 253, 15, Color("3b3027"))
		draw_wrapped(objective(), 87, 276, 455, 13, Color("493d32"))
	else:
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
	draw_text("← / → 쪽 넘기기      TAB 닫기", 85, 322, 13, Color("806b51"))

func draw_pause() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(.02,.04,.06,.78))
	bg_panel(Rect2(160, 97, 320, 175), Color(.07,.11,.13,.98), Color(.57,.49,.38))
	draw_centered("일시 정지", 320, 135, 23, GOLD)
	draw_centered("ESC  계속하기", 320, 172, 15)
	draw_centered("1   기록 저장", 320, 205, 15)
	draw_centered("2   제목 화면", 320, 238, 15)

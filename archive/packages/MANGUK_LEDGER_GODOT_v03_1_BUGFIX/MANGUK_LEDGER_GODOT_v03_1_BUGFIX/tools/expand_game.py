from pathlib import Path
p=Path(__file__).resolve().parents[1]/'scripts/main.gd'
s=p.read_text()
def sub(a,b):
 global s
 if a not in s:raise Exception('NOT FOUND: '+a[:100]);
 s=s.replace(a,b,1)
sub('var saved_hint_timer: float = 0.0','''var saved_hint_timer: float = 0.0
var ox_x: float = 1250.0
var chapter_title: String = "제1장 · 강물은 북쪽으로 흐르지 않았다"''')
sub('for scene_name in ["tent", "camp", "river", "flood", "dawn"]:', 'for scene_name in ["tent", "camp", "river", "flood", "dawn", "road", "village", "village_night", "homestead", "march_camp"]:')
sub('for name in ["gang", "doik", "jeong", "han", "yubaek", "soldier"]:', 'for name in ["gang", "doik", "jeong", "han", "yubaek", "soldier", "otak", "widow", "yeonhwa", "courier"]:')
sub('ambience = AudioStreamPlayer.new()', '''portraits["ox"] = load("res://assets/characters/ox.png")
	ambience = AudioStreamPlayer.new()''')
sub('player_x = 150.0\n\tfacing = 1','player_x = 150.0\n\tox_x = 1250.0\n\tfacing = 1')
sub('''		if stage == "camp" and phase == 6 and player_x > 470.0 and not flags.has("alarm"):
''','''		if stage == "village" and phase == 15 and bool(flags.get("ox_leading", false)):
			# The ox follows slowly; rushing away means it will be left behind.
			if absf(player_x - ox_x) < 220.0 and player_x > ox_x:
				ox_x = move_toward(ox_x, player_x - 86.0, 63.0 * delta)
		if stage == "village_night" and phase == 16:
			# The confrontation progresses when the player reaches the farmer, not on a blind timer.
			if player_x > 1010.0 and not flags.has("night_seen"):
				flags["night_seen"] = true
				show_dialogue("강윤", ["횃불 너머로 오탁이 보인다. 자신이 길렀던 소의 고삐를 풀고 있다.", "경비병이 창을 들고 다가간다. 이대로 두면 큰일이 날 것 같다."])
		if stage == "camp" and phase == 6 and player_x > 470.0 and not flags.has("alarm"):
''')
sub('''		"flood": return 1050.0
		_: return 640.0''','''		"flood": return 1050.0
		"road": return 1780.0
		"village", "village_night": return 1900.0
		"homestead": return 1020.0
		"march_camp": return 1150.0
		_: return 640.0''')
sub('''	if stage == "ending":
		if key == KEY_ENTER or key == KEY_SPACE or key == KEY_E:''','''	if stage == "interlude":
		if key == KEY_ENTER or key == KEY_SPACE or key == KEY_E:
			trigger("chapter2_start")
		return
	if stage == "ending":
		if key == KEY_ENTER or key == KEY_SPACE or key == KEY_E:''')
sub('''		"flood":
			items = [{"x": 840.0, "name": "수레의 밧줄 풀기", "event": "finish_flood"}]
	return items''','''		"flood":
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
	return items''')
# old triggers altered via cases
sub('''		"enter_tent": set_stage("tent", 648.0)
''','''		"enter_tent":
			if phase >= 8:
				show_dialogue("강윤", ["돌아가는 군대에 필요한 것은 군막의 서류보다 출발 명부다. 한언석을 찾아가자."])
			else:
				set_stage("tent", 648.0)
''')
sub('''		"doik":
			if phase == 0:''','''		"doik":
			if phase == 9:
				flags["ch2_doik"] = true
				show_dialogue("손도익", ["드디어 개경으로 돌아간다! 가는 길에 술이라도 구해볼까?", "하지만 왕께서 명하신 진군을 거역한 셈이야. 너는 어떻게 생각하느냐?"], [
					{"label": "왕명보다 사람의 목숨이 먼저다", "event": "march_lives"},
					{"label": "왕명을 거스르는 것은 두렵다", "event": "march_fear"}
				])
			elif phase == 0:''')
sub('''		"jeong":
			if not flags.has("letter"):''','''		"jeong":
			if phase == 9:
				flags["ch2_jeong"] = true
				show_dialogue("정무생", ["강 서리, 이제 편지를 보내지 않아도 되겠구려. 내가 직접 가서 읽어줄 수 있으니.", "분이에게 말하겠소. 아버지가 전쟁에 나갔지만 아무도 죽이지 않고 돌아왔다고."], [], "ch2_jeong_done")
			elif not flags.has("letter"):''')
sub('''		"han":
			if phase == 0:''','''		"han":
			if phase == 8:
				phase = 9
				show_dialogue("한언석", ["요동으로 향했던 창끝을 개경으로 돌린다. 돌아갈 자들의 명부를 다시 작성해야 하네.", "도익과 정무생을 만나 출발 준비를 확인하게. 돌아갈 수 있다는 말이 모두에게 같은 뜻은 아닐 걸세."])
				autosave()
			elif phase == 9:
				show_dialogue("한언석", ["먼저 병사들과 이야기하고 돌아오게. 떠나기 전에 알아야 할 사정이 있겠지."])
			elif phase == 10:
				phase = 11
				set_stage("road", 110.0)
				show_dialogue("한언석", ["이제 행군한다. 수레가 뒤처지지 않도록 살피게.", "군대가 남쪽으로 향한다고 곧바로 모두가 집으로 가는 것은 아니다."])
			elif phase == 0:''')
sub('''		"ending":
			phase = 8
			autosave()
			set_stage("ending", 315.0)
			start_music("dawn")
''','''		"ending":
			phase = 8
			flags["chapter1_complete"] = true
			set_stage("interlude", 315.0)
			start_music("dawn")
''')
# extensive branch appended before default pass
marker='''		_:
			pass

func autosave()'''
assert marker in s
extension='''		"chapter2_start":
			phase = 8
			set_stage("camp", 112.0)
			start_music("theme")
			show_dialogue("강윤", ["제2장. 돌아갈 곳이 있는 사람들.", "군대는 남쪽으로 돌아서지만, 어느 누구도 무엇이 기다리는지는 알지 못한다.", "한언석에게 출발 명부에 관한 명령을 받자."])
		"ch2_jeong_done":
			check_march_ready()
		"march_lives", "march_fear":
			flags["march_opinion"] = action
			show_dialogue("손도익", ["그래. 어느 쪽이 옳았는지는 훗날 알게 될지도 모르지.", "하지만 난 지금 네가 살아 있다는 사실이 좋아."], [], "ch2_doik_done")
		"ch2_doik_done":
			check_march_ready()
		"road_doik":
			show_dialogue("손도익", ["어제는 왕명을 따랐고 오늘은 장수를 따르는구나.", "네가 내 이름을 쓰는 장부에는 적어도 살아 있는 사람으로 남고 싶다."])
		"road_jeong":
			show_dialogue("정무생", ["아내 복녀와 딸 분이가 기다리는 집은 아직 멀었소.", "개경에 도착하면 우리 같은 군사들도 돌려보내 주겠지요?"], [
				{"label": "그렇게 되길 바랍니다", "event": "road_jeong_hope"},
				{"label": "아직 약속할 수 없습니다", "event": "road_jeong_doubt"}
			])
		"road_jeong_hope", "road_jeong_doubt":
			flags["jeong_hope"] = action
			show_dialogue("정무생", ["집 앞의 조그만 개울이 무척 그립구려. 사람은 돌아갈 곳이 있어야 사는 모양이오."])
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
			show_dialogue("연화", ["누렁이는 뭘 잘못했어요?", "아저씨, 누렁이를 어디로 데려갈 거예요?"], [
				{"label": "곧 돌아올 거야", "event": "child_lie"},
				{"label": "미안해. 데려가야 해", "event": "child_truth"}
			])
		"child_lie", "child_truth":
			flags["child_answer"] = action
			show_dialogue("강윤", ["어린 연화는 내 표정을 한참 바라본 뒤 소의 목을 다시 끌어안았다."])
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
			if phase == 15 and ox_x >= 1480.0:
				phase = 16
				flags["ox_delivered"] = true
				set_stage("village_night", 440.0)
				show_dialogue("강윤", ["밤이 되었다. 끌고 온 누렁이는 군영에 묶였고, 낯선 마을은 쥐 죽은 듯 조용하다.", "그런데 멀리에서 소란이 들린다. 무슨 일이 생긴 걸까?"], [], "night_entered")
			elif phase == 15:
				alert("소가 너무 뒤처져 있다. 누렁이 곁으로 돌아가 천천히 이동하자.")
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
		"child_grief":
			if not flags.has("child_grief"):
				flags["child_grief"] = true
				show_dialogue("연화", ["할아버지는 자요?", "... 누렁이는 언제 와요?"], [], "home_check")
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
			set_stage("ending", 315.0)
			start_music("dawn")
		_:
			pass

func check_march_ready() -> void:
	if flags.has("ch2_jeong") and flags.has("ch2_doik") and phase == 9:
		phase = 10
		alert("출발 준비 완료 · 한언석에게 보고하자")
		autosave()

func autosave()'''
s=s.replace(marker,extension,1)
# saving extra data
sub('''"record": official_record, "x": player_x, "facing": facing, "intro": intro_seen''','''"record": official_record, "x": player_x, "ox_x": ox_x, "facing": facing, "intro": intro_seen''')
sub('''	player_x = float(data.get("x", 150.0))''','''	player_x = float(data.get("x", 150.0))
	ox_x = float(data.get("ox_x", 1250.0))''')
sub('''if stage not in ["tent", "camp", "river", "flood"]:''','''if stage not in ["tent", "camp", "river", "flood", "interlude", "road", "village", "village_night", "homestead", "march_camp"]:''')
# interlude and ending screens
sub('''	if stage == "ending":
		draw_background("dawn", 280.0 + sin(tick * .08) * 42.0)''','''	if stage == "interlude":
		draw_background("dawn", 300.0 + sin(tick * .09) * 24.0)
		draw_rect(Rect2(0, 0, W, H), Color(.02,.04,.08,.52))
		draw_centered("제1장 끝", 320.0, 83.0, 22, GOLD)
		draw_centered("강물은 북쪽으로 흐르지 않았다", 320.0, 127.0, 23, PAPER)
		draw_centered("돌아가는 길에도 사람은 죽을 수 있다.", 320.0, 181.0, 16, PAPER)
		draw_centered("다음: 제2장  돌아갈 곳이 있는 사람들", 320.0, 242.0, 16, GOLD)
		draw_centered("ENTER   이야기를 계속한다", 320.0, 310.0, 15)
		return
	if stage == "ending":
		draw_background("march_camp", 240.0 + sin(tick * .08) * 27.0)''')
start=s.index('''	if stage == "ending":
		draw_background("march_camp"''')
end=s.index('''		return

	draw_background(stage, scroll)''',start)
new='''	if stage == "ending":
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
		draw_centered("1~3장 완료   ·   ENTER  첫 화면", 320.0, 338.0, 13)
		return

'''
s=s[:start]+new+s[end+len('\t\treturn\n\n'):]
# actor draw extras
sub('''		"flood":
			actor("doik", 824.0, GROUND)
	actor("gang", player_x, GROUND + jump_y, true)''','''		"flood":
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
	actor("gang", player_x, GROUND + jump_y, true)

func draw_ox(wx: float) -> void:
	var sx: float = wx - scroll
	if sx < -125.0 or sx > W + 125.0: return
	var frame: int = (int(tick * 4.0) % 5) if stage == "village" and phase == 15 else 0
	var tex: Texture2D = portraits["ox"]
	draw_ellipse_shadow(Vector2(sx, GROUND - 1.0), 51.0, 4.0)
	draw_texture_rect_region(tex, Rect2(sx - 60.0, GROUND - 80.0, 120.0, 80.0), Rect2(float(frame * 120), 0.0, 120.0, 80.0))''')
# phase objectives replace block entirety
start=s.index('func objective() -> String:')
end=s.index('func draw_hud()',start)
s=s[:start]+'''func objective() -> String:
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
		9: return "도익과 정무생의 출발 준비를 확인하자"
		10: return "한언석에게 행군 명부를 보고하자"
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
		_: return "제3장 · 기록되어야 할 이름들"

func chapter_label() -> String:
	if phase <= 7: return "제1장  |  위화도"
	if phase <= 11: return "제2장  |  돌아갈 곳"
	return "제3장  |  돌아가는 군대"

'''+s[end:]
sub('''draw_text("제1부  |  위화도", 22, 28, 12, GOLD)''','''draw_text(chapter_label(), 22, 28, 12, GOLD)''')
# create extended ledger using new 4 tabs -> left/right toggle
sub('''		elif key == KEY_LEFT or key == KEY_A:
			journal_tab = 0
		elif key == KEY_RIGHT or key == KEY_D:
			journal_tab = 1''','''		elif key == KEY_LEFT or key == KEY_A:
			journal_tab = maxi(0, journal_tab - 1)
		elif key == KEY_RIGHT or key == KEY_D:
			journal_tab = mini(3, journal_tab + 1)''')
sub('''draw_text("◀  공식 기록" if journal_tab == 0 else "개인 기록  ▶", 84, 91, 16, Color("75533b"))''','''var tab_titles: Array = ["공식 기록", "개인 기록", "징발·사고", "인물과 선택"]
	draw_text("◀   " + str(tab_titles[journal_tab]) + "   ▶", 84, 91, 16, Color("75533b"))''')
sub('''	else:
		var yy: float = 119.0
		for item in [''','''	elif journal_tab == 1:
		var yy: float = 119.0
		for item in [''')
sub('''		if yy < 146.0:
			draw_text("아직 장부에 남긴 것이 많지 않다.", 87, 133, 14, Color("645547"))
	draw_text("← / → 쪽 넘기기      TAB 닫기", 85, 322, 13, Color("806b51"))''','''		if yy < 146.0:
			draw_text("아직 장부에 남긴 것이 많지 않다.", 87, 133, 14, Color("645547"))
	elif journal_tab == 2:
		draw_text("덕암리 · 오탁 · 황소 한 마리", 87, 124, 16, Color("40342b"))
		draw_line(Vector2(87, 133), Vector2(565, 133), Color("b6a188"), 1)
		draw_wrapped("오탁의 황소를 군영에 징발함. 보상은 추후 지급." if phase >= 14 else "아직 조사하지 않은 징발 문서.", 87, 154, 472, 13, Color("4c4032"))
		draw_wrapped("오탁은 소를 되찾으려다 군사와 충돌해 사망." if flags.has("otak_dead") else "사망 기록 없음", 87, 194, 472, 13, Color("8a4941"))
		draw_wrapped("개인 기록: 연화는 황소를 누렁이라 불렀다." if flags.get("otak_record", "") == "otak_keep" else "연화와 황소의 이름은 공식 문서에 기록되지 않음.", 87, 236, 470, 13, Color("4c4032"))
		draw_wrapped("아직 소를 돌려주지는 못했다." if phase >= 14 else "덕암리에서 벌어질 일을 알지 못한다.", 87, 277, 460, 12, Color("6d5849"))
	elif journal_tab == 3:
		draw_text("인물들과 남겨진 말", 87, 121, 16, Color("40342b"))
		var y: float = 152.0
		for item in [
			"손도익 · 살아서 돌아가자는 약속",
			"정무생 · 아내 복녀와 딸 분이가 기다린다",
			"박주언 · 평산 출신, 열아홉",
			"오탁 · 덕암리의 농부" if phase >= 12 else "오탁 · 아직 만나지 않음",
			"연화 · 누렁이를 기다리는 아이" if phase >= 12 else "연화 · 아직 만나지 않음"
		]:
			draw_text("• " + str(item), 87, y, 13, Color("4c4032"))
			y += 29.0
	draw_text("← / → 쪽 넘기기      TAB 닫기", 85, 322, 13, Color("806b51"))''')
# replace old title updated
sub('''draw_centered("비 내리는 위화도", 320.0, 201.0, 17, GOLD)''','''draw_centered("비 내리는 위화도  ·  1~3장", 320.0, 201.0, 17, GOLD)''')
# precipitation for homestead off
sub('''	draw_rain()
	if phase >= 4 and stage != "flood":''','''	if stage != "homestead": draw_rain()
	if phase >= 4 and stage != "flood":''')
# version info
p.write_text(s)
print('updated',len(s),'lines',len(s.splitlines()))

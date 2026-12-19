extends Control

const BASE = Color("0c161a")
const PANEL = Color("14262a")
const PANEL_LIGHT = Color("1a3135")
const STROKE = Color("2a4447")
const WHITE = Color("eef5ec")
const MUTED = Color("9ab2b0")
const MINT = Color("74e2b6")
const GOLD = Color("f4c77c")

var mode := "history"
var games: Array[Dictionary] = []
var studies: Array[Dictionary] = []
var puzzles: Array[Dictionary] = []
var intuitions: Array[Dictionary] = []
var active_game := 0
var ply := 0
var puzzle_index := 0
var intuition_index := 0
var sandbox: Array[Dictionary] = []
var current_override: Dictionary = {}
var selected := -1
var predicting := false
var _pending_promotions: Array[Dictionary] = []
var _notice := ""
var _revealed_hint := false
var stats := {"correct": 0, "attempts": 0, "puzzle_solved": [], "intuition_solved": []}

var board: ChessBoard
var badge: Label
var header_stats: Label
var current_mode_label: Label
var lesson_title: Label
var lesson_meta: Label
var lesson_text: Label
var explanation_title: Label
var explanation_text: Label
var instruction_text: Label
var notation_text: RichTextLabel
var position_text: Label
var progress_text: Label
var notice_text: Label
var hint_text: Label
var game_picker: OptionButton
var game_picker_label: Label
var mode_buttons := {}
var action_button: Button
var first_button: Button
var prev_button: Button
var next_button: Button
var last_button: Button
var hint_button: Button
var solution_button: Button
var promotion_row: HBoxContainer
var board_card: PanelContainer

func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic", "Noto Sans", "Arial"])
	var custom_theme := Theme.new()
	custom_theme.default_font = font
	custom_theme.default_font_size = 16
	theme = custom_theme
	_load_stats()
	games = ChessLabData.games()
	puzzles = ChessLabData.puzzles()
	intuitions = ChessLabData.intuitions()
	for raw_game in games:
		studies.append(_prepare_game(raw_game))
	sandbox = [ChessRules.from_fen(ChessRules.INITIAL_FEN)]
	_build_ui()
	_refresh()

func _prepare_game(g: Dictionary) -> Dictionary:
	var next := g.duplicate(true)
	var states: Array[Dictionary] = [ChessRules.from_fen(ChessRules.INITIAL_FEN)]
	var moves: Array[Dictionary] = []
	var displayed: Array[String] = []
	for san in g["san"]:
		var previous: Dictionary = states.back()
		var move := ChessRules.find_san(previous, san)
		if move.is_empty():
			push_error("History PGN does not match legal moves: " + str(g["title"]) + " / " + san + " (ply " + str(moves.size()) + ")")
			break
		moves.append(move)
		displayed.append(ChessRules.move_san(previous, move))
		states.append(ChessRules.apply_move(previous, move))
	next["states"] = states
	next["moves"] = moves
	next["displayed"] = displayed
	return next

func _load_stats() -> void:
	if not FileAccess.file_exists("user://chess_lab_progress.json"):
		return
	var file := FileAccess.open("user://chess_lab_progress.json", FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		for k in stats.keys():
			if parsed.has(k):
				stats[k] = parsed[k]

func _save_stats() -> void:
	var file := FileAccess.open("user://chess_lab_progress.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(stats, "  "))

func _record(correct: bool, bucket: String = "", index: int = -1) -> void:
	stats["attempts"] += 1
	if correct:
		stats["correct"] += 1
		if bucket != "" and index >= 0 and not stats[bucket].has(index):
			stats[bucket].append(index)
	_save_stats()

func _box(bg: Color = PANEL, radius: int = 18, outline: bool = true) -> PanelContainer:
	var container := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	if outline:
		style.set_border_width_all(1)
		style.border_color = STROKE
	container.add_theme_stylebox_override("panel", style)
	return container

func _label(value: String, font_size: int = 16, color: Color = WHITE, strong: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.size_flags_horizontal = Control.SIZE_FILL
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	# Headings, menu labels and short status labels must have a REAL minimum width.
	# Wrapping every Label allowed HBoxContainer to squeeze title labels to 0 px,
	# which turned "CHESS LAB" into a vertical column and pushed the board below the window.
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	if strong:
		l.add_theme_color_override("font_shadow_color", Color(color, 0.10))
		l.add_theme_constant_override("shadow_offset_y", 1)
	return l

func _button(value: String, important: bool = false, width: int = 0) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(width, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color", Color("0a2320") if important else WHITE)
	b.add_theme_color_override("font_hover_color", Color("091c1b") if important else MINT)
	b.add_theme_color_override("font_pressed_color", Color("0a2320") if important else MINT)
	b.add_theme_font_size_override("font_size", 14)
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(11)
		style.content_margin_left = 15
		style.content_margin_right = 15
		style.content_margin_top = 11
		style.content_margin_bottom = 11
		if style_name == "normal":
			style.bg_color = MINT if important else PANEL_LIGHT
		elif style_name == "hover":
			style.bg_color = Color("a2f3d5") if important else Color("264a4b")
		elif style_name == "pressed":
			style.bg_color = Color("52c5a0") if important else Color("214b44")
		else:
			style.bg_color = Color("304442")
		b.add_theme_stylebox_override(style_name, style)
	return b

func _vbox(sep: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

func _hbox(sep: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

func _separator() -> HSeparator:
	var s := HSeparator.new()
	s.add_theme_constant_override("separation", 8)
	return s

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = BASE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var app := _vbox(0)
	add_child(app)
	# Anchors are set *after* parenting, so the root VBox uses the viewport size.
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var top := _box(Color("122529"), 0, false)
	top.custom_minimum_size.y = 87
	app.add_child(top)
	var top_row := _hbox(12)
	top.add_child(top_row)
	var logo := _label("♞", 35, MINT, true)
	top_row.add_child(logo)
	var wordmark := _vbox(0)
	wordmark.add_child(_label("CHESS LAB", 23, WHITE, true))
	wordmark.add_child(_label("명국으로 배우는 체스 직관", 12, MUTED))
	wordmark.custom_minimum_size.x = 240
	top_row.add_child(wordmark)
	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(top_spacer)
	badge = _label("STUDY MODE", 12, MINT)
	top_row.add_child(badge)
	top_row.add_child(_label("   •   ", 13, MUTED))
	header_stats = _label("", 13, WHITE)
	top_row.add_child(header_stats)
	# Never allow status/header lines to reflow vertically.
	logo.autowrap_mode = TextServer.AUTOWRAP_OFF
	header_stats.autowrap_mode = TextServer.AUTOWRAP_OFF

	var margins := MarginContainer.new()
	margins.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margins.add_theme_constant_override("margin_left", 22)
	margins.add_theme_constant_override("margin_right", 22)
	margins.add_theme_constant_override("margin_top", 22)
	margins.add_theme_constant_override("margin_bottom", 22)
	app.add_child(margins)
	var columns := _hbox(18)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margins.add_child(columns)

	var left := _box()
	left.custom_minimum_size.x = 224
	left.size_flags_horizontal = Control.SIZE_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	var menu := _vbox(12)
	left.add_child(menu)
	menu.add_child(_label("TRAINING ROOMS", 12, MINT, true))
	menu.add_child(_label("나만의 체스 연구실", 19, WHITE, true))
	menu.add_child(_separator())
	for item in [
		["history", "01   역사적 명국"],
		["puzzle", "02   전술 퍼즐"],
		["intuition", "03   직관 훈련"],
		["sandbox", "04   자유 분석"]
	]:
		var b := _button(item[1], false)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_switch_mode.bind(item[0]))
		menu.add_child(b)
		mode_buttons[item[0]] = b
	menu.add_child(_separator())
	game_picker_label = _label("명국 선택", 13, MUTED)
	menu.add_child(game_picker_label)
	game_picker = OptionButton.new()
	game_picker.custom_minimum_size.y = 48
	for g in studies:
		game_picker.add_item(g["title"])
	game_picker.item_selected.connect(_select_game)
	menu.add_child(game_picker)
	menu.add_child(_separator())
	menu.add_child(_label("나의 훈련 기록", 16, WHITE, true))
	progress_text = _label("", 14, MUTED)
	progress_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu.add_child(progress_text)
	var flexible := Control.new()
	flexible.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_child(flexible)
	var shortcut := _box(Color("1b3c38"), 14, false)
	var short_stack := _vbox(5)
	short_stack.add_child(_label("⌨  단축키", 13, MINT, true))
	short_stack.add_child(_label("← →  이전 / 다음\nF  체스판 뒤집기\nH  힌트", 13, WHITE))
	shortcut.add_child(short_stack)
	menu.add_child(shortcut)

	var center := _vbox(12)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.custom_minimum_size.x = 510
	columns.add_child(center)
	var board_heading := _hbox(10)
	center.add_child(board_heading)
	current_mode_label = _label("명국 연구", 22, WHITE, true)
	board_heading.add_child(current_mode_label)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_heading.add_child(space)
	position_text = _label("", 13, MUTED)
	board_heading.add_child(position_text)
	board_card = _box(Color("243e3d"), 16, false)
	board_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(board_card)
	var board_center := CenterContainer.new()
	board_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_center.custom_minimum_size = Vector2(500, 500)
	board_card.add_child(board_center)
	board = ChessBoard.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.square_pressed.connect(_on_square_pressed)
	board_center.add_child(board)
	promotion_row = _hbox(6)
	promotion_row.visible = false
	center.add_child(promotion_row)
	var controls := _hbox(7)
	center.add_child(controls)
	first_button = _button("⏮", false, 48)
	prev_button = _button("◀ 이전", false, 80)
	next_button = _button("다음 ▶", false, 80)
	last_button = _button("⏭", false, 48)
	for b in [first_button, prev_button, next_button, last_button]:
		controls.add_child(b)
	first_button.pressed.connect(_first)
	prev_button.pressed.connect(_previous)
	next_button.pressed.connect(_next)
	last_button.pressed.connect(_last)
	var grow := Control.new()
	grow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(grow)
	var flip_button := _button("↻ 방향", false)
	flip_button.pressed.connect(func(): board.flipped = not board.flipped; board.queue_redraw())
	controls.add_child(flip_button)
	var bottom := _box(Color("193235"), 13, false)
	center.add_child(bottom)
	instruction_text = _label("", 14, WHITE)
	instruction_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(instruction_text)

	var right := _box()
	right.custom_minimum_size.x = 310
	right.size_flags_horizontal = Control.SIZE_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var inspector := _vbox(13)
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector.custom_minimum_size.x = 262
	scroll.add_child(inspector)
	inspector.add_child(_label("THE THINKING ROOM", 12, MINT, true))
	lesson_title = _label("", 24, WHITE, true)
	inspector.add_child(lesson_title)
	lesson_meta = _label("", 13, MUTED)
	inspector.add_child(lesson_meta)
	inspector.add_child(_separator())
	lesson_text = _label("", 15, WHITE)
	lesson_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspector.add_child(lesson_text)
	action_button = _button("이 수 예측해 보기", true)
	action_button.pressed.connect(_action)
	inspector.add_child(action_button)
	hint_button = _button("힌트 보기", false)
	hint_button.pressed.connect(_show_hint)
	inspector.add_child(hint_button)
	hint_text = _label("", 14, GOLD)
	hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspector.add_child(hint_text)
	inspector.add_child(_separator())
	explanation_title = _label("COACH NOTE", 12, MINT, true)
	inspector.add_child(explanation_title)
	explanation_text = _label("", 14, WHITE)
	explanation_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspector.add_child(explanation_text)
	notice_text = _label("", 14, GOLD)
	notice_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspector.add_child(notice_text)
	inspector.add_child(_separator())
	inspector.add_child(_label("기보 / 진행", 13, MUTED, true))
	notation_text = RichTextLabel.new()
	notation_text.scroll_active = true
	notation_text.fit_content = false
	notation_text.custom_minimum_size.y = 170
	notation_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notation_text.add_theme_color_override("default_color", WHITE)
	notation_text.add_theme_font_size_override("normal_font_size", 14)
	inspector.add_child(notation_text)
	solution_button = _button("처음으로", false)
	solution_button.pressed.connect(_reset)
	inspector.add_child(solution_button)

func _switch_mode(next_mode: String) -> void:
	mode = next_mode
	selected = -1
	predicting = false
	current_override = {}
	_notice = ""
	_revealed_hint = false
	_clear_promotion()
	_refresh()

func _select_game(index: int) -> void:
	active_game = index
	ply = 0
	selected = -1
	predicting = false
	_notice = ""
	_revealed_hint = false
	_refresh()

func _state() -> Dictionary:
	match mode:
		"history":
			return studies[active_game]["states"][ply]
		"puzzle":
			return current_override if not current_override.is_empty() else ChessRules.from_fen(puzzles[puzzle_index]["fen"])
		"intuition":
			var task: Dictionary = intuitions[intuition_index]
			return current_override if not current_override.is_empty() else studies[task["game"]]["states"][task["ply"]]
		_:
			return sandbox.back()

func _last_move() -> Dictionary:
	if mode == "history" and ply > 0:
		return studies[active_game]["moves"][ply - 1]
	if not current_override.is_empty():
		return current_override.get("last_move", {})
	return {}

func _refresh() -> void:
	if board == null:
		return
	var s := _state()
	var legal: Array[Dictionary] = ChessRules.legal_moves(s)
	var targets: Array[int] = []
	for m in legal:
		if m["from"] == selected and not targets.has(m["to"]):
			targets.append(m["to"])
	board.configure(s, selected, targets, _last_move())
	var status := ChessRules.outcome(s)
	position_text.text = status
	var tries: int = stats["attempts"]
	var ratio := "—" if tries == 0 else str(roundi(float(stats["correct"]) * 100.0 / tries)) + "%"
	header_stats.text = "정답률  " + ratio + "    |    풀이  " + str(stats["puzzle_solved"].size()) + "/" + str(puzzles.size())
	progress_text.text = "전술 퍼즐  " + str(stats["puzzle_solved"].size()) + " / " + str(puzzles.size()) + "\n직관 카드  " + str(stats["intuition_solved"].size()) + " / " + str(intuitions.size()) + "\n누적 정답률  " + ratio
	game_picker.visible = mode == "history"
	game_picker_label.visible = mode == "history"
	game_picker.select(active_game)
	for k in mode_buttons.keys():
		var b: Button = mode_buttons[k]
		b.modulate = Color.WHITE if k == mode else Color("9caeae")
	badge.text = {"history": "CLASSIC GAMES", "puzzle": "TACTICS", "intuition": "INTUITION", "sandbox": "FREE ANALYSIS"}[mode]
	hint_text.text = ""
	if mode == "history":
		_refresh_history(s)
	elif mode == "puzzle":
		_refresh_puzzle(s)
	elif mode == "intuition":
		_refresh_intuition(s)
	else:
		_refresh_sandbox(s)
	if _revealed_hint:
		hint_text.text = _current_hint()
	notice_text.text = _notice

func _refresh_history(s: Dictionary) -> void:
	var g: Dictionary = studies[active_game]
	var total: int = g["moves"].size()
	current_mode_label.text = "역사적 명국 복기"
	lesson_title.text = g["title"]
	lesson_meta.text = g["year"] + "  ·  " + g["result"]
	lesson_text.text = str(g["white"]) + "  vs  " + str(g["black"]) + "\n" + g["theme"]
	var extra: String = g["notes"].get(ply, g["intro"])
	explanation_text.text = extra
	if ply == total:
		explanation_text.text = extra + "\n\n게임 종료. 체크메이트와 공격 기물의 연결을 확인해 봐."
	elif predicting:
		explanation_text.text = "지금은 정답을 공개하지 않을게. 후보 수를 두세 개 정한 뒤 상대의 강제 응수를 계산해 봐."
	var is_end := ply >= total
	instruction_text.text = "예측 모드: 말을 눌러 실전 수를 찾아보자." if predicting else "◀ ▶ 로 복기하고 '이 수 예측'을 눌러 당시 선수의 선택을 추측해 봐."
	action_button.text = "예측 취소" if predicting else "이 수 예측해 보기"
	action_button.disabled = is_end
	first_button.disabled = ply == 0
	prev_button.disabled = ply == 0
	next_button.disabled = is_end
	last_button.disabled = is_end
	first_button.visible = true
	last_button.visible = true
	hint_button.visible = true
	solution_button.text = "첫 수로 돌아가기"
	notation_text.text = _format_history(g, ply)

func _refresh_puzzle(s: Dictionary) -> void:
	var task: Dictionary = puzzles[puzzle_index]
	current_mode_label.text = "전술 퍼즐"
	lesson_title.text = task["title"]
	lesson_meta.text = task["level"] + "  ·  " + task["topic"] + "  ·  " + str(puzzle_index + 1) + "/" + str(puzzles.size())
	lesson_text.text = ("백" if s["turn"] == "w" else "흑") + " 차례. 기물 이동으로 정답을 입력해 봐."
	var solved := not current_override.is_empty()
	explanation_text.text = task["explain"] if solved else "체크, 잡기, 위협 순으로 후보 수를 찾아봐. 정답을 선택하기 전 상대의 응수를 계산해 보자."
	instruction_text.text = "정답! 풀이를 읽고 다음 문제로 넘어가자." if solved else "기물을 선택하면 이동 가능한 칸이 표시돼. 목표는 전술적 해답을 찾는 것."
	action_button.text = "다음 퍼즐 →"
	action_button.disabled = false
	first_button.visible = false
	last_button.visible = false
	prev_button.disabled = puzzle_index == 0
	next_button.disabled = puzzle_index == puzzles.size() - 1
	hint_button.visible = not solved
	solution_button.text = "다시 풀기"
	notation_text.text = "[%s]  %s\n\n%s" % [task["level"], task["topic"], ("풀이 완료 ✓" if solved else "아직 풀지 않은 퍼즐")]

func _refresh_intuition(s: Dictionary) -> void:
	var task: Dictionary = intuitions[intuition_index]
	var origin: Dictionary = studies[task["game"]]
	var solved := not current_override.is_empty()
	current_mode_label.text = "직관 훈련"
	lesson_title.text = task["title"]
	lesson_meta.text = origin["title"] + "  ·  " + str(intuition_index + 1) + "/" + str(intuitions.size())
	lesson_text.text = task["question"]
	explanation_text.text = task["explain"] if solved else "이 문제의 정답은 '당시 명국에서 실제로 선택한 수'다. 모든 합법 수의 객관적 엔진 순위를 의미하지는 않아."
	instruction_text.text = "실전 선택을 찾았어. 왜 그 수였는지 설명해 봐." if solved else "수읽기: 후보 수 → 상대의 최선 응수 → 나에게 남는 이득을 생각해 봐."
	action_button.text = "다음 직관 카드 →"
	action_button.disabled = false
	first_button.visible = false
	last_button.visible = false
	prev_button.disabled = intuition_index == 0
	next_button.disabled = intuition_index == intuitions.size() - 1
	hint_button.visible = not solved
	solution_button.text = "다시 생각하기"
	notation_text.text = "사건: %s\n실전까지 %d 반수 진행\n\n%s" % [origin["title"], int(task["ply"]), ("풀이 완료 ✓" if solved else "답안 대기 중")]

func _refresh_sandbox(s: Dictionary) -> void:
	current_mode_label.text = "자유 분석 보드"
	lesson_title.text = "나만의 수읽기"
	lesson_meta.text = "법적으로 유효한 수만 이동 가능"
	lesson_text.text = "내 수를 두고 상대의 응수까지 직접 실험해 봐. 체크, 캐슬링, 앙파상, 승격을 지원해."
	explanation_text.text = "Stockfish 평가 점수는 아직 연결하지 않았어. 이 보드는 수순 탐색 및 기초 합법성 검사를 위한 연습장이다."
	instruction_text.text = "선택 → 이동 / 이전: 한 수 되돌리기 / 처음: 초기 배치."
	action_button.text = "새 보드 시작"
	action_button.disabled = false
	first_button.visible = true
	last_button.visible = false
	first_button.disabled = sandbox.size() == 1
	prev_button.disabled = sandbox.size() == 1
	next_button.disabled = true
	hint_button.visible = false
	solution_button.text = "초기화"
	notation_text.text = "총 %d 반수 진행\n\n%s" % [sandbox.size() - 1, ChessRules.outcome(s)]

func _format_history(g: Dictionary, at: int) -> String:
	var lines := ""
	for i in range(g["displayed"].size()):
		if i % 2 == 0:
			lines += "\n" + str((i >> 1) + 1) + ".  "
		var m: String = g["displayed"][i]
		lines += ("▶ " if i == at - 1 else "") + m + ("    " if i % 2 == 0 else "")
	return lines.strip_edges() + "\n\n진행: %d / %d 반수" % [at, g["moves"].size()]

func _current_hint() -> String:
	match mode:
		"puzzle": return "힌트 · " + puzzles[puzzle_index]["hint"]
		"intuition": return "힌트 · " + intuitions[intuition_index]["hint"]
		"history":
			var g: Dictionary = studies[active_game]
			return "힌트 · " + str(g["notes"].get(ply, "체크, 캡처, 위협 순서로 후보를 점검해 봐."))
		_: return ""

func _show_hint() -> void:
	_revealed_hint = not _revealed_hint
	_refresh()

func _action() -> void:
	_notice = ""
	_revealed_hint = false
	selected = -1
	_clear_promotion()
	match mode:
		"history": predicting = not predicting
		"puzzle": _advance_puzzle(1)
		"intuition": _advance_intuition(1)
		"sandbox": sandbox = [ChessRules.from_fen(ChessRules.INITIAL_FEN)]
	_refresh()

func _advance_puzzle(delta: int) -> void:
	puzzle_index = posmod(puzzle_index + delta, puzzles.size())
	current_override = {}
	selected = -1
	_revealed_hint = false
	_notice = ""

func _advance_intuition(delta: int) -> void:
	intuition_index = posmod(intuition_index + delta, intuitions.size())
	current_override = {}
	selected = -1
	_revealed_hint = false
	_notice = ""

func _first() -> void:
	if mode == "history": ply = 0
	elif mode == "sandbox": sandbox = [ChessRules.from_fen(ChessRules.INITIAL_FEN)]
	_after_navigation()

func _previous() -> void:
	match mode:
		"history": ply = maxi(0, ply - 1)
		"puzzle": _advance_puzzle(-1)
		"intuition": _advance_intuition(-1)
		"sandbox":
			if sandbox.size() > 1: sandbox.pop_back()
	_after_navigation()

func _next() -> void:
	match mode:
		"history": ply = mini(ply + 1, studies[active_game]["moves"].size())
		"puzzle": _advance_puzzle(1)
		"intuition": _advance_intuition(1)
	_after_navigation()

func _last() -> void:
	if mode == "history": ply = studies[active_game]["moves"].size()
	_after_navigation()

func _reset() -> void:
	match mode:
		"history": ply = 0
		"puzzle": current_override = {}
		"intuition": current_override = {}
		"sandbox": sandbox = [ChessRules.from_fen(ChessRules.INITIAL_FEN)]
	_after_navigation()

func _after_navigation() -> void:
	selected = -1
	predicting = false
	_notice = ""
	_revealed_hint = false
	_clear_promotion()
	_refresh()

func _on_square_pressed(square: int) -> void:
	if mode == "history" and not predicting:
		_notice = "먼저 '이 수 예측해 보기'를 눌러 줘."
		_refresh()
		return
	if mode == "history" and ply >= studies[active_game]["moves"].size():
		return
	if (mode == "puzzle" or mode == "intuition") and not current_override.is_empty():
		_notice = "이미 풀이를 완료했어. 다음 문제로 이동하거나 다시 풀어 봐."
		_refresh()
		return
	var s := _state()
	var b: Array = s["b"]
	if ChessRules.side_of(b[square]) == s["turn"]:
		selected = -1 if selected == square else square
		_notice = ""
		_refresh()
		return
	if selected < 0:
		return
	var matches: Array[Dictionary] = []
	for m in ChessRules.legal_moves(s):
		if m["from"] == selected and m["to"] == square:
			matches.append(m)
	if matches.size() == 1:
		_commit_move(matches[0])
	elif matches.size() > 1:
		_show_promotion(matches)
	else:
		_notice = "합법 수가 아니야. 초록색 표식을 확인해 봐."
		_refresh()

func _show_promotion(choices: Array[Dictionary]) -> void:
	_pending_promotions = choices
	for child in promotion_row.get_children():
		child.queue_free()
	promotion_row.add_child(_label("승격할 기물: ", 14, GOLD))
	var promotion_names := {"q": "퀸", "r": "룩", "b": "비숍", "n": "나이트"}
	for m in choices:
		var b := _button(str(promotion_names[m["promo"]]), false)
		b.pressed.connect(_commit_move.bind(m))
		promotion_row.add_child(b)
	promotion_row.visible = true
	_notice = "프로모션할 기물을 선택해 봐."
	_refresh()

func _clear_promotion() -> void:
	_pending_promotions.clear()
	if promotion_row != null:
		promotion_row.visible = false

func _commit_move(m: Dictionary) -> void:
	var s := _state()
	var played_san := ChessRules.move_san(s, m)
	var played_uci := ChessRules.uci(m)
	var expected := ""
	match mode:
		"history":
			var g: Dictionary = studies[active_game]
			if ply >= g["moves"].size(): return
			expected = ChessRules.uci(g["moves"][ply])
			if played_uci == expected:
				ply += 1
				predicting = false
				_notice = "실전 착수 일치 ✓   " + played_san + " — 왜 이 수인지 말로 설명해 봐."
				_record(true)
			else:
				_notice = played_san + "도 합법 수지만 명국의 실제 착수와는 달라. 다른 후보를 다시 골라 보자."
				_record(false)
		"puzzle":
			var task: Dictionary = puzzles[puzzle_index]
			expected = task["move"]
			if played_uci == expected:
				current_override = ChessRules.apply_move(s, m)
				current_override["last_move"] = m
				_notice = "정답 ✓   " + played_san
				_record(true, "puzzle_solved", puzzle_index)
			else:
				_notice = "아직 아니야. " + played_san + " 이후 상대의 응수를 확인하고 다시 생각해 봐."
				_record(false)
		"intuition":
			var task: Dictionary = intuitions[intuition_index]
			var g: Dictionary = studies[task["game"]]
			expected = ChessRules.uci(g["moves"][task["ply"]])
			if played_uci == expected:
				current_override = ChessRules.apply_move(s, m)
				current_override["last_move"] = m
				_notice = "실전 착수 일치 ✓   " + played_san
				_record(true, "intuition_solved", intuition_index)
			else:
				_notice = "흥미로운 후보야. 다만 당시 명국에서는 다른 수를 선택했어. 다시 고민해 봐."
				_record(false)
		"sandbox":
			sandbox.append(ChessRules.apply_move(s, m))
			_notice = played_san + "  ·  " + ChessRules.outcome(sandbox.back())
	selected = -1
	_revealed_hint = false
	_clear_promotion()
	_refresh()

func _unhandled_key_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_LEFT:
		_previous()
	elif key_event.keycode == KEY_RIGHT:
		_next()
	elif key_event.keycode == KEY_F:
		board.flipped = not board.flipped
		board.queue_redraw()
	elif key_event.keycode == KEY_H:
		_show_hint()

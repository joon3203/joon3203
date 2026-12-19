class_name ChessRules
extends RefCounted

const INITIAL_FEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
const FILES = "abcdefgh"
const KNIGHT_STEPS = [Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1), Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1)]
const KING_STEPS = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const BISHOP_STEPS = [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const ROOK_STEPS = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

static func index_of(square: String) -> int:
	if square.length() < 2:
		return -1
	var file := FILES.find(square.substr(0, 1))
	var rank := square.substr(1, 1).to_int()
	if file < 0 or rank < 1 or rank > 8:
		return -1
	return (8 - rank) * 8 + file

static func square_of(pos: int) -> String:
	if pos < 0 or pos >= 64:
		return "?"
	return FILES.substr(pos % 8, 1) + str(8 - (pos >> 3))

static func valid_coord(x: int, y: int) -> bool:
	return x >= 0 and x < 8 and y >= 0 and y < 8

static func white_piece(p: String) -> bool:
	return p != "." and p == p.to_upper()

static func side_of(p: String) -> String:
	if p == ".":
		return ""
	return "w" if white_piece(p) else "b"

static func opponent(side: String) -> String:
	return "b" if side == "w" else "w"

static func from_fen(fen: String) -> Dictionary:
	var f := fen.strip_edges().split(" ", false)
	if f.size() < 4:
		push_error("Incomplete FEN: " + fen)
		return {}
	var board: Array[String] = []
	for row in f[0].split("/"):
		for c in row:
			if c >= "1" and c <= "8":
				for i in range(int(c)):
					board.append(".")
			else:
				board.append(c)
	if board.size() != 64:
		push_error("Invalid FEN: " + fen)
		return {}
	return {"b": board, "turn": f[1], "castle": f[2] if f[2] != "-" else "", "ep": -1 if f[3] == "-" else index_of(f[3]), "half": int(f[4]) if f.size() >= 5 else 0, "full": int(f[5]) if f.size() >= 6 else 1}

static func copy_state(s: Dictionary) -> Dictionary:
	var n := s.duplicate()
	n["b"] = s["b"].duplicate()
	return n

static func mk_move(f: int, t: int, promo: String = "", special: String = "") -> Dictionary:
	return {"from": f, "to": t, "promo": promo, "special": special}

static func uci(m: Dictionary) -> String:
	return square_of(m["from"]) + square_of(m["to"]) + m["promo"]

static func legal_moves(s: Dictionary) -> Array[Dictionary]:
	var ans: Array[Dictionary] = []
	if s.is_empty():
		return ans
	for m in pseudo_moves(s):
		var trial := apply_move(s, m)
		if not is_check(trial, s["turn"]):
			ans.append(m)
	return ans

static func find_uci(s: Dictionary, notation: String) -> Dictionary:
	for m in legal_moves(s):
		if uci(m) == notation:
			return m
	return {}

static func pseudo_moves(s: Dictionary) -> Array[Dictionary]:
	var ans: Array[Dictionary] = []
	var b: Array = s["b"]
	var mover: String = s["turn"]
	for i in range(64):
		var piece: String = b[i]
		if side_of(piece) != mover:
			continue
		var p := piece.to_lower()
		var x := i % 8
		var y := i >> 3
		if p == "p":
			var advance := -1 if mover == "w" else 1
			var ny := y + advance
			if valid_coord(x, ny) and b[ny * 8 + x] == ".":
				append_pawn(ans, i, ny * 8 + x)
				var origin := 6 if mover == "w" else 1
				if y == origin and b[(y + 2 * advance) * 8 + x] == ".":
					ans.append(mk_move(i, (y + 2 * advance) * 8 + x))
			for dx in [-1, 1]:
				var nx: int = x + dx
				if not valid_coord(nx, ny):
					continue
				var dest: int = ny * 8 + nx
				if b[dest] != "." and side_of(b[dest]) == opponent(mover) and b[dest].to_lower() != "k":
					append_pawn(ans, i, dest)
				elif dest == s["ep"]:
					var cap: int = y * 8 + nx
					if b[cap].to_lower() == "p" and side_of(b[cap]) == opponent(mover):
						ans.append(mk_move(i, dest, "", "ep"))
		elif p == "n" or p == "k":
			var jumps: Array = KNIGHT_STEPS if p == "n" else KING_STEPS
			for d in jumps:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if valid_coord(nx, ny):
					var dest: int = ny * 8 + nx
					if side_of(b[dest]) != mover and b[dest].to_lower() != "k":
						ans.append(mk_move(i, dest))
			if p == "k":
				var row := 7 if mover == "w" else 0
				var kflag := "K" if mover == "w" else "k"
				var qflag := "Q" if mover == "w" else "q"
				var rook := "R" if mover == "w" else "r"
				if i == row * 8 + 4 and not is_check(s, mover):
					if s["castle"].contains(kflag) and b[row * 8 + 7] == rook and b[row * 8 + 5] == "." and b[row * 8 + 6] == "." and not attacked(s, row * 8 + 5, opponent(mover)) and not attacked(s, row * 8 + 6, opponent(mover)):
						ans.append(mk_move(i, row * 8 + 6, "", "castle"))
					if s["castle"].contains(qflag) and b[row * 8] == rook and b[row * 8 + 1] == "." and b[row * 8 + 2] == "." and b[row * 8 + 3] == "." and not attacked(s, row * 8 + 3, opponent(mover)) and not attacked(s, row * 8 + 2, opponent(mover)):
						ans.append(mk_move(i, row * 8 + 2, "", "castle"))
		else:
			var rays: Array = []
			if p == "b" or p == "q":
				rays.append_array(BISHOP_STEPS)
			if p == "r" or p == "q":
				rays.append_array(ROOK_STEPS)
			for d in rays:
				var nx: int = x + d.x
				var ny: int = y + d.y
				while valid_coord(nx, ny):
					var dest: int = ny * 8 + nx
					if side_of(b[dest]) == mover:
						break
					if b[dest].to_lower() == "k":
						break
					ans.append(mk_move(i, dest))
					if b[dest] != ".":
						break
					nx += d.x
					ny += d.y
	return ans

static func append_pawn(arr: Array[Dictionary], f: int, t: int) -> void:
	if (t >> 3) == 0 or (t >> 3) == 7:
		for promo in ["q", "r", "b", "n"]:
			arr.append(mk_move(f, t, promo))
	else:
		arr.append(mk_move(f, t))

static func attacked(s: Dictionary, dest: int, attacker: String) -> bool:
	if dest < 0 or dest >= 64:
		return false
	var b: Array = s["b"]
	var tx := dest % 8
	var ty := dest >> 3
	for i in range(64):
		var piece: String = b[i]
		if side_of(piece) != attacker:
			continue
		var p := piece.to_lower()
		var x := i % 8
		var y := i >> 3
		if p == "p":
			if ty == y + (-1 if attacker == "w" else 1) and abs(tx - x) == 1:
				return true
			continue
		if p == "n":
			for d in KNIGHT_STEPS:
				if x + d.x == tx and y + d.y == ty:
					return true
			continue
		if p == "k":
			if max(abs(tx - x), abs(ty - y)) == 1:
				return true
			continue
		var dirs: Array = []
		if p == "b" or p == "q":
			dirs.append_array(BISHOP_STEPS)
		if p == "r" or p == "q":
			dirs.append_array(ROOK_STEPS)
		for d in dirs:
			var nx: int = x + d.x
			var ny: int = y + d.y
			while valid_coord(nx, ny):
				var sq: int = ny * 8 + nx
				if sq == dest:
					return true
				if b[sq] != ".":
					break
				nx += d.x
				ny += d.y
	return false

static func is_check(s: Dictionary, color: String = "") -> bool:
	var who: String = color if color != "" else s["turn"]
	var king := "K" if who == "w" else "k"
	var pos: int = s["b"].find(king)
	if pos < 0:
		return true
	return attacked(s, pos, opponent(who))

static func apply_move(s: Dictionary, m: Dictionary) -> Dictionary:
	var n := copy_state(s)
	var b: Array = n["b"]
	var f: int = m["from"]
	var t: int = m["to"]
	var piece: String = b[f]
	var captured: String = b[t]
	var color: String = s["turn"]
	b[f] = "."
	b[t] = m["promo"].to_upper() if m["promo"] != "" and color == "w" else (m["promo"] if m["promo"] != "" else piece)
	if m["special"] == "ep":
		b[((f >> 3) * 8) + (t % 8)] = "."
	if m["special"] == "castle":
		var rook_from: int = ((f >> 3) * 8) + (7 if t > f else 0)
		var rook_to: int = f + (1 if t > f else -1)
		b[rook_to] = b[rook_from]
		b[rook_from] = "."
	var rights: String = s["castle"]
	if piece == "K":
		rights = rights.replace("K", "").replace("Q", "")
	elif piece == "k":
		rights = rights.replace("k", "").replace("q", "")
	var corners := {63: "K", 56: "Q", 7: "k", 0: "q"}
	if piece.to_lower() == "r" and corners.has(f):
		rights = rights.replace(corners[f], "")
	if captured.to_lower() == "r" and corners.has(t):
		rights = rights.replace(corners[t], "")
	n["castle"] = rights
	n["ep"] = (f + t) / 2 if piece.to_lower() == "p" and abs(t - f) == 16 else -1
	n["half"] = 0 if piece.to_lower() == "p" or captured != "." or m["special"] == "ep" else int(s["half"]) + 1
	n["full"] = int(s["full"]) + (1 if color == "b" else 0)
	n["turn"] = opponent(color)
	return n

static func move_san(s: Dictionary, m: Dictionary) -> String:
	var f: int = m["from"]
	var t: int = m["to"]
	var b: Array = s["b"]
	var p: String = b[f].to_upper()
	var capture: bool = b[t] != "." or m["special"] == "ep"
	var notation := ""
	if m["special"] == "castle":
		notation = "O-O" if t > f else "O-O-O"
	else:
		if p != "P":
			notation = p
			var ambiguous: Array[Dictionary] = []
			for test in legal_moves(s):
				if test["to"] == t and test["from"] != f and b[test["from"]] == b[f]:
					ambiguous.append(test)
			if not ambiguous.is_empty():
				var same_file := false
				var same_rank := false
				for other in ambiguous:
					if other["from"] % 8 == f % 8:
						same_file = true
					if (other["from"] >> 3) == (f >> 3):
						same_rank = true
				if not same_file:
					notation += FILES.substr(f % 8, 1)
				elif not same_rank:
					notation += str(8 - (f >> 3))
				else:
					notation += square_of(f)
		elif capture:
			notation = FILES.substr(f % 8, 1)
		notation += ("x" if capture else "") + square_of(t)
		if m["promo"] != "":
			notation += "=" + m["promo"].to_upper()
	var next := apply_move(s, m)
	if is_check(next):
		notation += "#" if legal_moves(next).is_empty() else "+"
	return notation

static func find_san(s: Dictionary, text: String) -> Dictionary:
	var clean := text.replace("!", "").replace("?", "")
	for m in legal_moves(s):
		if move_san(s, m).replace("+", "").replace("#", "") == clean.replace("+", "").replace("#", ""):
			return m
	return {}

static func outcome(s: Dictionary) -> String:
	var moves := legal_moves(s)
	if moves.is_empty():
		if is_check(s):
			return "체크메이트 · " + ("흑" if s["turn"] == "w" else "백") + " 승리"
		return "스테일메이트 · 무승부"
	if int(s["half"]) >= 150:
		return "75수 규칙 · 무승부"
	var b: Array = s["b"]
	var minor := []
	for p in b:
		if p != "." and p.to_lower() != "k":
			minor.append(p.to_lower())
	if minor.is_empty() or (minor.size() == 1 and minor[0] in ["n", "b"]):
		return "기물 부족 · 무승부"
	return ("백" if s["turn"] == "w" else "흑") + " 차례" + (" · 체크" if is_check(s) else "")

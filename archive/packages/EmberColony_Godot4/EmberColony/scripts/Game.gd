extends Node2D
## 변방의 불씨 / Ember Colony — single-scene, procedural colony survival prototype.
## Godot 4.3+. No addons, servers, APIs, or external assets required.

const TILE = 32
const W = 48
const H = 34
const DAY_LENGTH = 175.0
const FONT = preload("res://assets/NanumSquareR.ttf")
const NAMES = ["하린", "윤서", "도현", "민재", "서아", "지우", "태민", "유나", "지호", "나린", "주원", "서진"]
const HAIR = [Color("3b3028"), Color("76513d"), Color("252b32"), Color("b68b53")]
const SHIRTS = [Color("e8a36a"), Color("70b8ad"), Color("b8a1dc"), Color("d8c378"), Color("8db7db"), Color("db8e90")]
const TOOL_NAMES = {
	"select": "선택", "chop": "벌목", "mine": "채굴", "pick": "채집",
	"wall": "돌벽", "floor": "나무 바닥", "bed": "침대", "farm": "농경지", "cancel": "작업 취소"
}
const COSTS = {"wall": {"stone": 3}, "floor": {"wood": 1}, "bed": {"wood": 5}, "farm": {}}
const DIRS = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

@onready var cam: Camera2D = $Camera2D
@onready var ui: Control = $CanvasLayer/UI

var rng := RandomNumberGenerator.new()
var seed_value := 0
var cells: Array = []
var astar := AStarGrid2D.new()
var colonists: Array = []
var raiders: Array = []
var jobs: Array = []
var particles: Array = []
var logs: Array[String] = []
var stock := {"wood": 30, "stone": 22, "food": 30}
var next_id := 1
var next_job_id := 1
var game_day := 1
var game_time := 8.0
var world_seconds := 0.0
var raid_cooldown := 105.0
var arrival_cooldown := 260.0
var speed := 1
var game_over := false
var won := false
var chosen_tool := "select"
var selected_id := -1
var hovering_cell := Vector2i(-1, -1)
var painting := false
var panning := false
var last_painted := Vector2i(-999, -999)
var night_lerp := 0.0
var ui_timer := 0.0
var job_timer := 0.0
var toast_timer := 0.0
var splash_visible := true
var total_harvest_wood := 0
var total_built_beds := 2
var total_farms := 0
var raid_survived := 0

var top_panel: Panel
var left_panel: Panel
var right_panel: Panel
var bottom_panel: Panel
var top_stats: Label
var time_text: Label
var summary_text: Label
var colonist_text: Label
var log_text: Label
var hint_text: Label
var goal_text: Label
var toast_label: Label
var splash_panel: Panel
var tool_buttons := {}
var speed_buttons := {}

func _ready() -> void:
	rng.randomize()
	seed_value = rng.randi()
	cam.position = Vector2(W * TILE * 0.5, H * TILE * 0.5)
	cam.zoom = Vector2(0.96, 0.96)
	cam.make_current()
	_new_world()
	_create_ui()
	_layout_ui()
	_log("정착민 세 명이 낯선 계곡에 도착했다.")
	_toast("나무를 베고, 광물을 캐고, 농장을 가꿔 정착지를 지키세요.")
	_update_ui()
	queue_redraw()

func _new_world() -> void:
	rng.seed = seed_value
	cells.clear()
	jobs.clear()
	colonists.clear()
	raiders.clear()
	particles.clear()
	stock = {"wood": 30, "stone": 22, "food": 30}
	next_id = 1
	next_job_id = 1
	game_day = 1
	game_time = 8.0
	world_seconds = 0.0
	raid_cooldown = 105.0
	arrival_cooldown = 260.0
	game_over = false
	won = false
	selected_id = -1
	total_harvest_wood = 0
	total_built_beds = 2
	total_farms = 0
	raid_survived = 0
	for y in range(H):
		var row: Array = []
		for x in range(W):
			var noise := _noise_at(x, y)
			var ground := "grass"
			if noise < -0.63:
				ground = "water"
			elif noise < -0.49:
				ground = "sand"
			var feature := ""
			var r := rng.randf()
			if ground == "grass":
				if r < 0.075:
					feature = "tree"
				elif r < 0.108:
					feature = "rock"
				elif r < 0.143:
					feature = "bush"
			row.append({"ground": ground, "feature": feature, "growth": 0.0, "variant": rng.randi_range(0, 7)})
		cells.append(row)
	# A meadow at the original landing site, with simple starter shelter.
	for y in range(12, 22):
		for x in range(17, 31):
			_tile(Vector2i(x, y))["ground"] = "grass"
			_tile(Vector2i(x, y))["feature"] = ""
	for y in range(16, 21):
		for x in range(22, 28):
			_tile(Vector2i(x, y))["feature"] = "floor"
	for p in [Vector2i(24, 18), Vector2i(25, 18)]:
		_tile(p)["feature"] = "bed"
	for p in [Vector2i(23, 20), Vector2i(24, 20), Vector2i(25, 20), Vector2i(26, 20)]:
		_tile(p)["feature"] = "stockpile"
	# Nearby work deliberately visible from the first screen.
	for p in [Vector2i(15, 16), Vector2i(14, 18), Vector2i(17, 23), Vector2i(30, 14), Vector2i(33, 18), Vector2i(31, 23), Vector2i(18, 9)]:
		_tile(p)["ground"] = "grass"
		_tile(p)["feature"] = "tree"
	for p in [Vector2i(17, 14), Vector2i(34, 21), Vector2i(15, 22)]:
		_tile(p)["ground"] = "grass"
		_tile(p)["feature"] = "rock"
	for p in [Vector2i(20, 11), Vector2i(30, 22), Vector2i(16, 19), Vector2i(31, 15)]:
		_tile(p)["ground"] = "grass"
		_tile(p)["feature"] = "bush"
	_setup_pathfinding()
	_add_colonist(Vector2i(23, 17))
	_add_colonist(Vector2i(25, 17))
	_add_colonist(Vector2i(27, 17))

func _noise_at(x: int, y: int) -> float:
	# Large-scale patches give the colony an organic landscape without image files.
	return sin(float(x) * 0.28 + float(seed_value % 37)) * 0.35 + cos(float(y) * 0.31 + float(seed_value % 47)) * 0.31 + sin(float(x + y) * 0.18) * 0.14

func _tile(p: Vector2i) -> Dictionary:
	return cells[p.y][p.x]

func _in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < W and p.y < H

func _blocked(p: Vector2i) -> bool:
	if not _in_bounds(p):
		return true
	var c := _tile(p)
	return c["ground"] == "water" or c["feature"] in ["tree", "rock", "wall"]

func _setup_pathfinding() -> void:
	astar.region = Rect2i(0, 0, W, H)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	for y in range(H):
		for x in range(W):
			var p := Vector2i(x, y)
			astar.set_point_solid(p, _blocked(p))

func _refresh_path_point(p: Vector2i) -> void:
	astar.set_point_solid(p, _blocked(p))

func _add_colonist(tile_pos: Vector2i) -> void:
	var index := colonists.size()
	var person := {
		"id": next_id, "name": NAMES[(next_id - 1) % NAMES.size()],
		"pos": Vector2(tile_pos) + Vector2(0.5, 0.5),
		"hp": 100.0, "hunger": rng.randf_range(73.0, 97.0),
		"energy": rng.randf_range(65.0, 95.0), "mood": 80.0,
		"state": "대기", "job": -1, "path": [], "path_idx": 0,
		"work": 0.0, "pace": rng.randf_range(2.0, 2.65),
		"skill": rng.randf_range(0.85, 1.25), "attack_cd": 0.0,
		"shirt": SHIRTS[index % SHIRTS.size()],
		"hair": HAIR[index % HAIR.size()], "facing": 1,
		"resting": false
	}
	next_id += 1
	colonists.append(person)

func _process(delta: float) -> void:
	var dt := minf(delta, 0.08) * float(speed)
	if dt > 0.0 and not game_over:
		_simulate(dt)
	for i in range(particles.size() - 1, -1, -1):
		particles[i]["life"] = float(particles[i]["life"]) - delta
		particles[i]["pos"] += particles[i]["velocity"] * delta
		if particles[i]["life"] <= 0.0:
			particles.remove_at(i)
	ui_timer += delta
	if ui_timer >= 0.2:
		ui_timer = 0.0
		_update_ui()
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0 and toast_label != null:
			toast_label.visible = false
	queue_redraw()

func _simulate(dt: float) -> void:
	world_seconds += dt
	game_time += dt * (24.0 / DAY_LENGTH)
	if game_time >= 24.0:
		game_time -= 24.0
		game_day += 1
		_log("%d일째 아침. 식량과 방어시설을 점검하자." % game_day)
	night_lerp = clampf((absf(game_time - 12.0) - 5.0) / 6.0, 0.0, 0.70)
	for y in range(H):
		for x in range(W):
			var t: Dictionary = cells[y][x]
			if t["feature"] == "farm":
				t["growth"] = minf(1.0, float(t["growth"]) + dt / 90.0)
	job_timer += dt
	if job_timer >= 2.5:
		job_timer = 0.0
		_generate_farm_jobs()
	for a in colonists:
		_advance_colonist(a, dt)
	for r in raiders:
		_advance_raider(r, dt)
	for i in range(colonists.size() - 1, -1, -1):
		if colonists[i]["hp"] <= 0.0:
			_log("%s(이)가 숨졌다. 정착민이 %d명 남았다." % [colonists[i]["name"], colonists.size() - 1])
			_release_job(colonists[i])
			colonists.remove_at(i)
	for i in range(raiders.size() - 1, -1, -1):
		if raiders[i]["hp"] <= 0.0:
			_add_burst(raiders[i]["pos"], Color("df6f65"), 10)
			stock["food"] += 3
			raiders.remove_at(i)
			raid_survived += 1
			_log("습격자를 격퇴했다. 전리품 식량 +3")
	if colonists.is_empty():
		game_over = true
		speed = 0
		_show_splash("정착지 붕괴", "마지막 정착민이 쓰러졌습니다.\n새로운 계곡에서 다시 시작해 보세요.", true)
	raid_cooldown -= dt
	if raid_cooldown <= 0.0:
		_spawn_raiders()
		raid_cooldown = maxf(105.0, 175.0 - float(game_day) * 9.0)
	arrival_cooldown -= dt
	if arrival_cooldown <= 0.0 and colonists.size() < 8:
		arrival_cooldown = 225.0
		_add_colonist(Vector2i(24, 16))
		_log("떠돌이 여행자가 정착지에 합류했다!")
		_toast("새 정착민이 도착했습니다!")

func _generate_farm_jobs() -> void:
	for y in range(H):
		for x in range(W):
			var p := Vector2i(x, y)
			if _tile(p)["feature"] == "farm" and float(_tile(p)["growth"]) >= 1.0:
				if not _job_at(p):
					_add_job("farm_harvest", p)

func _advance_colonist(a: Dictionary, dt: float) -> void:
	a["attack_cd"] = maxf(0.0, float(a["attack_cd"]) - dt)
	a["hunger"] = maxf(0.0, float(a["hunger"]) - dt * 0.49)
	if a["hunger"] <= 0.0:
		a["hp"] = float(a["hp"]) - dt * 1.8
	if float(a["hunger"]) < 40.0 and int(stock["food"]) > 0:
		stock["food"] -= 1
		a["hunger"] = minf(100.0, float(a["hunger"]) + 53.0)
		_toast("%s 식사 · 식량 -1" % a["name"], 2.0)
	if float(a["energy"]) < 17.0:
		a["resting"] = true
		_release_job(a)
	if bool(a["resting"]):
		a["state"] = "휴식"
		var restored := 0.75
		if _near_bed(a["pos"]):
			restored = 2.3
		a["energy"] = minf(100.0, float(a["energy"]) + dt * restored)
		a["mood"] = minf(100.0, float(a["mood"]) + dt * 0.13)
		if float(a["energy"]) >= 90.0:
			a["resting"] = false
		return
	var threat := _nearest_raider(a["pos"], 5.8)
	if not threat.is_empty():
		_release_job(a)
		a["state"] = "방어 중"
		var distance: float = a["pos"].distance_to(threat["pos"])
		if distance > 0.95:
			_move_direct(a, threat["pos"], dt)
		elif a["attack_cd"] <= 0.0:
			threat["hp"] = float(threat["hp"]) - 22.0 * float(a["skill"])
			a["attack_cd"] = 1.0
			_add_burst(threat["pos"], Color("eccb86"), 4)
		return
	if int(a["job"]) == -1:
		_choose_job(a)
	if int(a["job"]) == -1:
		a["state"] = "대기"
		a["energy"] = minf(100.0, float(a["energy"]) + dt * 0.13)
		return
	var j := _get_job(int(a["job"]))
	if j.is_empty():
		a["job"] = -1
		return
	if not _job_valid(j):
		_remove_job(int(j["id"]))
		return
	var dest: Vector2i = j["spot"]
	var dest_pos := Vector2(dest) + Vector2(0.5, 0.5)
	if a["pos"].distance_to(dest_pos) > 0.19:
		a["state"] = "이동: " + _job_description(j)
		if not _follow_path(a, dest, dt):
			_release_job(a)
	else:
		a["state"] = _job_description(j)
		a["energy"] = maxf(0.0, float(a["energy"]) - dt * 0.35)
		a["work"] = float(a["work"]) + dt * float(a["skill"])
		j["progress"] = float(a["work"]) / _job_duration(j)
		if float(a["work"]) >= _job_duration(j):
			_complete_job(j, a)

func _move_direct(a: Dictionary, target: Vector2, dt: float) -> void:
	# Raiders are intentionally melee-only; defenders steer around nearby obstacles.
	var offset: Vector2 = target - a["pos"]
	if absf(offset.x) > 0.03:
		a["facing"] = 1 if offset.x >= 0.0 else -1
	var next_pos: Vector2 = a["pos"].move_toward(target, float(a["pace"]) * dt)
	if not _blocked(Vector2i(floori(next_pos.x), floori(next_pos.y))):
		a["pos"] = next_pos

func _near_bed(pos: Vector2) -> bool:
	for y in range(maxi(0, floori(pos.y) - 2), mini(H, ceili(pos.y) + 3)):
		for x in range(maxi(0, floori(pos.x) - 2), mini(W, ceili(pos.x) + 3)):
			if cells[y][x]["feature"] == "bed":
				return true
	return false

func _nearest_raider(pos: Vector2, radius: float) -> Dictionary:
	var closest: Dictionary = {}
	var best := radius
	for r in raiders:
		if float(r["hp"]) <= 0.0:
			continue
		var dist: float = pos.distance_to(r["pos"])
		if dist < best:
			closest = r
			best = dist
	return closest

func _advance_raider(r: Dictionary, dt: float) -> void:
	r["cooldown"] = maxf(0.0, float(r["cooldown"]) - dt)
	var target: Dictionary = {}
	var shortest := INF
	for a in colonists:
		var dist: float = r["pos"].distance_to(a["pos"])
		if dist < shortest:
			shortest = dist
			target = a
	if target.is_empty():
		return
	if shortest <= 0.85:
		if r["cooldown"] <= 0.0:
			target["hp"] = float(target["hp"]) - 10.0
			r["cooldown"] = 1.5
			_add_burst(target["pos"], Color("e89173"), 5)
	else:
		var old_pos: Vector2 = r["pos"]
		var desired: Vector2 = target["pos"]
		var candidate: Vector2 = old_pos.move_toward(desired, dt * 1.55)
		if not _blocked(Vector2i(floori(candidate.x), floori(candidate.y))):
			r["pos"] = candidate
		else:
			# Move along one open cardinal direction instead of being stuck in trees.
			var dirs := [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
			dirs.sort_custom(func(v1, v2): return (old_pos + v1).distance_squared_to(desired) < (old_pos + v2).distance_squared_to(desired))
			for d in dirs:
				var alt: Vector2 = old_pos + d * dt * 1.5
				if not _blocked(Vector2i(floori(alt.x), floori(alt.y))):
					r["pos"] = alt
					break

func _spawn_raiders() -> void:
	var num := mini(4, 1 + int(game_day / 2))
	for i in range(num):
		var found := false
		for attempt in range(120):
			var edge := rng.randi_range(0, 3)
			var p := Vector2i(rng.randi_range(2, W - 3), rng.randi_range(2, H - 3))
			if edge == 0:
				p.x = 2
			elif edge == 1:
				p.x = W - 3
			elif edge == 2:
				p.y = 2
			else:
				p.y = H - 3
			if not _blocked(p):
				raiders.append({"pos": Vector2(p) + Vector2(0.5, 0.5), "hp": 65.0 + float(game_day) * 6.0, "cooldown": 0.0})
				found = true
				break
		if not found:
			break
	_log("경고! 약탈자 %d명이 정착지를 습격한다." % raiders.size())
	_toast("⚠ 약탈자 접근! 주민들이 자동으로 맞서 싸웁니다.", 6.0)

func _add_burst(pos: Vector2, shade: Color, count: int) -> void:
	for i in range(count):
		particles.append({"pos": pos * TILE, "velocity": Vector2(rng.randf_range(-45, 45), rng.randf_range(-65, 15)), "life": rng.randf_range(0.22, 0.62), "shade": shade})

# ───────────────────── WORK ORDERS / AUTONOMOUS COLONISTS ─────────────────────
func _job_at(p: Vector2i) -> bool:
	for j in jobs:
		if j["at"] == p:
			return true
	return false

func _add_job(kind: String, p: Vector2i) -> void:
	jobs.append({"id": next_job_id, "kind": kind, "at": p, "reserved": -1, "progress": 0.0, "spot": p})
	next_job_id += 1

func _get_job(id: int) -> Dictionary:
	for j in jobs:
		if int(j["id"]) == id:
			return j
	return {}

func _remove_job(id: int) -> void:
	for a in colonists:
		if int(a["job"]) == id:
			a["job"] = -1
			a["path"] = []
			a["work"] = 0.0
	for i in range(jobs.size() - 1, -1, -1):
		if int(jobs[i]["id"]) == id:
			jobs.remove_at(i)

func _release_job(a: Dictionary) -> void:
	var id: int = int(a["job"])
	if id != -1:
		var j := _get_job(id)
		if not j.is_empty():
			j["reserved"] = -1
			j["progress"] = 0.0
	a["job"] = -1
	a["path"] = []
	a["path_idx"] = 0
	a["work"] = 0.0

func _can_pay(kind: String) -> bool:
	if not COSTS.has(kind):
		return true
	for resource in COSTS[kind]:
		if int(stock[resource]) < int(COSTS[kind][resource]):
			return false
	return true

func _pay(kind: String) -> void:
	if COSTS.has(kind):
		for resource in COSTS[kind]:
			stock[resource] -= int(COSTS[kind][resource])

func _job_valid(j: Dictionary) -> bool:
	var p: Vector2i = j["at"]
	if not _in_bounds(p):
		return false
	var feature: String = _tile(p)["feature"]
	match j["kind"]:
		"chop": return feature == "tree"
		"mine": return feature == "rock"
		"pick": return feature == "bush"
		"farm_harvest": return feature == "farm" and float(_tile(p)["growth"]) >= 1.0
		"wall", "floor", "bed", "farm": return feature == "" or feature == "floor"
	return false

func _job_duration(j: Dictionary) -> float:
	match j["kind"]:
		"chop": return 4.7
		"mine": return 6.0
		"pick": return 3.6
		"wall": return 3.9
		"floor": return 2.1
		"bed": return 5.0
		"farm": return 3.2
		"farm_harvest": return 3.0
	return 4.0

func _job_description(j: Dictionary) -> String:
	match j["kind"]:
		"chop": return "벌목 중"
		"mine": return "채굴 중"
		"pick": return "열매 채집"
		"wall": return "돌벽 건설"
		"floor": return "바닥 설치"
		"bed": return "침대 제작"
		"farm": return "농경지 조성"
		"farm_harvest": return "작물 수확"
	return "작업 중"

func _find_work_spot(from_cell: Vector2i, j: Dictionary) -> Dictionary:
	var p: Vector2i = j["at"]
	var possible: Array[Vector2i] = []
	if j["kind"] in ["chop", "mine", "pick", "wall"]:
		for direction in DIRS:
			var candidate: Vector2i = p + direction
			if not _blocked(candidate):
				possible.append(candidate)
	else:
		if not _blocked(p):
			possible.append(p)
	var best_path: Array[Vector2i] = []
	var best_pos := p
	var best_len := 999999
	for target in possible:
		var path: Array[Vector2i] = astar.get_id_path(from_cell, target)
		if target == from_cell:
			path = [from_cell]
		if not path.is_empty() and path.size() < best_len:
			best_len = path.size()
			best_path = path
			best_pos = target
	if best_len == 999999:
		return {}
	return {"spot": best_pos, "path": best_path, "distance": best_len}

func _choose_job(a: Dictionary) -> void:
	var best: Dictionary = {}
	var best_score := INF
	var info: Dictionary = {}
	var current := Vector2i(floori(a["pos"].x), floori(a["pos"].y))
	for j in jobs:
		if int(j["reserved"]) != -1 or not _job_valid(j) or not _can_pay(j["kind"]):
			continue
		var found := _find_work_spot(current, j)
		if found.is_empty():
			continue
		var score: float = float(found["distance"]) + (2.0 if j["kind"] == "farm_harvest" else 0.0)
		if score < best_score:
			best = j
			info = found
			best_score = score
	if not best.is_empty():
		best["reserved"] = int(a["id"])
		best["spot"] = info["spot"]
		a["job"] = int(best["id"])
		a["path"] = info["path"]
		a["path_idx"] = 1
		a["work"] = 0.0

func _follow_path(a: Dictionary, target_tile: Vector2i, dt: float) -> bool:
	var path: Array = a["path"]
	var idx: int = int(a["path_idx"])
	if path.is_empty() or idx >= path.size():
		var start := Vector2i(floori(a["pos"].x), floori(a["pos"].y))
		if start == target_tile:
			a["pos"] = Vector2(target_tile) + Vector2(0.5, 0.5)
			return true
		var new_path: Array[Vector2i] = astar.get_id_path(start, target_tile)
		if new_path.is_empty():
			return false
		a["path"] = new_path
		a["path_idx"] = 1
		path = new_path
		idx = 1
	if idx >= path.size():
		return true
	var next_tile: Vector2i = path[idx]
	if _blocked(next_tile):
		a["path"] = []
		return true
	var destination := Vector2(next_tile) + Vector2(0.5, 0.5)
	var previous: Vector2 = a["pos"]
	a["pos"] = previous.move_toward(destination, dt * float(a["pace"]))
	if destination.x > previous.x + 0.01:
		a["facing"] = 1
	elif destination.x < previous.x - 0.01:
		a["facing"] = -1
	if a["pos"].distance_to(destination) <= 0.02:
		a["path_idx"] = idx + 1
	return true

func _complete_job(j: Dictionary, a: Dictionary) -> void:
	var p: Vector2i = j["at"]
	var kind: String = j["kind"]
	if not _job_valid(j):
		_remove_job(int(j["id"]))
		return
	if kind in ["wall", "floor", "bed", "farm"] and not _can_pay(kind):
		_release_job(a)
		return
	match kind:
		"chop":
			_tile(p)["feature"] = ""
			stock["wood"] += 7
			total_harvest_wood += 7
			_add_burst(Vector2(p) + Vector2(0.5, 0.5), Color("84bb7e"), 9)
		"mine":
			_tile(p)["feature"] = ""
			stock["stone"] += 6
			_add_burst(Vector2(p) + Vector2(0.5, 0.5), Color("adb3ae"), 9)
		"pick":
			_tile(p)["feature"] = ""
			stock["food"] += 9
			_add_burst(Vector2(p) + Vector2(0.5, 0.5), Color("d27f86"), 8)
		"wall":
			_pay(kind)
			_tile(p)["feature"] = "wall"
			_add_burst(Vector2(p) + Vector2(0.5, 0.5), Color("b8c3bc"), 7)
		"floor":
			_pay(kind)
			_tile(p)["feature"] = "floor"
		"bed":
			_pay(kind)
			_tile(p)["feature"] = "bed"
			total_built_beds += 1
		"farm":
			_pay(kind)
			_tile(p)["feature"] = "farm"
			_tile(p)["growth"] = 0.15
			total_farms += 1
		"farm_harvest":
			stock["food"] += 11
			_tile(p)["growth"] = 0.02
			_add_burst(Vector2(p) + Vector2(0.5, 0.5), Color("b9d67c"), 8)
	if kind in ["chop", "mine", "wall"]:
		_refresh_path_point(p)
	_remove_job(int(j["id"]))
	if kind in ["bed", "farm"]:
		_toast("%s 완료!" % _job_description(j), 2.2)

func _order_cell(kind: String, p: Vector2i) -> void:
	if not _in_bounds(p):
		return
	if kind == "cancel":
		for j in jobs.duplicate():
			if j["at"] == p:
				_remove_job(int(j["id"]))
		return
	if _job_at(p):
		return
	var t := _tile(p)
	var f: String = t["feature"]
	var is_ok := false
	match kind:
		"chop": is_ok = f == "tree"
		"mine": is_ok = f == "rock"
		"pick": is_ok = f == "bush"
		"wall", "floor", "bed", "farm":
			is_ok = t["ground"] != "water" and f == ""
			if kind == "floor" and f == "floor":
				is_ok = false
	if is_ok:
		_add_job(kind, p)

func _zone_order(kind: String, p: Vector2i) -> void:
	if p == last_painted:
		return
	last_painted = p
	_order_cell(kind, p)

# ───────────────────────── PROCEDURAL VISUALS ────────────────────────────
func _draw() -> void:
	if cells.is_empty():
		return
	# A couple of draw calls per detail, no textures or asset imports necessary.
	var v := get_viewport_rect().size
	var world_min := cam.position - v / (2.0 * cam.zoom.x)
	var world_max := cam.position + v / (2.0 * cam.zoom.x)
	var x0 := maxi(0, floori(world_min.x / TILE) - 2)
	var y0 := maxi(0, floori(world_min.y / TILE) - 2)
	var x1 := mini(W, ceili(world_max.x / TILE) + 2)
	var y1 := mini(H, ceili(world_max.y / TILE) + 2)
	for y in range(y0, y1):
		for x in range(x0, x1):
			_draw_tile(x, y)
	for y in range(y0, y1):
		for x in range(x0, x1):
			_draw_feature(x, y)
	_draw_camp_fire()
	for j in jobs:
		var p: Vector2i = j["at"]
		if p.x >= x0 and p.x < x1 and p.y >= y0 and p.y < y1:
			_draw_job(j)
	for a in colonists:
		_draw_colonist(a)
	for r in raiders:
		_draw_raider(r)
	for puff in particles:
		var pp: Vector2 = puff["pos"]
		var sz := maxf(1.0, float(puff["life"]) * 8.0)
		draw_circle(pp, sz, puff["shade"])
	if night_lerp > 0.0:
		draw_rect(Rect2(Vector2.ZERO, Vector2(W * TILE, H * TILE)), Color(0.045, 0.08, 0.17, night_lerp), true)
		_draw_lamplight(Vector2(24.5 * TILE, 19.5 * TILE), 107.0)
	if _in_bounds(hovering_cell) and not splash_visible:
		var highlight := Color("f6df9f") if chosen_tool != "select" else Color("def3f0")
		draw_rect(Rect2(Vector2(hovering_cell * TILE) + Vector2(1, 1), Vector2(TILE - 2, TILE - 2)), highlight, false, 2.0)

func _draw_tile(x: int, y: int) -> void:
	var c: Dictionary = cells[y][x]
	var p := Vector2(x * TILE, y * TILE)
	var v: int = int(c["variant"])
	match c["ground"]:
		"grass":
			var base := Color("68876d") if v % 3 == 0 else (Color("739172") if v % 3 == 1 else Color("708c70"))
			draw_rect(Rect2(p, Vector2(TILE, TILE)), base)
			if v % 2 == 0:
				draw_line(p + Vector2(6, 22), p + Vector2(8, 17), Color("85a47a", 0.62), 1.4)
				draw_line(p + Vector2(9, 22), p + Vector2(11, 19), Color("96a97e", 0.55), 1.2)
			if v % 4 == 0:
				draw_circle(p + Vector2(23, 8), 1.6, Color("c8be85", 0.55))
		"sand":
			draw_rect(Rect2(p, Vector2(TILE, TILE)), Color("acaa85"))
			draw_line(p + Vector2(4, 10), p + Vector2(11, 8), Color("d4c299", 0.4), 1.0)
		"water":
			draw_rect(Rect2(p, Vector2(TILE, TILE)), Color("4a7e86"))
			var wave := sin(world_seconds * 1.4 + float(x) * 0.7 + float(y) * 0.8) * 2.0
			draw_line(p + Vector2(5, 9 + wave), p + Vector2(18, 9 + wave), Color("98bdb2", 0.50), 1.5)
			draw_line(p + Vector2(14, 23 - wave), p + Vector2(27, 23 - wave), Color("93b8a9", 0.38), 1.5)
	# Map grid remains subtle but supports exact tile-based designations.
	draw_rect(Rect2(p, Vector2(TILE, TILE)), Color(0.07, 0.19, 0.18, 0.12), false, 0.8)

func _draw_feature(x: int, y: int) -> void:
	var c: Dictionary = cells[y][x]
	var f: String = c["feature"]
	if f == "":
		return
	var p := Vector2(float(x * TILE), float(y * TILE))
	var center := p + Vector2(16, 16)
	match f:
		"tree":
			draw_circle(center + Vector2(4, 10), 14, Color(0.12, 0.21, 0.20, 0.27))
			draw_rect(Rect2(p + Vector2(13, 16), Vector2(7, 14)), Color("674b38"))
			draw_rect(Rect2(p + Vector2(15, 17), Vector2(2, 11)), Color("9e7650"))
			draw_circle(p + Vector2(10, 13), 10, Color("3c6853"))
			draw_circle(p + Vector2(23, 13), 11, Color("3d7457"))
			draw_circle(p + Vector2(17, 7), 12, Color("4b805c"))
			draw_circle(p + Vector2(12, 7), 4, Color("7aa377", 0.75))
			draw_circle(p + Vector2(23, 9), 3, Color("91b37b", 0.67))
		"rock":
			draw_ellipse_fake(center + Vector2(3, 10), 13, 7, Color(0.17, 0.20, 0.23, 0.22))
			draw_colored_polygon(PackedVector2Array([p + Vector2(3, 23), p + Vector2(10, 11), p + Vector2(23, 8), p + Vector2(30, 23), p + Vector2(24, 29), p + Vector2(8, 29)]), Color("8c9b98"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(10, 11), p + Vector2(23, 8), p + Vector2(19, 20), p + Vector2(6, 22)]), Color("b2bfad"))
			draw_line(p + Vector2(19, 20), p + Vector2(24, 29), Color("63777b"), 1.2)
		"bush":
			draw_ellipse_fake(center + Vector2(2, 9), 12, 5, Color(0.15, 0.20, 0.16, 0.3))
			draw_circle(p + Vector2(11, 19), 8, Color("3e7655"))
			draw_circle(p + Vector2(21, 16), 9, Color("4b845a"))
			draw_circle(p + Vector2(16, 11), 8, Color("609261"))
			for offset in [Vector2(11, 13), Vector2(20, 18), Vector2(16, 22), Vector2(22, 10)]:
				draw_circle(p + offset, 2.7, Color("cd6972"))
		"floor":
			_draw_floor(p)
		"wall":
			draw_rect(Rect2(p + Vector2(2, 4), Vector2(28, 27)), Color("56676a"))
			draw_rect(Rect2(p + Vector2(3, 3), Vector2(26, 23)), Color("a8aca0"))
			draw_rect(Rect2(p + Vector2(4, 5), Vector2(24, 5)), Color("c9c9b6"))
			draw_line(p + Vector2(4, 15), p + Vector2(28, 15), Color("647478"), 2.0)
			draw_line(p + Vector2(15, 15), p + Vector2(15, 27), Color("617273"), 2.0)
			draw_line(p + Vector2(10, 4), p + Vector2(10, 15), Color("788680"), 1.2)
		"bed":
			_draw_floor(p)
			draw_rect(Rect2(p + Vector2(5, 3), Vector2(23, 28)), Color("624b42"))
			draw_rect(Rect2(p + Vector2(8, 6), Vector2(17, 22)), Color("d4b5a0"))
			draw_rect(Rect2(p + Vector2(8, 15), Vector2(17, 13)), Color("7f9fbd"))
			draw_rect(Rect2(p + Vector2(9, 7), Vector2(15, 7)), Color("f3e5d3"))
			draw_line(p + Vector2(8, 17), p + Vector2(25, 17), Color("aac3cd"), 1.0)
		"farm":
			draw_rect(Rect2(p + Vector2(1, 1), Vector2(30, 30)), Color("65503b"))
			for i in range(3):
				draw_line(p + Vector2(6 + i * 9, 3), p + Vector2(6 + i * 9, 28), Color("95734d"), 3)
			var growth: float = c["growth"]
			if growth > 0.08:
				for i in range(3):
					for j in range(3):
						var q := p + Vector2(7 + i * 9, 8 + j * 8)
						var leaf := Color("b3c86d") if growth >= 1.0 else Color("76b66a")
						var size := 1.5 + growth * 3.5
						draw_circle(q, size, leaf)
						if growth > 0.65:
							draw_circle(q + Vector2(-2, 1), 2.0, Color("d8cf80"))
		"stockpile":
			_draw_floor(p)
			draw_rect(Rect2(p + Vector2(4, 9), Vector2(24, 19)), Color("9c7046"))
			draw_rect(Rect2(p + Vector2(4, 6), Vector2(24, 7)), Color("ca995c"))
			draw_line(p + Vector2(7, 12), p + Vector2(25, 26), Color("644b38"), 2.0)
			draw_line(p + Vector2(25, 12), p + Vector2(7, 26), Color("644b38"), 2.0)

func _draw_floor(p: Vector2) -> void:
	draw_rect(Rect2(p, Vector2(TILE, TILE)), Color("9a8061"))
	for y in range(1, 4):
		draw_line(p + Vector2(0, y * 8), p + Vector2(32, y * 8), Color("6d5948", 0.75), 1.1)
	for x in range(2):
		draw_line(p + Vector2(10 + x * 16, 1), p + Vector2(10 + x * 16, 8), Color("6d5948", 0.65), 1.0)

func draw_ellipse_fake(center: Vector2, rx: float, ry: float, fill: Color) -> void:
	# Polygon helper for small soft shadows.
	var points := PackedVector2Array()
	for i in range(13):
		var theta := TAU * float(i) / 12.0
		points.append(center + Vector2(cos(theta) * rx, sin(theta) * ry))
	draw_colored_polygon(points, fill)

func _draw_camp_fire() -> void:
	var p := Vector2(24 * TILE + 13, 21 * TILE + 12)
	draw_ellipse_fake(p + Vector2(0, 6), 15, 8, Color("394941"))
	draw_line(p + Vector2(-9, 7), p + Vector2(10, -2), Color("735744"), 5)
	draw_line(p + Vector2(-11, -1), p + Vector2(9, 8), Color("7c5d44"), 5)
	var wobble := sin(world_seconds * 6.0) * 2.0
	draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 5), p + Vector2(-1, -10 + wobble), p + Vector2(5, -3), p + Vector2(8, 5)]), Color("eca75a"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-2, 5), p + Vector2(2, -3 + wobble), p + Vector2(5, 5)]), Color("f9d48c"))

func _draw_lamplight(center: Vector2, radius: float) -> void:
	# Light area is drawn as concentric translucent circles after the night wash.
	for i in range(6, 0, -1):
		var f := float(i) / 6.0
		draw_circle(center, radius * f, Color(0.87, 0.63, 0.29, 0.012 * (1.0 - f)))

func _draw_job(j: Dictionary) -> void:
	var p: Vector2i = j["at"]
	var origin := Vector2(p * TILE)
	var is_gather: bool = j["kind"] in ["chop", "mine", "pick", "farm_harvest"]
	var tint := Color("eec57e") if is_gather else Color("8dcad7")
	draw_rect(Rect2(origin + Vector2(2, 2), Vector2(28, 28)), Color(tint.r, tint.g, tint.b, 0.18), true)
	draw_rect(Rect2(origin + Vector2(2, 2), Vector2(28, 28)), tint, false, 1.7)
	if not is_gather:
		match j["kind"]:
			"wall":
				draw_rect(Rect2(origin + Vector2(7, 8), Vector2(18, 17)), Color("a9c8ca", 0.32))
			"bed":
				draw_rect(Rect2(origin + Vector2(9, 5), Vector2(15, 23)), Color("d4a5c4", 0.35))
	if float(j["progress"]) > 0.0:
		draw_rect(Rect2(origin + Vector2(3, 28), Vector2(26 * minf(1.0, float(j["progress"])), 3)), Color("f6e3a0"))

func _draw_colonist(a: Dictionary) -> void:
	var p: Vector2 = a["pos"] * TILE
	var bob := sin(world_seconds * 8.2 + float(a["id"])) * 1.1 if a["state"].begins_with("이동") else 0.0
	if int(a["id"]) == selected_id:
		draw_arc(p + Vector2(0, 6), 17, 0.0, TAU, 36, Color("f4df93"), 2.7)
	draw_ellipse_fake(p + Vector2(0, 10), 11, 4, Color(0.12, 0.18, 0.17, 0.3))
	# Hands, boots, torso, head, hair: small readable silhouette.
	draw_rect(Rect2(p + Vector2(-7, 1 + bob), Vector2(5, 9)), Color("343b3c"))
	draw_rect(Rect2(p + Vector2(2, 1 + bob), Vector2(5, 9)), Color("343b3c"))
	draw_rect(Rect2(p + Vector2(-8, -9 + bob), Vector2(16, 14)), a["shirt"])
	draw_circle(p + Vector2(-9, -3 + bob), 3.0, Color("e9bb91"))
	draw_circle(p + Vector2(9, -3 + bob), 3.0, Color("e9bb91"))
	draw_circle(p + Vector2(0, -13 + bob), 7.3, Color("efc59d"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -13 + bob), p + Vector2(-6, -20 + bob), p + Vector2(4, -21 + bob), p + Vector2(7, -17 + bob), p + Vector2(5, -13 + bob)]), a["hair"])
	draw_circle(p + Vector2(float(a["facing"]) * 2.2, -13 + bob), 1.1, Color("514a44"))
	if float(a["hp"]) < 100.0:
		draw_rect(Rect2(p + Vector2(-12, -31), Vector2(24, 3)), Color("523b3c"))
		draw_rect(Rect2(p + Vector2(-12, -31), Vector2(24 * clampf(float(a["hp"]) / 100.0, 0.0, 1.0), 3)), Color("ce8072"))
	draw_string(FONT, p + Vector2(-20, -24), str(a["name"]), HORIZONTAL_ALIGNMENT_CENTER, 40, 12, Color("fffae9"))

func _draw_raider(r: Dictionary) -> void:
	var p: Vector2 = r["pos"] * TILE
	draw_ellipse_fake(p + Vector2(1, 9), 13, 5, Color(0.18, 0.13, 0.16, 0.35))
	draw_rect(Rect2(p + Vector2(-7, -8), Vector2(14, 20)), Color("8e4d4e"))
	draw_circle(p + Vector2(0, -14), 7, Color("d08e79"))
	draw_rect(Rect2(p + Vector2(-7, -21), Vector2(14, 6)), Color("4e343d"))
	draw_line(p + Vector2(8, -2), p + Vector2(17, -12), Color("d5d1b5"), 2.7)
	draw_rect(Rect2(p + Vector2(-12, -33), Vector2(24, 4)), Color("46363d"))
	draw_rect(Rect2(p + Vector2(-12, -33), Vector2(24 * clampf(float(r["hp"]) / 90.0, 0.0, 1.0), 4)), Color("e87d78"))

# ─────────────────────────── PLAYER INTERFACE ───────────────────────────
func _style_panel(bg: Color, line: Color, radius: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = line
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	return sb

func _create_panel() -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _style_panel(Color("18272cf2"), Color("516868"), 12))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(panel)
	return panel

func _label(value: String, font_size: int = 15, color: Color = Color("e5e8da")) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _button(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(0, 36)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color("e4eadf"))
	b.add_theme_stylebox_override("normal", _style_panel(Color("2b3f45"), Color("45646a"), 7))
	b.add_theme_stylebox_override("hover", _style_panel(Color("41605d"), Color("9abf9b"), 7))
	b.add_theme_stylebox_override("pressed", _style_panel(Color("5d7566"), Color("b0d3a6"), 7))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b

func _create_ui() -> void:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 15
	ui.theme = theme
	top_panel = _create_panel()
	left_panel = _create_panel()
	right_panel = _create_panel()
	bottom_panel = _create_panel()
	var top_box := HBoxContainer.new()
	top_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top_box.add_theme_constant_override("separation", 16)
	top_box.offset_left = 18
	top_box.offset_right = -16
	top_box.offset_top = 11
	top_panel.add_child(top_box)
	var brand := _label("변방의 불씨", 21, Color("e7d4a6"))
	brand.custom_minimum_size.x = 155
	top_box.add_child(brand)
	top_stats = _label("", 17, Color("dce8d9"))
	top_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_box.add_child(top_stats)
	time_text = _label("", 15, Color("c1d0c9"))
	time_text.custom_minimum_size.x = 132
	top_box.add_child(time_text)
	for option in [0, 1, 2, 4]:
		var title := "⏸" if option == 0 else "%d×" % option
		var b := _button(title)
		b.custom_minimum_size = Vector2(47, 36)
		b.pressed.connect(_set_speed.bind(option))
		top_box.add_child(b)
		speed_buttons[option] = b
	var left_pad := MarginContainer.new()
	left_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	left_pad.add_theme_constant_override("margin_left", 13)
	left_pad.add_theme_constant_override("margin_top", 15)
	left_pad.add_theme_constant_override("margin_right", 13)
	left_pad.add_theme_constant_override("margin_bottom", 10)
	left_panel.add_child(left_pad)
	var left_box := VBoxContainer.new()
	left_box.add_theme_constant_override("separation", 7)
	left_pad.add_child(left_box)
	left_box.add_child(_label("작업 지시", 20, Color("eed7a7")))
	left_box.add_child(_label("드래그로 여러 칸 지정 가능", 12, Color("8fa9a4")))
	var tools := [
		["select", "V", "선택 / 주민 정보"],
		["chop", "C", "나무 벌목  +7 목재"],
		["mine", "M", "바위 채굴  +6 석재"],
		["pick", "H", "열매 채집  +9 식량"],
		["wall", "1", "돌벽 건설  석재 3"],
		["floor", "2", "나무 바닥  목재 1"],
		["bed", "3", "침대 제작  목재 5"],
		["farm", "4", "농경지  무료"],
		["cancel", "X", "작업 취소"]
	]
	for t in tools:
		var mode: String = t[0]
		var b := _button("[%s]  %s" % [t[1], t[2]])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_set_tool.bind(mode))
		left_box.add_child(b)
		tool_buttons[mode] = b
	var flexible_gap := Control.new()
	flexible_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_box.add_child(flexible_gap)
	left_box.add_child(_label("지시한 작업을 주민들이\n자동으로 수행합니다.", 12, Color("a7bcb4")))
	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 6)
	left_box.add_child(util_row)
	var save_btn := _button("저장 F5")
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.pressed.connect(_save_game)
	util_row.add_child(save_btn)
	var load_btn := _button("불러오기 F9")
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_btn.pressed.connect(_load_game)
	util_row.add_child(load_btn)
	var help_btn := _button("게임 방법  ?")
	help_btn.pressed.connect(func(): _show_splash("변방의 불씨", _help_text(), false))
	left_box.add_child(help_btn)

	var right_pad := MarginContainer.new()
	right_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	right_pad.add_theme_constant_override("margin_left", 17)
	right_pad.add_theme_constant_override("margin_right", 17)
	right_pad.add_theme_constant_override("margin_top", 18)
	right_pad.add_theme_constant_override("margin_bottom", 13)
	right_panel.add_child(right_pad)
	var right_box := VBoxContainer.new()
	right_box.add_theme_constant_override("separation", 12)
	right_pad.add_child(right_box)
	right_box.add_child(_label("정착지 현황", 20, Color("eed7a7")))
	summary_text = _label("", 14, Color("d0e0d6"))
	right_box.add_child(summary_text)
	right_box.add_child(HSeparator.new())
	right_box.add_child(_label("선택한 정착민", 18, Color("eed7a7")))
	colonist_text = _label("", 14, Color("d0ded8"))
	colonist_text.custom_minimum_size.y = 145
	right_box.add_child(colonist_text)
	right_box.add_child(HSeparator.new())
	right_box.add_child(_label("생존 목표", 18, Color("eed7a7")))
	goal_text = _label("", 14, Color("d4dfcf"))
	goal_text.custom_minimum_size.y = 145
	right_box.add_child(goal_text)
	right_box.add_child(HSeparator.new())
	right_box.add_child(_label("정착지 기록", 18, Color("eed7a7")))
	log_text = _label("", 12, Color("b8cfc6"))
	log_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_box.add_child(log_text)

	var bottom_box := HBoxContainer.new()
	bottom_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bottom_box.offset_left = 15
	bottom_box.offset_right = -15
	bottom_box.offset_top = 10
	bottom_panel.add_child(bottom_box)
	hint_text = _label("", 13, Color("cad9cc"))
	hint_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_box.add_child(hint_text)
	bottom_box.add_child(_label("휠: 확대/축소   우클릭 드래그: 이동   SPACE: 일시정지", 12, Color("93b1ac")))

	toast_label = _label("", 17, Color("ffe6ac"))
	toast_label.add_theme_stylebox_override("normal", _style_panel(Color("24373c"), Color("a4a36f"), 9))
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.visible = false
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(toast_label)

	splash_panel = _create_panel()
	splash_panel.add_theme_stylebox_override("panel", _style_panel(Color("1a2a2c"), Color("c1a577"), 16))
	var splash_pad := MarginContainer.new()
	splash_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		splash_pad.add_theme_constant_override("margin_" + side, 36)
	splash_pad.add_theme_constant_override("margin_top", 28)
	splash_pad.add_theme_constant_override("margin_bottom", 30)
	splash_panel.add_child(splash_pad)
	var splash_col := VBoxContainer.new()
	splash_col.add_theme_constant_override("separation", 17)
	splash_pad.add_child(splash_col)
	var splash_title := _label("", 29, Color("eed8a8"))
	splash_title.name = "SplashTitle"
	splash_col.add_child(splash_title)
	var splash_body := _label("", 16, Color("dae4d9"))
	splash_body.name = "SplashBody"
	splash_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	splash_col.add_child(splash_body)
	var splash_go := _button("정착 시작  ▶")
	splash_go.name = "SplashGo"
	splash_go.custom_minimum_size.y = 48
	splash_go.pressed.connect(_close_splash)
	splash_col.add_child(splash_go)
	_set_tool("select")
	_show_splash("변방의 불씨", _help_text(), false)

func _help_text() -> String:
	return """작은 식민지의 첫 사흘을 버티고, 새로운 정착지를 만들어 보세요.

① [C]로 나무에 벌목 명령을 내려 목재를 모읍니다.
② [M] 채굴, [H] 채집으로 석재와 식량을 확보합니다.
③ [3] 침대를 늘리고, [4] 농경지를 만들어 식량을 키웁니다.
④ [1] 돌벽으로 방어하고 약탈자의 습격을 버텨 보세요.

주민들은 알아서 이동하며, 작업하고, 먹고, 쉬고, 싸웁니다.
왼쪽 도구를 선택한 뒤 맵을 클릭하거나 드래그하세요.
마우스 휠로 확대하고 우클릭 드래그로 지도를 움직입니다.

SPACE: 일시정지   |   1·2·3·4: 건설   |   F5/F9: 저장/불러오기
목표: 나무 21개 수집 + 침대 4개 + 농경지 6칸 + 4일 생존"""

func _show_splash(title: String, body: String, restart: bool) -> void:
	splash_visible = true
	speed = 0
	splash_panel.visible = true
	var col: VBoxContainer = splash_panel.get_child(0).get_child(0)
	col.get_node("SplashTitle").text = title
	col.get_node("SplashBody").text = body
	col.get_node("SplashGo").text = "새 정착지 만들기" if restart else "정착 시작  ▶"
	splash_panel.set_meta("restart", restart)
	_layout_ui()

func _close_splash() -> void:
	if bool(splash_panel.get_meta("restart", false)):
		seed_value = rng.randi()
		_new_world()
		logs.clear()
		_log("새로운 계곡에서 다시 시작했다.")
	splash_panel.visible = false
	splash_visible = false
	speed = 1
	_update_ui()

func _set_tool(mode: String) -> void:
	chosen_tool = mode
	for key in tool_buttons:
		var b: Button = tool_buttons[key]
		b.modulate = Color("f4e0a4") if key == mode else Color.WHITE
	_update_ui()

func _set_speed(new_speed: int) -> void:
	if splash_visible or game_over:
		return
	speed = new_speed
	_update_ui()

func _layout_ui() -> void:
	if top_panel == null:
		return
	var s := get_viewport_rect().size
	top_panel.position = Vector2(12, 9)
	top_panel.size = Vector2(s.x - 24, 59)
	left_panel.position = Vector2(12, 80)
	left_panel.size = Vector2(242, maxf(520.0, s.y - 143))
	right_panel.position = Vector2(s.x - 304, 80)
	right_panel.size = Vector2(292, maxf(530.0, s.y - 143))
	bottom_panel.position = Vector2(12, s.y - 54)
	bottom_panel.size = Vector2(s.x - 24, 43)
	toast_label.position = Vector2(s.x * 0.5 - 250, 75)
	toast_label.size = Vector2(500, 40)
	splash_panel.size = Vector2(minf(665, s.x - 100), minf(515, s.y - 100))
	splash_panel.position = (s - splash_panel.size) * 0.5

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_layout_ui()

func _update_ui() -> void:
	if top_stats == null:
		return
	top_stats.text = "목재  %d    석재  %d    식량  %d    주민  %d" % [stock["wood"], stock["stone"], stock["food"], colonists.size()]
	var hour := int(floorf(game_time))
	var minute := int((game_time - float(hour)) * 60.0)
	time_text.text = "%d일차  %02d:%02d" % [game_day, hour, minute]
	for value in speed_buttons:
		var b: Button = speed_buttons[value]
		b.modulate = Color("f5db91") if speed == value else Color.WHITE
	summary_text.text = "작업 대기: %d건\n침대: %d개   농경지: %d칸\n적대자: %d명\n현재 속도: %s" % [jobs.size(), total_built_beds, total_farms, raiders.size(), "일시정지" if speed == 0 else "%d배" % speed]
	var a := _selected_colonist()
	if a.is_empty():
		colonist_text.text = "주민을 클릭하면\n체력, 식사, 피로, 작업\n상태를 확인할 수 있습니다."
	else:
		colonist_text.text = "%s\n체력   %s\n포만감  %s\n활력   %s\n기분   %s\n상태   %s" % [a["name"], _bar(a["hp"]), _bar(a["hunger"]), _bar(a["energy"]), _bar(a["mood"]), a["state"]]
	goal_text.text = "%s  목재 채집  %d / 21\n%s  침대 총 4개  %d / 4\n%s  농경지 6칸  %d / 6\n%s  4일차 도달  %d / 4\n%s  습격 격퇴" % ["✓" if total_harvest_wood >= 21 else "□", mini(total_harvest_wood, 21), "✓" if total_built_beds >= 4 else "□", mini(total_built_beds, 4), "✓" if total_farms >= 6 else "□", mini(total_farms, 6), "✓" if game_day >= 4 else "□", mini(game_day, 4), "✓" if raid_survived >= 1 else "□"]
	log_text.text = "\n".join(logs)
	hint_text.text = "선택 도구: %s   |   작업 %d개 대기  |  %s" % [TOOL_NAMES[chosen_tool], jobs.size(), "습격 경보!" if not raiders.is_empty() else "정착지를 확장하세요"]
	if not won and game_day >= 4 and total_harvest_wood >= 21 and total_built_beds >= 4 and total_farms >= 6 and raid_survived >= 1:
		won = true
		_toast("목표 달성! 변방의 불씨가 마침내 정착지가 되었습니다.", 7.0)
		_log("모든 생존 목표 달성! 자유롭게 더 확장할 수 있다.")

func _bar(value: float) -> String:
	var amount := clampi(int(roundf(value / 12.5)), 0, 8)
	return "■".repeat(amount) + "·".repeat(8 - amount) + "  %d" % int(value)

func _selected_colonist() -> Dictionary:
	for a in colonists:
		if int(a["id"]) == selected_id:
			return a
	return {}

func _log(msg: String) -> void:
	logs.push_front("· " + msg)
	if logs.size() > 7:
		logs.resize(7)

func _toast(msg: String, seconds: float = 4.0) -> void:
	if toast_label == null:
		return
	toast_label.text = msg
	toast_label.visible = true
	toast_timer = seconds

func _map_click(mouse: Vector2) -> void:
	var location := Vector2i(floori(mouse.x / TILE), floori(mouse.y / TILE))
	if chosen_tool == "select":
		selected_id = -1
		for a in colonists:
			if a["pos"].distance_to(mouse / TILE) < 0.52:
				selected_id = int(a["id"])
				break
		_update_ui()
	else:
		_zone_order(chosen_tool, location)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			painting = false
		if not event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			panning = false
	if not (event is InputEventKey):
		return
	if not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_V: _set_tool("select")
		KEY_C: _set_tool("chop")
		KEY_M: _set_tool("mine")
		KEY_H: _set_tool("pick")
		KEY_1: _set_tool("wall")
		KEY_2: _set_tool("floor")
		KEY_3: _set_tool("bed")
		KEY_4: _set_tool("farm")
		KEY_X: _set_tool("cancel")
		KEY_F5: _save_game()
		KEY_F9: _load_game()
		KEY_SPACE:
			if not splash_visible:
				speed = 1 if speed == 0 else 0
				_update_ui()
		KEY_ESCAPE:
			if splash_visible:
				_close_splash()
			else:
				_show_splash("변방의 불씨", _help_text(), false)

func _unhandled_input(event: InputEvent) -> void:
	if splash_visible:
		return
	if event is InputEventMouseMotion:
		if panning:
			cam.position -= event.relative / cam.zoom
			cam.position.x = clampf(cam.position.x, 190, W * TILE - 190)
			cam.position.y = clampf(cam.position.y, 140, H * TILE - 140)
		var screen: Vector2 = event.position
		if _in_game_area(screen):
			var world := get_global_mouse_position()
			hovering_cell = Vector2i(floori(world.x / TILE), floori(world.y / TILE))
			if painting and chosen_tool != "select":
				_zone_order(chosen_tool, hovering_cell)
		else:
			hovering_cell = Vector2i(-1, -1)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			panning = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and _in_game_area(event.position):
				painting = true
				last_painted = Vector2i(-999, -999)
				_map_click(get_global_mouse_position())
			elif not event.pressed:
				painting = false
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if _in_game_area(event.position):
				var zoom := 1.10 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.10
				cam.zoom = Vector2.ONE * clampf(cam.zoom.x * zoom, 0.62, 1.75)

func _in_game_area(screen: Vector2) -> bool:
	var s := get_viewport_rect().size
	return screen.y > 76 and screen.y < s.y - 58 and screen.x > 260 and screen.x < s.x - 312

# ───────────────────────── SAVE / RESTART ─────────────────────────────
func _save_game() -> void:
	var worker_data := []
	for a in colonists:
		worker_data.append({"name": a["name"], "id": a["id"], "x": a["pos"].x, "y": a["pos"].y, "hp": a["hp"], "hunger": a["hunger"], "energy": a["energy"], "mood": a["mood"]})
	var job_data := []
	for j in jobs:
		job_data.append({"kind": j["kind"], "x": j["at"].x, "y": j["at"].y})
	var raid_data := []
	for r in raiders:
		raid_data.append({"x": r["pos"].x, "y": r["pos"].y, "hp": r["hp"]})
	var save := {"version": 1, "seed": seed_value, "cells": cells, "workers": worker_data, "jobs": job_data, "raiders": raid_data, "stock": stock, "day": game_day, "time": game_time, "world_seconds": world_seconds, "raid_cooldown": raid_cooldown, "arrival_cooldown": arrival_cooldown, "wood_gathered": total_harvest_wood, "beds": total_built_beds, "farms": total_farms, "raids": raid_survived}
	var f := FileAccess.open("user://ember_colony_save.json", FileAccess.WRITE)
	if f == null:
		_toast("저장 실패: 파일을 열 수 없습니다.")
		return
	f.store_string(JSON.stringify(save))
	f.close()
	_toast("정착지를 저장했습니다. (F9로 불러오기)")

func _load_game() -> void:
	if not FileAccess.file_exists("user://ember_colony_save.json"):
		_toast("저장된 게임이 없습니다. F5로 저장하세요.")
		return
	var f := FileAccess.open("user://ember_colony_save.json", FileAccess.READ)
	if f == null:
		_toast("세이브 파일을 읽지 못했습니다.")
		return
	var contents := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(contents)
	if not (parsed is Dictionary) or int(parsed.get("version", 0)) != 1:
		_toast("저장 파일 형식이 올바르지 않습니다.")
		return
	seed_value = int(parsed["seed"])
	_new_world()
	var loaded_cells: Array = parsed["cells"]
	if loaded_cells.size() != H:
		_toast("지도 데이터가 손상되었습니다.")
		return
	cells = loaded_cells
	_setup_pathfinding()
	stock = parsed["stock"]
	game_day = int(parsed["day"])
	game_time = float(parsed["time"])
	world_seconds = float(parsed["world_seconds"])
	raid_cooldown = float(parsed["raid_cooldown"])
	arrival_cooldown = float(parsed["arrival_cooldown"])
	total_harvest_wood = int(parsed["wood_gathered"])
	total_built_beds = int(parsed["beds"])
	total_farms = int(parsed["farms"])
	raid_survived = int(parsed["raids"])
	colonists.clear()
	next_id = 1
	for a_data in parsed["workers"]:
		var pos := Vector2(float(a_data["x"]), float(a_data["y"]))
		_add_colonist(Vector2i(floori(pos.x), floori(pos.y)))
		var a: Dictionary = colonists.back()
		a["id"] = int(a_data["id"])
		a["name"] = a_data["name"]
		a["pos"] = pos
		a["hp"] = float(a_data["hp"])
		a["hunger"] = float(a_data["hunger"])
		a["energy"] = float(a_data["energy"])
		a["mood"] = float(a_data["mood"])
		next_id = maxi(next_id, int(a["id"]) + 1)
	jobs.clear()
	next_job_id = 1
	for j_data in parsed["jobs"]:
		_add_job(j_data["kind"], Vector2i(int(j_data["x"]), int(j_data["y"])))
	raiders.clear()
	for r_data in parsed["raiders"]:
		raiders.append({"pos": Vector2(float(r_data["x"]), float(r_data["y"])), "hp": float(r_data["hp"]), "cooldown": 0.0})
	logs.clear()
	_log("저장한 정착지를 불러왔습니다.")
	selected_id = -1
	won = false
	game_over = false
	splash_visible = false
	splash_panel.visible = false
	speed = 1
	_toast("불러오기 완료. 정착민들이 다시 작업을 시작합니다.")
	_update_ui()

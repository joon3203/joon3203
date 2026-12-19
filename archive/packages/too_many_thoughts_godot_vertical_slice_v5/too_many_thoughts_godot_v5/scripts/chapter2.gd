extends Node2D

const BulletScene := preload("res://scenes/Bullet.tscn")

@onready var player = $Player
@onready var ally = $Ally
@onready var hud = $HUD
@onready var camera: Camera2D = $Player/Camera2D
@onready var house_sequence: CanvasLayer = $HouseSequence
@onready var house_text: Label = $HouseSequence/Panel/SceneText
@onready var house_prompt: Label = $HouseSequence/Panel/AdvanceHint

var shake := 0.0
var inspecting_house := false
var house_checked := false
var house_step := 0

const HOUSE_MIN_X := 268.0
const HOUSE_MAX_X := 442.0

var house_lines := [
	"문을 밀자 눅눅한 흙냄새와 화약 냄새가 섞여 들어온다.",
	"방 안. 어린 북한군 병사가 마을 노인에게 소총을 겨누고 있다.",
	"소년의 총구가 흔들린다. 손가락은 방아쇠 위에서 굳어 있다.",
	"밖에서 누군가 고함친다.  \"뭐 하고 있나!\"",
	"소년은 이를 악물지만 끝내 쏘지 못한다. 잠깐 주인공과 눈이 마주친다.",
	"곧 총성이 터지고 벽의 흙이 튄다. 소년은 뒷문으로 달아난다.",
	"박 상병  ·  ...애새끼였네.\n주인공은 아무 말도 하지 않는다."
]

func _ready() -> void:
	player.shot.connect(_spawn_bullet)
	player.hp_changed.connect(hud.set_hp)
	player.ammo_changed.connect(hud.set_ammo)
	player.died.connect(_on_player_died)
	player.reload_started.connect(_on_reload_started)
	ally.shot.connect(_spawn_bullet)
	ally.line_spoken.connect(_on_line_spoken)
	hud.set_hp(player.hp, player.max_hp)
	hud.set_ammo(player.ammo, player.reserve_ammo)
	house_sequence.visible = false
	_start_scene()

func _process(delta: float) -> void:
	if inspecting_house:
		if Input.is_action_just_pressed("interact"):
			_advance_house_sequence()
		return

	if Input.is_action_just_pressed("request_ammo"):
		ally.request_ammo()
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()

	_update_house_interaction()

	shake = maxf(0.0, shake - delta * 10.0)
	if shake > 0.0:
		camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	else:
		camera.offset = camera.offset.lerp(Vector2.ZERO, minf(delta * 12.0, 1.0))

func _update_house_interaction() -> void:
	if house_checked:
		hud.hide_hint()
		return
	var near_house := player.global_position.x >= HOUSE_MIN_X and player.global_position.x <= HOUSE_MAX_X
	if near_house:
		hud.show_hint("E  ·  민가 확인")
		if Input.is_action_just_pressed("interact"):
			_begin_house_sequence()
	else:
		hud.hide_hint()

func _begin_house_sequence() -> void:
	inspecting_house = true
	house_step = 0
	hud.hide_hint()
	player.velocity = Vector2.ZERO
	ally.velocity = Vector2.ZERO
	player.set_physics_process(false)
	ally.set_physics_process(false)
	house_sequence.visible = true
	house_text.text = house_lines[house_step]
	house_prompt.text = "E  ·  계속"

func _advance_house_sequence() -> void:
	house_step += 1
	if house_step >= house_lines.size():
		_end_house_sequence()
		return
	house_text.text = house_lines[house_step]
	if house_step == house_lines.size() - 1:
		house_prompt.text = "E  ·  밖으로 나가기"

func _end_house_sequence() -> void:
	house_sequence.visible = false
	inspecting_house = false
	house_checked = true
	player.set_physics_process(true)
	ally.set_physics_process(true)
	player.global_position.x = maxf(player.global_position.x, 455.0)
	ally.global_position.x = minf(player.global_position.x - 46.0, ally.global_position.x)
	hud.show_subtitle("정 이병  ·  아까 걔... 나보다 어려 보이던데.", 3.0)

func _start_scene() -> void:
	await get_tree().create_timer(0.25).timeout
	hud.show_title("2장  ·  사람", 2.8)
	await get_tree().create_timer(1.2).timeout
	hud.show_subtitle("박 상병  ·  마을이 너무 조용한데.", 2.6)
	await get_tree().create_timer(3.0).timeout
	hud.show_subtitle("박 상병  ·  총구 내려놓진 말고. 민가부터 확인하자.", 3.0)

func _spawn_bullet(origin: Vector2, direction: Vector2, team: int) -> void:
	var b = BulletScene.instantiate()
	$Bullets.add_child(b)
	b.global_position = origin
	b.setup(direction, team)
	$Gunshot.pitch_scale = randf_range(0.94, 1.06)
	$Gunshot.play()
	shake = 3.2 if team == 0 else 1.4

func _on_line_spoken(text: String) -> void:
	hud.show_subtitle("박 상병  ·  " + text, 1.8)

func _on_player_died() -> void:
	hud.show_death()

func _on_reload_started() -> void:
	$ReloadSound.pitch_scale = randf_range(0.96, 1.04)
	$ReloadSound.play()

func _on_wind_finished() -> void:
	$Wind.play()

extends Node2D

const BulletScene := preload("res://scenes/Bullet.tscn")

@onready var player = $Player
@onready var ally = $Ally
@onready var hud = $HUD
@onready var camera: Camera2D = $Player/Camera2D

var started := false
var intro_done := false
var shake := 0.0

func _ready() -> void:
	player.shot.connect(_spawn_bullet)
	player.hp_changed.connect(hud.set_hp)
	player.ammo_changed.connect(hud.set_ammo)
	player.died.connect(_on_player_died)
	player.reload_started.connect(_on_reload_started)
	ally.shot.connect(_spawn_bullet)
	ally.line_spoken.connect(_on_line_spoken)
	for e in get_tree().get_nodes_in_group("enemy"):
		e.shot.connect(_spawn_bullet)
	# sync initial values because signals may have fired before connection
	hud.set_hp(player.hp, player.max_hp)
	hud.set_ammo(player.ammo, player.reserve_ammo)
	_start_intro()

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("request_ammo"):
		ally.request_ammo()
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
	shake = maxf(0.0, shake - delta * 10.0)
	if shake > 0.0:
		camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	else:
		camera.offset = camera.offset.lerp(Vector2.ZERO, minf(delta*12.0,1.0))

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

func _start_intro() -> void:
	await get_tree().create_timer(0.4).timeout
	hud.show_title("1950년 6월  ·  서울 남쪽", 3.0)
	await get_tree().create_timer(1.0).timeout
	hud.show_subtitle("박 상병  ·  야. 정신 똑바로 차려. 남쪽으로 빠진다.", 2.8)
	await get_tree().create_timer(3.1).timeout
	hud.show_subtitle("박 상병  ·  탄 떨어지면 Q 눌러. 가까이 있으면 내가 던져줄게.", 3.0)
	intro_done = true

func _on_reload_started() -> void:
	$ReloadSound.pitch_scale = randf_range(0.96, 1.04)
	$ReloadSound.play()

func _on_wind_finished() -> void:
	$Wind.play()

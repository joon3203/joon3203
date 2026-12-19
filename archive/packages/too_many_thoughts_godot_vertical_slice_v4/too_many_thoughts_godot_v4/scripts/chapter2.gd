extends Node2D

const BulletScene := preload("res://scenes/Bullet.tscn")

@onready var player = $Player
@onready var ally = $Ally
@onready var hud = $HUD
@onready var camera: Camera2D = $Player/Camera2D
var shake := 0.0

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
	_start_scene()

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("request_ammo"):
		ally.request_ammo()
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
	shake = maxf(0.0, shake - delta * 10.0)
	if shake > 0.0:
		camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	else:
		camera.offset = camera.offset.lerp(Vector2.ZERO, minf(delta * 12.0, 1.0))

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

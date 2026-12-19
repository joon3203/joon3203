extends CharacterBody2D

signal shot(origin: Vector2, direction: Vector2, owner_team: int)
signal hp_changed(current: int, maximum: int)
signal ammo_changed(current: int, reserve: int)
signal died
signal reload_started

@export var speed := 150.0
@export var acceleration := 1100.0
@export var air_acceleration := 700.0
@export var jump_velocity := -360.0
@export var max_hp := 5
@export var magazine_size := 8
@export var reserve_ammo := 24
@export var fire_interval := 0.18

var hp := 5
var ammo := 8
var facing := 1.0
var coyote_time := 0.0
var jump_buffer := 0.0
var fire_cooldown := 0.0
var reload_timer := 0.0
var hit_flash := 0.0
var walk_phase := 0.0
var dead := false

const COYOTE_MAX := 0.12
const JUMP_BUFFER_MAX := 0.12
const RELOAD_TIME := 0.75

func _ready() -> void:
	hp = max_hp
	ammo = magazine_size
	queue_redraw()
	hp_changed.emit(hp, max_hp)
	ammo_changed.emit(ammo, reserve_ammo)

func _physics_process(delta: float) -> void:
	if dead:
		velocity.y += 1200.0 * delta
		move_and_slide()
		return

	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	hit_flash = maxf(0.0, hit_flash - delta)
	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			_finish_reload()

	if is_on_floor():
		coyote_time = COYOTE_MAX
	else:
		coyote_time = maxf(0.0, coyote_time - delta)
		velocity.y += 1200.0 * delta

	if Input.is_action_just_pressed("jump"):
		jump_buffer = JUMP_BUFFER_MAX
	else:
		jump_buffer = maxf(0.0, jump_buffer - delta)

	if jump_buffer > 0.0 and coyote_time > 0.0:
		velocity.y = jump_velocity
		jump_buffer = 0.0
		coyote_time = 0.0

	if Input.is_action_just_released("jump") and velocity.y < -110.0:
		velocity.y *= 0.48

	var axis := Input.get_axis("move_left", "move_right")
	if absf(axis) > 0.01:
		facing = signf(axis)
	var target := axis * speed
	var accel := acceleration if is_on_floor() else air_acceleration
	velocity.x = move_toward(velocity.x, target, accel * delta)
	if absf(axis) < 0.01 and is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)

	if absf(velocity.x) > 5.0 and is_on_floor():
		walk_phase += delta * 12.0

	if Input.is_action_pressed("shoot"):
		_try_shoot()
	if Input.is_action_just_pressed("reload"):
		_start_reload()

	move_and_slide()
	queue_redraw()

func _try_shoot() -> void:
	if fire_cooldown > 0.0 or reload_timer > 0.0:
		return
	if ammo <= 0:
		_start_reload()
		return
	ammo -= 1
	fire_cooldown = fire_interval
	var aim := (get_global_mouse_position() - global_position).normalized()
	if aim.length() < 0.1:
		aim = Vector2(facing, 0.0)
	facing = 1.0 if aim.x >= 0.0 else -1.0
	var muzzle := global_position + Vector2(15.0 * facing, -9.0)
	shot.emit(muzzle, aim, 0)
	velocity.x -= aim.x * 18.0
	ammo_changed.emit(ammo, reserve_ammo)
	queue_redraw()

func _start_reload() -> void:
	if reload_timer > 0.0 or ammo >= magazine_size or reserve_ammo <= 0:
		return
	reload_timer = RELOAD_TIME
	reload_started.emit()

func _finish_reload() -> void:
	var needed := magazine_size - ammo
	var loaded := mini(needed, reserve_ammo)
	ammo += loaded
	reserve_ammo -= loaded
	ammo_changed.emit(ammo, reserve_ammo)

func add_ammo(amount: int) -> void:
	reserve_ammo += amount
	ammo_changed.emit(ammo, reserve_ammo)

func take_damage(amount: int, impulse := Vector2.ZERO) -> void:
	if dead:
		return
	hp -= amount
	velocity += impulse
	hit_flash = 0.12
	hp_changed.emit(maxi(hp, 0), max_hp)
	queue_redraw()
	if hp <= 0:
		dead = true
		died.emit()

func _draw() -> void:
	var flash := hit_flash > 0.0
	var body_col := Color("fff0d1") if flash else Color("57614d")
	var uniform := Color("c9d2b0") if flash else Color("4b5848")
	var skin := Color("ffd8b1") if flash else Color("c9a17d")
	var dark := Color("1e2724")
	var bob := sin(walk_phase) * 1.0 if is_on_floor() else -1.0
	var leg := sin(walk_phase) * 3.0 if absf(velocity.x) > 5.0 and is_on_floor() else 0.0

	# shadow
	_draw_flat_ellipse(Vector2(0, 17), Vector2(10, 3), Color(0,0,0,0.28))
	# legs
	draw_rect(Rect2(-7, 6 + bob, 5, 13 + leg), dark)
	draw_rect(Rect2(2, 6 + bob, 5, 13 - leg), dark)
	# torso + pack
	draw_rect(Rect2(-9, -10 + bob, 18, 18), uniform)
	draw_rect(Rect2(-13 if facing > 0 else 8, -8 + bob, 6, 13), Color("303b32"))
	# head / helmet
	draw_rect(Rect2(-5, -17 + bob, 10, 8), skin)
	draw_arc(Vector2(0, -17 + bob), 7, PI, TAU, 8, Color("2e3830"), 5.0)
	# arm and rifle follows mouse-ish facing
	draw_line(Vector2(0, -5 + bob), Vector2(11 * facing, -3 + bob), skin, 4.0)
	draw_line(Vector2(6 * facing, -5 + bob), Vector2(20 * facing, -7 + bob), dark, 3.0)
	draw_line(Vector2(15 * facing, -7 + bob), Vector2(26 * facing, -7 + bob), Color("4a4035"), 2.0)

func _draw_flat_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(16):
		var a := TAU * float(i) / 16.0
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(pts, color)

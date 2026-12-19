extends CharacterBody2D

signal shot(origin: Vector2, direction: Vector2, owner_team: int)

@export var patrol_distance := 90.0
@export var speed := 55.0
@export var hp := 3
@export var fire_range := 280.0
@export var fire_interval := 0.95

var start_x := 0.0
var facing := -1.0
var cooldown := 0.4
var hit_flash := 0.0
var dead := false
var target: Node2D

func _ready() -> void:
	start_x = global_position.x
	target = get_tree().get_first_node_in_group("player") as Node2D
	queue_redraw()

func _physics_process(delta: float) -> void:
	if dead:
		velocity.y += 1200.0 * delta
		move_and_slide()
		return
	velocity.y += 1200.0 * delta
	cooldown = maxf(0.0, cooldown - delta)
	hit_flash = maxf(0.0, hit_flash - delta)

	if is_instance_valid(target):
		var to_target := target.global_position - global_position
		if absf(to_target.x) <= fire_range and absf(to_target.y) < 70.0:
			facing = 1.0 if to_target.x > 0 else -1.0
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if cooldown <= 0.0:
				cooldown = fire_interval
				var dir := (target.global_position + Vector2(0,-8) - (global_position + Vector2(0,-8))).normalized()
				shot.emit(global_position + Vector2(15 * facing, -8), dir, 1)
		else:
			_patrol(delta)
	else:
		_patrol(delta)
	move_and_slide()
	queue_redraw()

func _patrol(delta: float) -> void:
	if global_position.x < start_x - patrol_distance:
		facing = 1.0
	elif global_position.x > start_x + patrol_distance:
		facing = -1.0
	velocity.x = move_toward(velocity.x, facing * speed, 250.0 * delta)

func take_damage(amount: int, impulse := Vector2.ZERO) -> void:
	if dead:
		return
	hp -= amount
	velocity += impulse
	hit_flash = 0.1
	if hp <= 0:
		dead = true
		collision_layer = 0
		collision_mask = 1
		velocity = Vector2(signf(impulse.x) * 80.0, -180.0)
		rotation = -0.35 * signf(impulse.x)
		await get_tree().create_timer(1.2).timeout
		queue_free()

func _draw() -> void:
	var flash := hit_flash > 0.0
	var uniform := Color("eadbc6") if flash else Color("6a6d52")
	var dark := Color("262a23")
	var skin := Color("d2a781")
	# shadow
	_draw_flat_ellipse(Vector2(0, 17), Vector2(10, 3), Color(0,0,0,0.28))
	draw_rect(Rect2(-7, 7, 5, 12), dark)
	draw_rect(Rect2(2, 7, 5, 12), dark)
	draw_rect(Rect2(-9, -10, 18, 18), uniform)
	draw_rect(Rect2(-5, -17, 10, 8), skin)
	draw_arc(Vector2(0,-17), 7, PI, TAU, 8, Color("4a4d39"), 5.0)
	draw_line(Vector2(0,-5), Vector2(11*facing,-3), skin, 4.0)
	draw_line(Vector2(5*facing,-6), Vector2(25*facing,-7), dark, 3.0)

func _draw_flat_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(16):
		var a := TAU * float(i) / 16.0
		pts.append(center + Vector2(cos(a)*radius.x, sin(a)*radius.y))
	draw_colored_polygon(pts, color)

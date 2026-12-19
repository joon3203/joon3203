extends CharacterBody2D

signal shot(origin: Vector2, direction: Vector2, owner_team: int)
signal line_spoken(text: String)

@export var follow_offset := -72.0
var target: Node2D
var facing := 1.0
var cooldown := 0.0
var walk_phase := 0.0

func _ready() -> void:
	target = get_tree().get_first_node_in_group("player") as Node2D

func _physics_process(delta: float) -> void:
	velocity.y += 1200.0 * delta
	cooldown = maxf(0.0, cooldown - delta)
	if is_instance_valid(target):
		var desired_x := target.global_position.x + follow_offset
		var dx := desired_x - global_position.x
		if absf(dx) > 24.0:
			facing = signf(dx)
			velocity.x = move_toward(velocity.x, facing * 120.0, 600.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
		var enemy := _nearest_enemy()
		if enemy != null and global_position.distance_to(enemy.global_position) < 250.0:
			facing = 1.0 if enemy.global_position.x > global_position.x else -1.0
			if cooldown <= 0.0:
				cooldown = 0.8
				shot.emit(global_position + Vector2(15*facing,-8), (enemy.global_position-global_position).normalized(), 0)
	if absf(velocity.x) > 5.0 and is_on_floor():
		walk_phase += delta*10.0
	move_and_slide()
	queue_redraw()

func request_ammo() -> bool:
	if not is_instance_valid(target):
		return false
	if global_position.distance_to(target.global_position) > 110.0:
		line_spoken.emit("가까이 와. 탄약 던진다.")
		return false
	if target.has_method("add_ammo"):
		target.add_ammo(8)
		line_spoken.emit("받아! 아껴 써.")
		return true
	return false

func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node2D:
			var d := global_position.distance_squared_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	return best

func _draw() -> void:
	var bob := sin(walk_phase) if is_on_floor() else -1.0
	var uniform := Color("566456")
	var skin := Color("c8a07d")
	var dark := Color("202722")
	draw_rect(Rect2(-7,7+bob,5,12), dark)
	draw_rect(Rect2(2,7+bob,5,12), dark)
	draw_rect(Rect2(-9,-10+bob,18,18), uniform)
	draw_rect(Rect2(-5,-17+bob,10,8), skin)
	draw_arc(Vector2(0,-17+bob),7,PI,TAU,8,Color("343d34"),5.0)
	draw_line(Vector2(0,-5+bob),Vector2(11*facing,-3+bob),skin,4.0)
	draw_line(Vector2(6*facing,-6+bob),Vector2(25*facing,-7+bob),dark,3.0)

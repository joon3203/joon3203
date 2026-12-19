extends Area2D

@export var speed := 640.0
@export var damage := 1
var direction := Vector2.RIGHT
var team := 0
var life := 1.6

func setup(dir: Vector2, owner_team: int) -> void:
	direction = dir.normalized()
	team = owner_team
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	life -= delta
	if life <= 0.0:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if team == 0 and body.is_in_group("enemy") and body.has_method("take_damage"):
		body.take_damage(damage, direction * 90.0)
		queue_free()
	elif team == 1 and body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, direction * 70.0)
		queue_free()
	elif body is StaticBody2D:
		queue_free()

func _draw() -> void:
	draw_line(Vector2(-5, 0), Vector2(5, 0), Color("f6df9b"), 2.0)
	draw_circle(Vector2(4,0), 2.0, Color("fff4ce"))

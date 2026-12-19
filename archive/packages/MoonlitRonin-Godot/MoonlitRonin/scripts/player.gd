extends CharacterBody2D

signal slash(origin: Vector2, direction: int)
signal dust(origin: Vector2, tint: Color, count: int)

const RUN_SPEED: float = 155.0
const JUMP_SPEED: float = 285.0
const GRAVITY: float = 780.0
var facing: int = 1
var jumps: int = 0
var dash_time: float = 0.0
var dash_cooldown: float = 0.0
var slash_time: float = 0.0
var attack_cooldown: float = 0.0
var coyote_time: float = 0.0
var jump_buffer: float = 0.0
var walk_phase: float = 0.0
var elapsed: float = 0.0
var enabled: bool = true
var afterimages: Array[Dictionary] = []

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(12, 29)
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = Vector2(0, -14.5)
	add_child(collider)
	floor_snap_length = 3.0

func respawn() -> void:
	position = Vector2(76, 270)
	velocity = Vector2.ZERO
	jumps = 0
	dash_time = 0.0
	dash_cooldown = 0.0
	slash_time = 0.0
	attack_cooldown = 0.0
	coyote_time = 0.0
	jump_buffer = 0.0
	afterimages.clear()
	facing = 1

func _physics_process(dt: float) -> void:
	elapsed += dt
	for ghost in afterimages:
		ghost.life -= dt
	afterimages = afterimages.filter(func(ghost: Dictionary) -> bool: return ghost.life > 0.0)
	if not enabled:
		queue_redraw()
		return
	dash_cooldown = maxf(0.0, dash_cooldown - dt)
	slash_time = maxf(0.0, slash_time - dt)
	attack_cooldown = maxf(0.0, attack_cooldown - dt)
	jump_buffer = maxf(0.0, jump_buffer - dt)
	if is_on_floor():
		coyote_time = 0.1
		jumps = 0
	else:
		coyote_time = maxf(0.0, coyote_time - dt)
	var axis := Input.get_axis("move_left", "move_right")
	if not is_zero_approx(axis):
		facing = 1 if axis > 0.0 else -1
	if Input.is_action_just_pressed("jump"):
		jump_buffer = 0.12
	if jump_buffer > 0.0 and (coyote_time > 0.0 or jumps < 2):
		velocity.y = -JUMP_SPEED
		jumps = 1 if coyote_time > 0.0 else jumps + 1
		coyote_time = 0.0
		jump_buffer = 0.0
		dust.emit(position, Color("94b6ba"), 8)
	if Input.is_action_just_pressed("dash") and dash_cooldown <= 0.0:
		dash_time = 0.15
		dash_cooldown = 0.65
		dust.emit(position - Vector2(0, 14), Color("7fc2cd"), 8)
	if Input.is_action_just_pressed("attack") and attack_cooldown <= 0.0:
		slash_time = 0.19
		attack_cooldown = 0.3
		slash.emit(position - Vector2(0, 14), facing)
	if dash_time > 0.0:
		dash_time -= dt
		velocity = Vector2(facing * 490.0, 0)
		afterimages.append({"position": position, "life": 0.17, "facing": facing})
	else:
		velocity.x = move_toward(velocity.x, axis * RUN_SPEED, (1700.0 if is_on_floor() else 1000.0) * dt)
		velocity.y += GRAVITY * dt
		if not Input.is_action_pressed("jump") and velocity.y < -100.0:
			velocity.y += 900.0 * dt
	move_and_slide()
	position.x = clampf(position.x, 6, 2444)
	walk_phase += absf(velocity.x) * dt * 0.075
	if position.y > 460:
		respawn()
	queue_redraw()

func block(x: float, y: float, w: float, h: float, color: String) -> void:
	draw_rect(Rect2(x, y, w, h), Color(color))

func polygon(points: Array, color: String) -> void:
	draw_colored_polygon(PackedVector2Array(points), Color(color))

func body() -> void:
	var running := absf(velocity.x) > 20.0 and is_on_floor()
	var leg: float = sin(walk_phase) * 5.0 if running else 1.0
	if not is_on_floor():
		leg = -3.0
	polygon([Vector2(-2,7),Vector2(-12,8),Vector2(-23-absf(velocity.x)*0.025,4+sin(elapsed*15)*3),Vector2(-18,11),Vector2(-8,12)], "b84e57")
	block(-5,13,9,10,"1a2537")
	block(-5+leg*0.4,22,4,6,"36485b")
	block(1-leg*0.4,22,4,6,"526175")
	block(-6+leg*0.4,27,6,2,"c0b79b")
	block(1-leg*0.4,27,6,2,"c0b79b")
	polygon([Vector2(-5,10),Vector2(3,10),Vector2(7,23),Vector2(-9,23)],"344856")
	block(-5,11,3,11,"70828a")
	block(-5,18,12,3,"a0464e")
	block(-3,3,8,7,"cbb293")
	block(3,5,3,3,"e5ccb1")
	block(4,5,2,1,"242735")
	block(-4,1,8,3,"222535")
	polygon([Vector2(-12,3),Vector2(-5,-3),Vector2(4,-3),Vector2(13,3)],"b8a27c")
	block(-13,3,27,2,"dfc898")
	block(-7,0,16,1,"d0b789")
	block(-8,16,2,20,"171e2e")
	block(-9,16,4,3,"bba576")
	if slash_time > 0.0:
		block(4,12,12,3,"cbb293")
		block(14,9,2,9,"ddbd7b")
		block(16,12,26,2,"eaf7ed")
	else:
		block(4,12,4,8,"617581")
		block(4,19,4,3,"cab195")

func _draw() -> void:
	for ghost in afterimages:
		draw_set_transform(ghost.position - position - Vector2(0,29), 0, Vector2(ghost.facing, 1))
		draw_rect(Rect2(-7, 1, 14, 27), Color(0.45, 0.8, 0.87, float(ghost.life)*1.8))
	draw_set_transform(Vector2(0,-29), 0, Vector2(facing, 1))
	body()
	if slash_time > 0.0:
		draw_set_transform(Vector2(0,-15), 0, Vector2(facing,1))
		var points := PackedVector2Array([Vector2(8,-26),Vector2(29,-21),Vector2(43,-8),Vector2(46,9),Vector2(33,25),Vector2(13,27),Vector2(33,10),Vector2(32,-6)])
		draw_colored_polygon(points, Color(0.83, 0.96, 0.9, slash_time / 0.19))
	draw_set_transform(Vector2.ZERO)

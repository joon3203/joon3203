extends CharacterBody2D
# Foot pivot is the collision capsule's bottom. Frame selection depends on distance,
# rather than elapsed time, keeping gait speed tied to actual world movement.
var sprite: AnimatedSprite2D
var clock: float = 0.0
var stride: float = 0.0
var facing: float = 1.0
var locked: bool = false
var action: String = ""
var action_time: float = 0.0
var state: String = "idle"
var was_grounded: bool = true
var trail: Array[Vector3] = []
func _ready() -> void:
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 14
	capsule.height = 104
	shape.shape = capsule
	shape.position = Vector2(0,-52)
	add_child(shape)
	sprite = AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(0,-64)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim in ["idle","walk","run","crouch","interact","write","hurt","dodge","jump","land","fear","stop","turn"]:
		frames.add_animation(anim)
		var n: int = 8 if anim in ["idle","walk","run"] else 1
		for i in range(n):
			var path: String = "res://art/hero/%s_%d.png" % [anim,i]
			if ResourceLoader.exists(path): frames.add_frame(anim,load(path))
		frames.set_animation_speed(anim,8)
	sprite.sprite_frames = frames
	add_child(sprite)
func trigger(a: String, duration: float) -> void:
	action = a
	action_time = duration
func _physics_process(dt: float) -> void:
	clock += dt
	queue_redraw()
	action_time = maxf(0,action_time-dt)
	if action_time == 0: action = ""
	var direction: float = 0.0
	if not locked:
		direction = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var crouching: bool = not locked and (Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
	var running: bool = Input.is_physical_key_pressed(KEY_SHIFT)
	var speed: float = 255.0 if running else 130.0
	if crouching: speed = 65
	if direction and direction != facing:
		facing = direction
		if is_on_floor(): trigger("turn",0.10)
	if direction == 0 and absf(velocity.x)>100 and action == "" and is_on_floor(): trigger("stop",0.18)
	velocity.x = move_toward(velocity.x,direction*speed,dt*1600)
	if action == "dodge": velocity.x = facing*350
	if locked: velocity.x = 0
	if not is_on_floor(): velocity.y += 1050*dt
	var before: Vector2 = position
	move_and_slide()
	position.x = clampf(position.x,55,2345)
	stride += absf(position.x-before.x)
	if is_on_floor() and not was_grounded: trigger("land",0.14)
	was_grounded = is_on_floor()
	state = "idle"
	if absf(velocity.x)>8: state = "run" if running else "walk"
	if crouching: state = "crouch"
	if not is_on_floor(): state = "jump"
	if action != "": state = action
	sprite.flip_h = facing<0
	sprite.animation = state
	if state in ["walk","run"]:
		sprite.frame = int(stride/(17.0 if state=="run" else 12.0))%8
	elif state == "idle": sprite.frame = int(clock*5)%8
	else: sprite.frame = 0
func _unhandled_key_input(event: InputEvent) -> void:
	if locked or not event.is_pressed() or event.is_echo(): return
	if event.physical_keycode == KEY_SPACE and is_on_floor(): velocity.y = -400
	if event.physical_keycode == KEY_Q and is_on_floor() and action_time==0: trigger("dodge",0.32)

func _draw() -> void:
	if is_on_floor():
		draw_set_transform(Vector2(0,-2),0,Vector2(1,0.22))
		draw_circle(Vector2.ZERO,23,Color(0.02,0.03,0.04,0.28))
		draw_set_transform(Vector2.ZERO)

extends Node2D

const Player = preload("res://scripts/player.gd")
const Backdrop = preload("res://scripts/backdrop.gd")
const PLATFORMS: Array[Rect2] = [Rect2(0,300,470,100),Rect2(500,272,230,100),Rect2(780,239,220,130),Rect2(1050,292,280,100),Rect2(1400,257,230,120),Rect2(1690,222,210,150),Rect2(1950,285,500,100)]
var player: Player
var camera: Camera2D
var background: Backdrop
var dummies: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var elapsed: float = 0.0
var shake: float = 0.0
var won: bool = false
var paused: bool = false
var status: Label
var dash_bar: ColorRect
var title_layer: CanvasLayer
var title_panel: Control

func _ready() -> void:
	_setup_input()
	var backdrop_layer := CanvasLayer.new()
	backdrop_layer.layer = -1
	add_child(backdrop_layer)
	background = Backdrop.new()
	backdrop_layer.add_child(background)
	for area in PLATFORMS:
		var ground := StaticBody2D.new()
		ground.name = "Roof_%d" % ground.get_instance_id()
		ground.position = area.position
		var shape := RectangleShape2D.new()
		shape.size = area.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = area.size * 0.5
		ground.add_child(collider)
		add_child(ground)
	player = Player.new()
	player.name = "Samurai"
	player.z_index = 2
	add_child(player)
	player.slash.connect(_on_slash)
	player.dust.connect(_burst)
	camera = Camera2D.new()
	camera.position = Vector2(320,180)
	add_child(camera)
	_build_ui()
	reset_game()
	player.enabled = false
	get_window().focus_exited.connect(_on_focus_lost)

func _setup_input() -> void:
	var bindings := {"move_left":[KEY_A,KEY_LEFT],"move_right":[KEY_D,KEY_RIGHT],"jump":[KEY_SPACE],"dash":[KEY_SHIFT],"attack":[KEY_J],"restart":[KEY_R],"pause_game":[KEY_ESCAPE]}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action,event)

func _label(text: String, at: Vector2, size: int, color: String, parent: Node) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color(color))
	parent.add_child(label)
	return label

func _build_ui() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	_label("MOONLIT RONIN",Vector2(18,12),14,"ded7c3",hud)
	status = _label("REACH THE RED GATE  >",Vector2(18,30),9,"a1b5c2",hud)
	var bar_bg := ColorRect.new()
	bar_bg.position = Vector2(18,46)
	bar_bg.size = Vector2(60,2)
	bar_bg.color = Color("33495c")
	hud.add_child(bar_bg)
	dash_bar = ColorRect.new()
	dash_bar.position = Vector2(18,46)
	dash_bar.size = Vector2(60,2)
	dash_bar.color = Color("cba978")
	hud.add_child(dash_bar)
	_label("A/D  MOVE    SPACE  DOUBLE JUMP    SHIFT  DASH    J  SLASH    R  RESET    ESC  PAUSE",Vector2(18,342),9,"c9cfc9",hud)
	title_layer = CanvasLayer.new()
	title_layer.layer = 10
	add_child(title_layer)
	title_panel = Control.new()
	title_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_layer.add_child(title_panel)
	var shade := ColorRect.new()
	shade.color = Color(0.025,0.04,0.075,0.8)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_panel.add_child(shade)
	_label("MOONLIT RONIN",Vector2(174,109),28,"e3d3b1",title_panel)
	_label("A blade beneath the moon.",Vector2(222,153),12,"aebcc3",title_panel)
	var start := Button.new()
	start.text = "BEGIN / RESUME"
	start.position = Vector2(236,194)
	start.size = Vector2(168,35)
	start.pressed.connect(_resume)
	title_panel.add_child(start)
	start.grab_focus()

func _resume() -> void:
	paused = false
	player.enabled = true
	title_panel.hide()

func _on_focus_lost() -> void:
	if player.enabled:
		paused = true
		player.enabled = false
		title_panel.show()

func reset_game() -> void:
	player.respawn()
	camera.position = Vector2(320,180)
	particles.clear()
	dummies = [{"x":370.0,"y":300.0,"cut":false},{"x":890.0,"y":239.0,"cut":false},{"x":1510.0,"y":257.0,"cut":false},{"x":2050.0,"y":285.0,"cut":false}]
	won = false
	shake = 0
	status.text = "REACH THE RED GATE  >"

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		reset_game()
	if event.is_action_pressed("pause_game"):
		if title_panel.visible:
			_resume()
		else:
			paused = true
			player.enabled = false
			title_panel.show()

func _process(dt: float) -> void:
	if not paused:
		elapsed += dt
		for particle in particles:
			particle.life -= dt
			particle.position += particle.velocity * dt
			particle.velocity.y += 240.0 * dt
		particles = particles.filter(func(v: Dictionary) -> bool: return v.life > 0.0)
	var target := Vector2(clampf(player.position.x+110,320,2130),180)
	camera.position = camera.position.lerp(target, minf(1.0,dt*7.0))
	shake = maxf(0.0,shake-dt*22)
	camera.offset = Vector2(randf_range(-shake,shake),randf_range(-shake,shake))
	background.camera_x = camera.position.x-320
	background.elapsed = elapsed
	background.queue_redraw()
	dash_bar.size.x = 60.0 * (1.0-player.dash_cooldown/0.65)
	if player.position.x > 2310 and not won:
		won = true
		_update_status()
	queue_redraw()

func _update_status() -> void:
	var count: int = 0
	for dummy in dummies:
		if dummy.cut:
			count += 1
	status.text = ("GATE REACHED!  " if won else "TRAINING  ") + str(count) + "/4" + ("   R: RESTART" if won else "   > RED GATE")

func _on_slash(origin: Vector2, direction: int) -> void:
	for dummy in dummies:
		var center := Vector2(dummy.x,dummy.y-20)
		if not dummy.cut and absf(center.x-(origin.x+direction*22)) < 42 and absf(center.y-origin.y) < 35:
			dummy.cut = true
			_burst(center,Color("edc087"),25)
			shake = 4.0
	_update_status()

func _burst(origin: Vector2, tint: Color, count: int) -> void:
	for i in range(count):
		particles.append({"position":origin,"velocity":Vector2(randf_range(-90,90),randf_range(-120,5)),"life":randf_range(0.2,0.65),"color":tint})

func block(x: float, y: float, w: float, h: float, color: String) -> void:
	draw_rect(Rect2(roundf(x),roundf(y),w,h),Color(color))

func _lantern(x: float, y: float) -> void:
	block(x,y-18,1,18,"50606b")
	draw_circle(Vector2(x,y+6),24,Color("e9a26615"))
	block(x-5,y,11,14,"a95347")
	block(x-4,y+2,9,10,"edac70")
	block(x-1,y+2,2,10,"f9d49a")
	block(x-4,y-2,9,2,"43373a")
	block(x-4,y+14,9,2,"43373a")
	block(x,y+16,1,5,"ce7759")

func _draw() -> void:
	for area in PLATFORMS:
		var x: float = area.position.x
		var y: float = area.position.y
		var width: float = area.size.x
		block(x,y,width,110,"162535")
		block(x,y+7,width,5,"0d1926")
		block(x,y,width,3,"85928e")
		block(x,y+3,width,3,"425968")
		for a in range(int(x),int(x+width),19):
			block(a,y+1,1,6,"233749")
			block(a+4,y+22,11,2,"243849")
		for a in range(int(x+28),int(x+width-20),79):
			block(a,y+15,3,70,"344354")
			block(a+10,y+30,30,38,"b27d5225")
			for k in range(3):
				block(a+14+k*9,y+30,2,38,"182533")
		block(x+30,y-56,3,56,"55616a")
		block(x+30,y-57,25,3,"55616a")
		_lantern(x+54,y-40)
	# Red torii gate: final destination.
	block(2305,185,9,100,"9b4c4c")
	block(2376,185,9,100,"9b4c4c")
	block(2291,197,108,8,"b45b54")
	block(2285,175,120,10,"be6658")
	draw_colored_polygon(PackedVector2Array([Vector2(2279,168),Vector2(2295,174),Vector2(2395,174),Vector2(2411,168),Vector2(2406,181),Vector2(2284,181)]),Color("27333b"))
	block(2340,182,10,26,"783c42")
	block(2338,200,15,19,"d1ab76")
	for dummy in dummies:
		var x: float = dummy.x
		var y: float = dummy.y
		block(x-2,y-26,4,26,"897461")
		block(x-10,y-3,20,3,"536068")
		if not dummy.cut:
			block(x-8,y-27,16,16,"bea16c")
			block(x-11,y-22,22,3,"735c47")
			block(x-5,y-34,10,7,"d0b47c")
			block(x-2,y-27,3,16,"8d604b")
		else:
			block(x-12,y-7,10,4,"bea16c")
	for particle in particles:
		draw_rect(Rect2(particle.position,Vector2(2,2)),particle.color)
	for i in range(80):
		var x: float = fposmod(i*73-elapsed*(14+i%5*6),2500)
		var y: float = fposmod(i*47+elapsed*(9+i%3),370)
		block(x,y,3,1,"c58a966f")
		block(x+1,y+1,2,1,"c58a964f")

extends Node2D
var story_stage: int = 0
var incident_time: float = 0.0
var departure_time: float = 0.0
var camera_x: float = 0.0
var time: float = 0.0
var props: Dictionary = {}
func _ready() -> void:
	for key in ["distance","house","stable","cart","tree","otak","yeonhwa","cow","guard"]:
		var path: String = "res://art/%s.png"%("cow_fixed" if key=="cow" else key)
		if ResourceLoader.exists(path): props[key]=load(path)
func _process(dt: float) -> void:
	time += dt
	queue_redraw()
func poly(points: Array, color: String) -> void:
	draw_colored_polygon(PackedVector2Array(points),Color(color))
func prop(key: String, x: float, y: float, w: float, h: float) -> void:
	if props.has(key): draw_texture_rect(props[key],Rect2(x-camera_x,y,w,h),false)
func _draw() -> void:
	# Independent world-space depth layers; never baked scenery behind a sprite.
	if props.has("distance"):
		draw_texture_rect(props["distance"],Rect2(-camera_x*0.13,-140,1536,660),false)
	poly([Vector2(0,479),Vector2(1280,453),Vector2(1280,580),Vector2(0,580)],"293d39")
	# Props stand on the same world datum as the physics floor.
	prop("tree",50,164,310,396)
	prop("house",210,242,530,305)
	prop("house",1500,260,490,282)
	prop("stable",850,282,385,265)
	prop("cart",1810,442,210,107)
	# Painted stone foundation; seeded deterministic texture in world coordinates.
	draw_rect(Rect2(0,548,1280,172),Color("24282a"))
	draw_rect(Rect2(0,548,1280,12),Color("81715b"))
	var rng := RandomNumberGenerator.new()
	rng.seed=191388
	# Individually varied stone courses, lit top edges and recessed mortar.
	for row in range(7):
		var wx: float = -50.0 if row%2 else 0.0
		while wx<2450:
			var width: float = rng.randf_range(24,64)
			var x: float = floor(wx-camera_x)
			var y: float = 566+row*23+rng.randi_range(-2,2)
			var col: Color = [Color("424746"),Color("50514b"),Color("353f40"),Color("5b584e")][rng.randi_range(0,3)]
			var pts: PackedVector2Array=PackedVector2Array([Vector2(x+5,y),Vector2(x+width-6,y-1),Vector2(x+width,y+6),Vector2(x+width-4,y+20),Vector2(x+3,y+21),Vector2(x,y+9)])
			draw_colored_polygon(pts,col)
			draw_line(Vector2(x+5,y+1),Vector2(x+width-6,y),col.lightened(0.13),2)
			for speck in range(5):
				draw_rect(Rect2(x+rng.randf_range(6,width-5),y+rng.randf_range(5,17),2,1),col.lightened(0.08))
			wx+=width+2
	for i in range(65):
		var x: float = i*41-camera_x
		draw_line(Vector2(x,559),Vector2(x+12,548),Color("343f39"),2)
	# Split rail fence, gaps intentionally preserve interaction readability.
	for base in [20,1300,2110]:
		for i in range(5):
			var x: float = base+i*35-camera_x
			draw_rect(Rect2(x,507,5,42),Color("252e30"))
			draw_line(Vector2(x,516),Vector2(x+35,513),Color("4d4840"),5)
	if story_stage==0 and incident_time<4.0:
		prop("otak",716,445,75,115)
	elif story_stage==0 and incident_time<4.6 and props.has("otak"):
		var fall: float=clampf((incident_time-4.0)/0.6,0,1)
		draw_set_transform(Vector2(753-camera_x,560-fall*15),-PI/2*fall)
		draw_texture_rect(props["otak"],Rect2(-37+fall*22,-115,75-fall*45,115),false)
		draw_set_transform(Vector2.ZERO)
	else:
		# Covered silhouette sits entirely above the same ground datum as the player.
		var bx: float=638-camera_x
		draw_colored_polygon(PackedVector2Array([Vector2(bx,552),Vector2(bx+8,537),Vector2(bx+23,531),Vector2(bx+39,536),Vector2(bx+74,535),Vector2(bx+108,544),Vector2(bx+120,558),Vector2(bx,558)]),Color("9c9883"))
		for i in range(5): draw_line(Vector2(bx+30+i*15,540),Vector2(bx+22+i*15,555),Color("777969"),2)
	prop("yeonhwa",1125,475,48,85)
	if story_stage<3: prop("cow",960+departure_time*72,461,151,99)
	prop("guard",lerpf(1350,790,clampf(incident_time/3,0,1)) if story_stage==0 else 1350,417,83,143)
	prop("cart",2130,442,210,107)
	# Lantern light is additive-looking soft concentric circles, not baked UI.
	for wx in [344,638,913,1590]:
		var x: float = wx-camera_x
		for j in range(6,0,-1): draw_circle(Vector2(x,425),j*10,Color(1,0.57,0.22,0.012))
		draw_rect(Rect2(x-5,413,10,17),Color("dfad68"))
		draw_rect(Rect2(x-7,411,14,3),Color("342e2b"))
	# Sparse drifting pollen; full-resolution UI remains separate from the world.
	for i in range(32):
		var p := Vector2(fposmod(i*87.4+time*(6+i%5)-camera_x*0.8,1300),250+fmod(i*43.8+sin(time+i)*5,290))
		draw_rect(Rect2(p,Vector2(2,1)),Color(0.94,0.75,0.51,0.35))

	# Foreground grasses anchor the walking plane and add another depth cue.
	for i in range(140):
		var x: float = i*19-camera_x*1.06
		var y: float = 690+sin(i*2.7)*19
		draw_line(Vector2(x,735),Vector2(x-8+sin(time+i)*2,y),Color("182524"),3)
		draw_line(Vector2(x,735),Vector2(x+10,y+9),Color("202e2b"),2)


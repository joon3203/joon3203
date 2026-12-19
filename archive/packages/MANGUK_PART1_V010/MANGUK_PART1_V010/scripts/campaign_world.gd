extends "res://scripts/world.gd"
var region: String="camp"
var period: String="비 내리는 낮"
var raining: bool=true
var chapter_no: int=1
var marker_x: float=500
var marker_kind: String="investigate"
var npc: String=""
var scene_dark: float=0
var danger: bool=false
var player_x: float=250
var arrows: Array[float]=[]
var danger_clock: float=0
var obstacle_positions: Array=[750.0,1150.0,1520.0]
func _ready() -> void:
	super._ready()
	var atlas: Texture2D=load("res://art/campaign_modules.png")
	var regions: Dictionary={"pavilion":Rect2(0,0,772,500),"gate":Rect2(776,0,760,490),"shelves":Rect2(0,595,750,380),"temple":Rect2(750,510,786,465)}
	for key in regions:
		var texture:=AtlasTexture.new();texture.atlas=atlas;texture.region=regions[key];props[key]=texture
	var cast: Texture2D=load("res://art/cast_v10.png")
	var bounds: Dictionary={"doik":Rect2(211,7,242,511),"han":Rect2(671,16,211,505),"seo":Rect2(1145,71,178,451),"yu":Rect2(223,524,204,486),"jeong":Rect2(686,525,187,485),"yeonhwa":Rect2(1140,652,165,357)}
	for key in bounds:
		var texture:=AtlasTexture.new();texture.atlas=cast;texture.region=bounds[key];props[key]=texture
	if ResourceLoader.exists("res://art/overcast_v10.png"):props["overcast"]=load("res://art/overcast_v10.png")

func actor(x: float) -> void:
	var names: Dictionary={"손도익":"doik","한언석":"han","유서련":"seo","유정현":"yu","정무생":"jeong"}
	if names.has(npc):
		var texture: Texture2D=props[names[npc]]
		var heights: Dictionary={"손도익":139.0,"한언석":132.0,"유서련":121.0,"유정현":126.0,"정무생":117.0}
		var h: float=heights[npc]
		var w: float=h*texture.get_width()/texture.get_height()
		draw_set_transform(Vector2(x-camera_x,558),0,Vector2(1,0.20));draw_circle(Vector2.ZERO,22,Color(0,0,0,0.30));draw_set_transform(Vector2.ZERO)
		draw_set_transform(Vector2(x-camera_x,560),0,Vector2(-1 if player_x<x else 1,1))
		draw_texture_rect(texture,Rect2(-w/2,-h,w,h),false)
		draw_set_transform(Vector2.ZERO)
	else:prop("guard" if npc!="연화" else "yeonhwa",x-35,417 if npc!="연화" else 475,75 if npc!="연화" else 40,143 if npc!="연화" else 85)

func _draw() -> void:
	if region=="village":
		super._draw()
		if npc in ["손도익","한언석","유서련","유정현","정무생"]:actor(marker_x)
	else:
		if props.has("distance"):
			var distant: Texture2D=props.get("overcast",props.distance) if period in ["밤","비 내리는 낮","흐린 낮"] else props.distance
			draw_texture_rect(distant,Rect2(-camera_x*0.13,-140,1536,660),false,Color("677994") if period=="밤" else Color("b7c4cb") if chapter_no<3 else Color.WHITE)
		# Atmospheric bands sit between mountains and inhabited space.
		for band in range(9):draw_rect(Rect2(0,415+band*9,1280,11),Color(0.29,0.39,0.44,0.015))
		draw_rect(Rect2(0,515,1280,45),Color("283a3d"))
		for i in range(160):
			var bx: float=i*17-camera_x
			draw_line(Vector2(bx,548),Vector2(bx+8,518+sin(i*1.7)*9),Color("233638"),2)
		if region in ["camp","river","detention","forest"]:
			for i in range(7):
				var x: float=i*350-camera_x*0.6
				draw_texture_rect(props.tree,Rect2(x,255,225,288),false,Color("7f9296"))
			for wx in [110,970,1840]:
				if region=="forest": prop("tree",wx,165,310,396)
				else: tent(wx-camera_x,region=="detention")
		else:
			for wx in [100,1020,1880]:
				if region=="fortress":
					if wx==1020:wall(wx-camera_x)
					else:stone_wall(wx-camera_x,650)
				elif region=="capital":prop("house",wx,245,510,300)
				elif region=="infirmary":prop("temple",wx,245,510,302)
				else: prop("house",wx,245,510,300)
			if region=="courtyard":
				prop("tree",1300,166,310,396)
				draw_rect(Rect2(1050-camera_x,502,90,58),Color("545956"))
				draw_rect(Rect2(1043-camera_x,495,104,12),Color("818378"))
			if region in ["archive","infirmary"]:
				for wx in [480,1090,1720]:
					if region=="archive":prop("shelves",wx-90,340,400,203)
					draw_rect(Rect2(wx-camera_x,488,105,12),Color("5a4937"))
					for dx in [5,90]: draw_rect(Rect2(wx+dx-camera_x,500,7,60),Color("433a32"))
					for j in range(6): draw_rect(Rect2(wx+9+j*12-camera_x,475,10,12),Color("bdab80") if region=="archive" else Color("73928c"))
		ground()
		prop("cart",1850,452,200,108)
		if npc not in ["강윤","서술",""]:
			actor(marker_x)
		if raining:
			for i in range(100):
				var x: float=fposmod(i*71.3-time*100,1320)
				var y: float=fposmod(i*43.7+time*380,700)
				draw_line(Vector2(x,y),Vector2(x-5,y+13),Color(0.55,0.66,0.74,0.24),1)
	ambient_details()
	if marker_kind in ["investigate","record"]:
		var x: float=marker_x-camera_x
		draw_rect(Rect2(x-17,529,34,28),Color("76624a"))
		draw_rect(Rect2(x-14,527,28,5),Color("c6b284"))
	if marker_kind!="":
		var x: float=marker_x-camera_x
		var y: float=404+sin(time*2)*3
		draw_colored_polygon(PackedVector2Array([Vector2(x,y-7),Vector2(x+6,y),Vector2(x,y+7),Vector2(x-6,y)]),Color("e0bd79"))
	if danger:
		for wx in obstacle_positions:
			draw_rect(Rect2(wx-camera_x-20,522,40,38),Color("645e50"))
			draw_line(Vector2(wx-camera_x-20,523),Vector2(wx-camera_x+20,523),Color("ac9774"),3)
		for wx in arrows:
			var x: float=wx-camera_x
			draw_line(Vector2(x,480),Vector2(x+28,480),Color("d4c6a6"),2)
			draw_line(Vector2(x,480),Vector2(x+6,477),Color("d4c6a6"),1)

	if scene_dark>0: draw_rect(Rect2(0,0,1280,720),Color(0.02,0.04,0.06,scene_dark))
func tent(x: float, barred: bool) -> void:
	draw_texture_rect(props.pavilion,Rect2(x,205,530,343),false)
	if barred:
		for i in range(6):draw_rect(Rect2(x+180+i*21,425,5,122),Color("484238"))
func wall(x: float) -> void:
	draw_texture_rect(props.gate,Rect2(x,96,700,452),false)
func ground() -> void:
	# The lip ends exactly at y=560, matching the physics floor and all feet.
	draw_rect(Rect2(0,548,1280,172),Color("252b2c"))
	var rng:=RandomNumberGenerator.new();rng.seed=138800+chapter_no
	for row in range(6):
		var wx: float=-65 if row%2 else 0
		while wx<2500:
			var width: float=rng.randf_range(29,75)
			var x: float=floor(wx-camera_x)
			var y: float=562+row*26+rng.randi_range(-3,3)
			var col: Color=[Color("464b48"),Color("353f40"),Color("55554c"),Color("3d4543")][rng.randi_range(0,3)]
			var pts:=PackedVector2Array([Vector2(x+5,y),Vector2(x+width-5,y-1),Vector2(x+width,y+8),Vector2(x+width-4,y+22),Vector2(x+3,y+23),Vector2(x,y+10)])
			draw_colored_polygon(pts,col)
			draw_line(Vector2(x+5,y+1),Vector2(x+width-5,y),col.lightened(0.10),1)
			for j in range(7):draw_rect(Rect2(x+rng.randf_range(5,width-5),y+rng.randf_range(5,20),2,1),col.lightened(0.09))
			wx+=width+2
	for i in range(150):
		var x: float=i*17-camera_x
		draw_rect(Rect2(x,548+rng.randi_range(0,7),rng.randi_range(8,22),rng.randi_range(3,6)),Color("716e5e"))
		if i%3==0:draw_line(Vector2(x,559),Vector2(x+9,549),Color("33433a"),2)
	for band in range(16):draw_rect(Rect2(0,560+band*10,1280,10),Color(0.025,0.04,0.05,float(band)/22))
	for i in range(14):
		var x: float=i*177-camera_x
		draw_line(Vector2(x,556),Vector2(x+42,556),Color(0.63,0.71,0.72,0.18 if raining else 0.06),1)
func stone_wall(x: float, width: float) -> void:
	draw_rect(Rect2(x,278,width,270),Color("414d51"))
	for row in range(9):
		for col in range(14):
			var px: float=x+col*48-(24 if row%2 else 0)
			draw_rect(Rect2(px,284+row*29,45,26),Color("505b5c") if (col+row)%3 else Color("475355"))
	for i in range(11):draw_rect(Rect2(x+i*60,255,42,30),Color("4f5b5c"))
func ambient_details() -> void:
	# Warm lamps, sparks and foreground silhouettes remain separate from the map.
	if region!="village":
		for wx in [390,1260,2050]:
			var x: float=wx-camera_x
			draw_rect(Rect2(x-2,458,4,91),Color("343839"))
			for r in range(10,0,-1):draw_circle(Vector2(x,458),r*7.0,Color(1,0.58,0.23,0.007+sin(time*2+wx)*0.001))
			draw_rect(Rect2(x-6,449,12,19),Color("d99a50"))
			draw_rect(Rect2(x-3,453,6,11),Color("f2cd8b"))
			draw_rect(Rect2(x-8,446,16,4),Color("292e31"))
		for i in range(70):
			var x: float=i*37-camera_x*1.07
			var y: float=690+sin(i*2.7)*20
			draw_line(Vector2(x,730),Vector2(x-8+sin(time+i)*2,y),Color("182527"),3)
		for i in range(16):
			var x: float=fposmod(i*173+time*8-camera_x*0.8,1300)
			draw_rect(Rect2(x,410+sin(time*0.5+i)*45+i*5,2,1),Color(0.89,0.75,0.52,0.25))

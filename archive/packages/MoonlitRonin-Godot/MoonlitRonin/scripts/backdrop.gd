extends Node2D

var camera_x: float = 0.0
var elapsed: float = 0.0

func block(x: float, y: float, w: float, h: float, color: String) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), w, h), Color(color))

func roof(x: float, y: float, width: float, tint: String) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x-15,y+5),Vector2(x+3,y-4),Vector2(x+14,y-12),Vector2(x+width-14,y-12),Vector2(x+width-3,y-4),Vector2(x+width+15,y+5)]), Color(tint))
	block(x-14,y+5,width+28,3,"46646c")
	for a in range(int(x), int(x+width), 11):
		block(a,y-8,1,12,"365360")

func building(x: float, y: float, width: float, height: float, near: bool) -> void:
	block(x,y,width,height,"132b3c" if near else "101e31")
	for k in range(0,int(height),31):
		roof(x,y+k,width,"1c3443" if near else "182b3d")
		if near:
			for a in range(10,int(width)-8,20):
				block(x+a,y+k+13,10,12,"b17d52")
				block(x+a+4,y+k+13,2,12,"453d38")

func _draw() -> void:
	block(0,0,640,360,"101b30")
	for y in range(0,200,4):
		draw_rect(Rect2(0,y,640,4),Color((16+y*0.03)/255.0,(27+y*0.055)/255.0,(48+y*0.07)/255.0))
	draw_circle(Vector2(492-camera_x*0.035,65),25,Color("d6dcc8"))
	block(476-camera_x*0.035,62,18,3,"abbfb9")
	block(491-camera_x*0.035,80,12,2,"abbfb9")
	for i in range(65):
		block(fposmod(i*97.3-camera_x*0.02,660),18+(i*37)%140,1,1,"677d94" if i%3 else "bfbea6")
	for i in range(-1,9):
		var x: float = i*190-camera_x*0.12
		var top: float = 92+posmod(i,3)*18
		draw_colored_polygon(PackedVector2Array([Vector2(x-40,228),Vector2(x+100,top),Vector2(x+240,228)]),Color("20384b"))
		draw_colored_polygon(PackedVector2Array([Vector2(x+63,top+37),Vector2(x+100,top),Vector2(x+131,top+36),Vector2(x+105,top+28),Vector2(x+95,top+38)]),Color("506372"))
	for i in range(-1,16):
		building(i*112-camera_x*0.3,180+posmod(i,3)*17,76,180,false)
	for i in range(-1,12):
		var x: float = i*210-camera_x*0.56
		building(x,229+posmod(i,2)*11,130,140,true)
		if i%2 == 0:
			building(x+33,192,65,37,true)
			roof(x+42,187,47,"1c3443")
	block(0,258,640,70,"243b492c")
	for i in range(9):
		var x: float = fposmod(i*123+elapsed*3-camera_x*0.08,900)-130
		block(x,99+i%3*22,85,3,"71818b16")

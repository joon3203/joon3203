extends Node2D

func _ready() -> void:
	queue_redraw()

func _draw() -> void:
	# sky bands
	draw_rect(Rect2(-400,-280,3600,640), Color("202831"))
	draw_rect(Rect2(-400,-120,3600,480), Color("2b3437"))
	draw_rect(Rect2(-400,20,3600,340), Color("3a3d37"))
	# distant haze
	for i in range(28):
		var x := float(i*120 - 180)
		var h := float(35 + (i*37)%70)
		draw_rect(Rect2(x, 205-h, 80, h), Color(0.12,0.14,0.14,0.45))
		if i % 3 == 0:
			draw_rect(Rect2(x+8, 220-h, 18, 5), Color(0.28,0.25,0.19,0.18))
	# ruined midground
	for i in range(18):
		var x2 := float(i*165 - 120)
		var h2 := float(55 + (i*53)%105)
		var w := float(90 + (i*19)%55)
		var col := Color(0.10,0.11,0.10,0.82)
		draw_rect(Rect2(x2, 246-h2, w, h2), col)
		# broken roof / chunks
		if i % 2 == 0:
			var roof := PackedVector2Array([Vector2(x2,246-h2),Vector2(x2+w*0.4,232-h2),Vector2(x2+w*0.7,246-h2)])
			draw_colored_polygon(roof,col)
		for yy in range(2, int(h2/18)):
			for xx in range(1, int(w/22)):
				if (xx+yy+i)%3 != 0:
					draw_rect(Rect2(x2+xx*20, 246-h2+yy*17, 6, 7), Color(0.32,0.27,0.17,0.35))
	# telephone poles
	for px in [120.0, 780.0, 1460.0, 2140.0]:
		draw_rect(Rect2(px,90,5,155),Color("171a18"))
		draw_rect(Rect2(px-24,108,53,4),Color("171a18"))
	# foreground rubble strip
	for i in range(85):
		var rx := float(i*34 - 100)
		var ry := float(250 + (i*13)%18)
		draw_rect(Rect2(rx,ry,18+((i*7)%18),4+((i*5)%7)),Color("34342e"))

extends Node2D

func _ready() -> void:
	queue_redraw()

func _draw() -> void:
	# 2장: 전투 직후의 조용한 농촌 마을. 1장과 색/실루엣을 확실히 다르게 한다.
	draw_rect(Rect2(-300, -240, 2200, 600), Color("30383a"))
	draw_rect(Rect2(-300, 30, 2200, 330), Color("4b4a40"))
	# 먼 산
	var mountains := PackedVector2Array([
		Vector2(-300, 170), Vector2(-80, 60), Vector2(120, 150),
		Vector2(340, 45), Vector2(560, 155), Vector2(850, 70),
		Vector2(1120, 150), Vector2(1400, 65), Vector2(1700, 170)
	])
	mountains.append(Vector2(1700, 270))
	mountains.append(Vector2(-300, 270))
	draw_colored_polygon(mountains, Color("252d2d"))
	# 초가집/기와집 실루엣
	for data in [[310.0, 218.0, 115.0], [720.0, 220.0, 135.0], [1160.0, 215.0, 105.0]]:
		var x := float(data[0])
		var y := float(data[1])
		var w := float(data[2])
		draw_rect(Rect2(x, y, w, 48), Color("25251f"))
		var roof := PackedVector2Array([
			Vector2(x - 12, y + 4), Vector2(x + w * 0.48, y - 34), Vector2(x + w + 14, y + 4)
		])
		draw_colored_polygon(roof, Color("181c1b"))
		draw_rect(Rect2(x + w * 0.44, y + 21, 15, 27), Color("121514"))
	# 논두렁/잔해
	for i in range(42):
		var rx := float(i * 38 - 70)
		var ry := float(255 + (i * 17) % 12)
		draw_rect(Rect2(rx, ry, 24, 3), Color("37372f"))

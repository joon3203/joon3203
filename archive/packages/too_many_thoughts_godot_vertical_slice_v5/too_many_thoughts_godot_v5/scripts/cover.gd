extends StaticBody2D

func _ready() -> void:
	queue_redraw()

func _draw() -> void:
	# Visible sandbag/rubble cover matching the collision footprint.
	draw_rect(Rect2(-25, -15, 50, 30), Color("393a32"))
	draw_rect(Rect2(-23, -12, 22, 10), Color("5a5648"))
	draw_rect(Rect2(2, -12, 21, 10), Color("514e43"))
	draw_rect(Rect2(-16, 0, 30, 9), Color("605a49"))
	draw_line(Vector2(-25, -15), Vector2(25, -15), Color("77705d"), 2.0)

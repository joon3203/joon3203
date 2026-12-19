extends Node2D
# Procedural paper, ink rules and binding; text remains accessible native UI.
func _draw() -> void:
	var rng:=RandomNumberGenerator.new();rng.seed=1388
	for i in range(1800):
		var p:=Vector2(rng.randf_range(8,962),rng.randf_range(8,497))
		draw_line(p,p+Vector2(rng.randf_range(1,5),0),Color(0.28,0.18,0.09,0.035),1)
	for i in range(18):
		draw_rect(Rect2(462+i,12,1,480),Color(0.25,0.16,0.08,0.16*(1.0-float(i)/18)))
	for x in [22,485]:
		draw_line(Vector2(x,104),Vector2(x+435,104),Color("a48c64"),1)
		for i in range(5):draw_line(Vector2(x+i,14+i),Vector2(x+435,14+i),Color(0.33,0.24,0.12,0.07),1)
	for y in [60,150,240,330,420]:
		draw_arc(Vector2(463,y),9,0,PI,12,Color("796346"),2)

extends Area2D
var done := false

func _on_body_entered(body: Node) -> void:
	if done or not body.is_in_group("player"):
		return
	done = true
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.show_subtitle("박 상병  ·  살았네. ...일단은.", 2.5)
		await get_tree().create_timer(2.7).timeout
		hud.show_title("VERTICAL SLICE END\n다음: 마을 · 첫 번째 죽음 · 펜던트", 6.0)

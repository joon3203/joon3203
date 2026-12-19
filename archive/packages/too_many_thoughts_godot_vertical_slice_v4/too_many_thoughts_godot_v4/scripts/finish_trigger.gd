extends Area2D

@export_file("*.tscn") var next_scene_path := "res://scenes/Chapter2.tscn"
var done := false

func _on_body_entered(body: Node) -> void:
	if done or not body.is_in_group("player"):
		return

	# 마지막 적을 두고 그냥 달려서 챕터를 넘기는 것을 막는다.
	if not get_tree().get_nodes_in_group("enemy").is_empty():
		var hud = get_tree().get_first_node_in_group("hud")
		if hud:
			hud.show_subtitle("박 상병  ·  아직 적이 남았다. 뒤를 정리하고 가자.", 2.0)
		return

	done = true
	monitoring = false
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.show_subtitle("박 상병  ·  살았네. ...일단은.", 1.8)
	await get_tree().create_timer(2.0).timeout

	if next_scene_path.is_empty():
		return
	var err := get_tree().change_scene_to_file(next_scene_path)
	if err != OK:
		push_error("다음 장면 전환 실패: %s (error %d)" % [next_scene_path, err])

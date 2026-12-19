extends SceneTree

var main: Node
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures.append(label)

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._resume()
	await frames(40)
	var p = main.player
	check(p.is_on_floor(),"initial landing")
	var start_x: float = p.position.x
	Input.action_press("move_right")
	await frames(30)
	Input.action_release("move_right")
	check(p.position.x > start_x+50,"right movement")
	Input.action_press("jump")
	await frames(6)
	Input.action_release("jump")
	check(p.position.y < 280,"jump leaves ground")
	await frames(4)
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	check(p.jumps == 2 and p.velocity.y < 0,"double jump")
	await frames(80)
	check(p.is_on_floor(),"lands on roof")
	p.position = Vector2(343,300)
	p.facing = 1
	Input.action_press("attack")
	await frames(2)
	Input.action_release("attack")
	check(main.dummies[0].cut,"slash cuts dummy")
	Input.action_press("dash")
	await frames(3)
	Input.action_release("dash")
	check(p.dash_cooldown > 0.0 and p.velocity.x > 400,"dash velocity and cooldown")
	p.position = Vector2(600,500)
	await frames(3)
	check(p.position.x < 100 and p.dash_time == 0.0,"fall respawn resets dash")
	main.reset_game()
	await frames(30)
	Input.action_press("move_right")
	var release_for_second: bool = false
	for step in range(1500):
		if p.is_on_floor():
			Input.action_release("jump")
			release_for_second = false
			for platform in main.PLATFORMS:
				if absf(p.position.y-platform.position.y) < 3 and p.position.x > platform.position.x and p.position.x < platform.end.x and platform.end.x-p.position.x < 25:
					Input.action_press("jump")
		elif release_for_second:
			Input.action_press("jump")
			release_for_second = false
		elif p.jumps == 1 and p.velocity.y > -40:
			Input.action_release("jump")
			release_for_second = true
		if main.won:
			break
		await frames(1)
	Input.action_release("move_right")
	Input.action_release("jump")
	check(main.won,"full route reaches red gate")
	main._on_focus_lost()
	check(not p.enabled and main.title_panel.visible,"focus-loss pause")
	main._resume()
	check(p.enabled and not main.title_panel.visible,"resume")
	main.reset_game()
	check(not main.won and not main.dummies[0].cut,"restart restores state")
	print("RESULT: ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)

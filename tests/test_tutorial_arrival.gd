extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("run_test")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func run_test() -> void:
	root.get_node("CoreProgression").persistence_enabled = false
	var config = root.get_node("RunConfig")
	var saves = root.get_node("SaveSlots")
	saves.active_slot = 0
	saves.restoring = false
	config.total_dives = 0
	config.start_run("medium", {})
	var scene = load("res://scenes/RoguelikeRun.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	check(scene.state == "landing" and scene.room.show_controls, "First run needs landing and controls")
	check(not scene.player.controls_enabled and scene.enemies.get_child_count() == 0, "Landing must lock movement and delay enemies")
	scene._process_arrival(1.2)
	check(scene.player.position == scene.ARRIVAL.LANDING, "Robot must land on pad")
	scene._process_arrival(0.5)
	check(scene.state == "arrival" and scene.player.controls_enabled, "Landing must release movement")
	scene._enter_tower()
	check(scene.arrival_pending, "Tower cannot be entered from landing pad")
	if "--capture-tutorial" in OS.get_cmdline_user_args():
		# Let the robot's 3D viewport render before capturing the 2D courtyard.
		for frame in 8:
			await process_frame
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://reviews/tutorial-arrival.png")
		for sample in [[Vector2(768, 1500), "middle"], [scene.ARRIVAL.EXIT, "tower"]]:
			scene.player.position = sample[0]
			scene._process_arrival(2.0)
			var camera := scene.get_node("Camera2D") as Camera2D
			camera.reset_smoothing()
			camera.force_update_scroll()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://reviews/tutorial-%s.png" % sample[1])
	scene.player.position = scene.ARRIVAL.EXIT
	scene._enter_tower()
	check(scene.state == "combat" and not scene.arrival_pending, "Tower must start first combat chamber")
	scene.free()
	config.start_run("medium", {})
	scene = load("res://scenes/RoguelikeRun.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	check(scene.state == "landing" and not scene.room.show_controls, "Repeat run must land without instructions")
	scene.free()
	saves.restoring = true
	saves.checkpoint = {"run":{"run":{"arrival_pending":false}}}
	scene = load("res://scenes/RoguelikeRun.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	check(scene.state == "combat", "Combat save must resume without landing replay")
	scene.free()
	print("Tutorial arrival checks: ", "PASS" if failures == 0 else "FAIL")
	quit(failures)

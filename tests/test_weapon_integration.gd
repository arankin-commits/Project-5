extends SceneTree
var failures := 0
func _initialize() -> void:
	call_deferred("run_checks")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func run_checks() -> void:
	root.get_node("CoreProgression").persistence_enabled = false
	var config = root.get_node("RunConfig")
	var saves = root.get_node("SaveSlots")
	saves.active_slot = 0
	saves.restoring = false
	config.start_run("medium",{})
	var run = load("res://scenes/RoguelikeRun.tscn").instantiate()
	root.add_child(run)
	current_scene = run
	run._process_arrival(1.2)
	run._process_arrival(0.5)
	run.player.set_physics_process(false)
	var player = run.player
	player.swap_weapon()
	player.swap_timer = 0
	player.energy = 0
	var enemy = load("res://scripts/run_enemy.gd").new()
	run.enemies.add_child(enemy)
	enemy.position = player.position + Vector2(0,-180)
	enemy.set_physics_process(false)
	var before: float = enemy.health
	check(player.perform_attack(Vector2.UP),"Ranged activation failed")
	for i in 25:
		await physics_frame
	check(enemy.health < before and player.energy > 0,"Projectile failed to hit and restore energy in world")
	var stored_energy: float = player.energy
	var stored_ammo: int = player.weapon_state().ammo
	saves.active_slot = 1
	saves.save_run(run)
	check(saves.checkpoint.run.player.energy == stored_energy,"Energy missing from checkpoint")
	saves.restoring = true
	run.free()
	run = load("res://scenes/RoguelikeRun.tscn").instantiate()
	root.add_child(run)
	current_scene = run
	check(run.player.energy == stored_energy and run.player.weapon_state().ammo == stored_ammo and run.player.equipped_index == 1,"Load restored wrong weapon resources")
	run._process_arrival(1.2)
	run._process_arrival(0.5)
	var inventory: Node
	for child in run.get_children():
		if child.get_script() == load("res://scripts/weapon_inventory.gd"):
			inventory = child
	var event := InputEventAction.new()
	event.action = "inventory"
	event.pressed = true
	inventory._input(event)
	check(paused and inventory.opened,"Tab did not open inventory")
	await process_frame
	if "--capture-weapons" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://reviews/weapon-inventory.png")
	inventory.close_inventory()
	check(not paused,"Closing inventory left game paused")
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	run.player.position = run.ARRIVAL.EXIT
	run._unhandled_input(press)
	check(run.arrival_pending,"E press interacted before release")
	run.interact_press_time = Time.get_ticks_msec()-1000
	press.pressed = false
	run._unhandled_input(press)
	check(run.arrival_pending,"Holding E interacted")
	run.interact_press_time = Time.get_ticks_msec()
	run._unhandled_input(press)
	check(not run.arrival_pending,"Tap E failed to interact")
	run.free()
	saves.active_slot = 0
	await process_frame
	print("WEAPON_INTEGRATION_FAILURES=",failures)
	quit(failures)

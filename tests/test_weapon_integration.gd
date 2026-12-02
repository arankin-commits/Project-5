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
	var model = player.get_node("ModelVisual")
	var start_energy: float = player.energy
	check(player.perform_attack(Vector2.UP),"Energy cannon did not fire")
	check(model.current_clip == "Energy_Cannon_Fire" and model.reaction_time > 0,"Cannon animation not triggered by activation")
	check(player.energy < start_energy and player.weapon_state().ammo == 0,"Energy cannon used wrong resource")
	check(player.arm_origin("right") != player.arm_origin("left"),"Arm origins overlap")
	player.facing = Vector2.DOWN
	check(player.arm_origin("right").x < player.arm_origin("left").x,"Front-view cannon must be on the blueprint's screen left")
	player.attack_cooldown = 0
	player.attack_pose = 0
	model.advance_pose(0.1)
	player.perform_attack(Vector2.UP)
	check(model.pose_time == 0,"Repeated cannon fire did not restart clip")
	player.attack_pose = 0
	check(not run.use_grapple(Vector2.RIGHT),"Unequipped grapple bypassed arm selection")
	check(player.swap_weapon(),"Q did not switch to left arm")
	player.swap_timer = 0
	check(player.weapon_data().kind == "grapple","Left arm is not grapple")
	check(not player.perform_attack(Vector2.RIGHT),"Grapple should not connect to empty floor without an object or enemy")
	var g_target = load("res://scripts/run_enemy.gd").new()
	run.enemies.add_child(g_target)
	g_target.position = player.position + Vector2(180, 0)
	g_target.set_physics_process(false)
	await physics_frame
	check(player.perform_attack(Vector2.RIGHT),"Equipped grapple should launch toward an enemy or object")
	check(model.current_clip == "Grapple_Launch_Retract" and is_equal_approx(model.reaction_time, 0.256),"Grapple animation duration incorrect")
	player.clear_grapple_state()
	g_target.free()
	run._clear_projectiles()
	await process_frame
	player.swap_weapon()
	player.swap_timer = 0
	player.energy = 80
	player.attack_cooldown = 0
	var enemy = load("res://scripts/run_enemy.gd").new()
	run.enemies.add_child(enemy)
	enemy.position = player.position + Vector2(0,-180)
	enemy.set_physics_process(false)
	var before: float = enemy.health
	check(player.perform_attack(Vector2.UP),"Ranged activation failed")
	for i in 25:
		await physics_frame
	check(enemy.health < before and player.energy < 80,"Cannon projectile failed to hit or consume energy")
	player.attack_pose = 0
	check(player.swap_weapon(),"Failed to reselect left arm")
	player.swap_timer = 0
	check(not player.equipped_weapons.has("repeater"),"Repeater remains in player loadout")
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
	run.player.equipped_weapons = ["energy_blade","repeater"]
	run.player.equipped_index = 1
	run.player.weapon_states["repeater"] = {"ammo":42,"attack_cooldown":0.0,"special_cooldown":0.0}
	run.player.normalize_arm_loadout()
	check(not run.player.equipped_weapons.has("repeater") and not run.player.weapon_states.has("repeater"),"Legacy repeater was not removed")
	check(run.player.weapon_data().kind == "energy","Legacy selected repeater did not migrate to cannon")
	run.free()
	saves.active_slot = 0
	await process_frame
	print("WEAPON_INTEGRATION_FAILURES=",failures)
	quit(failures)

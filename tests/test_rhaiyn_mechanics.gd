extends SceneTree

const RUN := preload("res://scenes/RoguelikeRun.tscn")
const ENEMY := preload("res://scripts/run_enemy.gd")
const STEP := 1.0 / 60.0
const TEST_ORIGIN := Vector2(10000, 10000)

var run
var player
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	root.get_node("CoreProgression").persistence_enabled = false
	var config = root.get_node("RunConfig")
	config.start_run("medium", {})
	config.biome = "boiler"
	config.run_seed = 38417
	run = RUN.instantiate()
	root.add_child(run)
	current_scene = run
	player = run.player
	run._load_room(0)
	player.configure_skills([])
	run.room.hazards_enabled = false
	for enemy in run.enemies.get_children():
		enemy.active = false
	player.set_physics_process(false)
	player.global_position = TEST_ORIGIN
	player.invulnerability = 0.0
	await physics_frame
	player.swap_weapon()
	player.swap_timer = 0.0
	await _check_grapple()
	await _check_slams()
	_check_dodge()
	await _play_combat_room()
	run.queue_free()
	await process_frame
	print("RHAIYN_MECHANICS_CHECKS=", checks, " FAILURES=", failures)
	quit(1 if failures else 0)

func _wall(point: Vector2) -> StaticBody2D:
	var wall := StaticBody2D.new()
	wall.collision_layer = 8
	wall.position = point
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(20, 140)
	collider.shape = shape
	wall.add_child(collider)
	run.add_child(wall)
	return wall

func _check_grapple() -> void:
	var mask: int = player.collision_mask
	player.collision_mask = 9
	var blocked := _wall(TEST_ORIGIN + Vector2(23, 0))
	await physics_frame
	check(not run.use_grapple(Vector2.ZERO) and player.grapple_cooldown == 0, "Zero aim started Grapple cooldown")
	check(not run.use_grapple(Vector2.RIGHT) and player.grapple_cooldown == 0, "A wall flush with the player started Grapple cooldown")
	blocked.free()
	await physics_frame
	check(not run.use_grapple(Vector2.RIGHT) and player.grapple_cooldown == 0, "Empty floor started Grapple")
	var far_wall := _wall(TEST_ORIGIN + Vector2(400, 0))
	var enemy = _test_enemy(TEST_ORIGIN + Vector2(240, 0))
	await physics_frame
	var spawn: Vector2 = enemy.global_position
	check(run.use_grapple(Vector2.RIGHT, 800.0), "Grapple did not activate toward an enemy within range")
	check(player.grapple_active and player.grapple_target.x < spawn.x and player.grapple_target.x <= TEST_ORIGIN.x + 227.0, "Grapple did not target the enemy rather than empty floor")
	check(player.grapple_cooldown == 4.0, "Grapple did not immediately set the 4 s cooldown")
	Input.action_press("move_left")
	player._physics_process(STEP)
	Input.action_release("move_left")
	check(is_equal_approx(player.global_position.distance_to(TEST_ORIGIN), 420.0 * STEP), "Grapple movement did not use 420 px/s or was overridden by movement input")
	check(enemy.global_position == spawn, "Grapple displaced an enemy")
	for i in 60:
		if not player.grapple_active:
			break
		player._physics_process(STEP)
	check(not player.grapple_active and player.global_position.x <= TEST_ORIGIN.x + 227.0, "Grapple did not stop at the enemy target")
	check(player.momentum_timer == 1.5, "Finished Grapple did not create exactly 1.5 s of Momentum")
	check(not run.use_grapple(Vector2.RIGHT), "Grapple cooldown allowed another cast after travel")
	player._physics_process(1.49)
	check(player.momentum_timer > 0.0, "Momentum expired before 1.5 s")
	player._physics_process(0.02)
	check(player.momentum_timer == 0.0, "Momentum did not expire")
	enemy.free()
	far_wall.free()
	player.global_position = TEST_ORIGIN
	player.grapple_cooldown = 0.0
	var wall := _wall(TEST_ORIGIN + Vector2(100, 0))
	await physics_frame
	check(run.use_grapple(Vector2.RIGHT), "Grapple rejected the clear segment before a wall")
	check(player.grapple_target.x <= TEST_ORIGIN.x + 77.0, "The targeting sweep ignored the player radius or layer 8 wall")
	for i in 30:
		if not player.grapple_active:
			break
		player._physics_process(STEP)
	check(not player.grapple_active and player.global_position.x <= TEST_ORIGIN.x + 77.0, "Grapple crossed solid geometry")
	# A solid entering the path after targeting still blocks travel.
	wall.free()
	var anchor_wall := _wall(TEST_ORIGIN + Vector2(260, 0))
	player.global_position = TEST_ORIGIN
	player.grapple_cooldown = 0.0
	await physics_frame
	check(run.use_grapple(Vector2.RIGHT), "Second clear Grapple toward wall did not start")
	wall = _wall(TEST_ORIGIN + Vector2(100, 0))
	await physics_frame
	for i in 30:
		if not player.grapple_active:
			break
		player._physics_process(STEP)
	check(not player.grapple_active and player.global_position.x <= TEST_ORIGIN.x + 77.0 and player.momentum_timer == 1.5, "A travel collision did not stop Grapple and grant Momentum")
	wall.free()
	anchor_wall.free()
	player.collision_mask = mask

func _test_enemy(point: Vector2, hull := 200.0):
	var enemy := ENEMY.new()
	enemy.target = player
	enemy.active = false
	enemy.position = point
	run.enemies.add_child(enemy)
	enemy.health = hull
	enemy.max_health = hull
	return enemy

func _check_slams() -> void:
	var mask: int = player.collision_mask
	player.collision_mask = 9
	var anchor := _wall(TEST_ORIGIN + Vector2(300, 0))
	await physics_frame
	player.clear_grapple_state()
	player.global_position = TEST_ORIGIN
	player.damage_multiplier = 1.0
	check(not player.start_ground_slam() and player.ground_slam_cooldown == 0, "Grounded Slam started or consumed cooldown")
	var inner = _test_enemy(TEST_ORIGIN + Vector2(0, 90))
	var second = _test_enemy(TEST_ORIGIN + Vector2(-40, 0))
	var outside_normal = _test_enemy(TEST_ORIGIN + Vector2(0, 91))
	var outer = _test_enemy(TEST_ORIGIN + Vector2(0, 150))
	var beyond = _test_enemy(TEST_ORIGIN + Vector2(0, 151))
	var dead = _test_enemy(TEST_ORIGIN, 0.0)
	var dead_hits: Array[float] = []
	dead.damaged.connect(func(damage: float, _direction: Vector2, _element: String): dead_hits.append(damage))
	var hull: float = run.health
	player.grapple_cooldown = 0.0
	check(run.use_grapple(Vector2.RIGHT) and player.start_ground_slam(), "Slam failed during Grapple travel")
	check(not player.grapple_active and player.velocity == Vector2.ZERO and player.global_position == TEST_ORIGIN, "Slam did not cancel Grapple in place")
	check(player.momentum_timer == 0.0, "Canceled Grapple granted Momentum")
	check(inner.health == 170 and second.health == 170 and outside_normal.health == 200, "Normal Slam did not deal 30 exactly once per enemy within 90 px")
	check(player.grapple_cooldown == 2.0, "Two enemies refunded more than 2 s of Grapple cooldown")
	check(player.ground_slam_cooldown == 5.0, "Slam did not start a 5 s cooldown")
	player.momentum_timer = 1.5
	check(not player.start_ground_slam(), "Slam cooldown allowed a second cast")
	player._physics_process(5.0)
	check(player.ground_slam_cooldown == 0.0, "Slam cooldown did not tick to zero")
	player.momentum_timer = 1.5
	player.grapple_cooldown = 1.4
	check(player.start_ground_slam(), "Momentum did not allow Slam")
	check(inner.health == 120 and outer.health == 150 and beyond.health == 200, "Momentum Slam did not deal 50 exactly once per enemy within 150 px")
	check(player.grapple_cooldown == 0.0, "Grapple refund did not clamp to zero")
	check(dead_hits.is_empty() and run.health == hull, "Ground Slam hit a dead enemy or the player")
	player.ground_slam_cooldown = 0.0
	player.grapple_cooldown = 3.0
	player.damage_multiplier = 1.25
	check(player.start_ground_slam() and outer.health == 87.5 and player.grapple_cooldown == 1.0, "Momentum Slam missed the combat multiplier or exact 2 s refund")
	for enemy in [inner, second, outside_normal, outer, beyond, dead]:
		enemy.free()
	player.ground_slam_cooldown = 0.0
	player.grapple_cooldown = 3.0
	check(player.start_ground_slam() and player.grapple_cooldown == 3.0, "A missed Slam changed Grapple cooldown")
	player.ground_slam_cooldown = 0.0
	player.grapple_cooldown = 0.0
	check(run.use_grapple(Vector2.RIGHT) and player.start_ground_slam() and player.grapple_cooldown == 4.0, "A missed airborne Slam changed Grapple cooldown")
	player.damage_multiplier = 1.0
	anchor.free()
	player.collision_mask = mask

func _check_dodge() -> void:
	player.clear_grapple_state()
	var base_duration: float = player.dash_duration
	var base_distance: float = _measure_dodge()
	check(absf(base_distance - player.dash_speed * base_duration) < 0.02, "Normal Dodge departed from current base distance")
	player.momentum_timer = 1.5
	var momentum_distance: float = _measure_dodge()
	check(absf(momentum_distance - base_distance * 1.5) < 0.02 and player.dash_duration == base_duration, "Momentum Dodge did not add exactly 50% distance using the current base duration")
	player.momentum_timer = 0.01
	player.dash_cooldown = 0.0
	player.invulnerability = 0.0
	check(player.start_dash(Vector2.RIGHT) and is_equal_approx(player.dash_timer, base_duration * 1.5), "Momentum Dodge duration was not 1.5x")
	check(is_equal_approx(player.invulnerability, base_duration * 0.75), "Momentum Dodge invulnerability was not half the effective duration")
	for i in 7:
		player._physics_process(STEP)
	player.apply_enemy_status("weaken", 1.0, player)
	check(player.momentum_timer == 0.0 and not player.enemy_statuses.has("weaken"), "First-half status protection changed when Momentum expired mid-dash")
	check(not player.take_damage(1) and player.perfect_triggered, "First-half Momentum Dodge did not trigger Perfect Dodge")
	run._end_perfect_slow()
	for i in 2:
		player._physics_process(STEP)
	player.apply_enemy_status("weaken", 1.0, player)
	check(player.dash_timer > 0 and player.enemy_statuses.has("weaken") and player.take_damage(1), "Second-half Momentum Dodge incorrectly blocked damage or status")
	player.clear_enemy_statuses()
	player.cards.assign(["light_speed"])
	player.invulnerability = 0.0
	player.dash_cooldown = 0.0
	player.momentum_timer = 1.5
	var start: Vector2 = player.global_position
	check(player.start_dash(Vector2.RIGHT) and absf(start.distance_to(player.global_position) - base_distance * 1.5) < 0.02, "Light Speed lost its instant travel or Momentum scaling")
	check(is_equal_approx(player.invulnerability, player.dash_timer), "Light Speed lost its existing full-dash protection")
	player.cards.clear()

func _measure_dodge() -> float:
	player.global_position = TEST_ORIGIN
	player.dash_cooldown = 0.0
	player.invulnerability = 0.0
	check(player.start_dash(Vector2.RIGHT), "Dodge rejected in open space")
	for i in 30:
		if player.dash_timer <= 0:
			break
		player._physics_process(STEP)
	return player.global_position.distance_to(TEST_ORIGIN)

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _mouse_button(button_index: MouseButton, down: bool, cursor: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button_index
	event.pressed = down
	event.position = cursor
	event.global_position = cursor
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _mouse_left(down: bool, cursor: Vector2) -> void:
	_mouse_button(MOUSE_BUTTON_LEFT, down, cursor)

func _mouse_right(down: bool, cursor: Vector2) -> void:
	_mouse_button(MOUSE_BUTTON_RIGHT, down, cursor)

func _capture(name: String) -> void:
	if DisplayServer.get_name() != "headless" and "--capture-rhaiyn" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var file := OS.get_environment("TEMP").path_join("project5-rhaiyn-" + name + ".png")
		check(root.get_texture().get_image().save_png(file) == OK, "Could not save rendered " + name)

func _clear_heading(distance: float) -> Vector2:
	for i in 16:
		var direction := Vector2.from_angle(i * TAU / 16.0)
		if not player.move_and_collide(direction * distance, true):
			return direction
	return Vector2.ZERO

func _combat_lane(distance: float) -> Vector2:
	var center: Vector2 = run.room.world_bounds.get_center()
	var points: Array[Vector2] = run.room.safe_spawns(12, run.rng)
	points.sort_custom(func(a: Vector2, b: Vector2): return a.distance_squared_to(center) < b.distance_squared_to(center))
	for point in points:
		player.global_position = point
		var heading := _clear_heading(distance)
		if heading != Vector2.ZERO:
			return heading
	return Vector2.ZERO

func _play_combat_room() -> void:
	run._load_room(0)
	player.configure_skills([])
	player.grapple_cooldown = 0.0
	player.ground_slam_cooldown = 0.0
	player.perfect_reward_timer = 0.0
	run.room.hazards_enabled = false
	for enemy in run.enemies.get_children():
		enemy.active = false
		enemy.global_position = Vector2(-2000, -2000)
	await physics_frame
	var direction := _combat_lane(360.0)
	var start: Vector2 = player.global_position
	check(direction != Vector2.ZERO, "No clear corridor in the seeded combat room")
	if direction == Vector2.ZERO:
		return
	var camera: Camera2D = run.get_node("Camera2D")
	camera.position = run.room.camera_target(start)
	camera.reset_smoothing()
	camera.force_update_scroll()
	var destination := start + direction * 135.0
	var cursor := root.get_canvas_transform() * destination
	root.warp_mouse(cursor)
	var motion := InputEventMouseMotion.new()
	motion.position = cursor
	motion.global_position = cursor
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	player.set_physics_process(true)
	if player.weapon_data().kind != "grapple":
		_key(KEY_Q, true)
		await physics_frame
		await physics_frame
		_key(KEY_Q, false)
		for i in 12:
			if player.swap_timer <= 0.0:
				break
			await physics_frame
	check(player.weapon_data().kind == "grapple", "Q did not switch to left-arm Grapple")
	_key(KEY_E, true)
	_key(KEY_E, false)
	check(player.ground_slam_cooldown == 0.0, "E activated Slam on the ground in the combat room")
	_mouse_left(true, cursor)
	await physics_frame
	await physics_frame
	_mouse_left(false, cursor)
	check(not player.grapple_active and player.grapple_cooldown == 0.0, "Left click connected Grapple to empty floor instead of objects/enemies")
	var target = run.enemies.get_child(0)
	target.global_position = player.global_position + direction * 75.0
	target.health = 400.0
	player.ground_slam_cooldown = 0.0
	player.special_cooldown = 0.0
	_mouse_right(true, cursor)
	await physics_frame
	await physics_frame
	_mouse_right(false, cursor)
	check(player.ground_slam_cooldown > 0.0 and target.health < 400.0, "RMB special on grapple arm did not perform grounded Ground Slam")
	player.ground_slam_cooldown = 0.0
	player.special_cooldown = 0.0
	player.attack_pose = 0.0
	target.global_position = start + direction * 200.0
	target.health = 400.0
	player.facing = direction
	await physics_frame
	_key(KEY_J, true)
	await physics_frame
	await physics_frame
	_key(KEY_J, false)
	check(player.grapple_active and player.global_position.distance_to(start) > 0.0, "Primary attack (J) on grapple arm did not start visible Grapple travel toward enemy")
	await _capture("grapple")
	for i in 70:
		if not player.grapple_active:
			break
		await physics_frame
	check(player.momentum_timer > 0.0, "No Momentum after the input-driven Grapple")
	await _capture("momentum")
	target.global_position = player.global_position + direction * 125.0
	target.health = 400.0
	var remaining: float = player.grapple_cooldown
	_mouse_right(true, cursor)
	await physics_frame
	await physics_frame
	_mouse_right(false, cursor)
	check(is_equal_approx(target.health, 350.0), "Special (RMB) on grapple arm did not land a 50-damage Momentum Slam at 125 px")
	check(absf(player.grapple_cooldown - (remaining - 2.0)) < 0.06, "Input-driven Momentum Slam did not refund 2 s")
	await create_timer(0.26).timeout
	await _capture("momentum-slam")
	var config = run.config
	config.pick_element("fire")
	player.energy = 100.0
	_key(KEY_F, true)
	await physics_frame
	await physics_frame
	_key(KEY_F, false)
	check(player.energy == 75 and player.core_cooldown > 0, "Physical F did not trigger Core Burst")
	_key(KEY_Q, true)
	await physics_frame
	await physics_frame
	_key(KEY_Q, false)
	for i in 12:
		if player.swap_timer <= 0.0:
			break
		await physics_frame
	check(player.weapon_data().kind == "energy", "Q did not switch back to Right-arm Energy Cannon")
	target.global_position = player.global_position + direction * 65.0
	player.facing = direction
	var enemy_hull: float = target.health
	_key(KEY_J, true)
	await physics_frame
	await physics_frame
	await physics_frame
	_key(KEY_J, false)
	check(target.health < enemy_hull, "Physical J did not damage an enemy with a normal strike")
	for i in 30:
		if player.attack_cooldown <= 0.0 and player.special_cooldown <= 0.0:
			break
		await physics_frame
	target.global_position = player.global_position + direction * 65.0
	enemy_hull = target.health
	_key(KEY_K, true)
	await physics_frame
	await physics_frame
	_key(KEY_K, false)
	for i in 10:
		if target.health < enemy_hull:
			break
		await physics_frame
	check(target.health < enemy_hull and player.special_cooldown > 0, "Physical K did not damage an enemy with a Heavy Strike")
	for i in 240:
		if player.grapple_cooldown <= 0.0:
			break
		await physics_frame
	player.swap_weapon()
	player.swap_timer = 0.0
	var dodge_lane := _clear_heading(275.0)
	if dodge_lane == Vector2.ZERO:
		dodge_lane = _combat_lane(275.0)
	check(dodge_lane != Vector2.ZERO, "No clear Dodge lane in the seeded combat room")
	if dodge_lane == Vector2.ZERO:
		return
	target.global_position = player.global_position + dodge_lane * 120.0
	await physics_frame
	check(run.use_grapple(dodge_lane, 120.0), "Grapple could not activate again after the refund")
	for i in 30:
		if not player.grapple_active:
			break
		await physics_frame
	start = player.global_position
	player.facing = dodge_lane
	_key(KEY_SPACE, true)
	await physics_frame
	await physics_frame
	_key(KEY_SPACE, false)
	check(is_equal_approx(player.effective_dash_duration, 0.27), "Physical Space did not start the Momentum Dodge")
	await _capture("momentum-dodge")
	for i in 25:
		if player.dash_timer <= 0.0:
			break
		await physics_frame
	check(absf(player.global_position.distance_to(start) - 229.5) < 0.2, "Live Momentum Dodge did not travel 229.5 px in the clear corridor")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	check(paused, "Escape did not open the run pause menu")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	check(not paused, "Escape did not resume the run")
	run.rooms[run.room_index].reward = "weapon_upgrade"
	run.wave_index = run.rooms[run.room_index].waves.size() - 1
	for enemy in run.enemies.get_children():
		enemy.take_damage(10000.0)
	await process_frame
	check(run.state == "reward" and is_instance_valid(run.reward_item), "Combat did not enter the reward state")
	player.global_position = run.reward_item.global_position
	_key(KEY_E, true)
	_key(KEY_E, false)
	check(run.hud.modal.visible and not player.controls_enabled, "Physical E no longer claims the reward")
	check(run.choose_reward(run.reward_choices[0].id), "Reward selection failed")
	player.global_position = run.room.exit_positions[0]
	_key(KEY_E, true)
	_key(KEY_E, false)
	await process_frame
	check(run.room_index == 1 and run.state == "combat", "Physical E no longer continues to the next room")

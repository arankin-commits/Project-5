extends SceneTree

const BULLET := preload("res://scripts/player_bullet.gd")
const ROCK := preload("res://scripts/player_rock_projectile.gd")
const ENEMY := preload("res://scripts/run_enemy.gd")
const ROBOT := preload("res://scripts/medium_robot.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAILURE: " + message)
	else:
		print("  PASS: " + message)

func _spawn_wall(parent: Node, rect: Rect2, layer := 1) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.position = rect.position + rect.size * 0.5
	var col := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	col.shape = box
	body.add_child(col)
	parent.add_child(body)
	return body

func _fire_bullet(stage: Node2D, enemies_node: Node2D, player: CharacterBody2D, dir: Vector2, heavy := false) -> Node2D:
	var bullet := BULLET.new()
	player.facing = dir.normalized()
	bullet.position = player.arm_origin("right")
	bullet.direction = dir.normalized()
	var data: Dictionary = player.weapon_data().duplicate(true)
	data.heavy = heavy
	bullet.shot = data
	bullet.shooter = player
	bullet.enemies = enemies_node
	stage.add_child(bullet)
	return bullet

func _run() -> void:
	print("--- Running test_bullet_hitboxes.gd ---")
	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage

	var enemies_node := Node2D.new()
	stage.add_child(enemies_node)

	var player := ROBOT.new()
	player.position = Vector2(400, 400)
	stage.add_child(player)
	player.set_physics_process(false)

	# 1. Horizontal right/left/down/up shots hit Medium enemies from arm_origin
	for case in [
		["right", Vector2.RIGHT, Vector2(580, 400), "Medium"],
		["left", Vector2.LEFT, Vector2(220, 400), "Medium"],
		["up", Vector2.UP, Vector2(400, 220), "Medium"],
		["down", Vector2.DOWN, Vector2(400, 580), "Medium"],
		["tiny right", Vector2.RIGHT, Vector2(560, 400), "Tiny"],
		["large left", Vector2.LEFT, Vector2(240, 400), "Large"]
	]:
		var enemy := ENEMY.new()
		enemy.enemy_size = case[3]
		enemy.position = case[2]
		enemies_node.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.enemy_size = case[3]
		var before := enemy.health
		_fire_bullet(stage, enemies_node, player, case[1])
		for _i in 20:
			await physics_frame
		check(enemy.health < before, "Bullet hit failed for %s (%s)" % [case[0], case[3]])
		enemy.free()

	# 2. Enemies standing behind the shooter are NOT hit
	var rear_enemy := ENEMY.new()
	rear_enemy.position = player.position + Vector2(0, 30)
	enemies_node.add_child(rear_enemy)
	rear_enemy.set_physics_process(false)
	var rear_before := rear_enemy.health
	_fire_bullet(stage, enemies_node, player, Vector2.UP)
	for _i in 15:
		await physics_frame
	check(rear_enemy.health == rear_before, "Shot fired UP hit enemy standing behind player")
	rear_enemy.free()

	# 3. Layer 8 (pit / partial cover) does NOT block player bullets, while Layer 1 wall DOES block them
	var pit := _spawn_wall(stage, Rect2(480, 360, 40, 80), 8)
	var across_pit := ENEMY.new()
	across_pit.position = Vector2(580, 400)
	enemies_node.add_child(across_pit)
	across_pit.set_physics_process(false)
	var pit_before := across_pit.health
	_fire_bullet(stage, enemies_node, player, Vector2.RIGHT)
	for _i in 20:
		await physics_frame
	check(across_pit.health < pit_before, "Layer 8 pit/cover blocked player bullet")
	across_pit.free()
	pit.free()

	var solid_wall := _spawn_wall(stage, Rect2(480, 350, 30, 100), 1)
	var behind_wall := ENEMY.new()
	behind_wall.position = Vector2(580, 400)
	enemies_node.add_child(behind_wall)
	behind_wall.set_physics_process(false)
	var wall_before := behind_wall.health
	_fire_bullet(stage, enemies_node, player, Vector2.RIGHT)
	for _i in 20:
		await physics_frame
	check(behind_wall.health == wall_before, "Player bullet shot through Layer 1 solid wall")
	behind_wall.free()
	solid_wall.free()

	# 4. Top-wall edge: player standing just below north wall shooting DOWN should not collide with north wall
	var north_wall := _spawn_wall(stage, Rect2(300, 375, 200, 10), 1)
	var south_enemy := ENEMY.new()
	south_enemy.position = Vector2(400, 520)
	enemies_node.add_child(south_enemy)
	south_enemy.set_physics_process(false)
	var south_before := south_enemy.health
	_fire_bullet(stage, enemies_node, player, Vector2.DOWN)
	for _i in 20:
		await physics_frame
	check(south_enemy.health < south_before, "North wall behind player blocked downward shot from arm_origin")
	south_enemy.free()
	north_wall.free()

	# 5. Aim origin aligns with chest height rather than feet
	var aim_pos := player.aim_origin()
	check(aim_pos.y < player.global_position.y - 20.0, "aim_origin should be elevated to torso height")

	# 6. Heavy energy shot sets shot.heavy = true
	var recorded_shots: Array = []
	player.ranged_requested.connect(func(_o, _d, shot): recorded_shots.append(shot))
	player.attack_cooldown = 0.0
	player.special_cooldown = 0.0
	player.energy = 100.0
	check(player.perform_attack(Vector2.RIGHT, true), "Special attack failed to fire")
	check(recorded_shots.size() == 1 and bool(recorded_shots[0].get("heavy", false)) == true, "Special shot missing heavy flag")

	# 7. Rock projectile does not destroy friendly player bullets
	var proj_node := Node2D.new()
	stage.add_child(proj_node)
	var friendly_bullet := BULLET.new()
	friendly_bullet.position = Vector2(450, 400)
	friendly_bullet.direction = Vector2.RIGHT
	friendly_bullet.shot = player.weapon_data().duplicate(true)
	friendly_bullet.shooter = player
	proj_node.add_child(friendly_bullet)
	var rock := ROCK.new()
	rock.position = Vector2(445, 400)
	rock.velocity = Vector2.RIGHT * 480.0
	rock.origin_player = player
	rock.enemies_node = enemies_node
	rock.projectiles_node = proj_node
	proj_node.add_child(rock)
	await physics_frame
	check(is_instance_valid(friendly_bullet) and not friendly_bullet.is_queued_for_deletion(), "Rock projectile destroyed friendly player bullet")
	friendly_bullet.free()
	rock.free()
	proj_node.free()

	# 8. Grapple works across layer 8 pit and near north wall in RoguelikeRun
	var config = root.get_node("RunConfig")
	var saves = root.get_node("SaveSlots")
	root.get_node("CoreProgression").persistence_enabled = false
	saves.active_slot = 0
	saves.restoring = false
	config.start_run("medium", {})
	var run = load("res://scenes/RoguelikeRun.tscn").instantiate()
	root.add_child(run)
	run._process_arrival(1.2)
	run._process_arrival(0.5)
	run.state = "combat"
	run.player.set_physics_process(false)
	run.player.swap_weapon()
	run.player.swap_timer = 0.0
	run.player.grapple_cooldown = 0.0
	run.player.position = Vector2(500, 500)
	var g_pit := _spawn_wall(run.room, Rect2(560, 460, 40, 80), 8)
	var g_north := _spawn_wall(run.room, Rect2(400, 475, 200, 10), 1)
	var g_enemy := ENEMY.new()
	# A sentry stays in place on its own but can run the grapple-drag physics.
	g_enemy.kind = "sentry"
	g_enemy.target = run.player
	g_enemy.position = Vector2(680, 500)
	run.enemies.add_child(g_enemy)
	var grappled: bool = run.use_grapple(Vector2.RIGHT)
	check(grappled, "Grapple failed to activate")
	check(run.player.grapple_active and run.player.grapple_target.x > 560.0 and g_enemy.position.x == 680.0, "Grapple across pit near north wall failed to zip player without displacing enemy")
	run.player.clear_grapple_state()
	var g_enemy_ref: WeakRef = weakref(g_enemy)
	g_enemy.free()
	g_pit.free()
	g_north.free()

	# 9. Bullet types: energy vs physical bullet tints, combo finisher & heavy radii, and core elemental effects
	var energy_b := BULLET.new()
	energy_b.shot = {"kind": "energy", "element": "regular", "heavy": false, "combo": 1}
	check(energy_b.bullet_tint() == Color("65efff"), "Energy bullet tint incorrect")
	check(energy_b.bullet_radius() == 4.0, "Normal energy bullet radius incorrect")
	energy_b.shot = {"kind": "energy", "element": "regular", "heavy": false, "combo": 3}
	check(energy_b.bullet_radius() == 5.5, "Combo 3 finisher bullet radius incorrect")
	energy_b.shot = {"kind": "energy", "element": "regular", "heavy": true, "combo": 1}
	check(energy_b.bullet_radius() == 8.0, "Heavy special bullet radius incorrect")
	var phys_b := BULLET.new()
	phys_b.shot = {"kind": "bullet", "element": "regular", "heavy": false, "combo": 1}
	check(phys_b.bullet_tint() == Color("ff6941"), "Physical bullet tint incorrect")
	energy_b.free()
	phys_b.free()

	# Ranged shot with Fire Core applies Burn on hit without stagger
	run.player.swap_weapon()
	run.player.swap_timer = 0.0
	run.player.attack_cooldown = 0.0
	run.player.energy = 100.0
	run.config.core_elements = ["fire"]
	var fire_target := ENEMY.new()
	fire_target.position = run.player.position + Vector2(180, 0)
	run.enemies.add_child(fire_target)
	fire_target.set_physics_process(false)
	var ft_before := fire_target.health
	check(run.player.perform_attack(Vector2.RIGHT), "Cannon with fire core failed to fire")
	for _i in 20:
		await physics_frame
	check(fire_target.health < ft_before and fire_target.elemental_state.is_burning(), "Energy cannon with Fire Core failed to burn enemy")
	check(fire_target.wall_stun_timer == 0.0, "Energy cannon bullet must not stagger enemy")
	fire_target.free()

	# 10. Character animations: player reel/stagger & enemy recover/sidestep/locomotion
	var p_view = run.player.get_node("ModelVisual")
	run.player.enemy_statuses["reel"] = {"remaining": 0.5, "source": g_enemy_ref, "distance": 40.0, "duration": 0.5, "clock": 0.0}
	p_view._process(0.016)
	check(p_view.current_clip == "Grapple_Drag", "Player reel status did not play Grapple_Drag")
	run.player.enemy_statuses.clear()

	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/industrial.json"))
	var scrambler = load("res://scripts/industrial_enemy.gd").new()
	scrambler.design = catalog["industrial_07"]
	scrambler.target = run.player
	run.enemies.add_child(scrambler)
	scrambler.set_physics_process(false)
	var s_view = scrambler.get_node("ModelVisual")
	scrambler.attack_kind = "sidestep"
	scrambler.state = "charge"
	scrambler.attack_generation = 1
	s_view._process(0.016)
	check(s_view.current_clip == "Dash", "Sidestep should play Dash instead of " + s_view.current_clip)
	scrambler.attack_kind = "shot"
	scrambler.state = "recover"
	scrambler.release_timer = 0.3
	scrambler.wall_stun_timer = 0.0
	scrambler.attack_generation = 2
	s_view._process(0.016)
	check(s_view.current_clip != "Stagger", "Enemy attack recovery incorrectly played Stagger")
	check(s_view.current_clip == "Deploy_Aim_Laser", "Signal Scrambler shot should play Deploy_Aim_Laser, got " + s_view.current_clip)
	scrambler.state = "chase"
	scrambler.release_timer = 0.0
	scrambler.velocity = Vector2(320, 0)
	s_view._process(0.016)
	check(s_view.current_clip == "Run", "Fast grounded enemy should play Run, got " + s_view.current_clip)
	scrambler.free()

	var wasp = load("res://scripts/industrial_enemy.gd").new()
	wasp.design = catalog["industrial_00"]
	wasp.target = run.player
	run.enemies.add_child(wasp)
	wasp.set_physics_process(false)
	var w_view = wasp.get_node("ModelVisual")
	wasp.state = "chase"
	wasp.velocity = Vector2(180, 0)
	w_view._process(0.016)
	check(w_view.current_clip == "Slow_Flight", "Slow flying enemy should play Slow_Flight, got " + w_view.current_clip)
	wasp.velocity = Vector2(320, 0)
	w_view._process(0.016)
	check(w_view.current_clip == "Fast_Flight", "Fast flying enemy should play Fast_Flight, got " + w_view.current_clip)
	wasp.free()

	# 11. Industrial enemy shot passes is_projectile = true (no Elemental Armor retaliation)
	run.player_cards.append("lightning_armor")
	run.player.invulnerability = 0.0
	run.player_armor_cooldown = 0.0
	var shooter_enemy := ENEMY.new()
	shooter_enemy.position = run.player.position + Vector2(100, 0)
	run.enemies.add_child(shooter_enemy)
	shooter_enemy.set_physics_process(false)
	var se_hp := shooter_enemy.health
	var ind_shot = load("res://scripts/industrial_attack.gd").new()
	ind_shot.source = shooter_enemy
	ind_shot.target = run.player
	ind_shot.spec = {"kind": "shot", "damage": 5.0}
	run.add_child(ind_shot)
	ind_shot.hit()
	check(shooter_enemy.health == se_hp, "Industrial enemy projectile triggered Elemental Armor retaliation")
	ind_shot.free()
	shooter_enemy.free()

	# 12. Industrial enemy bullet styles & Shearblade cone clip match combat lab
	var rail_enemy = load("res://scripts/industrial_enemy.gd").new()
	rail_enemy.design = catalog["industrial_13"]
	rail_enemy.target = run.player
	run.enemies.add_child(rail_enemy)
	rail_enemy.set_physics_process(false)
	check(str(rail_enemy._shot_style().bullet_style) == "rail", "Rail Lancer style incorrect")
	rail_enemy.free()

	var orb_enemy = load("res://scripts/industrial_enemy.gd").new()
	orb_enemy.design = catalog["industrial_20"]
	orb_enemy.target = run.player
	run.enemies.add_child(orb_enemy)
	orb_enemy.set_physics_process(false)
	check(str(orb_enemy._shot_style().bullet_style) == "orb", "Arc Drone orb style incorrect")
	orb_enemy.free()

	var shearblade = load("res://scripts/industrial_enemy.gd").new()
	shearblade.design = catalog["industrial_11"]
	shearblade.target = run.player
	run.enemies.add_child(shearblade)
	shearblade.set_physics_process(false)
	shearblade.attack_kind = "cone"
	shearblade.move_index = 1
	shearblade.state = "windup"
	var sb_view = shearblade.get_node("ModelVisual")
	sb_view._process(0.016)
	check(sb_view.current_clip == "Saw_Two_Hit", "Shearblade cone attack should play Saw_Two_Hit, got " + sb_view.current_clip)
	shearblade.free()

	run.free()
	stage.free()
	await process_frame

	print("--- BULLET_HITBOX_CHECKS=%d FAILURES=%d ---" % [checks, failures])
	quit(1 if failures > 0 else 0)

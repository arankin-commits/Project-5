extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAILURE: " + message)
	else:
		print("  PASS: " + message)

func _run() -> void:
	print("--- Running test_architecture_drops_ship_cards.gd ---")
	root.get_node("CoreProgression").persistence_enabled = false
	var config = root.get_node("RunConfig")
	var saves = root.get_node("SaveSlots")
	saves.active_slot = 0
	saves.restoring = false
	config.start_run("medium", {})

	var run = load("res://scenes/RoguelikeRun.tscn").instantiate()
	root.add_child(run)
	run._process_arrival(1.2)
	run._process_arrival(0.5)
	run.arrival_pending = false
	run.state = "combat"
	run.living_enemies = 5
	run.player.set_physics_process(false)
	run.player.position = Vector2(500, 500)

	# Task 1: Architecture & Grapple Ground Slam
	check(run.arch_main != null and run.arch_main.wave_manager != null and run.arch_main.hud != null and run.arch_main.progression != null and run.arch_main.player != null, "ArchMain binds WaveManager, HUD, Progression, and Player")
	check(run.player.arch_player != null and run.player.arch_player.energy_blast != null and run.player.arch_player.energy_recharge != null and run.player.arch_player.grapple != null and run.player.arch_player.ground_slam != null and run.player.arch_player.dodge != null, "ArchPlayer binds EnergyBlast, EnergyRecharge, Grapple, GroundSlam, Dodge")
	check(run.player.swap_weapon(), "Switch to left-arm grapple")
	run.player.swap_timer = 0.0
	check(run.player.weapon_data().kind == "grapple" and str(run.player.weapon_data().get("special_name", "")) == "Ground Slam", "Left-arm Grapple must have Ground Slam configured as special")
	var ind_script := preload("res://scripts/industrial_enemy.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/industrial.json"))
	var e1 = ind_script.new()
	e1.design = catalog["industrial_03"]
	e1.target = run.player
	e1.position = Vector2(500, 420) # Behind/upward, inside slam radius (90), tests 360-deg Ground Slam
	e1.active = true
	e1.defeated.connect(run._on_enemy_defeated)
	run.enemies.add_child(e1)
	e1.set_physics_process(false)
	var e_anchor = ind_script.new()
	e_anchor.design = catalog["industrial_03"]
	e_anchor.target = run.player
	e_anchor.position = Vector2(680, 500)
	e_anchor.active = false
	run.enemies.add_child(e_anchor)
	e_anchor.set_physics_process(false)
	await physics_frame
	check(run.player.perform_attack(Vector2.RIGHT, false), "Grapple primary attack should launch grapple hook toward enemy/object")
	e_anchor.free()
	check(run.player.arch_player.grapple.has_momentum(), "Grapple primary launch should build grapple momentum")
	run.player.attack_cooldown = 0.0
	run.player.special_cooldown = 0.0
	var hp_before: float = e1.health
	var gcd_before: float = run.player.grapple_cooldown
	check(run.player.perform_attack(Vector2.DOWN, true), "Grapple special (heavy=true) must trigger Ground Slam")
	check(e1.health < hp_before, "Ground Slam on grapple arm must damage enemies around player in 360-deg slam radius")
	check(run.player.grapple_cooldown < gcd_before, "Ground Slam consuming Grapple momentum must reduce grapple cooldown")

	# Task 2: Enemy Explosion & 3D Model Drops
	var fx_before: int = run.get_node("Effects").get_child_count()
	e1.take_damage(9999.0, Vector2.ZERO, 0.0)
	var has_explosion_ring := false
	for eff in run.get_node("Effects").get_children():
		if eff.get("kind") == "shockwave" or eff.get("kind") == "fire_slam":
			has_explosion_ring = true
	check(run.get_node("Effects").get_child_count() > fx_before and has_explosion_ring, "Defeated enemy must trigger multi-layer explosion effects")
	var drop_node = run.roll_drop_for_enemy(e1, true)
	check(drop_node != null and FileAccess.file_exists(str(drop_node.drop_info.get("path", ""))), "Enemy drop pickup must load a verified existing GLB from iron_enemy_drop_models")
	check(drop_node != null and drop_node.sprite != null and is_equal_approx(drop_node.sprite.scale.x, 1.5) and is_equal_approx(drop_node.DROP_VISUAL_SCALE, 1.5), "Enemy drop pickup sprite must be 2x larger (scale 1.5)")
	if drop_node != null:
		drop_node.settle_timer = 0.0
		drop_node.position = run.player.position + Vector2(10, 0)
		var count_before: int = run.collected_drops.size()
		run._collect_drop_pickups()
		check(run.collected_drops.size() == count_before + 1, "Walking over enemy drop pickup must collect the salvage item")
	await process_frame

	# Task 4: Elemental Cards Verification
	# electric_energy & raging_tempest & frost_recharge
	run.player_cards.assign(["electric_energy", "raging_tempest", "frost_recharge"])
	run.player.cards = run.player_cards
	run.player.charge_speed_mult = 3.0
	run.player.energy = 10.0
	run.player.tempest_charge_accum = 0.0
	run.player.tick_recharge(true, 0.5)
	check(run.player.movement_speed() == 0.0, "electric_energy / frost_recharge must lock movement while charging")
	check(is_equal_approx(run.player.energy, 10.0 + 24.0 * 3.0 * 0.25), "electric_energy must increase recharge rate by +200% (3x)")
	var shield_blocked: bool = not bool(run.player.take_damage(10.0, null, false))
	check(shield_blocked and run.player.frost_barrier_hits == 2, "frost_recharge must absorb hit and consume 1 of 3 barrier charges")
	run.player.tick_recharge(true, 1.5) # gains > 30 energy -> triggers raging_tempest on _process
	var rt_target = ind_script.new()
	rt_target.design = catalog["industrial_03"]
	rt_target.target = run.player
	rt_target.position = run.player.position + Vector2(120, 0)
	rt_target.active = true
	run.enemies.add_child(rt_target)
	rt_target.set_physics_process(false)
	var rt_hp: float = rt_target.health
	run._process(0.016)
	check(rt_target.health < rt_hp, "raging_tempest must strike nearby enemy when 30 energy is gained during manual charging")
	rt_target.free()

	# snow_down, everlasting_winter, flash_freeze, neurotoxin, virulent_strain, scorching_end, fire_spread
	run.player_cards.assign(["snow_down", "everlasting_winter", "flash_freeze", "neurotoxin", "virulent_strain", "scorching_end", "fire_spread", "miasma", "paralytic_venom", "whirlpool", "earthen_armor", "earth_arsenal", "rocksplosion"])
	run.player.cards = run.player_cards
	var fe = ind_script.new()
	fe.design = catalog["industrial_03"]
	fe.target = run.player
	fe.position = Vector2(700, 500)
	fe.active = true
	run.enemies.add_child(fe)
	fe.set_physics_process(false)
	var neighbor = ind_script.new()
	neighbor.design = catalog["industrial_03"]
	neighbor.target = run.player
	neighbor.position = Vector2(760, 500)
	neighbor.active = true
	run.enemies.add_child(neighbor)
	neighbor.set_physics_process(false)
	fe.take_damage(1.0, Vector2.ZERO, 0.0, "ice")
	check(fe.elemental_state.frost_timer > 4.0, "everlasting_winter must extend Frost duration to 5s")
	fe.elemental_state.frost_timer = 3.0
	fe.elemental_state.frozen_timer = 2.0
	fe.health = fe.max_health * 0.10
	fe.take_damage(1.0, Vector2.ZERO, 0.0, "ice")
	check(fe.dying or fe.health <= 0.0, "flash_freeze must shatter & execute frozen non-boss enemy below 15% HP")
	# viruent_strain + fire_spread on IndustrialEnemy death
	var dead_tox = ind_script.new()
	dead_tox.design = catalog["industrial_03"]
	dead_tox.target = run.player
	dead_tox.position = Vector2(740, 500)
	dead_tox.active = true
	run.enemies.add_child(dead_tox)
	dead_tox.set_physics_process(false)
	dead_tox.elemental_state.burn_timer = 3.0
	dead_tox.elemental_state.toxin_timer = 4.0
	dead_tox.last_damage_source = "explosion"
	dead_tox.health = 1.0
	var neigh_hp: float = neighbor.health
	dead_tox._die()
	check(neighbor.elemental_state.is_burning() and neighbor.elemental_state.is_toxin() and neighbor.health < neigh_hp, "IndustrialEnemy death must trigger fire_spread and virulent_strain onto nearby enemy")
	var has_scorch := false
	for z in run.active_elemental_zones:
		if str(z.get("kind", "")) == "scorching_end":
			has_scorch = true
	check(has_scorch, "Explosion kill with scorching_end must spawn burning ground zone")
	run._spawn_whirlpool(Vector2(600, 500))
	var has_whirl := false
	for z in run.active_elemental_zones:
		if str(z.get("kind", "")) == "whirlpool":
			has_whirl = true
	check(has_whirl, "whirlpool must spawn active water zone")

	# earthen_armor energy rock generation & earth_arsenal cap 5
	run.player.orbiting_rock_count = 0
	run.player.rock_energy_accum = 0.0
	run.player.energy = 100.0
	run.player.energy = 10.0 # spent 90 energy -> 2 rocks!
	check(run.player.orbiting_rock_count == 2, "earthen_armor must generate 1 orbiting rock per 45 energy, got %d" % run.player.orbiting_rock_count)

	# earthen_dash physical construct test
	run.player_cards.assign(["earthen_dash", "come_hither", "rocksplosion"])
	run.player.cards = run.player_cards
	run.player.position = Vector2(400, 500)
	run.player.dash_cooldown = 0.0
	run.player.dash_timer = 0.0
	run.player.energy = 100.0
	check(run.player.start_dash(Vector2.RIGHT), "earthen_dash player dash must succeed")
	var spawned_construct = null
	for ch in run.get_node("Effects").get_children():
		if ch is StaticBody2D and ch.has_method("consume_existence"):
			spawned_construct = ch
	check(spawned_construct != null and spawned_construct.collision_layer == 16 and spawned_construct.existence == 5, "earthen_dash must leave a physical StaticBody2D EarthConstruct with 5 existence")
	await physics_frame
	# Knocked enemy collides physically with EarthConstruct and consumes 1 existence
	var kb_victim = ind_script.new()
	kb_victim.design = catalog["industrial_03"]
	kb_victim.target = run.player
	kb_victim.position = Vector2(455, 500)
	kb_victim.active = true
	run.enemies.add_child(kb_victim)
	kb_victim.set_physics_process(false)
	var kb_hp_before: float = kb_victim.health
	kb_victim.apply_knockback(Vector2.LEFT, 100.0, "wind")
	check(kb_victim.health < kb_hp_before and spawned_construct.existence == 4, "Knocking enemy into physical EarthConstruct must collide, deal collision damage, and consume 1 existence")
	# Rocksplosion triggers when remaining 4 existence are consumed
	var rock_boom_hp: float = kb_victim.health
	kb_victim.position = spawned_construct.position + Vector2(30, 0)
	spawned_construct.consume_existence(4)
	check(kb_victim.health < rock_boom_hp, "Depleting EarthConstruct existence with rocksplosion must damage nearby enemies")
	kb_victim.free()

	run.free()
	await process_frame

	# Task 3: Flying Liberty Ship Scenes + Artwork + NPCs
	var expected_ship := {
		"res://scenes/FlyingLibertyMainHall.tscn": ["main_hall.gd", "old_man", "Steampunk Victorian Hall Without Labels.png"],
		"res://scenes/FlyingLibertyCockpit.tscn": ["cockpit_room.gd", "", ""],
		"res://scenes/FlyingLibertyComputerRoom.tscn": ["computer_room.gd", "cyber_security", "Victorian Steampunk Computer Room.png"],
		"res://scenes/FlyingLibertySyncChamber.tscn": ["sync_chamber.gd", "handler", "Empty Sync Chamber Steampunk Lab.png"],
		"res://scenes/FlyingLibertyWorkshop.tscn": ["workshop.gd", "engineer", "Engineering Workshop Without Engineer.png"]
	}
	for scene_path in expected_ship:
		var info: Array = expected_ship[scene_path]
		var s = load(scene_path).instantiate()
		root.add_child(s)
		var script_path: String = s.get_script().resource_path
		check(script_path.ends_with(str(info[0])), "%s must use original script %s (got %s)" % [scene_path, str(info[0]), script_path])
		var npc_ctrl = s.get("npc_controller")
		var npc_ok: bool = npc_ctrl != null and (str(info[1]).is_empty() or npc_ctrl.actors.has(str(info[1])))
		check(npc_ok, "%s must spawn Flying Liberty NPCs (checked %s)" % [scene_path, str(info[1])])
		if s.has_node("Interactions") and s.get_node("Interactions").get_child_count() > 0:
			var first_inter = s.get_node("Interactions").get_child(0)
			check(first_inter.get("shine_enabled") == true, "%s interactables must enable Hades shine" % scene_path)
		if not str(info[2]).is_empty():
			var found_art := false
			for ch in s.get_children():
				if ch is Sprite2D and ch.texture != null and ch.texture.resource_path.ends_with(str(info[2])):
					found_art = true
			check(found_art, "%s must render painted Flying liberty texture %s" % [scene_path, str(info[2])])
		s.free()
		await process_frame

	print("--- ARCH_DROPS_SHIP_CARDS_FAILURES=%d ---" % failures)
	quit(1 if failures > 0 else 0)

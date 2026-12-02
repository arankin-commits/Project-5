extends SceneTree

const DATA := preload("res://scripts/core_progression.gd")
const Space := preload("res://scripts/boiler_space.gd")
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
	var progress = root.get_node("CoreProgression")
	progress.persistence_enabled = false
	progress.unlocked_skills.assign(["root"])
	progress.xp = 0
	progress.special_items = 0
	check(not progress.unlock_skill("final_stand"), "Regular node unlocked without XP")
	progress.award(10000)
	check(not progress.unlock_skill("power_two"), "XP purchased special node")
	check(not progress.unlock_skill("nanobots_2"), "Prerequisite was bypassed")
	check(progress.unlock_skill("final_stand") and progress.xp == 9850, "XP cost wrong")
	check(not progress.unlock_skill("final_stand"), "Node bought twice")
	progress.award(0,20)
	var xp: int = progress.xp
	check(progress.unlock_skill("power_two") and progress.xp == xp and progress.special_items == 18, "Special node currency wrong")
	var config = root.get_node("RunConfig")
	for capacity in [1,2,3]:
		progress.unlocked_skills.assign(["root"])
		if capacity >= 2:
			progress.unlocked_skills.append("power_two")
		if capacity == 3:
			progress.unlocked_skills.append("power_three")
		config.start_run("medium",{})
		check(config.core_limit == capacity, "Capacity not applied")
		for i in capacity:
			check(config.pick_element(config.ELEMENTS[i]), "Core pick rejected below capacity")
			check(not config.pick_element(config.ELEMENTS[i]), "Duplicate core accepted")
		check(config.available_elements().is_empty(), "Core encounter available at capacity")
		check(not config.pick_element("invalid"), "Invalid element accepted")
		config.start_run("medium",{})
		check(config.core_elements.is_empty(), "Core elements carried to new run")
	progress.unlocked_skills.assign(["root"])
	for id in DATA.SKILLS:
		if id != "root":
			check(progress.unlock_skill(id), "Cannot unlock " + id)
	check(progress.rank("nanobots") == 5 and progress.rank("wall") == 3 and progress.rank("backstab") == 3, "Rank calculation wrong")
	# Persistence uses a workspace fixture, never the player's save.
	progress.persistence_enabled = true
	progress.save_progress("res://reviews/skill-test-save.cfg")
	var legacy := ConfigFile.new()
	legacy.load("res://reviews/skill-test-save.cfg")
	var legacy_skills: Array = progress.unlocked_skills.duplicate()
	legacy_skills.erase("perfect_reprisal")
	legacy_skills.append("perfect_dodge")
	legacy.set_value("progress", "skills", legacy_skills)
	legacy.save("res://reviews/skill-test-save.cfg")
	progress.unlocked_skills.assign(["root"])
	progress.xp = 0
	progress.load_progress("res://reviews/skill-test-save.cfg")
	check(progress.has_skill("heavy_grapple") and progress.xp > 0, "Save/load lost progression")
	check(progress.has_skill("perfect_reprisal") and not progress.has_skill("perfect_dodge"), "Perfect Fortune purchase was not migrated")
	progress.persistence_enabled = false
	config.start_run("medium",{})
	config.biome = "boiler"
	var run = load("res://scenes/RoguelikeRun.tscn").instantiate()
	root.add_child(run)
	current_scene = run
	run._load_room(0)
	await physics_frame
	run.room.hazards_enabled = false
	for foe in run.enemies.get_children():
		foe.active = false
	var player = run.player
	player.position = run.room.spawn_position
	check(is_equal_approx(player.backstab_multiplier,3.2), "Backstab ranks not applied")
	player.energy = 0
	player.gain_hit_energy()
	check(player.energy == 10, "Energy Siphon did not grant extra 5")
	player.energy = 98
	player.gain_hit_energy()
	check(player.energy == 100, "Energy exceeded cap")
	player.dash_cooldown = 0
	check(player.start_dash(Vector2.RIGHT), "First dodge rejected")
	check(player.start_dash(Vector2.LEFT), "Chained dodge rejected")
	check(not player.start_dash(Vector2.RIGHT), "Third dodge accepted")
	check(not player.take_damage(10) and player.perfect_reward_timer == 5, "Perfect dodge did not grant buff")
	var initial_xp: int = progress.xp
	var initial_items: int = progress.special_items
	run._award_progress(10,1)
	check(progress.xp == initial_xp+20 and progress.special_items == initial_items+1, "Perfect dodge did not double rewards")
	check(run.run_xp == 20 and run.run_items == 1, "Run reward counters did not double")
	player.perfect_reward_timer = 1.0
	player.perfect_damage_timer = 1.0
	player.dash_cooldown = 0
	player.start_dash(Vector2.RIGHT)
	player.take_damage(10)
	check(player.perfect_reward_timer == 5.0 and player.perfect_damage_timer == 5.0, "Second perfect dodge did not reset timer")
	run._award_progress(10,1)
	check(progress.xp == initial_xp+40 and progress.special_items == initial_items+2, "Reward multiplier stacked above 2x")
	player.perfect_reward_timer = 0.01
	player.perfect_damage_timer = 0.01
	player.set_physics_process(false)
	player._physics_process(0.02)
	run._award_progress(10,1)
	check(player.perfect_reward_timer == 0 and player.perfect_damage_timer == 0 and progress.xp == initial_xp+50 and progress.special_items == initial_items+3, "Rewards stayed doubled after expiration")
	player.set_physics_process(true)
	player.position = run.room.spawn_position
	player.perfect_reward_timer = 5.0
	player.perfect_damage_timer = 5.0
	player.dash_timer = 0
	var enemy = run.enemies.get_child(0)
	for other in run.enemies.get_children():
		if other != enemy:
			other.position = Vector2(-1000,-1000)
	enemy.position = player.position + Vector2(70,0)
	enemy.facing = Vector2.LEFT
	enemy.health = 1000
	enemy.wall_stun_timer = 0.3
	player.combo = 0
	player.attack_cooldown = 0
	player.perform_attack(Vector2.RIGHT)
	check(is_equal_approx(1000-enemy.health,24*1.25*1.45), "Perfect Reprisal and wall damage bonuses wrong")
	var hit_label: Label = null
	for child in run.get_node("Effects").get_children():
		if child is Label and child.text == str(roundi(24*1.25*1.45)):
			hit_label = child
	check(hit_label != null, "Damage number not spawned next to enemy on attack")
	if hit_label != null:
		check(hit_label.position.x > enemy.position.x, "Damage number should appear to the right of enemy on rightward strike")
		check(absf(hit_label.position.y - (enemy.position.y - 36)) < 15, "Damage number should be positioned next to torso")
	player.perfect_reward_timer = 0
	player.perfect_damage_timer = 0
	player.position = Vector2(12000, 12000)
	enemy.wall_stun_timer = 0
	enemy.facing = Vector2.LEFT
	enemy.position = player.position + Vector2(70,0)
	enemy.health = 1000
	player.combo = 0
	player.attack_cooldown = 0
	player.charge_time = 0.7
	player.release_charge(Vector2.RIGHT)
	check(is_equal_approx(1000-enemy.health,48), "Charged attack damage wrong")
	check(enemy.position.distance_to(player.position) > 180, "Charged attack did not knock back")

	# Leftward attack damage number placement
	enemy.health = 1000
	enemy.wall_stun_timer = 0.0
	player.position = Vector2(12000, 12000)
	enemy.position = player.position + Vector2(-70, 0)
	enemy.facing = Vector2.RIGHT
	player.combo = 0
	player.attack_cooldown = 0
	player.perform_attack(Vector2.LEFT)
	var left_label: Label = null
	for child in run.get_node("Effects").get_children():
		if child is Label and child.text == "24":
			left_label = child
	check(left_label != null, "Damage number not spawned on leftward attack")
	if left_label != null:
		check(left_label.position.x + left_label.size.x <= enemy.position.x, "Damage number should appear to the left of enemy on leftward strike")

	# Environmental hazard damage number placement
	enemy.take_damage(32)
	var hazard_label: Label = null
	for child in run.get_node("Effects").get_children():
		if child is Label and child.text == "32":
			hazard_label = child
	check(hazard_label != null, "Damage number not spawned on hazard damage")
	if hazard_label != null:
		check(absf(hazard_label.position.x - enemy.position.x) > 30, "Hazard damage number should appear next to enemy")
	# Collision-based wall stun, without manually setting the status.
	# Use an explicit wall instead of coordinates from the retired Boiler layout.
	var wall := StaticBody2D.new()
	wall.position = Vector2(12080,12000)
	wall.collision_layer = 1
	var wall_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(20,200)
	wall_shape.shape = rectangle
	wall.add_child(wall_shape)
	run.add_child(wall)
	await physics_frame
	enemy.position = Vector2(12000,12000)
	enemy.apply_knockback(Vector2.RIGHT,250)
	check(enemy.wall_stun_timer > 0, "Knockback against wall did not stun")
	check(is_equal_approx(enemy.wall_stun_timer, 0.3), "Knockback against wall did not stun for 0.3s")
	wall.queue_free()

	# Collision-based construct stun (obstacles on layer 1 or layer 8)
	var construct := StaticBody2D.new()
	construct.position = Vector2(12080,12000)
	construct.collision_layer = 8
	var construct_shape := CollisionShape2D.new()
	var construct_rect := RectangleShape2D.new()
	construct_rect.size = Vector2(40,40)
	construct_shape.shape = construct_rect
	construct.add_child(construct_shape)
	run.add_child(construct)
	await physics_frame
	enemy.wall_stun_timer = 0.0
	enemy.position = Vector2(12000,12000)
	enemy.apply_knockback(Vector2.RIGHT,250)
	check(is_equal_approx(enemy.wall_stun_timer, 0.3), "Knockback against construct did not stun for 0.3s")
	construct.queue_free()
	await physics_frame

	# Knockback in open space without walls or constructs should not stun
	enemy.wall_stun_timer = 0.0
	enemy.position = Vector2(12000,12000)
	enemy.apply_knockback(Vector2.RIGHT,50)
	check(enemy.wall_stun_timer == 0.0, "Knockback in open space should not stun")
	player.position = Vector2(12000, 12000)
	enemy.kind = "brute"
	enemy.position = player.position + Vector2(220,0)
	var brute_spawn: Vector2 = enemy.position
	player.attack_pose = 0.0
	player.dash_timer = 0.0
	player.swap_weapon()
	player.swap_timer = 0
	player.grapple_cooldown = 0
	check(run.use_grapple(Vector2.RIGHT), "Grapple rejected with the legacy Heavy Grapple skill")
	check(enemy.position == brute_spawn, "Legacy Heavy Grapple skill pulled the brute")
	player.clear_grapple_state()
	player.skills.erase("heavy_grapple")
	player.grapple_cooldown = 0
	check(run.use_grapple(Vector2.RIGHT), "Base Grapple required the legacy skill")
	check(enemy.position == brute_spawn, "Base Grapple pulled the brute")
	player.clear_grapple_state()
	player.attack_pose = 0.0
	player.dash_timer = 0.0
	player.swap_weapon()
	player.swap_timer = 0
	enemy.kind = "crawler"
	player.energy = 100
	config.pick_element("fire")
	config.pick_element("water")
	config.pick_element("lightning")
	enemy.position = player.position + Vector2(70,0)
	enemy.health = 1000
	check(run.use_core_power() and player.energy == 75, "Core burst energy cost wrong")
	check(is_equal_approx(enemy.health,897.5) and enemy.slow_timer == 3, "Multi-core effects missing")
	check(not run.use_core_power(), "Core cooldown bypassed")
	run._on_damage(1000)
	check(run.health == run.maximum_health*0.5 and run.final_stand_used and run.state == "combat", "Final Stand failed")
	run.maximum_health = 100
	run.health = 30
	run._load_room(1)
	check(run.health == 55, "Nanobots did not heal on new room")
	run._load_room(1)
	check(run.health == 55, "Nanobots healed twice in same room")
	# Reward generation must omit elemental cores once capacity is reached.
	for foe in run.enemies.get_children():
		foe.active = false
	run.wave_index = run.rooms[1]["waves"].size()-1
	run.living_enemies = 0
	run._check_clear()
	for choice in run.reward_choices:
		check(not choice.id.begins_with("core_"), "Core offered after capacity filled")
	run.state = "combat"
	run._on_damage(1000)
	check(run.state == "result", "Final Stand triggered twice")
	run.queue_free()
	await process_frame
	current_scene = null
	var tree = load("res://scenes/ui/CoreTerminal.tscn").instantiate()
	root.add_child(tree)
	tree.open_terminal()
	check(tree.skill_buttons.size() == 32, "Image tree missing nodes")
	tree._select_skill("power_three")
	check(tree.skill_detail.text.contains("three") and tree.unlock_button.disabled, "Selected node detail wrong")

	# Verify newly added nodes in terminal
	var expected_nodes := [
		"toxin_mastery", "core_weapon_rewards", "rarer_cards", "trap_rooms",
		"affinity_fire", "affinity_ice", "affinity_water", "affinity_lightning", "affinity_earth", "affinity_wind",
		"reroll_element", "reroll_weapon"
	]
	for node_id in expected_nodes:
		check(tree.skill_buttons.has(node_id), "Terminal missing button for: " + node_id)
		tree._select_skill(node_id)
		check(tree.skill_detail.text.contains(DATA.SKILLS[node_id].name), "Detail text mismatch for " + node_id)
		check(tree.skill_buttons[node_id].is_inside_tree(), "Node button not in scene tree: " + node_id)

	# Test Toxin Core Gating
	progress.unlocked_skills.assign(["root"])
	config.refresh_elements()
	check(not config.get_all_elements().has("toxin"), "Toxin in element pool without toxin_mastery")
	check(not config.is_element_reward("core_toxin"), "core_toxin valid without toxin_mastery")
	progress.unlocked_skills.append("power_two")
	progress.unlocked_skills.append("power_three")
	progress.unlocked_skills.append("toxin_mastery")
	config.start_run("medium", {})
	check(config.get_all_elements().has("toxin"), "Toxin not in element pool with toxin_mastery")
	check(config.is_element_reward("core_toxin"), "core_toxin invalid with toxin_mastery")
	check(config.available_elements().has("toxin"), "Toxin not in available elements")

	# Test Core Encounter Rules
	# At capacity 1 without power_two
	progress.unlocked_skills.assign(["root"])
	config.start_run("medium", {})
	check(config.core_limit == 1, "Core limit should be 1 without power upgrades")
	check(config.available_elements().size() == 6, "Should have 6 available base elements")
	config.pick_element("fire")
	check(config.available_elements().is_empty(), "Cores should not be available after 1 is picked without power_two")

	# At capacity 2 with power_two
	progress.unlocked_skills.append("power_two")
	config.start_run("medium", {})
	check(config.core_limit == 2, "Core limit should be 2 with power_two")
	config.pick_element("water")
	check(not config.available_elements().is_empty(), "Should still encounter cores after 1 is picked with power_two")
	config.pick_element("ice")
	check(config.available_elements().is_empty(), "Cores should stop after 2 are picked with power_two")

	# At capacity 3 with power_three
	progress.unlocked_skills.append("power_three")
	config.start_run("medium", {})
	check(config.core_limit == 3, "Core limit should be 3 with power_three")
	config.pick_element("lightning")
	check(not config.available_elements().is_empty(), "Should encounter cores after 1 is picked with power_three")
	config.pick_element("wind")
	check(not config.available_elements().is_empty(), "Should encounter cores after 2 is picked with power_three")
	config.pick_element("earth")
	check(config.available_elements().is_empty(), "Cores should stop after 3 are picked with power_three")

	# Test Elemental Cards roll with toxin and rarer_cards
	var toxin_cards := ElementalCards.get_element_cards("toxin")
	check(toxin_cards.size() == 11, "Toxin should have 11 cards defined")
	var rolled_toxin := ElementalCards.roll_elemental_cards("toxin", [])
	check(rolled_toxin.size() == 3, "Should roll 3 toxin card choices")

	# Test Rarer Cards skill boost
	progress.unlocked_skills.append("core_weapon_rewards")
	progress.unlocked_skills.append("rarer_cards")
	var rolled_rare := ElementalCards.roll_elemental_cards("toxin", [])
	check(rolled_rare.size() == 3, "Should roll 3 toxin card choices with rarer_cards")

	# Test Reroll skills
	check(progress.has_skill("reroll_element") == false, "reroll_element should not be unlocked yet")
	progress.unlocked_skills.append("reroll_element")
	progress.unlocked_skills.append("trap_rooms")
	progress.unlocked_skills.append("reroll_weapon")
	check(progress.has_skill("reroll_element"), "reroll_element should be unlocked")
	check(progress.has_skill("reroll_weapon"), "reroll_weapon should be unlocked")

	print("SKILL_TREE_CHECKS=", checks, " FAILURES=", failures)
	quit(1 if failures else 0)

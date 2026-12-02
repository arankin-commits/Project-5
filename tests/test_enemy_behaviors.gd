extends SceneTree

const ROBOT := preload("res://scripts/medium_robot.gd")
const IND_ENEMY := preload("res://scripts/industrial_enemy.gd")
const IND_ATTACK := preload("res://scripts/industrial_attack.gd")

var checks := 0
var failures := 0
var catalog: Dictionary = {}

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAILURE: " + message)
	else:
		print("  PASS: " + message)

func _spawn_ind(run: Node, key: String, pos: Vector2):
	var e = IND_ENEMY.new()
	e.design = catalog[key]
	e.target = run.player
	e.position = pos
	e.active = true
	run.enemies.add_child(e)
	e.set_physics_process(false)
	return e

func _clear_projectiles(run: Node) -> void:
	for c in run.get_node("Projectiles").get_children():
		c.queue_free()

func _run() -> void:
	print("--- Running test_enemy_behaviors.gd ---")
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/industrial.json"))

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
	run.player.position = Vector2(500, 500)

	var p_view = run.player.get_node("ModelVisual")
	var proj_node: Node = run.get_node("Projectiles")

	# 1. Melee attack staggers player; ranged projectile does NOT stagger player
	var melee_src = _spawn_ind(run, "industrial_03", Vector2(560, 500))
	run.player.invulnerability = 0.0
	run.player.stagger_timer = 0.0
	p_view.reaction_time = 0.0
	p_view.reaction_clip = ""
	var hit_ok: bool = run.player.take_damage(5.0, melee_src, false)
	check(hit_ok and run.player.stagger_timer > 0.0, "Melee hit must stagger player")
	check(run.player.movement_speed() < run.player.speed, "Staggered player movement speed should be slowed")
	check(not run.player.perform_attack(Vector2.RIGHT), "Staggered player should not be able to attack")
	p_view._process(0.016)
	check(p_view.current_clip == "Stagger", "Melee hit should play Stagger on player, got " + p_view.current_clip)

	run.player.invulnerability = 0.0
	run.player.stagger_timer = 0.0
	p_view.reaction_time = 0.0
	p_view.reaction_clip = ""
	p_view.play("Idle", true)
	var proj_hit_ok: bool = run.player.take_damage(5.0, melee_src, true)
	check(proj_hit_ok and run.player.stagger_timer == 0.0, "Ranged hit must NOT stagger player")
	p_view._process(0.016)
	check(p_view.current_clip != "Stagger", "Ranged hit should NOT play Stagger on player, got " + p_view.current_clip)
	melee_src.free()

	# 2. Flying enemies cannot be grapple-dragged; ground enemies can
	run.player.swap_weapon()
	run.player.swap_timer = 0.0
	run.player.grapple_cooldown = 0.0
	run.player.stagger_timer = 0.0
	var flyer_wasp = _spawn_ind(run, "industrial_00", Vector2(610, 500))
	var flyer_halo = _spawn_ind(run, "industrial_01", Vector2(620, 500))
	var flyer_shrike = _spawn_ind(run, "industrial_14", Vector2(630, 500))
	check(flyer_wasp.is_flying() and flyer_halo.is_flying() and flyer_shrike.is_flying(), "Flying models must report is_flying() == true")
	check(flyer_wasp.reference_gait == 1 and flyer_halo.reference_gait == 1, "Flying enemies must use airborne gait 1")
	run.use_grapple(Vector2.RIGHT)
	await create_timer(0.35).timeout
	check(flyer_wasp.position == Vector2(610, 500) and flyer_halo.position == Vector2(620, 500) and flyer_shrike.position == Vector2(630, 500), "Flying enemies must not be grapple-dragged")
	run.player.clear_grapple_state()
	run.player.position = Vector2(500, 500)
	flyer_wasp.free()
	flyer_halo.free()
	flyer_shrike.free()

	var ground_cutter = _spawn_ind(run, "industrial_03", Vector2(640, 500))
	ground_cutter.set_physics_process(true)
	check(not ground_cutter.is_flying(), "Ground enemy Cutter Sentry must report is_flying() == false")
	run.player.grapple_cooldown = 0.0
	check(run.use_grapple(Vector2.RIGHT), "Player Grapple must activate cleanly")
	run.player.clear_grapple_state()
	ground_cutter.start_grapple_drag(run.player, 100.0, 0.25)
	await create_timer(0.18).timeout
	ground_cutter.get_node("ModelVisual")._process(0.016)
	check(ground_cutter.get_node("ModelVisual").current_clip == "Grapple_Drag", "Grappled ground enemy must play Grapple_Drag (legs drag), got " + ground_cutter.get_node("ModelVisual").current_clip)
	await create_timer(0.20).timeout
	ground_cutter.set_physics_process(false)
	check(ground_cutter.position.x < 640.0, "Ground enemy must be grapple-dragged")

	# 3. Cutter Sentry two-hit sword combo + shield bash
	ground_cutter.position = Vector2(560, 500)
	ground_cutter.attack_direction = Vector2.LEFT
	ground_cutter.facing = Vector2.LEFT
	ground_cutter.move_index = 0
	ground_cutter.current_move = ground_cutter.moves[0].duplicate(true)
	ground_cutter._release_attack()
	var cs_cones := 0
	for c in proj_node.get_children():
		if c is IND_ATTACK and c.spec.get("kind") == "cone":
			cs_cones += 1
	check(cs_cones == 2, "Cutter Sentry move 0 should spawn 2 sword slash hits, got %d" % cs_cones)
	_clear_projectiles(run)
	await process_frame

	ground_cutter.move_index = 1
	ground_cutter.current_move = ground_cutter.moves[1].duplicate(true)
	ground_cutter.position = Vector2(560, 500)
	ground_cutter._release_attack()
	check(ground_cutter.guard_timer > 0.0, "Cutter Sentry shield bash should keep shield guard active")
	check(ground_cutter.position.x < 560.0, "Cutter Sentry shield bash should take a short forward step, got x=%f" % ground_cutter.position.x)
	_clear_projectiles(run)
	ground_cutter.free()
	await process_frame

	# 4. Boiler Bruiser slow brawler ground smash AOE
	var bruiser = _spawn_ind(run, "industrial_02", Vector2(560, 500))
	check(not bruiser.is_flying(), "Boiler Bruiser should be grounded")
	bruiser.move_index = 0
	bruiser.current_move = bruiser.moves[0].duplicate(true)
	bruiser._release_attack()
	var has_aoe := false
	for c in proj_node.get_children():
		if c is IND_ATTACK and str(c.spec.get("kind", "")) in ["disk", "ring", "cone", "pool"]:
			has_aoe = true
	check(has_aoe, "Boiler Bruiser smash should spawn ground AOE attack")
	_clear_projectiles(run)
	bruiser.free()
	await process_frame

	# 5. Saw Duelist 2-hit saw combo & triple re-aimable single-arm dash
	var saw = _spawn_ind(run, "industrial_11", Vector2(580, 500))
	saw.attack_kind = "combo"
	saw.move_index = 1
	saw.state = "ability"
	saw.get_node("ModelVisual")._process(0.016)
	check(saw.get_node("ModelVisual").current_clip == "Saw_Two_Hit", "Saw Duelist combo should play Saw_Two_Hit")
	saw.attack_direction = Vector2.LEFT
	saw.facing = Vector2.LEFT
	var dash_move := {"kind": "dash", "damage": 10.0, "reach": 120.0, "velocity": 320.0, "tell": 0.4, "recovery": 0.5, "cooldown": 4.0}
	saw.current_move = dash_move.duplicate(true)
	saw.attack_kind = "dash"
	saw._release_attack()
	check(saw.saw_dashes_left == 2, "Saw Duelist dash should queue 2 follow-up dashes (3 total), got %d" % saw.saw_dashes_left)
	check(saw.dash_remaining == 80.0, "Saw Duelist individual dash reach should be 80, got %f" % saw.dash_remaining)
	# Move player orthogonally and simulate finishing dash 1 + pause -> should re-aim and pick nearest arm
	run.player.position = saw.position + Vector2(0, -120)
	saw.dash_remaining = 0.0
	saw.saw_dashes_left = 2
	saw.saw_dash_pause = 0.0
	saw._physics_process(0.016) # finishes dash 1 -> enters pause
	check(saw.saw_dash_pause > 0.0 and saw.saw_dashes_left == 1, "Saw Duelist should enter stationary pause before dash 2")
	saw._physics_process(0.20) # pause expires -> re-aims up toward player
	check(saw.attack_direction.y < -0.5, "Saw Duelist should re-aim toward player between dashes, got " + str(saw.attack_direction))
	_clear_projectiles(run)
	saw.free()
	await process_frame

	# 6. Pike Enforcer narrow 36-degree single & 3-hit thrust combo (never broad sword slash)
	var pike = _spawn_ind(run, "industrial_21", Vector2(600, 500))
	pike.attack_direction = Vector2.LEFT
	pike.move_index = 1
	pike.current_move = {"kind": "combo", "damage": 12.0, "reach": 110.0, "arc": 90.0, "delay": 0.2, "second_damage": 14.0, "tell": 0.4, "recovery": 0.6, "cooldown": 4.0}
	pike.attack_kind = "combo"
	pike.state = "ability"
	pike.get_node("ModelVisual")._process(0.016)
	check(pike.get_node("ModelVisual").current_clip == "Pike_Three_Distinct_Thrusts", "Pike Enforcer combo should play Pike_Three_Distinct_Thrusts, got " + pike.get_node("ModelVisual").current_clip)
	pike._release_attack()
	var thrust_count := 0
	var all_narrow := true
	for c in proj_node.get_children():
		if c is IND_ATTACK and c.spec.get("kind") == "cone":
			thrust_count += 1
			if float(c.spec.get("arc", 90.0)) != 36.0:
				all_narrow = false
	check(thrust_count == 3 and all_narrow, "Pike Enforcer combo should spawn 3 narrow 36-degree thrusts")
	_clear_projectiles(run)
	pike.free()
	await process_frame

	# 7. Bulwark Ram shield run & guarded baton sweep
	run.player.position = Vector2(500, 500)
	var ram = _spawn_ind(run, "industrial_12", Vector2(580, 500))
	ram.attack_direction = Vector2.LEFT
	ram.facing = Vector2.LEFT
	ram.current_move = {"kind": "dash", "damage": 12.0, "reach": 160.0, "velocity": 260.0, "tell": 0.5, "recovery": 0.6, "cooldown": 4.0}
	ram.attack_kind = "dash"
	ram._release_attack()
	check(ram.guard_timer >= 1.5 and ram.state == "charge", "Bulwark Ram dash should activate Shield Run guard")
	ram.get_node("ModelVisual")._process(0.016)
	check(ram.get_node("ModelVisual").current_clip == "Shield_Run", "Bulwark Ram charge should play Shield_Run, got " + ram.get_node("ModelVisual").current_clip)
	_clear_projectiles(run)
	ram.free()
	await process_frame

	# 8. Hook Reaver grapple hit -> immediate reel priority -> pulls player without teleporting
	var reaver = _spawn_ind(run, "industrial_05", Vector2(720, 500))
	reaver.hooked = true
	reaver.hook_timer = 3.0
	reaver.move_index = 0
	reaver.move_cooldowns[0] = 4.0
	reaver.move_cooldowns[1] = 0.0
	var picked: int = reaver.choose_move()
	check(picked == 1 and str(reaver.moves[picked].kind) == "reel", "Hook Reaver with hooked=true must prioritize reel from range, got move %d" % picked)
	reaver.move_index = 1
	reaver.current_move = reaver.moves[1].duplicate(true)
	run.player.enemy_statuses.clear()
	run.player.dash_timer = 0.0
	var p_start: float = run.player.position.x
	reaver._release_attack()
	check(run.player.enemy_statuses.has("reel"), "Hook Reaver reel should apply reel status to player")
	check(run.player.position.x == p_start, "Hook Reaver reel must not teleport player instantly")
	p_view._process(0.016)
	check(p_view.current_clip == "Grapple_Drag", "Hooked player being reeled must play Grapple_Drag, got " + p_view.current_clip)
	run.player._tick_enemy_statuses(0.25)
	check(run.player.position.x > p_start and run.player.position.x < reaver.position.x, "Hooked player should be pulled gradually toward Hook Reaver")
	run.player.enemy_statuses.clear()
	reaver.free()
	await process_frame

	# 9. Chain Lash 3-hit forward whip (front only) + 2-hit circular 360 whip
	run.player.position = Vector2(500, 500)
	var lash = _spawn_ind(run, "industrial_15", Vector2(580, 500))
	lash.attack_direction = Vector2.RIGHT # facing away from player
	lash.move_index = 0
	lash.current_move = {"kind": "combo", "damage": 12.0, "reach": 140.0, "delay": 0.25, "second_damage": 14.0, "tell": 0.4, "recovery": 0.5, "cooldown": 4.0}
	lash._release_attack()
	var fwd_whips: Array = []
	for c in proj_node.get_children():
		if c is IND_ATTACK and bool(c.spec.get("whip_style", false)):
			fwd_whips.append(c)
	check(fwd_whips.size() == 3, "Chain Lash combo should create 3 forward whip hits, got %d" % fwd_whips.size())
	check(not fwd_whips[0].contains(run.player.position), "Chain Lash forward whip must NOT hit target behind enemy")
	_clear_projectiles(run)
	await process_frame

	lash.move_index = 1
	lash.current_move = {"kind": "cone", "damage": 12.0, "reach": 120.0, "arc": 120.0, "tell": 0.5, "recovery": 0.6, "cooldown": 5.0}
	lash._release_attack()
	var circ_whips: Array = []
	for c in proj_node.get_children():
		if c is IND_ATTACK and bool(c.spec.get("full_sweep", false)):
			circ_whips.append(c)
	check(circ_whips.size() == 2, "Chain Lash move 2 should create 2 circular whip sweeps, got %d" % circ_whips.size())
	check(circ_whips[0].contains(run.player.position), "Chain Lash circular whip should hit targets in all directions including behind")
	_clear_projectiles(run)
	lash.free()
	await process_frame

	# 10. Furnace Monk shove push vs spinning staff
	run.player.position = Vector2(500, 500)
	var monk = _spawn_ind(run, "industrial_22", Vector2(550, 500))
	monk.attack_direction = Vector2.LEFT
	monk.current_move = {"kind": "backstep", "damage": 8.0, "reach": 70.0, "tell": 0.3, "recovery": 0.4, "cooldown": 3.5}
	monk._release_attack()
	var shove_atk: IND_ATTACK = null
	for c in proj_node.get_children():
		if c is IND_ATTACK and float(c.spec.get("push", 0.0)) >= 75.0:
			shove_atk = c
	check(shove_atk != null, "Furnace Monk backstep should create shove attack with push >= 75")
	_clear_projectiles(run)
	monk.move_index = 0
	monk.current_move = {"kind": "cone", "damage": 12.0, "reach": 95.0, "arc": 110.0, "tell": 0.5, "recovery": 0.5, "cooldown": 4.0}
	monk._release_attack()
	var spin_arc := 0.0
	for c in proj_node.get_children():
		if c is IND_ATTACK:
			spin_arc = float(c.spec.get("arc", 0.0))
	check(spin_arc == 220.0, "Furnace Monk move 2 should spawn 220-deg spinning staff cone, got %f" % spin_arc)
	_clear_projectiles(run)
	monk.free()
	await process_frame

	# 11. Blade Halo continuous spinning blades & contact damage
	run.player.position = Vector2(500, 500)
	run.player.invulnerability = 0.0
	var halo = _spawn_ind(run, "industrial_01", Vector2(525, 500))
	halo.state = "chase"
	halo.get_node("ModelVisual")._process(0.016)
	check(halo.get_node("ModelVisual").current_clip == "Passive_Blade_Rotation", "Blade Halo must play Passive_Blade_Rotation during chase/idle")
	var hp_before: float = run.health
	halo._physics_process(0.016)
	check(run.health < hp_before and halo.blade_contact_cd > 0.0, "Blade Halo must deal passive contact damage within 38px")
	halo.free()

	# 12. Piston Bat post-bite retreat & Arc Musketeer/Scatter/Rocket/Flame/Mine/Bombard Moth behaviors
	var bat = _spawn_ind(run, "industrial_09", Vector2(560, 500))
	bat.state = "charge"
	bat.attack_kind = "dash"
	bat.current_move = {"kind": "dash", "damage": 8.0, "reach": 5.0, "velocity": 400.0}
	bat.dash_remaining = 5.0
	bat.attack_direction = Vector2.LEFT
	bat._physics_process(0.05)
	check(bat.retreat_timer > 0.0, "Piston Bat should set retreat_timer after dash")
	bat.free()

	var musketeer = _spawn_ind(run, "industrial_29", Vector2(760, 500))
	check(str(musketeer._shot_style().bullet_style) == "musket", "Arc Musketeer shot style should be musket")
	musketeer.attack_direction = Vector2.LEFT
	musketeer.current_move = {"kind": "shot", "damage": 8.0, "reach": 420.0, "count": 1, "tell": 0.4, "recovery": 0.5, "cooldown": 3.0}
	musketeer.attack_kind = "shot"
	musketeer._release_attack()
	check(musketeer.burst_shots_left == 2, "Arc Musketeer should queue 3-round burst (2 remaining after initial)")
	_clear_projectiles(run)
	musketeer.free()
	await process_frame

	var scatter = _spawn_ind(run, "industrial_27", Vector2(760, 500))
	scatter.attack_direction = Vector2.LEFT
	scatter.current_move = {"kind": "shot", "damage": 10.0, "reach": 260.0, "count": 1, "tell": 0.4, "recovery": 0.5, "cooldown": 3.0}
	scatter._release_attack()
	check(proj_node.get_child_count() == 5, "Scatter Blaster must fire 5-pellet cone, got %d" % proj_node.get_child_count())
	_clear_projectiles(run)
	scatter.free()
	await process_frame

	var gull = _spawn_ind(run, "industrial_16", Vector2(760, 500))
	gull.attack_direction = Vector2.LEFT
	gull.current_move = {"kind": "shot", "damage": 12.0, "reach": 440.0, "count": 1, "tell": 0.4, "recovery": 0.5, "cooldown": 3.0}
	gull._release_attack()
	var r_count := 0
	for c in proj_node.get_children():
		if c is IND_ATTACK and str(c.spec.get("bullet_style", "")) == "rocket":
			r_count += 1
	check(r_count == 2, "Rocket Gull must fire twin homing rockets, got %d" % r_count)
	_clear_projectiles(run)
	gull.free()
	await process_frame

	var flamethrower = _spawn_ind(run, "industrial_24", Vector2(600, 500))
	flamethrower.attack_direction = Vector2.LEFT
	flamethrower.current_move = {"kind": "cone", "damage": 8.0, "reach": 160.0, "arc": 60.0, "tell": 0.4, "recovery": 0.5, "cooldown": 3.0}
	flamethrower._release_attack()
	var is_flame := false
	for c in proj_node.get_children():
		if c is IND_ATTACK and bool(c.spec.get("flame", false)):
			is_flame = true
	check(is_flame, "Flame Projector cone must have flame=true styling")
	_clear_projectiles(run)
	flamethrower.free()
	await process_frame

	var miner = _spawn_ind(run, "industrial_26", Vector2(560, 500))
	miner.attack_direction = Vector2.LEFT
	miner.current_move = {"kind": "pool", "damage": 14.0, "reach": 120.0, "tell": 0.4, "recovery": 0.5, "cooldown": 3.0}
	miner._release_attack()
	var has_mine := false
	for c in proj_node.get_children():
		if c is IND_ATTACK and str(c.spec.get("kind", "")) == "mine":
			has_mine = true
	check(has_mine, "Mine Layer must place proximity mine")
	_clear_projectiles(run)
	miner.free()
	await process_frame

	var moth = _spawn_ind(run, "industrial_19", Vector2(700, 500))
	moth.attack_direction = Vector2.LEFT
	moth.current_move = moth.moves[0].duplicate(true)
	moth.attack_kind = "dash"
	moth._release_attack()
	check(moth.dash_remaining >= 224.0, "Bombard Moth dash should cover >= 224px bombing lane")
	var bombs_before: int = proj_node.get_child_count()
	for _step in 10:
		moth._physics_process(0.1)
	var bombs_dropped: int = proj_node.get_child_count() - bombs_before
	check(bombs_dropped >= 6, "Bombard Moth should drop multiple bombs along its bombing lane, dropped %d" % bombs_dropped)
	_clear_projectiles(run)
	moth.free()

	# 13. Unified 30-enemy roster (no biome-based duplicates, canonical names & live ability moves)
	var mv_catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/model_visuals.json"))
	var ab_catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/abilities.json"))
	check(catalog.size() == 30 and ab_catalog.size() == 30 and mv_catalog.industrial_mapping.size() == 30, "Expected exactly 30 unified enemies across configs")
	var unique_models := {}
	for k in catalog:
		var m_id := str(int(mv_catalog.industrial_mapping[k]))
		unique_models[m_id] = true
		check(str(catalog[k].name) == str(mv_catalog.enemy_models[m_id].name), "Name mismatch for %s" % k)
	check(unique_models.size() == 30, "All 30 models must be mapped 1-to-1, got %d" % unique_models.size())
	check(ab_catalog["industrial_00"].size() == 1 and str(ab_catalog["industrial_00"][0].kind) == "dash", "Talon Wasp must have only Talon Dive (no projectiles/filler)")
	check(ab_catalog["industrial_01"].size() == 0, "Blade Halo must use only passive spinning contact (no active filler moves)")
	check(str(ab_catalog["industrial_15"][0].kind) == "combo", "Chain Lash move 0 must be forward whip combo")
	check(str(ab_catalog["industrial_13"][0].kind) == "beam", "Rail Lancer must shoot a beam")
	check(str(ab_catalog["industrial_23"][0].kind) == "beam" and str(ab_catalog["industrial_23"][0].get("status", "")) == "steal", "Siphon Sniper must shoot a siphon beam")
	check(str(ab_catalog["industrial_07"][0].kind) == "beam" and float(ab_catalog["industrial_07"][0].duration) == 3.0, "Beam Surveyor must shoot a 3s beam")
	check(str(ab_catalog["industrial_18"][0].kind) == "lob" and ab_catalog["industrial_18"].size() == 1, "Mortar Loader must have only mortar lob")
	check(str(ab_catalog["industrial_25"][0].kind) == "shot", "Needle Skater must fire paired darts shot")
	check(str(ab_catalog["industrial_26"][0].kind) == "pool", "Mine Layer must place mine pool")
	check(str(ab_catalog["industrial_27"][0].kind) == "shot" and ab_catalog["industrial_27"].size() == 1, "Scatter Blaster must fire only scatter arc")
	check(str(ab_catalog["industrial_28"][0].kind) == "shot" and ab_catalog["industrial_28"].size() == 2 and str(ab_catalog["industrial_28"][1].kind) == "supercharge" and str(catalog["industrial_28"].name) == "Tesla Marshal", "industrial_28 must be Tesla Marshal with Tesla Blast + Arc Drone Supercharge")
	check(str(ab_catalog["industrial_29"][0].kind) == "shot" and ab_catalog["industrial_29"].size() == 1 and str(catalog["industrial_29"].name) == "Arc Musketeer", "industrial_29 must be Arc Musketeer with 3-round burst only")

	var wave_keys := {}
	for rm in run.rooms:
		for wv in rm.get("waves", []):
			for entry in wv:
				if str(entry).begins_with("industrial_"):
					wave_keys[str(entry)] = true
	check(wave_keys.size() > 8, "Maintenance rooms must draw from all 30 enemies instead of only 8 biome enemies, got %d" % wave_keys.size())

	# 14. Beam Surveyor (3s rotating beam), Rail/Siphon beams, Scatter 5-arc angles, Tesla Marshal chain buff
	run.player.position = Vector2(700, 500)
	var surveyor = _spawn_ind(run, "industrial_07", Vector2(500, 500))
	surveyor.attack_direction = Vector2.RIGHT
	surveyor.current_move = surveyor.moves[0].duplicate(true)
	surveyor._release_attack()
	var surv_beam: IND_ATTACK = null
	for c in proj_node.get_children():
		if c is IND_ATTACK and c.spec.get("kind") == "beam":
			surv_beam = c
	check(surv_beam != null and float(surv_beam.spec.get("duration", 0.0)) == 3.0 and surveyor.active_timer >= 2.9, "Beam Surveyor should spawn 3s active beam")
	run.player.position = Vector2(500, 700) # 90 degrees south
	var start_ang: float = surv_beam.direction.angle()
	surv_beam.set_physics_process(false)
	surv_beam._physics_process(0.5)
	var turned_ang: float = surv_beam.direction.angle()
	check(turned_ang > start_ang and turned_ang < PI * 0.49, "Beam Surveyor should turn beam slowly rather than snapping instantly (%f -> %f)" % [start_ang, turned_ang])
	_clear_projectiles(run)
	surveyor.free()
	await process_frame

	# Siphon Sniper & Rail Lancer beam hits
	run.player.position = Vector2(650, 500)
	run.player.invulnerability = 0.0
	run.player.energy = 80.0
	run.player.stagger_timer = 0.0
	var sniper = _spawn_ind(run, "industrial_23", Vector2(500, 500))
	sniper.attack_direction = Vector2.RIGHT
	sniper.current_move = sniper.moves[0].duplicate(true)
	sniper._release_attack()
	var sip_beam: IND_ATTACK = null
	for c in proj_node.get_children():
		if c is IND_ATTACK and c.spec.get("kind") == "beam":
			sip_beam = c
	check(sip_beam != null and str(sip_beam.spec.get("bullet_style", "")) == "siphon", "Siphon Sniper must fire siphon beam")
	sip_beam.set_physics_process(false)
	sip_beam._physics_process(0.05)
	check(run.player.energy < 80.0 and run.player.stagger_timer == 0.0, "Siphon beam should drain energy without staggering player")
	_clear_projectiles(run)
	sniper.free()
	await process_frame

	var railer = _spawn_ind(run, "industrial_13", Vector2(500, 500))
	railer.attack_direction = Vector2.RIGHT
	railer.current_move = railer.moves[0].duplicate(true)
	railer._release_attack()
	var rail_beam: IND_ATTACK = null
	for c in proj_node.get_children():
		if c is IND_ATTACK and c.spec.get("kind") == "beam":
			rail_beam = c
	check(rail_beam != null and str(rail_beam.spec.get("bullet_style", "")) == "rail", "Rail Lancer must fire rail beam")
	_clear_projectiles(run)
	railer.free()
	await process_frame

	# Scatter Blaster 5-shot spread angles distinct
	var sc2 = _spawn_ind(run, "industrial_27", Vector2(500, 500))
	sc2.attack_direction = Vector2.RIGHT
	sc2.current_move = sc2.moves[0].duplicate(true)
	sc2._release_attack()
	var angles := {}
	for c in proj_node.get_children():
		if c is IND_ATTACK and c.spec.get("kind") == "shot":
			angles[roundi(rad_to_deg(c.direction.angle()))] = true
	check(angles.size() == 5, "Scatter Blaster must fire 5 shots across distinct arc angles, got %d" % angles.size())
	_clear_projectiles(run)
	sc2.free()
	await process_frame

	# Tesla Marshal blast hitting player chains lightning to nearby enemies granting 3s speed & damage buff
	run.player.position = Vector2(600, 500)
	run.player.invulnerability = 0.0
	var marshal = _spawn_ind(run, "industrial_28", Vector2(500, 500))
	var ally = _spawn_ind(run, "industrial_03", Vector2(560, 540))
	ally.buff_timer = 0.0
	var base_chase_spd: float = ally._compute_chase_velocity(100.0, run.player.position).length()
	marshal.attack_direction = Vector2.RIGHT
	marshal.current_move = marshal.moves[0].duplicate(true)
	marshal._release_attack()
	var t_shot: IND_ATTACK = null
	for c in proj_node.get_children():
		if c is IND_ATTACK and str(c.spec.get("bullet_style", "")) == "tesla":
			t_shot = c
	check(t_shot != null, "Tesla Marshal must fire tesla blast")
	t_shot.global_position = run.player.position - Vector2(5, 0)
	t_shot.hit()
	check(is_equal_approx(ally.buff_timer, 3.0), "Tesla blast hitting player must grant 3s buff to nearby enemies, got %f" % ally.buff_timer)
	var buffed_chase_spd: float = ally._compute_chase_velocity(100.0, run.player.position).length()
	var buffed_atk := ally.create_attack({"kind": "cone", "damage": 10.0, "reach": 80.0}, ally.global_position, Vector2.RIGHT)
	check(buffed_chase_spd > base_chase_spd and buffed_atk.spec.damage == 12.5, "Tesla 3s buff must increase enemy speed and damage")
	_clear_projectiles(run)
	marshal.free()
	ally.free()

	# 15. 2.5x enemy grapple, shield bash, and charge speeds + no room-entry health regen
	check(float(ab_catalog["industrial_05"][0].velocity) == 525.0 and is_equal_approx(float(ab_catalog["industrial_05"][1].duration), 0.30), "Enemy grapple launch (525) & reel (0.30s) must be 2.5x faster")
	check(is_equal_approx(float(ab_catalog["industrial_03"][1].tell), 0.22) and is_equal_approx(float(ab_catalog["industrial_03"][1].recovery), 0.26), "Enemy shield bash timing must be 2.5x faster")
	check(float(ab_catalog["industrial_11"][1].velocity) == 800.0 and float(ab_catalog["industrial_12"][0].velocity) == 625.0 and float(ab_catalog["industrial_17"][0].velocity) == 787.5, "Enemy charge speeds must be 2.5x faster")
	# 16. Named enemy & grapple rules update (in clean room 0 before room load)
	_clear_projectiles(run)
	run.player.position = Vector2(500, 500)
	# 16a. Saw Duelist closest-arm selection on re-aim (Left vs Right relative to prior dash direction)
	var sd = _spawn_ind(run, "industrial_11", Vector2(600, 500))
	sd.attack_direction = Vector2.RIGHT
	sd.saw_dash_ref_dir = Vector2.RIGHT
	sd.saw_dash_pause = 0.1
	sd.saw_dashes_left = 1
	sd.state = "charge"
	run.player.position = sd.position + Vector2(60, 80) # +side of Vector2.RIGHT => +1 arm
	sd._physics_process(0.15)
	check(sd.saw_arm == 1 and sd.attack_direction.y > 0.5, "Saw Duelist should re-aim and extend +1 closest arm, got arm=%d dir=%s" % [sd.saw_arm, str(sd.attack_direction)])
	sd.saw_dash_ref_dir = Vector2.RIGHT
	sd.saw_dash_pause = 0.1
	run.player.position = sd.position + Vector2(60, -80) # -side of Vector2.RIGHT => -1 arm
	sd._physics_process(0.15)
	check(sd.saw_arm == -1 and sd.attack_direction.y < -0.5, "Saw Duelist should switch to -1 closest arm when player strafes opposite side, got arm=%d dir=%s" % [sd.saw_arm, str(sd.attack_direction)])
	var offhand_check := IND_ATTACK.new()
	offhand_check.direction = Vector2.RIGHT
	offhand_check.global_position = Vector2(600, 500)
	offhand_check.spec = {"kind": "disk", "radius": 40.0, "side_bias": -1}
	check(offhand_check.contains(Vector2(600, 480)) and not offhand_check.contains(Vector2(600, 520)), "Saw Duelist single-arm bias must only hit extended side")
	offhand_check.free()
	sd.free()

	# 16b. Pike Enforcer primary = Single Thrust (Pike_Single_Thrust), secondary = 3 distinct thrusts (Pike_Three_Distinct_Thrusts)
	_clear_projectiles(run)
	var pe = _spawn_ind(run, "industrial_21", Vector2(600, 500))
	pe.move_index = 0
	pe.attack_kind = "cone"
	pe.state = "ability"
	pe.get_node("ModelVisual")._process(0.016)
	check(pe.get_node("ModelVisual").current_clip == "Pike_Single_Thrust", "Pike primary must play Pike_Single_Thrust, got " + pe.get_node("ModelVisual").current_clip)
	pe.move_index = 1
	pe.attack_kind = "combo"
	pe.current_move = pe.moves[1].duplicate(true)
	pe._release_attack()
	pe.get_node("ModelVisual")._process(0.016)
	check(pe.get_node("ModelVisual").current_clip == "Pike_Three_Distinct_Thrusts", "Pike secondary must play Pike_Three_Distinct_Thrusts, got " + pe.get_node("ModelVisual").current_clip)
	var pe_delays := []
	for c in proj_node.get_children():
		if not c.is_queued_for_deletion() and c is IND_ATTACK and c.spec.get("kind") == "cone":
			pe_delays.append(float(c.spec.get("delay", -1.0)))
	pe_delays.sort()
	check(pe_delays.size() == 3 and is_equal_approx(float(pe_delays[1]), 0.46) and is_equal_approx(float(pe_delays[2]), 0.96), "Pike secondary must fire 3 staggered distinct thrusts at 0.0, 0.46, 0.96, got " + str(pe_delays))
	_clear_projectiles(run)
	pe.free()

	# 16c. Grapple lockout on player (cannot move, dash, or attack while reeled) & breaks on obstacle
	var hooker = _spawn_ind(run, "industrial_05", Vector2(720, 500))
	run.player.position = Vector2(560, 500)
	run.player.energy = 100.0
	run.player.dash_cooldown = 0.0
	run.player.dash_charges = 1
	run.player.attack_cooldown = 0.0
	run.player.controls_enabled = true
	run.player.apply_enemy_status("reel", 0.5, hooker, 120.0)
	check(not run.player.start_dash(Vector2.LEFT), "Player cannot dash out of being grappled")
	check(not run.player.perform_attack(Vector2.RIGHT), "Player cannot attack while grappled")
	run.player._physics_process(0.016)
	check(run.player.velocity == Vector2.ZERO, "Player cannot walk while grappled")
	var blocker := StaticBody2D.new()
	blocker.collision_layer = 1
	var bshape := RectangleShape2D.new()
	bshape.size = Vector2(20, 120)
	var bcol := CollisionShape2D.new()
	bcol.shape = bshape
	blocker.add_child(bcol)
	blocker.position = Vector2(640, 500)
	run.add_child(blocker)
	await physics_frame
	run.player._tick_enemy_statuses(0.05)
	check(not run.player.enemy_statuses.has("reel"), "Player grapple tether must break when blocked by obstacle")
	hooker.start_grapple_drag(run.player, 120.0, 0.4)
	hooker._physics_process(0.1)
	check(hooker.grapple_drag_timer == 0.0, "Enemy grapple drag must break when obstacle blocks pulling toward player")
	blocker.free()
	hooker.free()

	# 16d. Scythe Seraph secondary winds up and performs dash attack
	var seraph = _spawn_ind(run, "industrial_06", Vector2(600, 500))
	check(seraph.moves.size() >= 2 and str(seraph.moves[1].kind) == "dash" and is_equal_approx(float(seraph.moves[1].tell), 0.52), "Scythe Seraph secondary must be Scythe Dash with 0.52s windup")
	seraph.move_index = 1
	seraph.current_move = seraph.moves[1].duplicate(true)
	seraph.attack_kind = "dash"
	seraph.state = "windup"
	seraph.windup = float(seraph.current_move.tell)
	seraph.attack_direction = Vector2.LEFT
	seraph.get_node("ModelVisual")._process(0.016)
	check(seraph.get_node("ModelVisual").current_clip == "Scythe_Dash", "Scythe Seraph secondary must play Scythe_Dash, got " + seraph.get_node("ModelVisual").current_clip)
	seraph._release_attack()
	check(seraph.state == "charge", "Scythe Seraph dash release must enter charge state")
	seraph.free()

	# 16e. Eye Beacon signature attack opens eyes, fires 12 rapid beams, then cools down
	_clear_projectiles(run)
	var eye = _spawn_ind(run, "industrial_04", Vector2(700, 500))
	run.player.position = Vector2(500, 500)
	run.player.invulnerability = 0.0
	check(str(eye.moves[0].kind) == "beam" and int(eye.moves[0].get("count", 0)) == 12 and float(eye.moves[0].recovery) >= 2.0, "Eye Beacon must have 12-beam barrage + overheat recovery")
	eye.move_index = 0
	eye.current_move = eye.moves[0].duplicate(true)
	eye.attack_direction = Vector2.LEFT
	eye._release_attack()
	var eye_beams := 1
	for _step in 15:
		eye._physics_process(0.16)
	for c in proj_node.get_children():
		if not c.is_queued_for_deletion() and c is IND_ATTACK and c.spec.get("kind") == "beam" and str(c.spec.get("bullet_style", "")) == "eye_beam":
			eye_beams += 1
	check(eye_beams >= 12 and eye.state == "recover", "Eye Beacon must rapidly fire 12 beams before overheating into recover, beams=%d state=%s" % [eye_beams, eye.state])
	_clear_projectiles(run)
	eye.free()

	# 16f. Tesla Marshal supercharge beam links & relays to Arc Drones, and Arc Drone has 4 orbiting shields + 9-tile circle AOE
	var tm = _spawn_ind(run, "industrial_28", Vector2(500, 500))
	check(not tm.is_move_available(1), "Tesla Marshal supercharge must NOT be available without nearby Arc Drones")
	var ad1 = _spawn_ind(run, "industrial_20", Vector2(680, 500))
	var ad2 = _spawn_ind(run, "industrial_20", Vector2(820, 500))
	check(tm.is_move_available(1), "Tesla Marshal supercharge must be available when Arc Drone is within 260px")
	tm.move_index = 1
	tm.current_move = tm.moves[1].duplicate(true)
	tm.attack_kind = "supercharge"
	tm._release_attack()
	check(ad1.supercharge_timer > 0.0 and ad2.supercharge_timer > 0.0, "Tesla Marshal supercharge must link Arc Drone and relay to nearby Arc Drone")
	check(ad1.active_orbit_shield_count() == 4, "Arc Drone must start with 4 orbiting shields, got %d" % ad1.active_orbit_shield_count())
	var core_hp: float = ad1.health
	for _s in 4:
		ad1.take_damage(12.0, Vector2.RIGHT, 0.0)
	check(ad1.active_orbit_shield_count() == 0 and ad1.health == core_hp, "Breaking all 4 orbiting shields must keep core undamaged until all 4 break")
	ad1.take_damage(15.0, Vector2.RIGHT, 0.0)
	check(ad1.health < core_hp, "Core must take damage after all 4 orbiting shields are broken")
	ad1.move_index = 0
	ad1.current_move = ad1.moves[0].duplicate(true)
	ad1._release_attack()
	var sc_ring: IND_ATTACK = null
	for c in proj_node.get_children():
		if not c.is_queued_for_deletion() and c is IND_ATTACK and c.spec.get("kind") == "ring":
			sc_ring = c
	check(sc_ring != null and bool(sc_ring.spec.get("full_sweep", false)) and float(sc_ring.spec.reach) == 240.0 and float(sc_ring.spec.damage) == 22.0, "Supercharged Arc Drone must double AOE range (120->240) and damage (11->22) with full circle sweep")
	ad2.supercharge_timer = 0.0
	ad2.move_index = 0
	ad2.current_move = ad2.moves[0].duplicate(true)
	ad2._release_attack()
	var base_ring: IND_ATTACK = proj_node.get_children().back()
	check(base_ring.contains(ad2.global_position) and base_ring.contains(ad2.global_position + Vector2(115, 0)) and not base_ring.contains(ad2.global_position + Vector2(110, 110)), "Arc Drone AOE must be a full circle (not hollow ring and not square)")
	_clear_projectiles(run)
	tm.free()
	ad1.free()
	ad2.free()

	# 16g. Bombard Moth moves 2.5x faster during bombing run while bomb fall delay stays unchanged
	_clear_projectiles(run)
	var bmoth = _spawn_ind(run, "industrial_19", Vector2(600, 500))
	check(is_equal_approx(float(bmoth.moves[0].velocity), bmoth.speed * 2.5), "Bombard Moth attack velocity must be 2.5x base chase speed (%f vs %f)" % [float(bmoth.moves[0].velocity), bmoth.speed * 2.5])
	bmoth.move_index = 0
	bmoth.current_move = bmoth.moves[0].duplicate(true)
	bmoth.attack_kind = "dash"
	bmoth.attack_direction = Vector2.LEFT
	bmoth._release_attack()
	bmoth._physics_process(0.1)
	var bmoth_bomb: IND_ATTACK = null
	for c in proj_node.get_children():
		if not c.is_queued_for_deletion() and c is IND_ATTACK and c.spec.get("kind") == "disk" and c.spec.has("from_position"):
			bmoth_bomb = c
			break
	check(bmoth_bomb != null and is_equal_approx(float(bmoth_bomb.spec.get("delay", 0.0)), 0.48), "Bombard Moth bomb drop delay must stay unchanged at 0.48s")
	_clear_projectiles(run)
	bmoth.free()

	run.nanobot_healing = 25
	run.maximum_health = 100.0
	run.health = 40.0
	run.visited_rooms.clear()
	run.visited_rooms.append(0)
	run._load_room(1)
	check(run.health == 40.0, "Moving into a new room must not regenerate health, got %f" % run.health)

	run.free()
	await process_frame

	print("--- ENEMY_BEHAVIOR_CHECKS=%d FAILURES=%d ---" % [checks, failures])
	quit(1 if failures > 0 else 0)

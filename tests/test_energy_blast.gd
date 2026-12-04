extends SceneTree

const RUN := preload("res://scenes/RoguelikeRun.tscn")
const ENEMY := preload("res://scripts/run_enemy.gd")
const ORIGIN := Vector2(10000, 10000)

var failures := 0
var standalone_hits := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func step(frames: int) -> void:
	for i in range(frames):
		await physics_frame

func _run() -> void:
	root.get_node("CoreProgression").persistence_enabled = false
	var config = root.get_node("RunConfig")
	config.start_run("medium", {})
	config.biome = "boiler"
	var run = RUN.instantiate()
	root.add_child(run)
	current_scene = run
	run._process_arrival(1.2)
	run._process_arrival(0.5)
	var player = run.player
	player.position = run.ARRIVAL.EXIT
	run._enter_tower()
	player.configure_skills([])
	run.room.hazards_enabled = false
	for enemy in run.enemies.get_children():
		enemy.active = false
	player.global_position = ORIGIN
	await step(2)

	player.facing = Vector2.RIGHT
	var enemy := ENEMY.new()
	enemy.position = ORIGIN + Vector2.RIGHT * 120.0
	run.enemies.add_child(enemy)
	enemy.active = false
	enemy.health = 20.0
	enemy.defeated.connect(run._on_enemy_defeated)
	run.living_enemies += 1
	player.energy = 60.0
	Input.action_press("attack")
	await step(1)
	Input.action_release("attack")
	await step(12)
	check(run.kills == 1 and run.run_xp == 10, "Blast kill did not use the run's XP flow.")
	check(is_equal_approx(player.energy, 56.0), "A cannon hit should spend four energy without a refund.")
	check(not player.perform_attack(Vector2.RIGHT), "Blast cooldown allowed an early shot.")

	await step(30)
	player.energy = 75.0
	check(player.perform_attack(Vector2.RIGHT), "The cannon should fire again after cooldown.")
	check(player.energy == 71.0, "The cannon should spend four energy at high charge.")
	await step(31)
	player.energy = 3.0
	check(not player.perform_attack(Vector2.RIGHT) and player.energy == 3.0, "Low energy should prevent firing.")

	player.energy = 60.0
	# Walk away from the kill so a random energy pickup cannot affect the recharge check.
	Input.action_press("move_left")
	Input.action_press("recharge")
	var start: Vector2 = player.global_position
	await step(60)
	check(is_equal_approx(player.energy, 78.0), "Expected 78 energy after one second of recharge, got %s." % player.energy)
	check(absf(start.x - player.global_position.x - player.speed * 0.7) < 0.5, "Recharge should reduce walking speed by 30%.")
	player.energy = 99.9
	await step(2)
	check(player.energy == 100.0, "Recharge exceeded the energy cap.")
	Input.action_release("recharge")
	Input.action_release("move_left")

	# Exercise the standalone blast separately from the equipped cannon.
	var target := ENEMY.new()
	target.position = ORIGIN + Vector2.DOWN * 70.0
	run.enemies.add_child(target)
	target.active = false
	var initial_health := target.health
	var blast := preload("res://scripts/energy_blast.gd").new()
	blast.position = ORIGIN
	blast.velocity = Vector2.DOWN * 520.0
	run.get_node("Projectiles").add_child(blast)
	blast.enemy_hit.connect(func(): standalone_hits += 1)
	await step(12)
	check(standalone_hits == 1 and is_equal_approx(target.health, initial_health - 20.0), "Standalone blast should damage and signal once.")

	run.queue_free()
	await process_frame
	print("ENERGY_BLAST_FAILURES=", failures)
	quit(1 if failures else 0)

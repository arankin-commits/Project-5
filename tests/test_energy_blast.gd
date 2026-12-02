extends SceneTree

const RUN := preload("res://scenes/RoguelikeRun.tscn")
const ENEMY := preload("res://scripts/run_enemy.gd")
const ORIGIN := Vector2(10000, 10000)

var failures := 0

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
	var player = run.player
	player.configure_skills([])
	run.room.hazards_enabled = false
	for enemy in run.enemies.get_children():
		enemy.active = false
	player.global_position = ORIGIN
	await step(2)

	var direction: Vector2 = ORIGIN.direction_to(player.get_global_mouse_position())
	var enemy := ENEMY.new()
	enemy.position = ORIGIN + (player.facing if direction.is_zero_approx() else direction) * 65.0
	run.enemies.add_child(enemy)
	enemy.active = false
	enemy.health = 20.0
	enemy.defeated.connect(run._on_enemy_defeated)
	run.living_enemies += 1
	player.energy = 60.0
	Input.action_press("energy_blast")
	await step(1)
	Input.action_release("energy_blast")
	await step(12)
	check(run.kills == 1 and run.run_xp == 10, "Blast kill did not use the run's XP flow.")
	check(is_equal_approx(player.energy, 55.0), "Blast cost and enemy-hit refund should net 5 energy.")
	check(player.spend_blast_energy() == 0.0, "Blast cooldown allowed an early shot.")

	await step(30)
	player.energy = 75.0
	check(player.spend_blast_energy() == 30.0, "Boosted blast must deal 30 damage at 75 energy.")
	check(player.energy == 65.0, "Boosted blast should still cost 10 energy.")
	await step(31)
	player.energy = 9.0
	check(player.spend_blast_energy() == 0.0 and player.energy == 9.0, "Low energy should prevent firing.")

	player.energy = 60.0
	Input.action_press("move_right")
	Input.action_press("energy_recharge")
	var start: Vector2 = player.global_position
	await step(60)
	check(is_equal_approx(player.energy, 75.0), "Recharge should restore 15 energy in one second.")
	check(absf(player.global_position.x - start.x - player.speed * 0.7) < 0.5, "Recharge should reduce walking speed by 30%.")
	player.energy = 99.9
	await step(2)
	check(player.energy == 100.0, "Recharge exceeded the energy cap.")
	Input.action_release("energy_recharge")
	Input.action_release("move_right")

	player.configure_skills(["charged_attack"])
	player.energy = 70.0
	player.blast_propulsion_timer = player.BLAST_PROPULSION_WINDOW
	player.dash_direction = Vector2.RIGHT
	start = player.global_position
	check(player.spend_blast_energy() == 25.0, "Charged Strike should add 5 base blast damage.")
	check(is_equal_approx(player.global_position.x, start.x + player.BLAST_PROPULSION_DISTANCE), "Firing after a dash should boost movement in the dash direction.")
	check(player.blast_propulsion_timer == 0.0, "The dash boost should be consumed by one blast.")

	run.queue_free()
	await process_frame
	print("ENERGY_BLAST_FAILURES=", failures)
	quit(1 if failures else 0)

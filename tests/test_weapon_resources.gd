extends SceneTree

var failures := 0
func _initialize() -> void:
	call_deferred("run_checks")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run_checks() -> void:
	var player = load("res://scripts/medium_robot.gd").new()
	root.add_child(player)
	player.set_physics_process(false)
	player.energy = -10
	check(player.energy == 0, "Negative energy")
	player.energy = 10000
	check(player.energy == player.maximum_energy, "Energy overflow")
	player.energy = 0
	check(not player.start_dash(Vector2.RIGHT), "Dash activated without energy")
	check(not player.perform_attack(Vector2.RIGHT,true), "Special activated without energy")
	player.energy = 50
	var original_speed: float = player.speed
	player.tick_recharge(true, 1.25)
	check(is_equal_approx(player.energy,74), "Recharge startup/rate incorrect")
	check(is_equal_approx(player.movement_speed(), original_speed*0.7), "Charging slowdown incorrect")
	check(not player.perform_attack(Vector2.RIGHT), "Attack allowed during charging")
	check(not player.perform_attack(Vector2.RIGHT,true), "Special allowed during charging")
	player.tick_recharge(false,0)
	check(player.speed == original_speed and player.movement_speed() == original_speed, "Charging changed base speed")
	# Ammunition behavior remains supported for future equipment, but the
	# actual player has only cannon/grapple arms. Use an isolated test fixture.
	player.balance.weapons["repeater"] = player.balance.weapons.energy_blade.duplicate(true)
	player.balance.weapons.repeater.merge({"kind":"bullet","energy_cost":0.0,"ammo_capacity":60,"initial_ammo":60,"hit_energy":12.0},true)
	player.equipped_weapons[1] = "repeater"
	check(player.swap_weapon(), "Weapon swap failed")
	player.swap_timer = 0
	player.energy = 0
	var ammo: int = player.weapon_state().ammo
	var shots: Array = []
	player.ranged_requested.connect(func(_o,_d,shot): shots.append(shot))
	check(player.perform_attack(Vector2.RIGHT), "Bullet basic requires energy")
	check(player.weapon_state().ammo == ammo-1 and shots.size() == 1, "Bullet debit not exactly once")
	check(not player.perform_attack(Vector2.RIGHT), "Cooldown bypass")
	check(player.weapon_state().ammo == ammo-1, "Failed action consumed ammo")
	player.attack_pose = 0
	check(player.swap_weapon(), "Swap away failed")
	player.swap_timer = 0
	check(player.swap_weapon(), "Swap back failed")
	check(player.attack_cooldown > 0 and player.weapon_state().ammo == ammo-1, "Swap reset resources/cooldown")
	player.add_ammunition("repeater",-1000)
	check(player.weapon_state().ammo == 0, "Ammo underflow")
	player.attack_cooldown = 0
	player.swap_timer = 0
	check(not player.perform_attack(Vector2.RIGHT), "Empty gun fired")
	var enemy = load("res://scripts/run_enemy.gd").new()
	root.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.elite = true
	enemy.health = enemy.max_health
	check(not enemy.try_weapon_stagger(player.balance.stagger), "Healthy elite staggered")
	enemy.health = enemy.max_health*0.2
	check(enemy.try_weapon_stagger(player.balance.stagger), "Wounded elite failed stagger")
	enemy.wall_stun_timer = 0
	player.energy = 0
	var bullet = load("res://scripts/player_bullet.gd").new()
	bullet.shot = shots[0]
	bullet.shooter = player
	root.add_child(bullet)
	bullet.set_physics_process(false)
	bullet.resolve_hit(enemy)
	check(enemy.wall_stun_timer == 0, "Bullet hit staggered enemy")
	var gained: float = player.energy
	bullet.resolve_hit(enemy)
	check(gained > 0 and player.energy == gained, "Round recovery duplicated or missing")
	var no_damage = load("res://scripts/player_bullet.gd").new()
	no_damage.shot = shots[0].duplicate(true)
	no_damage.shot.damage = 0
	no_damage.shooter = player
	root.add_child(no_damage)
	no_damage.set_physics_process(false)
	enemy.health = enemy.max_health
	enemy.elite = false
	enemy.is_dead = false
	enemy.wall_stun_timer = 0
	no_damage.resolve_hit(enemy)
	check(enemy.wall_stun_timer == 0 and player.energy == gained, "Zero-damage bullet applied stagger or energy recovery")
	player.free()
	enemy.free()
	await process_frame
	print("WEAPON_RESOURCE_FAILURES=",failures)
	quit(failures)

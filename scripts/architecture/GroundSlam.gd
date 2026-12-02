class_name ArchGroundSlam
extends RefCounted

## Ground Slam special attack mounted on the Grapple Arm; consumes/feeds Grapple momentum and cooldown.

func execute(player: CharacterBody2D, grapple: RefCounted, direction: Vector2, data: Dictionary) -> Dictionary:
	var cost := maxf(0.0, float(data.get("special_energy_cost", 20.0)))
	if float(player.energy) < cost:
		return {}
	player.energy -= cost
	var facing_dir: Vector2 = direction.normalized() if direction.length_squared() > 0.01 else Vector2(player.facing)
	player.facing = facing_dir
	player.attack_pose = 0.24
	player.combo = 3
	player.attack_cooldown = float(data.get("special_interval", 0.55))
	player.special_cooldown = float(data.get("special_cooldown", 2.0))
	var resources: Dictionary = player.weapon_state()
	resources.attack_cooldown = player.attack_cooldown
	resources.special_cooldown = player.special_cooldown
	var base_damage := float(data.get("special_damage", 38.0))
	var base_reach := float(data.get("special_reach", 140.0))
	var momentum_bonus := 0.0
	if grapple != null:
		momentum_bonus = grapple.consume_momentum()
		if momentum_bonus > 0.0:
			grapple.reduce_cooldown(player, 1.0)
	var final_damage := base_damage * (1.0 + 0.25 * momentum_bonus) * float(player.call("combat_damage_multiplier"))
	var final_reach := base_reach * (1.0 + 0.15 * momentum_bonus)
	return {"damage": final_damage, "reach": final_reach, "direction": facing_dir}

class_name ArchGroundSlam
extends RefCounted

## Ground Slam special attack mounted on the Grapple Arm; consumes/feeds Grapple momentum and cooldown.

func execute(player: CharacterBody2D, grapple: RefCounted, direction: Vector2, _data: Dictionary) -> Dictionary:
	if not is_instance_valid(player):
		return {}
	var facing_dir: Vector2 = direction.normalized() if direction.length_squared() > 0.01 else Vector2(player.facing)
	var was_empowered := float(player.momentum_timer) > 0.0
	if not bool(player.start_ground_slam(true)):
		return {}
	player.facing = facing_dir
	player.attack_pose = 0.24
	player.combo = 3
	var resources: Dictionary = player.weapon_state()
	resources.special_cooldown = float(player.ground_slam_cooldown)
	if grapple != null:
		grapple.consume_momentum()
	var dmg: float = float(player.MOMENTUM_SLAM_DAMAGE if was_empowered else player.SLAM_DAMAGE) * float(player.call("combat_damage_multiplier"))
	var rad: float = float(player.MOMENTUM_SLAM_RADIUS if was_empowered else player.SLAM_RADIUS)
	return {"damage": dmg, "reach": rad, "direction": facing_dir}

class_name ArchGrapple
extends RefCounted

## Left-arm Grapple controller managing grapple launch cooldown and momentum.

var momentum := 0.0
var last_grapple_time := -10.0

func launch(player: CharacterBody2D, direction: Vector2, data: Dictionary) -> bool:
	if not is_instance_valid(player) or not player.grapple_handler.is_valid():
		return false
	if not bool(player.grapple_handler.call(direction)):
		return false
	momentum = 1.0
	last_grapple_time = float(Time.get_ticks_msec()) * 0.001
	player.attack_cooldown = float(data.attack_interval)
	var resources: Dictionary = player.weapon_state()
	resources.attack_cooldown = player.attack_cooldown
	return true

func has_momentum(window_seconds := 4.0) -> bool:
	if momentum <= 0.0:
		return false
	var now := float(Time.get_ticks_msec()) * 0.001
	return (now - last_grapple_time) <= window_seconds

func consume_momentum() -> float:
	var value := momentum if has_momentum() else 0.0
	momentum = 0.0
	return value

func reduce_cooldown(player: CharacterBody2D, seconds: float) -> void:
	if is_instance_valid(player):
		player.grapple_cooldown = maxf(0.0, float(player.grapple_cooldown) - seconds)

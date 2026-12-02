class_name ArchEnergyRecharge
extends RefCounted

## Energy reserve and manual recharge subsystem feeding Player and EnergyBlast.

func tick(player: CharacterBody2D, held: bool, delta: float) -> void:
	if not is_instance_valid(player):
		return
	var bal: Dictionary = player.balance
	if not held:
		player.recharge_interrupted = false
	var locked_frost: bool = player.manual_charging and player.cards.has("frost_recharge") and player.energy < player.maximum_energy and player.controls_enabled
	var effective_held := held or locked_frost
	var was_charging: bool = player.manual_charging
	player.manual_charging = effective_held and player.controls_enabled and player.dash_timer <= 0.0 and player.swap_timer <= 0.0 and not player.recharge_interrupted
	if not player.manual_charging:
		player.recharge_elapsed = 0.0
		player.frost_barrier_hits = 0
		return
	if not was_charging and player.cards.has("frost_recharge"):
		player.frost_barrier_hits = 3
	player.charging = false
	player.charge_time = 0.0
	var previous := float(player.recharge_elapsed)
	player.recharge_elapsed = previous + delta
	var startup := maxf(0.0, float(bal.energy.charge_startup))
	var active_delta := maxf(0.0, player.recharge_elapsed - startup) - maxf(0.0, previous - startup)
	var rate_mult := float(player.charge_speed_mult) if float(player.charge_speed_mult) > 0.0 else 1.0
	if player.cards.has("electric_energy"):
		rate_mult = maxf(rate_mult, 3.0)
	var gained := maxf(0.0, float(bal.energy.charge_per_second)) * rate_mult * active_delta
	player.energy += gained
	player.tempest_charge_accum += gained
	if locked_frost and player.energy >= player.maximum_energy:
		player.manual_charging = false
		player.frost_barrier_hits = 0

func can_spend(player: CharacterBody2D, amount: float) -> bool:
	return is_instance_valid(player) and float(player.energy) >= amount

func spend(player: CharacterBody2D, amount: float) -> void:
	if is_instance_valid(player):
		player.energy -= amount

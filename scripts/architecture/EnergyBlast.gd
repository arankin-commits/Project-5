class_name ArchEnergyBlast
extends RefCounted

## Primary/heavy energy blast weapon controller interacting with EnergyRecharge and Player.

func fire(player: CharacterBody2D, recharge: RefCounted, direction: Vector2, data: Dictionary, heavy := false) -> Dictionary:
	var cost := maxf(0.0, float(data.special_energy_cost if heavy else data.energy_cost))
	if not recharge.can_spend(player, cost):
		return {}
	recharge.spend(player, cost)
	var dmg := float(data.get("finisher_damage", data.damage) if int(player.combo) == 3 else data.damage)
	var reach := float(data.reach)
	if heavy:
		dmg = float(data.special_damage)
		reach = float(data.special_reach)
	var shot: Dictionary = data.duplicate(true)
	shot.damage = dmg * float(player.call("combat_damage_multiplier"))
	shot.reach = reach
	shot.heavy = heavy
	shot.combo = int(player.combo)
	shot.stagger = player.balance.stagger.duplicate(true)
	return shot

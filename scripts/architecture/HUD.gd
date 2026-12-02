class_name ArchHUD
extends RefCounted

## HUD adapter updating wave enemy counts, player stats, and progression rewards.

var run_hud: CanvasLayer

func bind(hud_node: CanvasLayer) -> void:
	run_hud = hud_node

func update_wave_status(wave_idx: int, total_waves: int, living_enemies: int, is_trap := false, trap_wave := 1, trap_total := 1) -> void:
	if not is_instance_valid(run_hud) or run_hud.get("objective") == null:
		return
	if is_trap:
		run_hud.objective.text = "SURVIVE WAVES: %d/%d   /   %d HOSTILES" % [trap_wave, trap_total, living_enemies]
	else:
		run_hud.objective.text = "WAVE %d/%d   /   %d HOSTILES" % [wave_idx + 1, total_waves, living_enemies]

func update_player_stats(health: float, max_health: float, dash_cd: float, special_cd: float) -> void:
	if is_instance_valid(run_hud) and run_hud.has_method("update_stats"):
		run_hud.update_stats(health, max_health, dash_cd, special_cd)

func on_progression_updated(_xp: int, _items: int) -> void:
	pass

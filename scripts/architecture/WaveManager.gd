class_name ArchWaveManager
extends RefCounted

## Wave and living-enemy manager coordinating Enemy nodes and reporting counts to HUD & Main.

const ENEMY_MOD := preload("res://scripts/architecture/Enemy.gd")
var run_node: Node2D
var hud: RefCounted
var tracked: Array = []

func bind(owner_run: Node2D, hud_ref: RefCounted) -> void:
	run_node = owner_run
	hud = hud_ref

func register_enemy(enemy: CharacterBody2D) -> RefCounted:
	var adapter := ENEMY_MOD.new()
	adapter.bind(enemy, self)
	tracked.append(adapter)
	sync_hud()
	return adapter

func on_enemy_defeated(_enemy: CharacterBody2D) -> void:
	sync_hud()

func sync_hud() -> void:
	if not is_instance_valid(run_node) or hud == null:
		return
	if str(run_node.get("state")) == "combat":
		var wave_idx := int(run_node.get("wave_index"))
		var rooms_arr: Array = run_node.get("rooms")
		var r_idx := int(run_node.get("room_index"))
		var total_waves := 1
		if r_idx >= 0 and r_idx < rooms_arr.size():
			total_waves = rooms_arr[r_idx].get("waves", []).size()
		hud.update_wave_status(wave_idx, total_waves, int(run_node.get("living_enemies")), bool(run_node.get("is_trap_room")), int(run_node.get("trap_current_wave")), int(run_node.get("trap_target_waves")))

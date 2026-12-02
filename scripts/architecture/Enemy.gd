class_name ArchEnemy
extends RefCounted

## Enemy state facade reporting health, AI state, and defeat back to WaveManager.

var enemy_node: CharacterBody2D
var wave_manager: RefCounted

func bind(enemy: CharacterBody2D, manager: RefCounted) -> void:
	enemy_node = enemy
	wave_manager = manager

func status_snapshot() -> Dictionary:
	if not is_instance_valid(enemy_node):
		return {"health": 0.0, "state": "dead", "velocity": Vector2.ZERO}
	return {
		"health": float(enemy_node.get("health")),
		"state": str(enemy_node.get("state")),
		"velocity": enemy_node.velocity
	}

func notify_defeated() -> void:
	if wave_manager != null and wave_manager.has_method("on_enemy_defeated"):
		wave_manager.on_enemy_defeated(enemy_node)

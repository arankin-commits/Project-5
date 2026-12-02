extends Node2D

signal enemy_hit

var velocity := Vector2.ZERO
var damage := 20.0
var lifetime := 1.5

func _ready() -> void:
	z_index = 6
	add_to_group("player_projectile")

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	var next := global_position + velocity * minf(delta, lifetime)
	lifetime -= delta
	# Sweep walls, enemies, and interior obstacles to catch the first impact.
	var query := PhysicsRayQueryParameters2D.create(global_position, next, 1 | 4 | 8)
	query.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var body = hit.collider
		if body is CharacterBody2D and body.has_method("take_damage") and body.health > 0.0:
			var previous_health: float = body.health
			body.take_damage(damage, velocity.normalized(), 0.0)
			if body.health < previous_health:
				enemy_hit.emit()
		queue_free()
		return
	global_position = next
	if lifetime <= 0.0:
		queue_free()

func _draw() -> void:
	var tail := -velocity.normalized()
	draw_line(Vector2.ZERO, tail * 24.0, Color("a7793e"), 6.0, true)
	draw_line(Vector2.ZERO, tail * 15.0, Color("e1c289"), 3.0, true)
	draw_circle(Vector2.ZERO, 5.0, Color("e1c289"))

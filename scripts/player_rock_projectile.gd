extends Node2D

var velocity := Vector2.ZERO
var damage := 32.0
var lifetime := 2.5
var can_return := false
var split_on_hit := false
var is_fragment := false
var returning := false
var origin_player: CharacterBody2D = null
var rotation_speed := 8.0
var enemies_node: Node2D = null
var projectiles_node: Node2D = null
var effects_callback: Callable
var last_hit_enemy: Node = null

func _ready() -> void:
	z_index = 6

func _is_enemy_projectile(proj: Node) -> bool:
	if not is_instance_valid(proj) or proj == self or proj.is_in_group("player_projectile"):
		return false
	if proj.get("target") == origin_player and origin_player != null:
		if proj.get("spec") is Dictionary:
			return str(proj.spec.get("kind", "")) in ["shot", "hook"]
		return true
	return false

func _physics_process(delta: float) -> void:
	lifetime -= delta
	rotation += rotation_speed * delta
	if lifetime <= 0.0:
		queue_free()
		return
	
	if returning and is_instance_valid(origin_player):
		var to_player := origin_player.global_position - global_position
		if to_player.length() < 28.0:
			queue_free()
			return
		velocity = to_player.normalized() * 520.0

	var next := global_position + velocity * delta
	
	# Deflect enemy projectiles
	if is_instance_valid(projectiles_node):
		for proj in projectiles_node.get_children():
			if _is_enemy_projectile(proj) and Geometry2D.get_closest_point_to_segment(proj.global_position, global_position, next).distance_to(proj.global_position) < 30.0:
				if effects_callback.is_valid():
					effects_callback.call(proj.global_position, "rocksplosion", 35.0, Color("c89650"))
				proj.queue_free()

	# Damage enemy
	if is_instance_valid(enemies_node):
		for enemy in enemies_node.get_children():
			if is_instance_valid(enemy) and enemy.get("health") > 0:
				if returning and enemy == last_hit_enemy:
					continue
				var height := float(enemy.hitbox_height()) if enemy.has_method("hitbox_height") else 75.0
				var radius := (float(enemy.hitbox_radius()) if enemy.has_method("hitbox_radius") else 20.0) + 12.0
				var closest := Geometry2D.get_closest_points_between_segments(global_position, next, enemy.global_position, enemy.global_position + Vector2(0.0, -height))
				if closest[0].distance_to(closest[1]) <= radius:
					last_hit_enemy = enemy
					enemy.call("take_damage", damage, velocity.normalized(), 35.0, "earth")
					if effects_callback.is_valid():
						effects_callback.call(global_position, "rocksplosion", 50.0, Color("c89650"))
					if can_return and not returning:
						returning = true
						damage *= 0.5
						global_position = next
						return
					if split_on_hit and not is_fragment and get_parent() != null:
						split_on_hit = false
						var frag_targets := []
						for other in enemies_node.get_children():
							if other != enemy and is_instance_valid(other) and other.get("health") > 0:
								frag_targets.append(other)
						for fi in 3:
							var frag: Node2D = get_script().new()
							frag.position = next
							var f_dir := global_position.direction_to(frag_targets[fi].global_position) if fi < frag_targets.size() else velocity.normalized().rotated((fi - 1) * 0.45)
							frag.velocity = f_dir * 460.0
							frag.damage = 12.0
							frag.is_fragment = true
							frag.last_hit_enemy = enemy
							frag.origin_player = origin_player
							frag.enemies_node = enemies_node
							frag.projectiles_node = projectiles_node
							frag.effects_callback = effects_callback
							get_parent().add_child(frag)
					queue_free()
					return

	global_position = next

func _draw() -> void:
	var pts: PackedVector2Array = [
		Vector2(-10, 6),
		Vector2(-4, -10),
		Vector2(8, -8),
		Vector2(11, 4),
		Vector2(3, 10)
	]
	draw_colored_polygon(pts, Color("8d6e53"))
	draw_polyline(pts, Color("d1a873"), 2.0)
	draw_circle(Vector2(-2, -2), 3.0, Color("c89650"))

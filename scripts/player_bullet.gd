extends Node2D

var shooter: CharacterBody2D
var enemies: Node2D
var direction := Vector2.RIGHT
var shot: Dictionary
var travelled := 0.0
var resolved := false
var floor_position := Vector2.ZERO
var _floor_initialized := false

func _ready() -> void:
	z_index = 5
	_init_floor_position()

func _init_floor_position() -> void:
	if _floor_initialized:
		return
	_floor_initialized = true
	floor_position = shooter.global_position if is_instance_valid(shooter) else global_position

func bullet_radius() -> float:
	return 8.0 if bool(shot.get("heavy", false)) else 4.0

func _enemy_hit_radius(enemy: Node) -> float:
	var base := float(enemy.hitbox_radius()) if enemy.has_method("hitbox_radius") else (38.0 if enemy.get("kind") == "boss" else 20.0)
	return base + bullet_radius()

func _enemy_hitbox_segment(enemy: Node) -> PackedVector2Array:
	var height := float(enemy.hitbox_height()) if enemy.has_method("hitbox_height") else (115.0 if enemy.get("kind") == "boss" else 75.0)
	return PackedVector2Array([enemy.global_position, enemy.global_position + Vector2(0.0, -height)])

func resolve_hit(enemy: Node) -> void:
	if resolved:
		return
	resolved = true
	# Projectile impacts deal damage without applying weapon stagger.
	var before: float = enemy.health
	enemy.take_damage(float(shot.damage), direction, 0.0, str(shot.element), "bullet")
	if enemy.health < before and is_instance_valid(shooter):
		shooter.energy += float(shot.hit_energy) * (0.6 if shooter.enemy_statuses.has("interference") else 1.0)
	queue_free()

func _physics_process(delta: float) -> void:
	if resolved:
		return
	_init_floor_position()
	var dir := direction.normalized() if direction.length_squared() > 0.0001 else Vector2.RIGHT
	var distance := minf(float(shot.projectile_speed) * delta, float(shot.reach) - travelled)
	var next := global_position + dir * distance
	var floor_next := floor_position + dir * distance
	var space := get_world_2d().direct_space_state
	# Layer 1 holds solid walls and obstacles; layer 8 is movement-only pits/low cover.
	var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(floor_position, floor_next, 1))
	var limit: float = floor_position.distance_to(wall.position) if not wall.is_empty() else distance + 1.0
	var victim: Node = null
	if is_instance_valid(enemies):
		for enemy in enemies.get_children():
			if enemy.health <= 0:
				continue
			if (enemy.global_position - floor_position).dot(dir) < -10.0:
				continue
			var seg := _enemy_hitbox_segment(enemy)
			var closest := Geometry2D.get_closest_points_between_segments(global_position, next, seg[0], seg[1])
			var hit_point: Vector2 = closest[0]
			var body_point: Vector2 = closest[1]
			var along := global_position.distance_to(hit_point)
			if hit_point.distance_to(body_point) <= _enemy_hit_radius(enemy):
				var wall_blocking := not space.intersect_ray(PhysicsRayQueryParameters2D.create(floor_position, enemy.global_position, 1)).is_empty()
				if not wall_blocking and along < limit:
					limit = along
					victim = enemy
	if victim != null:
		resolve_hit(victim)
		return
	travelled += distance
	if not wall.is_empty() or travelled >= float(shot.reach):
		resolved = true
		queue_free()
		return
	global_position = next
	floor_position = floor_next
	queue_redraw()

func _draw() -> void:
	var tint := Color("65efff") if shot.get("kind", "bullet") == "energy" else Color("ffba59")
	var heavy := bool(shot.get("heavy", false))
	draw_line(-direction * (32.0 if heavy else 24.0), Vector2.ZERO, tint, 8.0 if heavy else 5.0, true)
	draw_circle(Vector2.ZERO, 5.0 if heavy else 3.0, Color("fff4cf"))

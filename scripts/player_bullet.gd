extends Node2D

var shooter: CharacterBody2D
var enemies: Node2D
var direction := Vector2.RIGHT
var shot: Dictionary
var travelled := 0.0
var resolved := false

func resolve_hit(enemy: Node) -> void:
	if resolved:
		return
	resolved = true
	# Crowd control is a separate eligibility decision, including zero-damage hits.
	if enemy.has_method("try_weapon_stagger"):
		enemy.try_weapon_stagger(shot.stagger)
	var before: float = enemy.health
	enemy.take_damage(float(shot.damage), direction, 0.0, str(shot.element), "bullet")
	if enemy.health < before and is_instance_valid(shooter):
		shooter.energy += float(shot.hit_energy) * (0.6 if shooter.enemy_statuses.has("interference") else 1.0)
	queue_free()

func _physics_process(delta: float) -> void:
	if resolved:
		return
	var distance := minf(float(shot.projectile_speed)*delta, float(shot.reach)-travelled)
	var next := global_position + direction*distance
	var wall := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position,next,9))
	var limit: float = global_position.distance_to(wall.position) if not wall.is_empty() else distance+1.0
	var victim: Node = null
	if is_instance_valid(enemies):
		for enemy in enemies.get_children():
			if enemy.health <= 0:
				continue
			var point := Geometry2D.get_closest_point_to_segment(enemy.global_position,global_position,next)
			var along := global_position.distance_to(point)
			if point.distance_to(enemy.global_position) <= (32.0 if enemy.kind == "boss" else 20.0) and along < limit:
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
	queue_redraw()

func _draw() -> void:
	var tint := Color("65efff") if shot.get("kind", "bullet") == "energy" else Color("ffba59")
	draw_line(-direction*24,Vector2.ZERO,tint,5,true)
	draw_circle(Vector2.ZERO,3,Color("fff4cf"))

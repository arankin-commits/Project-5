extends Node2D

var velocity := Vector2.ZERO
var target: CharacterBody2D
var damage := 12.0
var lifetime := 5.0
var art_style := "bullet"
var art_tint := Color("ff7948")

func _ready() -> void:
	z_index = 4

func _physics_process(delta: float) -> void:
	lifetime -= delta
	var next := global_position + velocity*delta
	var query := PhysicsRayQueryParameters2D.create(global_position,next,1)
	if lifetime <= 0 or not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		queue_free()
		return
	if is_instance_valid(target) and Geometry2D.get_closest_point_to_segment(target.global_position,global_position,next).distance_to(target.global_position) < 22:
		target.call("take_damage", damage, self, true)
		queue_free()
		return
	global_position = next
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, 5.0, Color(0.06, 0.05, 0.07, 0.45))
	draw_set_transform(Vector2.ZERO)
	var head := Vector2(0, -18)
	preload("res://scripts/enemy_effect_art.gd").round_art(self,head,velocity.normalized(),art_style,5,art_tint)

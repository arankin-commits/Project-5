class_name EarthConstruct
extends StaticBody2D

## Physical stone construct left behind by Earthen Dash; blocks enemies/projectiles and holds 5 existence.

var existence := 5
var max_existence := 5
var radius := 26.0
var construct_state := {"heated_timer": 0.0, "frozen_timer": 0.0}
var contact_cooldown := 0.0
var enemies_node: Node2D = null
var projectiles_node: Node2D = null
var on_destroyed: Callable = Callable()
var destroyed := false

func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	z_index = 3
	var shape := CircleShape2D.new()
	shape.radius = radius
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	queue_redraw()

func consume_existence(amount := 1) -> void:
	if destroyed:
		return
	existence = maxi(0, existence - amount)
	queue_redraw()
	if existence <= 0:
		_shatter()

func interact_element(element: String) -> String:
	var result := ElementalSystem.TerrainInteractions.interact_earth_construct(construct_state, element)
	queue_redraw()
	return result

func _shatter() -> void:
	if destroyed:
		return
	destroyed = true
	if on_destroyed.is_valid():
		on_destroyed.call(global_position)
	queue_free()

func _physics_process(delta: float) -> void:
	if destroyed:
		return
	contact_cooldown = maxf(0.0, contact_cooldown - delta)
	construct_state["heated_timer"] = maxf(0.0, float(construct_state.get("heated_timer", 0.0)) - delta)
	construct_state["frozen_timer"] = maxf(0.0, float(construct_state.get("frozen_timer", 0.0)) - delta)
	if is_instance_valid(enemies_node) and contact_cooldown <= 0.0:
		for enemy in enemies_node.get_children():
			if is_instance_valid(enemy) and float(enemy.get("health")) > 0.0:
				var e_r := float(enemy.hitbox_radius()) if enemy.has_method("hitbox_radius") else 20.0
				if global_position.distance_to(enemy.global_position) <= radius + e_r + 4.0:
					contact_cooldown = 0.6
					if float(construct_state.get("heated_timer", 0.0)) > 0.0:
						enemy.call("take_damage", 6.0, Vector2.ZERO, 0.0, "fire", "secondary")
					elif float(construct_state.get("frozen_timer", 0.0)) > 0.0:
						enemy.call("take_damage", 4.0, Vector2.ZERO, 0.0, "ice", "secondary")
					consume_existence(1)
					break
	queue_redraw()

func _draw() -> void:
	var heated := float(construct_state.get("heated_timer", 0.0)) > 0.0
	var frozen := float(construct_state.get("frozen_timer", 0.0)) > 0.0
	# Ground shadow
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, radius + 4.0, Color(0.05, 0.04, 0.04, 0.55))
	draw_set_transform(Vector2.ZERO)
	# Monolith pillar body
	var body := PackedVector2Array([
		Vector2(-20, 6),
		Vector2(-22, -16),
		Vector2(-11, -38),
		Vector2(6, -42),
		Vector2(21, -22),
		Vector2(22, 4),
		Vector2(4, 12)
	])
	var base_col := Color("b85d38") if heated else (Color("7dbfe0") if frozen else Color("7d624a"))
	var edge_col := Color("ff8c42") if heated else (Color("b8f4ff") if frozen else Color("d1a873"))
	draw_colored_polygon(body, base_col)
	var top_facet := PackedVector2Array([
		Vector2(-11, -38),
		Vector2(6, -42),
		Vector2(14, -26),
		Vector2(-4, -22)
	])
	draw_colored_polygon(top_facet, base_col.lightened(0.22))
	draw_polyline(body, edge_col, 2.2, true)
	draw_line(Vector2(-4, -22), Vector2(2, -4), edge_col, 1.6, true)
	draw_line(Vector2(2, -4), Vector2(-10, 4), edge_col, 1.4, true)
	# Existence pips
	for i in max_existence:
		var pip_x := -12.0 + float(i) * 6.0
		var pip_col := edge_col if i < existence else Color(0.18, 0.14, 0.12, 0.8)
		draw_circle(Vector2(pip_x, -48), 2.3, pip_col)

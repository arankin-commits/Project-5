extends Node2D
class_name CockpitInteractable

const SHINE := preload("res://scripts/hades_shine.gd")

@export var prompt := "Interact"
@export_multiline var message := ""
@export var radius := 75.0
var shine_clock := 0.0
var shine_enabled := true

func _ready() -> void:
	z_index = 2
	shine_clock = float(absi(get_instance_id()) % 100) * 0.13

func _process(delta: float) -> void:
	shine_clock += delta
	if shine_enabled:
		queue_redraw()

func _shine_offset() -> Vector2:
	return Vector2.ZERO

func _shine_color() -> Color:
	if get("locked") == true:
		return Color("9e8660")
	return Color("ffd466")

func _draw() -> void:
	if not shine_enabled:
		return
	var in_focus := false
	var room := get_node_or_null("../..")
	if room != null and "player" in room and room.player != null:
		in_focus = in_range(room.player.global_position)
	var intensity := 1.25 if in_focus else 0.75
	if get("locked") == true:
		intensity = 0.28
	SHINE.draw_shine(self, _shine_offset(), shine_clock, _shine_color(), intensity, 0.95, true)

func distance_to_point(point: Vector2) -> float:
	return global_position.distance_to(point)

func in_range(point: Vector2) -> bool:
	return distance_to_point(point) <= radius

func activate(room: Node) -> void:
	room.show_message(prompt, message)

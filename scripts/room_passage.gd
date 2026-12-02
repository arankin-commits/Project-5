extends Area2D
class_name RoomPassage

const SHINE := preload("res://scripts/hades_shine.gd")

@export var half_extent := Vector2(35, 45)
@export_file("*.tscn") var target_scene := ""
@export var target_entry_id := ""

var transitioning := false
var armed := false
var shine_clock := 0.0

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := RectangleShape2D.new()
	shape.size = half_extent * 2.0
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	body_entered.connect(_on_body_entered)
	_arm_passage()

func _process(delta: float) -> void:
	shine_clock += delta
	queue_redraw()

func _draw() -> void:
	SHINE.draw_shine(self, Vector2.ZERO, shine_clock, Color("73f7e4"), 0.72, 0.85, true)

func _arm_passage() -> void:
	await get_tree().create_timer(0.35).timeout
	armed = true

func _on_body_entered(body: Node2D) -> void:
	if not armed or transitioning or not body is CharacterBody2D or not ResourceLoader.exists(target_scene):
		return
	transitioning = true
	call_deferred("_travel")

func _travel() -> void:
	CockpitDoor.pending_entry_id = target_entry_id
	get_tree().change_scene_to_file(target_scene)

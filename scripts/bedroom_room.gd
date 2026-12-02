extends Node2D

const DOOR := preload("res://scripts/cockpit_door.gd")
const PASSAGE := preload("res://scripts/room_passage.gd")
const SEAT := preload("res://scripts/seat_interactable.gd")

@onready var player: CharacterBody2D = $Player
var interactables: Array[CockpitInteractable] = []
var prompt: Label
var panel: PanelContainer
var panel_title: Label
var panel_text: Label

func _ready() -> void:
	CockpitDoor.take_entry_id()
	get_node("/root/BackgroundMusic").play_ship()
	add_child(preload("res://scripts/ship_menu.gd").new())
	_build_collision()
	_build_interactions()
	_build_passage()
	_build_ui()
	player.position = Vector2(820, 760)
	$Player/Camera2D.make_current()
	$Player/Camera2D.reset_smoothing()
	$Player/Camera2D.force_update_scroll()

func _process(_delta: float) -> void:
	var time_hud = get_node_or_null("ShipMenu/ShipTimeHUD")
	if time_hud != null and time_hud.is_modal_open():
		prompt.text = ""
		return
	var nearest := _nearest_interaction()
	prompt.text = "[E] %s" % nearest.prompt if nearest != null and not panel.visible else ""
	if Input.is_action_just_pressed("interact"):
		if panel.visible:
			panel.hide()
		elif nearest != null:
			nearest.activate(self)

func _build_interactions() -> void:
	var exit_door := DOOR.new() as CockpitDoor
	exit_door.name = "MainHallDoor"
	exit_door.position = Vector2(820, 845)
	exit_door.prompt = "Return to Main Hall"
	exit_door.radius = 95.0
	exit_door.target_room_id = "fly_hall"
	exit_door.target_scene = "res://scenes/FlyingLibertyMainHall.tscn"
	exit_door.target_entry_id = "from_bedroom"
	$Interactions.add_child(exit_door)
	interactables.append(exit_door)

	var desk_chair := SEAT.new() as SeatInteractable
	desk_chair.name = "DeskChairSeat"
	desk_chair.position = Vector2(535, 575)
	desk_chair.sit_position = Vector2(515, 575)
	desk_chair.sit_facing = Vector2.LEFT
	desk_chair.prompt = "Rest on Chair"
	desk_chair.radius = 105.0
	$Interactions.add_child(desk_chair)
	interactables.append(desk_chair)

	var bed_rest := SEAT.new() as SeatInteractable
	bed_rest.name = "BedroomBed"
	bed_rest.position = Vector2(1110, 405)
	bed_rest.sit_position = Vector2(1205, 390)
	bed_rest.sit_facing = Vector2.DOWN
	bed_rest.prompt = "Rest on Bed"
	bed_rest.radius = 120.0
	$Interactions.add_child(bed_rest)
	interactables.append(bed_rest)

func _build_passage() -> void:
	var return_passage := PASSAGE.new()
	return_passage.name = "MainHallReturn"
	return_passage.position = Vector2(820, 875)
	return_passage.half_extent = Vector2(85, 22)
	return_passage.target_scene = "res://scenes/FlyingLibertyMainHall.tscn"
	return_passage.target_entry_id = "from_bedroom"
	$Passages.add_child(return_passage)

func _nearest_interaction() -> CockpitInteractable:
	var nearest: CockpitInteractable
	var distance := INF
	for item in interactables:
		var d := item.global_position.distance_to(player.global_position)
		if d <= item.radius and d < distance:
			nearest = item
			distance = d
	return nearest

func _build_collision() -> void:
	# Walkable bronze bedroom floor matching Steampunk Bronze Bedroom Workshop.png (1639 x 960).
	var boundary := PackedVector2Array([
		Vector2(315, 735), Vector2(315, 255), Vector2(405, 165), Vector2(1245, 165),
		Vector2(1335, 255), Vector2(1335, 735), Vector2(1165, 845), Vector2(920, 845),
		Vector2(920, 910), Vector2(720, 910), Vector2(720, 845), Vector2(475, 845)
	])
	for i in boundary.size():
		_add_wall(boundary[i], boundary[(i + 1) % boundary.size()])
	_add_obstacle("Bookshelf", PackedVector2Array([Vector2(325, 225), Vector2(520, 225), Vector2(520, 380), Vector2(325, 380)]))
	_add_obstacle("Wardrobe", PackedVector2Array([Vector2(695, 220), Vector2(945, 220), Vector2(945, 385), Vector2(695, 385)]))
	_add_obstacle("Nightstand", PackedVector2Array([Vector2(995, 255), Vector2(1125, 255), Vector2(1125, 360), Vector2(995, 360)]))
	_add_obstacle("Bed", PackedVector2Array([Vector2(1125, 235), Vector2(1325, 235), Vector2(1325, 520), Vector2(1125, 520)]))
	_add_obstacle("WritingDeskAndChair", PackedVector2Array([Vector2(325, 425), Vector2(560, 425), Vector2(560, 685), Vector2(325, 685)]))
	_add_obstacle("ChestAndPlant", PackedVector2Array([Vector2(1030, 635), Vector2(1310, 635), Vector2(1310, 775), Vector2(1030, 775)]))

func _add_wall(a: Vector2, b: Vector2) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var segment := SegmentShape2D.new()
	segment.a = a
	segment.b = b
	shape.shape = segment
	body.add_child(shape)
	$Collision.add_child(body)

func _add_obstacle(node_name: String, points: PackedVector2Array) -> void:
	var body := StaticBody2D.new()
	body.name = node_name
	var shape := CollisionPolygon2D.new()
	shape.polygon = points
	body.add_child(shape)
	$Collision.add_child(body)

func _build_ui() -> void:
	prompt = Label.new()
	prompt.position = Vector2(450, 625)
	prompt.custom_minimum_size = Vector2(380, 40)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 24)
	prompt.add_theme_color_override("font_color", Color("ffe6b2"))
	$InteractionUI.add_child(prompt)
	panel = PanelContainer.new()
	panel.position = Vector2(380, 510)
	panel.custom_minimum_size = Vector2(520, 105)
	var box := VBoxContainer.new()
	panel.add_child(box)
	panel_title = Label.new()
	panel_title.add_theme_font_size_override("font_size", 25)
	box.add_child(panel_title)
	panel_text = Label.new()
	panel_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(panel_text)
	$InteractionUI.add_child(panel)
	panel.hide()
	var hint := Label.new()
	hint.text = "QUARTERS   WASD move   Space run   E interact"
	hint.position = Vector2(20, 18)
	hint.add_theme_color_override("font_color", Color("fff0ce"))
	$InteractionUI.add_child(hint)

func show_message(title: String, message: String) -> void:
	panel_title.text = title
	panel_text.text = message + "\n[E] Close"
	panel.show()

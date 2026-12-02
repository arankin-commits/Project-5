extends Node2D

# Room polygons trace the supplied plan at 8 game pixels per reference pixel.
# Layout takes priority over the original approximate room measurements.
const WIDTH := 8512.0
const HEIGHT := 1344.0
const STAIRS := [2760.0, 4496.0, 6736.0]
const TITLES := ["Command & Operations", "Social, Training & Crew Life", "Living Quarters", "Engineering, Maintenance & Propulsion"]
const COLORS := [Color("394b64"), Color("635b48"), Color("4c6148"), Color("665044")]
@export var initial_deck := 1
@export var initial_room := "Main hall"
var rooms: Array = []
var corridors: Array = []
var inner_hull := PackedVector2Array()
var deck := 1
var geometry: Node2D
var player: CharacterBody2D
var camera: Camera2D
var hud: Label
var setup: CanvasLayer
var terminal: CanvasLayer
var overview := false
var current_room := ""
var notice := ""
var furniture: Array[Rect2] = []
var room_labels: Array[Label] = []
var active_room: Dictionary = {}
var landing_points: Array[Vector2] = []
var wall_segments: Array = []
var bunk_count := 0
var saved_deck := 1
var saved_position := Vector2.ZERO
const HULL := [Vector2(0,672),Vector2(64,432),Vector2(224,256),Vector2(448,112),Vector2(768,32),Vector2(1152,0),Vector2(7440,0),Vector2(7888,48),Vector2(8144,160),Vector2(8320,320),Vector2(8448,512),Vector2(8512,672),Vector2(8448,864),Vector2(8320,1056),Vector2(8128,1200),Vector2(7872,1280),Vector2(7440,1344),Vector2(1152,1344),Vector2(768,1312),Vector2(448,1232),Vector2(224,1088),Vector2(64,912)]

func _ready() -> void:
	rooms = JSON.parse_string(FileAccess.get_file_as_string("res://data/flying_liberty_blockout.json"))
	corridors = JSON.parse_string(FileAccess.get_file_as_string("res://data/flying_liberty_corridors.json"))
	inner_hull = Geometry2D.offset_polygon(PackedVector2Array(HULL),-32,Geometry2D.JOIN_MITER)[0]
	player = CharacterBody2D.new()
	player.name = "Player"
	player.collision_layer = 2
	player.collision_mask = 1
	add_child(player)
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(48,48)
	shape.shape = box
	player.add_child(shape)
	var marker := Polygon2D.new()
	marker.polygon = PackedVector2Array([Vector2(-24,-24),Vector2(24,-24),Vector2(24,24),Vector2(-24,24)])
	marker.color = Color("83f5ed")
	player.add_child(marker)
	player.z_index = 5
	camera = Camera2D.new()
	player.add_child(camera)
	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Label.new()
	hud.position = Vector2(20,16)
	hud.add_theme_font_size_override("font_size",20)
	hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	hud.add_theme_constant_override("shadow_offset_x",2)
	hud.add_theme_constant_override("shadow_offset_y",2)
	ui.add_child(hud)
	setup = preload("res://scenes/ui/RunSetup.tscn").instantiate()
	add_child(setup)
	setup.start_requested.connect(_start_run)
	terminal = preload("res://scenes/ui/CoreTerminal.tscn").instantiate()
	add_child(terminal)
	add_child(preload("res://scripts/ship_menu.gd").new())
	get_node("/root/BackgroundMusic").play_ship()
	get_node("/root/RunConfig").consume_sync_return()
	build_deck(initial_deck)
	for room in rooms:
		if int(room.deck) == deck and room.name == initial_room:
			player.position = room_spawn(room)
	_fit_camera()

func block(rect: Rect2, color: Color, solid := false) -> void:
	var polygon := Polygon2D.new()
	polygon.polygon = PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
	polygon.color = color
	geometry.add_child(polygon)
	if solid:
		var body := StaticBody2D.new()
		body.position = rect.get_center()
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collision.shape = shape
		body.add_child(collision)
		geometry.add_child(body)

func label_at(text: String, at: Vector2, width: float, font_size := 24) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size.x = width
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_font_size_override("font_size",font_size)
	geometry.add_child(label)

# x/y/w/h retain the safe furnishing and label rectangle from the reference.
# polygon is the actual room footprint, including its curved hull frontage.
func room_polygon(room: Dictionary) -> PackedVector2Array:
	return polygon_from_coordinates(room.polygon)

func polygon_from_coordinates(coordinates: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in coordinates:
		points.append(Vector2(point[0],point[1]))
	return points

func room_spawn(room: Dictionary) -> Vector2:
	var door: Dictionary = room.doors[-1]
	var at := Vector2(door.x,door.y)
	var center := Vector2(room.x+room.w/2,room.y+room.h/2)
	return at + (center-at).normalized()*48

func is_corridor(at: Vector2) -> bool:
	for coordinates in corridors[deck]:
		if Geometry2D.is_point_in_polygon(at,polygon_from_coordinates(coordinates)):
			return true
	return false

func follows_inner_hull(a: Vector2, b: Vector2) -> bool:
	for i in inner_hull.size():
		var start := inner_hull[i]
		var end := inner_hull[(i+1)%inner_hull.size()]
		if Geometry2D.get_closest_point_to_segment(a,start,end).distance_to(a) < 0.1 and Geometry2D.get_closest_point_to_segment(b,start,end).distance_to(b) < 0.1:
			return true
	return false

func wall_segment(a: Vector2, b: Vector2, thickness: float) -> void:
	if a.distance_to(b) < 1:
		return
	wall_segments.append([a,b,thickness])
	var body := StaticBody2D.new()
	body.position = (a+b)/2
	body.rotation = (b-a).angle()
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(a.distance_to(b),thickness)
	collision.shape = shape
	body.add_child(collision)
	geometry.add_child(body)
	var line := Line2D.new()
	line.points = PackedVector2Array([a,b])
	line.width = thickness
	line.default_color = Color("a7b1b8") if thickness == 64 else Color("747f89")
	geometry.add_child(line)

func build_deck(index: int) -> void:
	deck = clampi(index,0,3)
	if is_instance_valid(geometry):
		remove_child(geometry)
		geometry.queue_free()
	geometry = Node2D.new()
	geometry.name = "DeckGeometry"
	add_child(geometry)
	furniture.clear()
	room_labels.clear()
	wall_segments.clear()
	landing_points.clear()
	bunk_count = 0
	for x in STAIRS:
		if deck != 0:
			landing_points.append(Vector2(x,192))
		if deck != 3:
			landing_points.append(Vector2(x,1120))
	var floor_shape := Polygon2D.new()
	floor_shape.polygon = PackedVector2Array(HULL)
	floor_shape.color = Color("171d23")
	geometry.add_child(floor_shape)
	for coordinates in corridors[deck]:
		var passage := Polygon2D.new()
		passage.polygon = polygon_from_coordinates(coordinates)
		passage.color = Color("303942")
		geometry.add_child(passage)
	for i in HULL.size():
		wall_segment(HULL[i],HULL[(i+1)%HULL.size()],64)
	for room in rooms:
		if int(room.deck) != deck:
			continue
		active_room = room
		var points := room_polygon(room)
		var floor_room := Polygon2D.new()
		floor_room.polygon = points
		floor_room.color = COLORS[deck]
		geometry.add_child(floor_room)
		for i in points.size():
			var start := points[i]
			var end := points[(i+1)%points.size()]
			if follows_inner_hull(start,end):
				continue
			var direction := (end-start).normalized()
			var length := start.distance_to(end)
			var gaps: Array = []
			for door in room.doors:
				var at := Vector2(door.x,door.y)
				if Geometry2D.get_closest_point_to_segment(at,start,end).distance_to(at) < 1:
					var offset := (at-start).dot(direction)
					gaps.append([offset-door.width/2,offset+door.width/2])
					var tangent := Vector2(-direction.y,direction.x)
					var threshold := Polygon2D.new()
					threshold.polygon = PackedVector2Array([at-direction*door.width/2-tangent*16,at+direction*door.width/2-tangent*16,at+direction*door.width/2+tangent*16,at-direction*door.width/2+tangent*16])
					threshold.color = Color("b4d0ba")
					geometry.add_child(threshold)
			gaps.sort_custom(func(a,b): return a[0]<b[0])
			var cursor := 0.0
			for gap in gaps:
				wall_segment(start+direction*cursor,start+direction*gap[0],32)
				cursor = gap[1]
			wall_segment(start+direction*cursor,start+direction*length,32)
		furnish(room,Rect2(room.x,room.y,room.w,room.h))
		var label := Label.new()
		label.set_meta("room",room)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.z_index = 4
		label.add_theme_color_override("font_shadow_color",Color("10151b"))
		label.add_theme_constant_override("shadow_offset_x",3)
		label.add_theme_constant_override("shadow_offset_y",3)
		label.add_theme_constant_override("outline_size",8)
		label.add_theme_color_override("font_outline_color",Color("20262b"))
		geometry.add_child(label)
		room_labels.append(label)
	active_room = {}
	for at in landing_points:
		var i := STAIRS.find(at.x)
		var color: Color = [Color("70b9ed"),Color("eac36c"),Color("c599e5")][i]
		block(Rect2(at-Vector2(128,128),Vector2(256,256)),color)
		for step in 8:
			block(Rect2(at+Vector2(-104,-104+step*28),Vector2(208,12)),Color("30383d"))
	_fit_camera()

func prop(at: Vector2, size: Vector2, text: String) -> bool:
	var rect := Rect2(at,size)
	var points := room_polygon(active_room)
	for corner in [at,at+Vector2(size.x,0),at+size,at+Vector2(0,size.y)]:
		if not Geometry2D.is_point_in_polygon(corner,points):
			return false
	for landing in landing_points:
		if rect.intersects(Rect2(landing-Vector2(152,152),Vector2(304,304))):
			return false
	for door in active_room.doors:
		var door_at := Vector2(door.x,door.y)
		var center := Vector2(active_room.x+active_room.w/2,active_room.y+active_room.h/2)
		if rect.grow(32).has_point(door_at) or rect.grow(32).has_point(door_at+(center-door_at).normalized()*48):
			return false
	for other in furniture:
		if rect.intersects(other):
			return false
	furniture.append(rect)
	block(rect,Color("89949b"),true)
	# Furniture labels are intentionally omitted; silhouettes remain plain blocks.
	if text == "Bunk":
		bunk_count += 1
		block(Rect2(at+Vector2(8,8),Vector2(size.x-16,32)),Color("bac4c9"))
	return true

func furnish(room: Dictionary, r: Rect2) -> void:
	var at := r.position+Vector2(32,64)
	var title: String = room.name.to_lower()
	if room.beds > 0:
		var count := int(room.beds/2)
		var top_door: bool = room.doors[0].y == room.y
		for i in count:
			var x := r.position.x+24+i*(r.size.x-144)/maxi(1,count-1)
			var y := r.end.y-216 if top_door else r.position.y+48
			prop(Vector2(x,y),Vector2(96,192),"Bunk")
			# Keep the entry aisle clear in the compact bow cabins.
			if r.size.y >= 416:
				prop(Vector2(x,y-80 if top_door else y+208),Vector2(64,64),"Locker")
	elif title.contains("wc") or title == "bathrooms" or title == "washroom":
		for i in maxi(1,int((r.size.x-64)/160)):
			prop(at+Vector2(i*160,0),Vector2(96,128),"Toilet")
	elif title == "showers":
		for i in 4:
			prop(at+Vector2(i*176,0),Vector2(96,96),"Shower")
	elif title.contains("medical"):
		for i in 3:
			prop(at+Vector2(i*192,0),Vector2(96,192),"Medical bed")
	elif title == "dining hall":
		for y in 3:
			for x in 3:
				var p := r.position+Vector2(80+x*416,112+y*256)
				prop(p,Vector2(320,128),"Table")
				for c in 4:
					prop(p+Vector2(16+c*72,-56),Vector2(48,48),"Chair")
					prop(p+Vector2(16+c*72,136),Vector2(48,48),"Chair")
	elif title.contains("lounge") or title == "smoking room":
		for i in 3:
			prop(at+Vector2(i*288,0),Vector2(224,96),"Sofa")
	elif title == "kitchen":
		for i in 2:
			prop(at+Vector2(i*288,0),Vector2(256,96),"Counter")
	elif title.contains("stores") or title.contains("cargo"):
		for i in 4:
			prop(at+Vector2(i*176,0),Vector2(96,96),"Crate")
	elif title.contains("workshop"):
		prop(at,Vector2(256,128),"Workbench")
		prop(at+Vector2(0,320),Vector2(256,128),"Workbench")
	elif title.contains("office") or title == "cockpit" or title.contains("computer") or title == "sync room":
		prop(at,Vector2(160,80 if title.contains("office") else 96),"Desk")
		prop(at+Vector2(56,112),Vector2(48,48),"Chair")
	elif title == "engine room":
		prop(r.position+Vector2(256,320),Vector2(896,384),"Engine")
	elif title.contains("engine") or title.contains("utility"):
		prop(at,Vector2(r.size.x-160,256),"Machinery")
	elif title == "gym":
		for i in 3:
			prop(r.position+Vector2(480,200+i*192),Vector2(96,128),"Exercise station")
	elif title == "briefing room":
		prop(r.position+Vector2(240,240),Vector2(320,128),"Table")

func _fit_camera() -> void:
	for label in room_labels:
		var room: Dictionary = label.get_meta("room")
		label.text = ""
		var font_size := 72 if overview else 24
		if overview and room.w < 450:
			font_size = 45
		label.add_theme_font_size_override("font_size",font_size)
		var words: PackedStringArray = str(room.short if overview else room.name).split(" ")
		var lines := ""
		var line := ""
		for word in words:
			var candidate := word if line.is_empty() else line+" "+word
			if not line.is_empty() and ThemeDB.fallback_font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > room.w-48:
				lines += line+"\n"
				line = word
			else:
				line = candidate
		label.text = lines+line
		label.reset_size()
		label.position = Vector2(room.x+16,room.y+16)
		label.size = Vector2(room.w-32,room.h-32 if overview else 48)
	if not is_instance_valid(camera):
		return
	camera.top_level = overview
	if overview:
		camera.position = Vector2(WIDTH/2,HEIGHT/2)
		var zoom_level := minf(get_viewport_rect().size.x/(WIDTH+256),get_viewport_rect().size.y/(HEIGHT+512))
		camera.zoom = Vector2.ONE*zoom_level
	else:
		camera.position = Vector2.ZERO
		camera.zoom = Vector2.ONE*0.85

func _physics_process(_delta: float) -> void:
	var modal := setup.visible or terminal.visible
	player.velocity = Vector2.ZERO if modal or overview else Input.get_vector("move_left","move_right","move_up","move_down")*(600.0 if Input.is_key_pressed(KEY_SHIFT) else 300.0)
	player.move_and_slide()
	var previous_room := current_room
	current_room = "Passage"
	for room in rooms:
		if int(room.deck) == deck and Geometry2D.is_point_in_polygon(player.position,room_polygon(room)):
			current_room = room.name
	if previous_room != current_room:
		get_node("/root/SaveSlots").save_ship(self)
	var near_stair := false
	for at in landing_points:
		if player.position.distance_to(at) < 160:
			near_stair = true
	hud.text = "FLYING LIBERTY | BLOCKOUT\nDeck %d - %s | %s\nWASD move | Shift run | M deck plan" % [deck+1,TITLES[deck],current_room]
	if overview:
		hud.text = "FLYING LIBERTY | REFERENCE LAYOUT BLOCKOUT\nDeck %d - %s\n1 / 2 / 3 / 4 inspect deck | M return to player\nBlue: fore stairs | Gold: midship stairs | Purple: aft stairs" % [deck+1,TITLES[deck]]
	if overview:
		return
	if near_stair:
		hud.text += "\n[Q] Deck above  /  [E] Deck below"
	elif current_room == "Sync room":
		hud.text += "\n[E] Configure run"
		if not notice.is_empty():
			hud.text += "\n" + notice
	elif current_room == "Mechanic workshop":
		hud.text += "\n[E] Skill terminal"

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or setup.visible or terminal.visible:
		return
	if event.keycode == KEY_M:
		if not overview:
			saved_deck = deck
			saved_position = player.position
			overview = true
			player.hide()
		else:
			overview = false
			build_deck(saved_deck)
			player.position = saved_position
			player.show()
		_fit_camera()
		return
	if overview:
		if event.keycode >= KEY_1 and event.keycode <= KEY_4:
			build_deck(event.keycode-KEY_1)
		return
	for at in landing_points:
		if player.position.distance_to(at) < 160:
			if event.keycode == KEY_Q or event.keycode == KEY_E:
				var destination := clampi(deck+(-1 if event.keycode == KEY_Q else 1),0,3)
				build_deck(destination)
				var best := Vector2(at.x,192 if deck == 3 else 1120)
				for landing in landing_points:
					if landing == at:
						best = landing
				player.position = best
			return
	if event.keycode == KEY_E:
		if current_room == "Sync room":
			if get_node("/root/RunConfig").is_sync_machine_locked():
				notice = "Visit the Deck 4 skill terminal before synchronizing."
			else:
				notice = ""
				setup.open_setup()
		elif current_room == "Mechanic workshop":
			get_node("/root/RunConfig").mark_skill_tree_opened()
			terminal.open_terminal()

func _start_run(modifiers: Dictionary) -> void:
	if get_node("/root/RunConfig").start_run(setup.selected_robot(),modifiers,setup.selected_route()):
		get_node("/root/SceneLoader").go("res://scenes/RoguelikeRun.tscn")

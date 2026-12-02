extends SceneTree

var failures: Array[String] = []
func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var ship = load("res://scenes/FlyingLibertyMainHall.tscn").instantiate()
	root.add_child(ship)
	await physics_frame
	check(ship.rooms.size() == 46,"Expected 46 rooms")
	var beds := [0,0,0,0]
	var bunks := 0
	var transitions := 0
	for d in 4:
		ship.build_deck(d)
		await physics_frame
		await physics_frame
		bunks += ship.bunk_count
		var query := PhysicsShapeQueryParameters2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(48,48)
		query.shape = shape
		query.collision_mask = 1
		var space = ship.get_world_2d().direct_space_state
		for room in ship.rooms:
			if int(room.deck) != d:
				continue
			beds[d] += int(room.beds)
			for door in room.doors:
				query.transform = Transform2D(0,Vector2(door.x,door.y))
				check(space.intersect_shape(query).is_empty(),"Blocked doorway: "+room.name)
			query.transform = Transform2D(0,ship.room_spawn(room))
			check(space.intersect_shape(query).is_empty(),"Blocked spawn: "+room.name)
			for point in ship.room_polygon(room):
				check(Geometry2D.is_point_in_polygon(point,PackedVector2Array(ship.HULL)),"Room outside hull: "+room.name)
		# Flood the actual collision world with the full player footprint. This
		# catches disconnected rooms even when their individual doors are clear.
		var walkable := {}
		for x in range(16,int(ship.WIDTH),32):
			for y in range(16,int(ship.HEIGHT),32):
				var at := Vector2(x,y)
				if not Geometry2D.is_point_in_polygon(at,PackedVector2Array(ship.HULL)):
					continue
				query.transform = Transform2D(0,at)
				if space.intersect_shape(query).is_empty():
					walkable[Vector2i(x,y)] = true
		# No walkable hull pockets may remain outside rooms and circulation.
		var unassigned: Array[Vector2i] = []
		for cell in walkable:
			var at := Vector2(cell)
			var assigned: bool = ship.is_corridor(at)
			for room in ship.rooms:
				if assigned or int(room.deck) != d:
					continue
				assigned = Geometry2D.is_point_in_polygon(at,ship.room_polygon(room))
				for door in room.doors:
					# Paired room doors bridge the thickness of a shared wall.
					if at.distance_to(Vector2(door.x,door.y)) <= door.width/2:
						assigned = true
			if not assigned:
				unassigned.append(cell)
		check(unassigned.is_empty(),"Unassigned walkable space on deck %d: %d cells %s" % [d+1,unassigned.size(),str(unassigned.slice(0,5))])
		var start: Vector2i
		var best := INF
		for cell in walkable:
			var distance: float = Vector2(cell).distance_to(ship.landing_points[0])
			if distance < best:
				best = distance
				start = cell
		var reachable := {start:true}
		var queue: Array[Vector2i] = [start]
		var cursor := 0
		while cursor < queue.size():
			var cell := queue[cursor]
			cursor += 1
			for delta in [Vector2i(32,0),Vector2i(-32,0),Vector2i(0,32),Vector2i(0,-32)]:
				var next: Vector2i = cell+delta
				if walkable.has(next) and not reachable.has(next):
					reachable[next] = true
					queue.append(next)
		for room in ship.rooms:
			if int(room.deck) != d:
				continue
			var found := false
			for cell in reachable:
				if Geometry2D.is_point_in_polygon(Vector2(cell),ship.room_polygon(room)):
					found = true
					break
			check(found,"Unreachable room: "+room.name)
		var landings: Array = ship.landing_points.duplicate()
		for at in landings:
			var found := false
			for cell in reachable:
				if Vector2(cell).distance_to(at) < 64:
					found = true
					break
			check(found,"Unreachable stair on deck %d: %s" % [d+1,at])
			for direction in [-1,1]:
				if d+direction < 0 or d+direction > 3:
					continue
				ship.player.position = at
				var event := InputEventKey.new()
				event.pressed = true
				event.keycode = KEY_Q if direction == -1 else KEY_E
				ship._unhandled_key_input(event)
				check(ship.deck == d+direction,"Stair destination deck")
				check(ship.landing_points.has(ship.player.position),"Stair arrival must be on a landing")
				transitions += 1
				ship.build_deck(d)
		print("Deck %d: %d reachable grid cells" % [d+1,reachable.size()])
	check(beds == [8,0,92,0],"Expected 8 command and 92 crew beds")
	check(bunks == 50,"Expected 50 physical bunk units, got %d" % bunks)
	ship.queue_free()
	await process_frame
	for entry in ["Cockpit","ComputerRoom","SyncChamber","Workshop"]:
		var scene = load("res://scenes/FlyingLiberty%s.tscn" % entry).instantiate()
		root.add_child(scene)
		await physics_frame
		check(scene.deck == scene.initial_deck,"Scene entry deck: "+entry)
		scene.queue_free()
		await process_frame
	print("Reference layout: %d failures; 46 rooms, 100 beds, %d stair transitions, room/corridor coverage, physical reachability and scene entry checks" % [failures.size(),transitions])
	quit(0 if failures.is_empty() else 1)

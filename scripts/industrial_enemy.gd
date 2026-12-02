extends "res://scripts/run_enemy.gd"

signal summon_requested(summoner: CharacterBody2D, enemy_key: String, count: int)
const REFERENCE_SHADER := preload("res://scripts/reference_enemy.gdshader")
const REFERENCE_ROWS := {"maintenance": 8, "factory": 8, "boiler": 9, "toxin_refinery": 8}
static var reference_layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/reference_sprites.json"))

const ATTACK := preload("res://scripts/industrial_attack.gd")
const MINE_RADIUS := 48.0
const MINE_OFFSET := 35.0
static var ability_catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/abilities.json"))

var reference_material: ShaderMaterial
var reference_row := 0
var reference_bounds: Dictionary
var reference_cell_size := Vector2.ZERO
var reference_sheet_size := Vector2.ZERO
var reference_gait := 0
var design: Dictionary
var animation_clock := 0.0
var animation_name := ""
var release_timer := 0.0
var attack_elapsed := 0.0
var aim_length := 0.0
var dying := false
var death_clock := 0.0
var moves: Array = []
var move_cooldowns := [0.0,0.0,0.0]
var move_index := -1
var current_move: Dictionary = {}
var recovery_timer := 0.0
var active_timer := 0.0
var dash_remaining := 0.0
var dash_hit := false
var bounced := false
var bent := false
var hooked := false
var hook_timer := 0.0
var guard_timer := 0.0
var guard_arc := 140.0
var buff_timer := 0.0
var is_summon := false
var summoner: WeakRef
var teleport_point := Vector2.ZERO
var attack_generation := 0
var model_id := 0
var saw_dashes_left := 0
var saw_dash_pause := 0.0
var saw_arm := 1
var prior_facing := Vector2.DOWN
var saw_dash_ref_dir := Vector2.DOWN
var burst_shots_left := 0
var burst_timer := 0.0
var blade_contact_cd := 0.0
var retreat_timer := 0.0
var supercharge_timer := 0.0
var linked_drones: Array = []
var orbit_shields: Array[float] = []
var orbit_angle := 0.0

func is_flying() -> bool:
	return model_id in [11, 12, 13, 14, 15, 26, 27, 28, 29, 30]

func _ready() -> void:
	kind = "brute" if (design.role in ["AOE", "Shield"] and str(design.get("size", "Medium")) == "Large") else "crawler"
	super._ready()
	elite = design.get("is_elite", false) == true
	stagger_resistance = float(design.get("stagger_resistance", 0.0))
	display_name = design.name
	moves = ability_catalog["industrial_%02d" % int(design.id)]
	health = float(design.hp)
	max_health = health
	# Enemy speed is determined by size category relative to robot speeds.
	var config = get_node_or_null("/root/RunConfig")
	var size_str: String = str(design.get("size", "Medium"))
	enemy_size = size_str
	if config != null and config.has_method("get_enemy_speed_by_size"):
		speed = config.get_enemy_speed_by_size(size_str)
	else:
		match size_str.to_lower().strip_edges():
			"tiny": speed = 331.25
			"small": speed = 304.75
			"medium": speed = 265.0
			"large": speed = 185.5
			_: speed = 265.0
	damage = float(design.get("contact_damage",maxi(4,int(design.danger)*4)))
	var biome: String = str(design.biome_key)
	var sheet: Texture2D = load(design.texture)
	reference_sheet_size = sheet.get_size()
	reference_row = int(design.sprite_row)
	reference_bounds = reference_layout[biome][reference_row]
	var strip := AtlasTexture.new()
	strip.atlas = sheet
	strip.region = Rect2(0, reference_bounds.top, sheet.get_width(), reference_bounds.height)
	strip.filter_clip = true
	visual.texture = strip
	visual.hframes = 8
	visual.vframes = 1
	var cell_size := Vector2(sheet.get_width() / 8.0, reference_bounds.height)
	reference_cell_size = cell_size
	var span := 145.0 if design.size == "Large" else 125.0
	if design.role == "Swarm":
		span = 125.0
	visual.scale = Vector2.ONE * span / cell_size.x * (0.76 if biome == "boiler" else 1.0)
	visual.offset = Vector2(0, -cell_size.y * 0.38)
	visual.position = Vector2.ZERO
	visual.flip_h = false
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	reference_gait = 1 if design.role == "Flying" or int(design.id) in [4, 16, 20] else (3 if design.role == "Swarm" else (2 if int(design.id) in [7, 8, 9, 17, 25, 31] else 0))
	reference_material = ShaderMaterial.new()
	reference_material.shader = REFERENCE_SHADER
	reference_material.set_shader_parameter("gait", float(reference_gait))
	visual.material = reference_material
	_update_animation(0.0)
	var model_visual := preload("res://scripts/model_visual.gd").new()
	model_visual.name = "ModelVisual"
	model_id = int(model_visual.catalog.industrial_mapping["industrial_%02d" % int(design.id)])
	model_visual.model_id = model_id
	model_visual.visible_height = 115.0 if enemy_size == "Large" else (55.0 if design.role == "Swarm" else 90.0)
	reference_gait = 1 if is_flying() else (3 if design.role == "Swarm" else (2 if int(design.id) in [7, 8, 9, 17, 25, 31] else 0))
	reference_material.set_shader_parameter("gait", float(reference_gait))
	add_child(model_visual)
	if model_id == 27:
		orbit_shields = [12.0, 12.0, 12.0, 12.0]

const RANGED_KINDS := ["shot", "lob", "hook", "radial", "beam"]

func is_ranged_move(move: Dictionary) -> bool:
	if move.is_empty():
		return false
	var k := str(move.get("kind", ""))
	if k in RANGED_KINDS:
		return true
	if design.get("role") == "Projectile":
		return true
	return false

func move_reach(index: int) -> float:
	if index < 0 or index >= moves.size():
		return 0.0
	var m: Dictionary = moves[index]
	var r := float(m.get("reach", 0.0)) + 20.0
	if model_id == 27 and supercharge_timer > 0.0 and str(m.get("kind", "")) == "ring":
		r = float(m.get("reach", 0.0)) * 2.0 + 20.0
	if is_ranged_move(m) or (hooked and str(m.get("kind", "")) in ["reel", "siphon"]):
		r = maxf(r, SCREEN_DISTANCE)
	return r

func _find_linked_arc_drones(link_range := 260.0, relay_range := 170.0) -> Array:
	var result: Array = []
	var parent_node := get_parent()
	if parent_node == null:
		return result
	var frontier: Array = []
	for other in parent_node.get_children():
		if other != self and other.get_script() == get_script() and float(other.get("health")) > 0.0 and int(other.get("model_id")) == 27:
			if global_position.distance_to(other.global_position) <= link_range:
				result.append(other)
				frontier.append(other)
	while not frontier.is_empty():
		var current_drone: Node2D = frontier.pop_front()
		for other in parent_node.get_children():
			if other != self and not result.has(other) and other.get_script() == get_script() and float(other.get("health")) > 0.0 and int(other.get("model_id")) == 27:
				if current_drone.global_position.distance_to(other.global_position) <= relay_range:
					result.append(other)
					frontier.append(other)
	return result

func is_move_available(index: int) -> bool:
	if index < 0 or index >= moves.size():
		return false
	if float(move_cooldowns[index]) > 0.0:
		return false
	var kind_str := str(moves[index].get("kind", ""))
	if kind_str in ["reel", "siphon"] and not hooked:
		return false
	if kind_str == "supercharge":
		return not _find_linked_arc_drones(float(moves[index].get("reach", 260.0)), float(moves[index].get("relay_reach", 170.0))).is_empty()
	if is_summon and kind_str in ["summon", "split"]:
		return false
	return true

func choose_move(require_in_range: bool = false) -> int:
	if not is_instance_valid(target):
		for step in 3:
			var index := (move_index + 1 + step) % 3
			if is_move_available(index):
				return index
		return -1

	var dist := position.distance_to(target.position)

	if hooked:
		for step in 3:
			var index := (move_index + 1 + step) % 3
			if is_move_available(index) and str(moves[index].get("kind", "")) in ["reel", "siphon"]:
				return index

	# If target is at range (> 120 px) and within screen distance,
	# prioritize available ranged moves that have line of sight.
	if dist > 120.0 and dist <= SCREEN_DISTANCE:
		for step in 3:
			var index := (move_index + 1 + step) % 3
			if is_move_available(index) and is_ranged_move(moves[index]):
				var kind_str := str(moves[index].get("kind", ""))
				if kind_str in ["shot", "hook"] and not has_line_of_sight_to_target():
					continue
				return index

	# Check moves in round-robin order that can reach the target at the current distance.
	for step in 3:
		var index := (move_index + 1 + step) % 3
		var kind_str := str(moves[index].get("kind", "")) if index < moves.size() else ""
		if is_move_available(index) and (move_reach(index) >= dist or kind_str == "supercharge"):
			if is_ranged_move(moves[index]) and kind_str in ["shot", "hook"] and dist > 120.0 and not has_line_of_sight_to_target():
				continue
			return index

	# If in-range is required (for attack_reach), return -1 if no move can reach.
	if require_in_range:
		return -1

	# Fallback (e.g. forced attack or test calls): return next available move.
	for step in 3:
		var index := (move_index + 1 + step) % 3
		if is_move_available(index):
			return index
	return -1

func attack_reach() -> float:
	var next := choose_move(true)
	return move_reach(next) if next >= 0 else 0.0

func _begin_attack() -> void:
	var next := choose_move()
	if next < 0:
		return
	move_index = next
	current_move = moves[next].duplicate(true)
	if is_ranged_move(current_move):
		current_move.reach = maxf(float(current_move.get("reach", 0.0)), SCREEN_DISTANCE)
	attack_generation += 1
	state = "windup"
	attack_kind = str(current_move.kind)
	windup = float(current_move.tell)
	guard_timer = 0
	attack_point = target.global_position
	prior_facing = facing if facing.length_squared() > 0.01 else Vector2.RIGHT
	attack_direction = global_position.direction_to(target.global_position)
	if current_move.get("rear",false):
		attack_direction = -attack_direction
	if attack_kind == "sidestep":
		attack_direction = attack_direction.orthogonal()
	elif attack_kind == "backstep":
		attack_direction = -attack_direction
	elif attack_kind == "supercharge":
		var drones := _find_linked_arc_drones(float(current_move.get("reach", 260.0)), float(current_move.get("relay_reach", 170.0)))
		if not drones.is_empty() and is_instance_valid(drones[0]):
			attack_direction = global_position.direction_to(drones[0].global_position)
	facing = attack_direction
	if attack_kind == "beam":
		aim_length = ATTACK.beam_reach(self, attack_direction, float(current_move.reach))
	if attack_kind == "teleport":
		teleport_point = safe_destination(target.position-attack_direction*65)
		attack_point = teleport_point
	velocity = Vector2.ZERO

func safe_destination(desired: Vector2) -> Vector2:
	var route: PackedVector2Array = room.path_between(position,desired)
	# Existing navigation guarantees connected floor; keep destinations local.
	var result := position
	for point in route:
		if position.distance_to(point) <= float(current_move.get("reach",180)) and room.is_logical_free(Space.unproject(point),25) and get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(position,point,1)).is_empty():
			result = point
	return result

func effects_parent() -> Node:
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor.has_node("Projectiles"):
			return ancestor.get_node("Projectiles")
		ancestor = ancestor.get_parent()
	return get_parent()

func _shot_style() -> Dictionary:
	match model_id:
		11: return {"bullet_style": "dart", "velocity": 460.0, "bullet_radius": 3.5}
		16: return {"bullet_style": "musket", "velocity": 560.0, "bullet_radius": 4.0}
		18: return {"bullet_style": "beam", "velocity": 500.0, "bullet_radius": 4.5}
		19: return {"bullet_style": "scatter", "velocity": 490.0, "bullet_radius": 3.0}
		20: return {"bullet_style": "tesla", "velocity": 360.0, "bullet_radius": 5.0}
		21: return {"bullet_style": "rail", "velocity": 620.0, "bullet_radius": 4.5}
		22: return {"bullet_style": "bullet", "velocity": 320.0, "bullet_radius": 4.5}
		23: return {"bullet_style": "beam", "velocity": 520.0, "bullet_radius": 4.5}
		26: return {"bullet_style": "rocket", "velocity": 260.0, "bullet_radius": 6.0}
		27: return {"bullet_style": "orb", "velocity": 265.0, "bullet_radius": 8.0}
		29: return {"bullet_style": "dart", "velocity": 730.0, "bullet_radius": 2.5}
		30: return {"bullet_style": "beam", "velocity": 520.0, "bullet_radius": 4.5}
		_: return {"bullet_style": "bullet", "velocity": 340.0, "bullet_radius": 4.5}

func _compute_chase_velocity(distance: float, goal: Vector2) -> Vector2:
	var dir_goal := position.direction_to(goal)
	var dir_target := position.direction_to(target.position)
	var side := dir_target.orthogonal() * (1.0 if (int(design.id) % 2 == 0) else -1.0)
	var move_speed := speed * (1.25 if phase_two else 1.0) * (1.3 if buff_timer > 0.0 else 1.0)
	if retreat_timer > 0.0:
		return -dir_target * move_speed * 0.85
	match model_id:
		1:
			guard_timer = maxf(guard_timer, 0.15)
			if distance < 105.0:
				return (dir_goal * 0.55 + side * 0.55).normalized() * move_speed * 0.85
		3:
			if distance < 160.0:
				return (dir_goal + side * 0.38).normalized() * move_speed
		4:
			if distance < 68.0:
				return -dir_target * move_speed * 0.75
			if distance < 135.0:
				return side * move_speed * 0.7
		5:
			guard_timer = maxf(guard_timer, 0.2)
			return dir_goal * move_speed * 0.85
		6, 14:
			if not hooked and move_cooldowns[0] <= 0.0 and distance >= 120.0 and distance <= 230.0:
				return side * move_speed * 0.65
		8:
			if distance < 58.0:
				return -dir_target * move_speed * 0.7
			if distance < 145.0:
				return side * move_speed * 0.6
		9, 11:
			if distance >= 100.0 and distance <= 185.0:
				return (dir_goal * 0.6 + side * 0.65).normalized() * move_speed
		10:
			if distance < 55.0:
				return -dir_target * move_speed * 0.7
			if distance < 120.0:
				return side * move_speed * 0.65
		15:
			if distance >= 85.0 and distance <= 145.0:
				return side * move_speed * 0.75
		16, 17, 18, 21, 22, 23, 26, 28, 29, 30:
			if distance < 130.0:
				return -dir_target * move_speed * 0.75
			if distance < 260.0:
				return side * move_speed * 0.6
		19, 20, 24, 25, 27:
			if distance < 85.0:
				return -dir_target * move_speed * 0.65
			if distance < 175.0:
				return side * move_speed * 0.6
	return dir_goal * move_speed

func _choose_saw_arm(dir_vec: Vector2) -> int:
	var right_vec := Vector2(-dir_vec.y, dir_vec.x)
	var lateral := (target.global_position - global_position).dot(right_vec)
	return 1 if lateral >= 0.0 else -1

func _fire_shot_wave(spec: Dictionary, base_dir: Vector2) -> void:
	var count := int(spec.get("count", 1))
	var spread_step := 0.15
	var lateral_offsets := [0.0]
	var style := _shot_style()
	if model_id == 19 and spec.kind == "shot":
		count = 5
		spread_step = 0.13
	elif model_id == 26 and spec.kind == "shot" and count == 1:
		count = 2
		spread_step = 0.16
		lateral_offsets = [-12.0, 12.0]
	elif model_id == 29 and spec.kind == "shot" and count == 1:
		count = 2
		spread_step = 0.0
		lateral_offsets = [-9.0, 9.0]
	for i in count:
		var spread := TAU * i / count if spec.kind == "radial" else (i - (count - 1) * 0.5) * spread_step
		var dir_i := base_dir.rotated(spread)
		var spawn_offset := base_dir.orthogonal() * float(lateral_offsets[i % lateral_offsets.size()]) if lateral_offsets.size() > 1 else Vector2.ZERO
		var projectile := spec.duplicate(true)
		projectile.kind = "hook" if spec.kind == "hook" else "shot"
		if projectile.kind == "shot":
			for key in style:
				if not projectile.has(key):
					projectile[key] = style[key]
			if model_id == 20:
				projectile.tesla_buff_duration = 3.0
				projectile.tesla_buff_radius = 280.0
			if count > 1 and int(spec.get("count", 1)) == 1:
				projectile.damage = float(spec.get("damage", 6)) * 0.65
		elif projectile.kind == "hook" and not projectile.has("velocity"):
			projectile.velocity = 525.0
		create_attack(projectile, global_position + spawn_offset, dir_i)

func create_attack(spec: Dictionary, point: Vector2, direction: Vector2) -> Node2D:
	var effect := ATTACK.new()
	effect.source = self
	effect.target = target
	effect.spec = spec.duplicate(true)
	var base_dmg := float(spec.get("damage", 0)) * (1.25 if buff_timer > 0 else 1.0)
	if elemental_state.is_wet():
		var wet_red := 0.35 if _player_cards().has("water_damage") else 0.20
		base_dmg *= (1.0 - wet_red)
	effect.spec.damage = base_dmg
	effect.direction = direction
	effect.position = point
	effects_parent().add_child(effect)
	return effect

func _release_attack() -> void:
	attack_elapsed = 0.0
	if current_move.is_empty():
		return
	move_cooldowns[move_index] = float(current_move.cooldown)
	recovery_timer = float(current_move.recovery)
	active_timer = .25
	release_timer = active_timer+recovery_timer
	state = "ability"
	dash_hit = false
	bounced = false
	bent = false
	saw_dashes_left = 0
	saw_dash_pause = 0.0
	burst_shots_left = 0
	burst_timer = 0.0
	var spec := current_move.duplicate(true)
	match str(spec.kind):
		"dash","sidestep","backstep":
			state = "charge"
			dash_remaining = float(spec.reach)
			if spec.kind == "dash" and model_id == 3:
				saw_dashes_left = 2
				saw_arm = _choose_saw_arm(prior_facing)
				saw_dash_ref_dir = attack_direction
				dash_remaining = 80.0
			if spec.kind == "dash" and model_id == 5:
				guard_timer = 1.6
				guard_arc = 140.0
			if spec.kind == "dash" and model_id == 28:
				dash_remaining = maxf(dash_remaining, 224.0)
			if spec.kind == "backstep" and model_id == 10:
				var shove := spec.duplicate(true)
				shove.kind = "cone"
				shove.reach = 70.0
				shove.arc = 70.0
				shove.push = 75.0
				shove.damage = maxf(4.0, damage * 0.6)
				create_attack(shove, global_position, attack_direction)
			if spec.get("guard",false):
				guard_timer = 2.0
				guard_arc = float(spec.arc)
		"guard":
			guard_timer = float(spec.duration)
			guard_arc = float(spec.arc)
			active_timer = guard_timer
		"teleport":
			position = teleport_point
			path_timer = 0
			active_timer = .3
		"summon":
			summon_requested.emit(self,str(spec.enemy),int(spec.count))
		"split":
			summon_requested.emit(self,"industrial_%02d" % int(design.id),1)
		"buff":
			var nearest: Node2D
			var distance := float(spec.reach)
			for other in get_parent().get_children():
				if other != self and other.get_script() == get_script() and other.health > 0 and other.design.role in ["Close Range","Charging","Shield"] and position.distance_to(other.position) < distance:
					nearest = other
					distance = position.distance_to(other.position)
			if nearest != null:
				nearest.buff_timer = float(spec.duration)
		"reel","siphon":
			if hooked and target.dash_timer <= 0:
				# Reels use the player's collision-aware movement, never teleportation.
				var pull_dist := float(spec.get("distance", 60))
				if str(spec.kind) == "reel" and model_id in [6, 14]:
					pull_dist = maxf(pull_dist, global_position.distance_to(target.global_position) - 42.0)
				target.apply_enemy_status(str(spec.kind), float(spec.duration), self, pull_dist)
				if int(design.id) == 14 and target.enemy_statuses.has("reel"):
					var nearest := target.global_position.distance_to(global_position)
					var destination := global_position
					for hazard in room.layout.get("hazards",[]):
						var point: Vector2 = room.source_point(hazard)
						if target.global_position.distance_to(point) < nearest:
							nearest = target.global_position.distance_to(point)
							destination = point
					target.enemy_statuses.reel.destination = destination
				active_timer = float(spec.duration)
		"regroup":
			move_and_collide(-attack_direction*25)
		"shot","hook","radial":
			if model_id == 16 and spec.kind == "shot" and int(spec.get("count", 1)) == 1:
				burst_shots_left = 2
				burst_timer = 0.15
				active_timer = 0.45
			_fire_shot_wave(spec, attack_direction)
		"beam":
			var beam_spec := spec.duplicate(true)
			if model_id == 18:
				beam_spec.duration = float(spec.get("duration", 3.0))
				beam_spec.turn_rate = float(spec.get("turn_rate", PI / 4.0))
				beam_spec.tick_interval = float(spec.get("tick_interval", 0.25))
				beam_spec.follow_source = true
				beam_spec.bullet_style = "beam"
				active_timer = float(beam_spec.duration)
				release_timer = active_timer + recovery_timer
			elif model_id == 21:
				beam_spec.duration = float(spec.get("duration", 0.26))
				beam_spec.bullet_style = "rail"
			elif model_id == 23:
				beam_spec.duration = float(spec.get("duration", 0.26))
				beam_spec.bullet_style = "siphon"
				beam_spec.status = str(spec.get("status", "steal"))
			elif model_id == 30:
				var shots := maxi(1, int(spec.get("count", 12)))
				var gap := float(spec.get("interval", 0.16))
				burst_shots_left = shots - 1
				burst_timer = gap
				active_timer = maxf(0.25, float(shots) * gap)
				release_timer = active_timer + recovery_timer
				beam_spec.duration = float(spec.get("duration", 0.11))
				beam_spec.bullet_style = "eye_beam"
			create_attack(beam_spec, global_position, attack_direction)
		"supercharge":
			linked_drones = _find_linked_arc_drones(float(spec.get("reach", 260.0)), float(spec.get("relay_reach", 170.0)))
			active_timer = float(spec.get("duration", 5.0))
			release_timer = active_timer + recovery_timer
			for drone in linked_drones:
				if is_instance_valid(drone) and float(drone.get("health")) > 0.0:
					drone.supercharge_timer = maxf(float(drone.get("supercharge_timer")), active_timer)
			if not linked_drones.is_empty() and is_instance_valid(linked_drones[0]):
				facing = global_position.direction_to(linked_drones[0].global_position)
		"lob":
			var lob_count := int(spec.get("count", 1))
			for i in lob_count:
				var lob := spec.duplicate(true)
				lob.kind = "disk"
				lob.delay = 0.35 + i * float(spec.get("delay", 0.8))
				lob.from_position = global_position
				lob.arc_height = 65.0
				var drop_pos := attack_point
				if model_id == 22 and lob_count == 3:
					if move_index == 1:
						drop_pos = attack_point + attack_direction.rotated(i * TAU / 3.0) * 46.0
					else:
						drop_pos = attack_point + attack_direction.orthogonal() * ((i - 1) * 40.0)
				else:
					drop_pos = attack_point + attack_direction.orthogonal() * (i * 42.0)
				create_attack(lob, drop_pos, attack_direction)
			if spec.has("pool"):
				create_attack({"kind":"pool","damage":3,"radius":39,"duration":spec.pool,"delay":.35},attack_point,attack_direction)
		"ring":
			if model_id == 27:
				spec.full_sweep = true
				if supercharge_timer > 0.0:
					spec.reach = float(spec.get("reach", 120.0)) * 2.0
					if spec.has("radius"):
						spec.radius = float(spec.radius) * 2.0
					spec.damage = float(spec.get("damage", 11.0)) * 2.0
			if model_id in [4, 7, 20, 27, 30] or str(spec.get("status", "")) in ["interference", "weaken"]:
				spec.electric = true
			create_attack(spec, global_position, attack_direction)
		"combo":
			if model_id == 4:
				var delays := [0.0, 0.46, 0.96]
				var mults := [0.65, 0.8, 1.0]
				for i in 3:
					var thrust := spec.duplicate(true)
					thrust.kind = "cone"
					thrust.arc = 36.0
					thrust.delay = float(delays[i])
					thrust.damage = float(spec.get("damage", 10)) * float(mults[i])
					thrust.hit_window = 0.16
					create_attack(thrust, global_position, attack_direction)
				active_timer = 1.25
				release_timer = active_timer + recovery_timer
			elif model_id == 8:
				for i in 3:
					var whip := spec.duplicate(true)
					whip.kind = "cone"
					whip.arc = 130.0
					whip.whip_style = true
					whip.delay = i * 0.28
					whip.damage = float(spec.get("damage", 10)) * (0.45 if i < 2 else 0.7)
					whip.hit_window = 0.18
					create_attack(whip, global_position, attack_direction)
				active_timer = 0.75
			else:
				for i in 2:
					var strike := spec.duplicate(true)
					strike.kind = "cone"
					strike.delay = i*float(spec.delay)
					strike.damage = spec.damage if i == 0 else spec.second_damage
					strike.hit_window = .25
					create_attack(strike,global_position,attack_direction.rotated((i-.5)*.35))
					if spec.has("pool"):
						create_attack({"kind":"pool","damage":3,"radius":18,"duration":spec.pool,"delay":strike.delay},global_position+attack_direction.rotated((i-.5)*.35)*float(spec.reach),attack_direction)
				active_timer = float(spec.delay)+.2
		"cone":
			if model_id == 1 and move_index == 0:
				var total := float(spec.get("damage", 9))
				for i in 2:
					var cut := spec.duplicate(true)
					cut.delay = i * 0.28
					cut.damage = floorf(total * 0.45) if i == 0 else (total - floorf(total * 0.45))
					cut.hit_window = 0.15
					create_attack(cut, global_position, attack_direction.rotated((i - 0.5) * 0.3))
				active_timer = 0.45
			elif model_id == 4:
				spec.arc = 36.0
				create_attack(spec, global_position, attack_direction)
			elif model_id == 5:
				guard_timer = maxf(guard_timer, 0.8)
				spec.arc = maxf(float(spec.get("arc", 110.0)), 135.0)
				create_attack(spec, global_position, attack_direction)
			elif model_id == 8:
				for i in 2:
					var sweep := spec.duplicate(true)
					sweep.kind = "ring"
					sweep.full_sweep = true
					sweep.whip_style = true
					sweep.delay = i * 0.42
					sweep.damage = float(spec.get("damage", 10)) * 0.65
					sweep.hit_window = 0.24
					create_attack(sweep, global_position, attack_direction)
				active_timer = 0.65
			elif model_id == 10:
				spec.arc = 220.0
				create_attack(spec, global_position, attack_direction)
			elif model_id == 24:
				spec.flame = true
				create_attack(spec, global_position, attack_direction)
			else:
				create_attack(spec, global_position, attack_direction)
		"disk":
			if model_id == 1:
				move_and_collide(attack_direction * 18.0)
				guard_timer = maxf(guard_timer, 0.24)
				spec.kind = "cone"
				spec.arc = 65.0
				spec.push = 30.0
				spec.duration = 0.08
				active_timer = 0.10
				release_timer = active_timer + recovery_timer
			create_attack(spec, global_position, attack_direction)
		"pool":
			if model_id == 25:
				var mine := spec.duplicate(true)
				mine.kind = "mine"
				mine.delay = 0.5
				mine.duration = 10.0
				mine.radius = MINE_RADIUS
				create_attack(mine, global_position + attack_direction * MINE_OFFSET, attack_direction)
			else:
				for i in int(spec.get("count",1)):
					create_attack(spec,global_position+attack_direction*35+attack_direction.orthogonal()*i*35,attack_direction)
		_:
			create_attack(spec,global_position,attack_direction)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not active or health <= 0 or not is_instance_valid(target):
		return
	var action_rate := 1.0
	if elemental_state.is_frost() and _player_cards().has("cold_spirit"):
		action_rate *= 0.75
	if elemental_state.is_toxin() and _player_cards().has("paralytic_venom"):
		action_rate *= 0.60
	for i in 3:
		move_cooldowns[i] = maxf(0,float(move_cooldowns[i]) - delta * action_rate)
	guard_timer = maxf(0,guard_timer-delta)
	buff_timer = maxf(0,buff_timer-delta)
	supercharge_timer = maxf(0.0, supercharge_timer - delta)
	hook_timer = maxf(0,hook_timer-delta)
	blade_contact_cd = maxf(0.0, blade_contact_cd - delta)
	retreat_timer = maxf(0.0, retreat_timer - delta)
	if model_id == 12 and blade_contact_cd <= 0.0 and global_position.distance_to(target.global_position) <= 38.0:
		blade_contact_cd = 0.5
		target.call("take_damage", damage, self, false)
	if hook_timer <= 0 or target.dash_timer > 0 or hit_flash > 0:
		hooked = false
	if wall_stun_timer > 0 or grapple_drag_timer > 0.0:
		if grapple_drag_timer > 0.0:
			burst_shots_left = 0
			saw_dashes_left = 0
			hooked = false
		super._physics_process(delta)
		return
	if state in ["ability","recover","charge"]:
		attack_elapsed += delta
		hit_flash = maxf(0,hit_flash-delta)
		velocity = Vector2.ZERO
		if burst_shots_left > 0 and state == "ability":
			burst_timer -= delta
			if burst_timer <= 0.0:
				burst_shots_left -= 1
				var aim := global_position.direction_to(target.global_position)
				if str(current_move.get("kind", "")) == "beam":
					burst_timer = float(current_move.get("interval", 0.16))
					facing = aim
					var beam_spec := current_move.duplicate(true)
					beam_spec.duration = float(current_move.get("duration", 0.11))
					beam_spec.bullet_style = "eye_beam"
					create_attack(beam_spec, global_position, aim)
				else:
					burst_timer = 0.15
					_fire_shot_wave(current_move, aim)
		if wall_stun_timer > 0:
			state = "recover"
		if state == "charge":
			if saw_dash_pause > 0.0:
				saw_dash_pause -= delta
				var aim_now := global_position.direction_to(target.global_position)
				facing = aim_now
				if saw_dash_pause <= 0.0:
					attack_direction = aim_now
					saw_arm = _choose_saw_arm(saw_dash_ref_dir)
					saw_dash_ref_dir = attack_direction
					dash_remaining = 80.0
					dash_hit = false
				queue_redraw()
				return
			var dash_vel := float(current_move.get("velocity", 650.0))
			if model_id == 28 and attack_kind == "dash":
				dash_vel = maxf(dash_vel, speed * 2.5)
			var amount := minf(dash_remaining, dash_vel * delta)
			var collision := move_and_collide(attack_direction*amount)
			var prev_dash := dash_remaining
			dash_remaining -= amount
			if current_move.get("bend",false) and not bent and dash_remaining < float(current_move.reach)*.5:
				attack_direction = attack_direction.rotated(PI/5)
				bent = true
			if collision != null:
				if current_move.get("bounce",false) and not bounced:
					attack_direction = attack_direction.bounce(collision.get_normal())
					bounced = true
				else:
					dash_remaining = 0
			var hit_r := 48.0 if model_id == 15 else 40.0
			if not dash_hit and float(current_move.damage) > 0 and global_position.distance_to(target.global_position) < hit_r:
				var contact := current_move.duplicate(true)
				contact.kind = "disk"
				contact.radius = hit_r
				if model_id == 3:
					contact.side_bias = saw_arm
				if model_id == 5:
					contact.push = 45.0
				create_attack(contact,global_position,attack_direction)
				dash_hit = true
			if current_move.get("trail",false) and int(dash_remaining/20) != int(prev_dash/20):
				create_attack({"kind":"pool","damage":5,"radius":20,"duration":1.5},global_position,attack_direction)
			if model_id == 28 and attack_kind == "dash":
				var prev_bucket := int(prev_dash / 28.0)
				var cur_bucket := int(dash_remaining / 28.0)
				for _b in range(maxi(0, prev_bucket - cur_bucket)):
					create_attack({"kind": "disk", "damage": maxf(4.0, float(current_move.get("damage", 12)) * 0.5), "radius": 45.0, "delay": 0.48, "from_position": global_position, "arc_height": 0.0}, global_position, attack_direction)
			if dash_remaining <= 0:
				if saw_dashes_left > 0:
					saw_dashes_left -= 1
					saw_dash_ref_dir = attack_direction
					saw_dash_pause = 0.18
				else:
					if model_id == 13 and attack_kind == "dash":
						retreat_timer = 0.25
					state = "recover"
		elif state == "ability":
			active_timer -= delta
			if attack_kind == "supercharge":
				linked_drones = _find_linked_arc_drones(float(current_move.get("reach", 260.0)), float(current_move.get("relay_reach", 170.0)))
				if linked_drones.is_empty():
					active_timer = 0.0
				else:
					for drone in linked_drones:
						if is_instance_valid(drone) and float(drone.get("health")) > 0.0:
							drone.supercharge_timer = maxf(float(drone.get("supercharge_timer")), active_timer)
			if active_timer <= 0:
				state = "recover"
		else:
			recovery_timer -= delta
			if recovery_timer <= 0:
				state = "chase"
				cooldown = .1
		queue_redraw()
		return
	super._physics_process(delta)

func _process(delta: float) -> void:
	if model_id == 27 and not orbit_shields.is_empty():
		orbit_angle = wrapf(orbit_angle + delta * 2.4, 0.0, TAU)
		queue_redraw()
	_update_animation(delta)

func _update_animation(delta: float) -> void:
	if visual == null:
		return
	release_timer = maxf(0.0,release_timer-delta)
	var next := "idle"
	if dying:
		next = "death"
	elif wall_stun_timer > 0:
		next = "recover"
	elif state == "windup":
		next = "windup"
	elif state in ["charge","ability"]:
		next = "attack"
	elif state == "recover":
		next = "recover"
	elif active and velocity.length_squared() > 25:
		next = "walk"
	if animation_name != next:
		animation_name = next
		animation_clock = 0
	animation_clock += delta
	var yaw := atan2(facing.x/56.0+facing.y/25.0,facing.y/25.0-facing.x/56.0)
	var direction := posmod(roundi(yaw/TAU*8),8)
	visual.frame = direction
	var anchor: Dictionary = reference_bounds.frames[direction]
	visual.offset = Vector2(reference_cell_size.x * 0.5 - float(anchor.center), reference_cell_size.y * 0.5 - float(anchor.bottom))
	reference_material.set_shader_parameter("frame_uv", Vector4(direction / 8.0, float(reference_bounds.top) / reference_sheet_size.y, 0.125, reference_cell_size.y / reference_sheet_size.y))
	reference_material.set_shader_parameter("foot_line", float(anchor.bottom) / reference_cell_size.y)
	reference_material.set_shader_parameter("pose_time", animation_clock)
	reference_material.set_shader_parameter("pose", float(["idle", "walk", "windup", "attack", "recover", "death"].find(next)))
	var pose_progress := clampf(animation_clock / 0.5, 0.0, 1.0)
	if next == "windup" and not current_move.is_empty():
		pose_progress = clampf(1.0 - windup / maxf(0.01, float(current_move.tell)), 0.0, 1.0)
	if next == "death":
		pose_progress = clampf(death_clock / 0.35, 0.0, 1.0)
	reference_material.set_shader_parameter("progress", pose_progress)
	visual.flip_h = false
	visual.position = Vector2.ZERO
	visual.modulate = Color(2,1.6,1.2) if hit_flash > 0 else Color.WHITE
	if buff_timer > 0:
		visual.modulate *= Color(1.5,1,.65)
	if state == "ability" and current_move.get("transit",false):
		visual.modulate.a = .2
	if next in ["idle", "walk"]:
		visual.position.y = sin(animation_clock * 4.0) * 3.0 if reference_gait == 1 else (-absf(sin(animation_clock * 12.0)) * 2.0 if next == "walk" else 0.0)
	if next == "attack":
		visual.position = facing*sin(animation_clock*PI*4)*5
	elif next == "recover":
		visual.rotation = sin(animation_clock*8)*.03
	else:
		visual.rotation = 0
	if dying:
		death_clock += delta
		visual.modulate.a = clampf((0.35 - death_clock) / 0.15, 0.0, 1.0)
		if death_clock >= 0.35:
			queue_free()

func active_orbit_shield_count() -> int:
	return orbit_shields.size()

func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, push_distance := 12.0, element := "regular", knockback_source := "regular") -> void:
	if health <= 0 or dying or is_dead:
		return
	if model_id == 27 and not orbit_shields.is_empty() and amount > 0.0 and amount < 5000.0:
		var target_idx := 0
		if knockback.length_squared() > 0.01:
			var incoming_dir := -knockback.normalized()
			var best_dot := -2.0
			for i in orbit_shields.size():
				var ang := orbit_angle + float(i) * TAU / float(orbit_shields.size())
				var dot_val := Vector2.from_angle(ang).dot(incoming_dir)
				if dot_val > best_dot:
					best_dot = dot_val
					target_idx = i
		orbit_shields[target_idx] = float(orbit_shields[target_idx]) - amount
		if float(orbit_shields[target_idx]) <= 0.0:
			orbit_shields.remove_at(target_idx)
		hit_flash = 0.12
		hooked = false
		queue_redraw()
		return
	# Ground hazards and radial core damage have no incoming direction.
	if guard_timer > 0 and knockback.length_squared() > 0:
		var incoming := -knockback.normalized()
		if incoming.dot(facing) >= cos(deg_to_rad(guard_arc * 0.5)):
			amount *= 0.15
			knockback = Vector2.ZERO
	hooked = false
	super.take_damage(amount, knockback, push_distance, element, knockback_source)

func _die() -> void:
	if dying:
		return
	_on_death_elemental_spread()
	health = 0
	active = false
	dying = true
	for drone in linked_drones:
		if is_instance_valid(drone):
			drone.supercharge_timer = 0.0
	linked_drones.clear()
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	defeated.emit(self)
	queue_redraw()

func _draw() -> void:
	if not dying:
		super._draw()
		if guard_timer > 0:
			var half := deg_to_rad(guard_arc*.5)
			EFFECT_ART.boundary(self,Vector2.ZERO,40,facing.angle()-half,facing.angle()+half,Color("85dbff"))
		if model_id == 27 and supercharge_timer > 0.0:
			draw_arc(Vector2(0, -18), 32.0, 0.0, TAU, 32, Color("52d2ff"), 3.0, true)
		if model_id == 27 and not orbit_shields.is_empty():
			var s_count := orbit_shields.size()
			var shield_col := Color("52d2ff") if supercharge_timer > 0.0 else Color("ffaa44")
			for i in s_count:
				var ang := orbit_angle + float(i) * TAU / float(s_count)
				var s_pos := Vector2(0, -18) + Vector2(cos(ang) * 34.0, sin(ang) * 22.0)
				draw_circle(s_pos, 7.0, Color("2e3a48"))
				draw_arc(s_pos, 7.0, 0.0, TAU, 16, shield_col, 2.5, true)
		if state == "charge" and model_id == 3 and saw_dash_pause <= 0.0:
			var arm_off := attack_direction.orthogonal() * (float(saw_arm) * 16.0) + attack_direction * 18.0 + Vector2(0, -20)
			draw_circle(arm_off,9.0,EFFECT_ART.INK,true,-1,true)
			for tooth in 8:
				var angle := tooth*TAU/8+animation_clock*11.0
				var radial := Vector2.from_angle(angle)
				draw_colored_polygon(PackedVector2Array([arm_off+radial*6, arm_off+radial*12, arm_off+radial.rotated(.6)*7]),EFFECT_ART.GOLD)
			draw_circle(arm_off,4.0,EFFECT_ART.LIGHT,true,-1,true)
		if state == "ability" and attack_kind == "supercharge" and not linked_drones.is_empty():
			var prev_pt := Vector2(0, -24)
			for drone in linked_drones:
				if is_instance_valid(drone) and float(drone.get("health")) > 0.0:
					var pt: Vector2 = drone.global_position - global_position + Vector2(0, -18)
					draw_line(prev_pt, pt, Color("52d2ff"), 5.0, true)
					draw_line(prev_pt, pt, Color("e6fbff"), 2.0, true)
					prev_pt = pt
		if hooked and is_instance_valid(target):
			EFFECT_ART.stroke(self,Vector2.ZERO,target.global_position-global_position,Color("c2a491"),2.4)
		if state == "windup" and attack_kind == "beam":
			var muzzle := Vector2(0, -28)
			draw_dashed_line(muzzle + attack_direction * minf(20.0, aim_length), muzzle + attack_direction * aim_length, EFFECT_ART.GOLD, 2.0, 9.0, true, true)

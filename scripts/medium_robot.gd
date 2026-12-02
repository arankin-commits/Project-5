extends CharacterBody2D

const IDLE_ART := preload("res://art/characters/medium_v2/directions.png")
const WALK_ART := preload("res://art/characters/medium_v2/walk.png")
const STRIKE_ART := preload("res://art/characters/medium_v2/strike.png")

signal attack_requested(origin: Vector2, direction: Vector2, damage: float, reach: float, heavy: bool)
signal damaged(amount: float, attacker: Node2D, is_projectile: bool)
signal dashed
signal grapple_requested(direction: Vector2)
signal core_requested
signal perfect_dodged

var last_dash_start := Vector2.ZERO
var last_dash_end := Vector2.ZERO

var controls_enabled := true
var appearance := "medium"
var speed := 265.0
var damage_multiplier := 1.0
var backstab_multiplier := 2.0
var dash_speed := 850.0
var dash_recharge := 0.7
var dash_duration := 0.18
var facing := Vector2.DOWN
var dash_direction := Vector2.DOWN
var dash_timer := 0.0
var dash_cooldown := 0.0
var attack_cooldown := 0.0
var special_cooldown := 0.0
var invulnerability := 0.0
var combo := 0
var combo_timer := 0.0
var walk_clock := 0.0
var attack_pose := 0.0
var visual: Sprite2D
var base_scale := Vector2(0.32, 0.32)
var skills: Array[String] = []
var cards: Array[String] = []
var charge_speed_mult := 1.0
var balance: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_balance.json"))
var maximum_energy: float = float(balance.energy.maximum):
	set(value):
		maximum_energy = maxf(0.0, value)
		energy = minf(energy, maximum_energy)
var energy: float = float(balance.energy.initial):
	set(value):
		energy = clampf(value, 0.0, maximum_energy)
var equipped_weapons: Array = balance.starting_weapons.duplicate()
var weapon_states: Dictionary = {}
var equipped_index := 0
var swap_timer := 0.0
var manual_charging := false
var recharge_elapsed := 0.0
var recharge_interrupted := false
var grapple_handler: Callable
signal ranged_requested(origin: Vector2, direction: Vector2, shot: Dictionary)

func normalize_arm_loadout() -> void:
	var previous: String = str(equipped_weapons[equipped_index]) if equipped_index >= 0 and equipped_index < equipped_weapons.size() else "energy_blade"
	equipped_weapons = balance.starting_weapons.duplicate()
	equipped_index = maxi(0,equipped_weapons.find(previous))
	for id in weapon_states.keys():
		if not equipped_weapons.has(id):
			weapon_states.erase(id)
	if previous == "repeater":
		attack_cooldown = float(weapon_state().attack_cooldown)
		special_cooldown = float(weapon_state().special_cooldown)

func weapon_data() -> Dictionary:
	return balance.weapons[equipped_weapons[equipped_index]]

func weapon_state() -> Dictionary:
	var id: String = equipped_weapons[equipped_index]
	if not weapon_states.has(id):
		weapon_states[id] = {"ammo": int(balance.weapons[id].initial_ammo), "attack_cooldown": 0.0, "special_cooldown": 0.0}
	return weapon_states[id]

func add_ammunition(weapon_id: String, amount: int) -> void:
	if not balance.weapons.has(weapon_id):
		return
	if not weapon_states.has(weapon_id):
		weapon_states[weapon_id] = {"ammo": 0, "attack_cooldown": 0.0, "special_cooldown": 0.0}
	weapon_states[weapon_id].ammo = clampi(int(weapon_states[weapon_id].ammo) + amount, 0, int(balance.weapons[weapon_id].ammo_capacity))

func swap_weapon() -> bool:
	if not controls_enabled or swap_timer > 0 or dash_timer > 0 or manual_charging or attack_pose > 0 or equipped_weapons.size() < 2:
		return false
	weapon_state().attack_cooldown = attack_cooldown
	weapon_state().special_cooldown = special_cooldown
	equipped_index = (equipped_index + 1) % equipped_weapons.size()
	attack_cooldown = float(weapon_state().attack_cooldown)
	special_cooldown = float(weapon_state().special_cooldown)
	swap_timer = maxf(0.0, float(balance.swap_duration))
	charging = false
	charge_time = 0.0
	combo = 0
	return true

func tick_recharge(held: bool, delta: float) -> void:
	if not held:
		recharge_interrupted = false
	manual_charging = held and controls_enabled and dash_timer <= 0 and swap_timer <= 0 and not recharge_interrupted
	if not manual_charging:
		recharge_elapsed = 0.0
		return
	charging = false
	charge_time = 0.0
	var previous := recharge_elapsed
	recharge_elapsed += delta
	var startup: float = maxf(0.0, float(balance.energy.charge_startup))
	var active_delta := maxf(0.0, recharge_elapsed-startup)-maxf(0.0, previous-startup)
	energy += maxf(0.0, float(balance.energy.charge_per_second)) * active_delta

func movement_speed() -> float:
	return speed * (0.70 if manual_charging else 1.0)

var charge_time := 0.0
var charging := false
var charged_strike := false
var perfect_reward_timer := 0.0
var perfect_damage_timer := 0.0
var dash_elapsed := 0.0
var perfect_triggered := false
var dash_charges := 1
var grapple_cooldown := 0.0
var core_cooldown := 0.0
var enemy_statuses := {}

func apply_enemy_status(effect: String, duration: float, source: Node, distance := 60.0) -> void:
	if (dash_timer > 0 and (cards.has("light_speed") or dash_elapsed <= dash_duration * 0.5)) or not controls_enabled:
		return
	# Refresh duration instead of stacking repeated applications.
	var clock := float(enemy_statuses.get(effect,{}).get("clock",0))
	enemy_statuses[effect] = {"remaining":duration,"source":weakref(source),"distance":distance,"duration":duration,"clock":clock}
	queue_redraw()

func clear_enemy_statuses() -> void:
	enemy_statuses.clear()
	queue_redraw()

func _tick_enemy_statuses(delta: float) -> void:
	for effect in enemy_statuses.keys():
		var status: Dictionary = enemy_statuses[effect]
		var source = status.source.get_ref()
		var active_delta := minf(delta,float(status.remaining))
		status.remaining -= delta
		var attached: bool = effect in ["reel","siphon","cling"]
		if attached and (not is_instance_valid(source) or source.health <= 0 or dash_timer > 0 or source.hit_flash > 0 or global_position.distance_to(source.global_position) > 180):
			enemy_statuses.erase(effect)
			continue
		if effect == "reel":
			if global_position.distance_to(source.global_position) > 35:
				var destination: Vector2 = status.get("destination",source.global_position)
				move_and_collide(global_position.direction_to(destination)*minf(global_position.distance_to(destination),float(status.distance)/float(status.duration)*active_delta))
		elif effect in ["poison","cling","siphon"]:
			status.clock += active_delta
			if status.clock >= 1.0:
				status.clock -= 1.0
				var amount := 3.0 if effect == "siphon" else 2.0
				if take_damage(amount) and effect == "siphon":
					source.health = minf(source.max_health,source.health+amount)
		if status.remaining <= 0:
			enemy_statuses.erase(effect)

func configure_skills(unlocked: Array) -> void:
	skills.assign(unlocked)
	dash_charges = 2 if skills.has("double_dodge") else 1

func gain_hit_energy() -> void:
	energy += float(weapon_data().hit_energy) * (2.0 if skills.has("energy_hit") else 1.0) * (0.6 if enemy_statuses.has("interference") else 1.0)

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var shape := CircleShape2D.new()
	shape.radius = 13
	var collider := CollisionShape2D.new()
	collider.shape = shape
	add_child(collider)
	visual = Sprite2D.new()
	visual.name = "CharacterVisual"
	visual.texture = IDLE_ART
	visual.hframes = 4
	visual.vframes = 2
	visual.scale = base_scale
	add_child(visual)
	_update_visual(0.0)
	var model_visual := preload("res://scripts/model_visual.gd").new()
	model_visual.name = "ModelVisual"
	model_visual.is_player = true
	model_visual.visible_height = 105.0
	add_child(model_visual)

func _physics_process(delta: float) -> void:
	swap_timer = maxf(0.0, swap_timer-delta)
	for id in weapon_states:
		weapon_states[id].attack_cooldown = maxf(0.0, float(weapon_states[id].attack_cooldown)-delta)
		weapon_states[id].special_cooldown = maxf(0.0, float(weapon_states[id].special_cooldown)-delta)
	tick_recharge(Input.is_action_pressed("recharge"), delta)
	if controls_enabled:
		_tick_enemy_statuses(delta)
	dash_cooldown = maxf(0, dash_cooldown - delta)
	if dash_cooldown <= 0:
		dash_charges = 2 if skills.has("double_dodge") else 1
	dash_elapsed += delta
	perfect_reward_timer = maxf(0, perfect_reward_timer - delta)
	perfect_damage_timer = maxf(0, perfect_damage_timer - delta)
	grapple_cooldown = maxf(0, grapple_cooldown - delta)
	core_cooldown = maxf(0, core_cooldown - delta)
	attack_cooldown = maxf(0, attack_cooldown - delta)
	special_cooldown = maxf(0, special_cooldown - delta)
	invulnerability = maxf(0, invulnerability - delta)
	combo_timer = maxf(0, combo_timer - delta)
	attack_pose = maxf(0, attack_pose - delta)
	if combo_timer <= 0:
		combo = 0
	if not controls_enabled:
		velocity = Vector2.ZERO
		dash_timer = 0
		charging = false
		charge_time = 0
		_update_visual(delta)
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("dash"):
		start_dash(input)
	if Input.is_action_just_pressed("swap_weapon"):
		swap_weapon()
	if dash_timer > 0:
		dash_timer -= delta
		if cards.has("light_speed"):
			velocity = Vector2.ZERO
		else:
			velocity = dash_direction * dash_speed
	else:
		velocity = input * movement_speed()
		if input.length_squared() > 0.01 and attack_pose <= 0:
			facing = input
		if manual_charging or swap_timer > 0:
			pass
		elif skills.has("charged_attack") and weapon_data().kind == "melee":
			if Input.is_action_pressed("attack"):
				charging = true
				facing = _aim_direction()
				if cards.has("electric_energy") or charge_speed_mult > 1.0:
					velocity = Vector2.ZERO
				var mult: float = 3.0 if cards.has("electric_energy") else charge_speed_mult
				charge_time = minf(1.2, charge_time + delta * mult)
			elif charging:
				release_charge(_aim_direction())
		elif Input.is_action_pressed("attack"):
			var direction := facing
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				direction = _mouse_aim_direction()
			perform_attack(direction)
		if Input.is_action_just_pressed("special"):
			var direction := facing
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				direction = _mouse_aim_direction()
			perform_attack(direction, true)
	move_and_slide()
	_update_visual(delta)
	queue_redraw()

func start_dash(direction: Vector2) -> bool:
	if dash_cooldown <= 0:
		dash_charges = 2 if skills.has("double_dodge") else 1
	if not controls_enabled or dash_charges <= 0 or dash_timer > 0 or swap_timer > 0 or energy < maxf(0.0, float(balance.energy.dash_cost)):
		return false
	energy -= maxf(0.0, float(balance.energy.dash_cost))
	manual_charging = false
	recharge_elapsed = 0.0
	dash_charges -= 1
	dash_elapsed = 0
	perfect_triggered = false
	charging = false
	charge_time = 0
	dash_direction = direction.normalized() if direction.length_squared() > 0.01 else facing
	facing = dash_direction
	dash_timer = dash_duration
	dash_cooldown = dash_recharge
	last_dash_start = global_position
	var dash_distance := dash_speed * dash_duration
	if cards.has("light_speed"):
		invulnerability = maxf(invulnerability, dash_duration)
		move_and_collide(dash_direction * dash_distance)
		last_dash_end = global_position
		velocity = Vector2.ZERO
	else:
		invulnerability = maxf(invulnerability, dash_duration * 0.5)
		velocity = dash_direction * dash_speed
		last_dash_end = global_position + dash_direction * dash_distance
	dashed.emit()
	return true

func perform_attack(direction: Vector2, heavy := false) -> bool:
	if not controls_enabled or manual_charging or swap_timer > 0 or attack_cooldown > 0 or dash_timer > 0 or (heavy and special_cooldown > 0):
		return false
	var data := weapon_data()
	var cost := maxf(0.0, float(data.special_energy_cost if heavy else data.energy_cost))
	var ammo_cost := maxi(0, int(data.special_ammo_cost)) if heavy else (1 if data.kind == "bullet" else 0)
	var resources := weapon_state()
	if energy < cost or int(resources.ammo) < ammo_cost:
		return false
	if data.kind == "grapple":
		if not grapple_handler.is_valid() or not grapple_handler.call(direction):
			return false
		energy -= cost
		resources.ammo = maxi(0,int(resources.ammo)-ammo_cost)
		attack_cooldown = float(data.special_interval if heavy else data.attack_interval)
		if heavy:
			special_cooldown = float(data.special_cooldown)
		resources.attack_cooldown = attack_cooldown
		resources.special_cooldown = special_cooldown
		return true
	energy -= cost
	resources.ammo = maxi(0, int(resources.ammo)-ammo_cost)
	facing = direction.normalized() if direction.length_squared() > 0.01 else facing
	combo = (combo % 3) + 1
	combo_timer = 0.95
	attack_pose = 0.19
	attack_cooldown = float(data.get("finisher_interval", data.attack_interval) if combo == 3 else data.attack_interval)
	var damage := float(data.get("finisher_damage", data.damage) if combo == 3 else data.damage)
	var reach := float(data.reach)
	if heavy:
		damage = float(data.special_damage)
		reach = float(data.special_reach)
		attack_cooldown = float(data.special_interval)
		special_cooldown = float(data.special_cooldown)
	resources.attack_cooldown = attack_cooldown
	resources.special_cooldown = special_cooldown
	if data.kind in ["bullet", "energy"]:
		var shot: Dictionary = data.duplicate(true)
		shot.damage = damage * combat_damage_multiplier()
		shot.reach = reach
		shot.heavy = heavy
		shot.hit_energy = float(data.hit_energy) * (2.0 if skills.has("energy_hit") else 1.0) if ammo_cost > 0 else 0.0
		shot.stagger = balance.stagger.duplicate(true)
		ranged_requested.emit(arm_origin("right"), facing, shot)
		return true
	if charged_strike:
		damage *= 2.0
		reach = 155.0
	attack_requested.emit(global_position, facing, damage * combat_damage_multiplier(), reach, heavy)
	return true

func combat_damage_multiplier() -> float:
	return damage_multiplier * (1.25 if perfect_damage_timer > 0 else 1.0) * (0.75 if enemy_statuses.has("weaken") else 1.0)

func aim_origin() -> Vector2:
	return global_position + Vector2(0, -38)

func _mouse_aim_direction() -> Vector2:
	var delta := get_global_mouse_position() - aim_origin()
	return delta.normalized() if delta.length_squared() > 1.0 else facing

func arm_origin(arm: String) -> Vector2:
	# The supplied +Z-forward rig places its cannon on local +X;
	# match the 2:1 orthographic camera foreshortening on vertical offsets.
	var right := Vector2(facing.y, -facing.x)
	var side := Vector2(right.x * 16.0, right.y * 8.0)
	var forward := Vector2(facing.x * 12.0, facing.y * 6.0)
	return global_position + Vector2(0, -38) + side * (1.0 if arm == "right" else -1.0) + forward

func _aim_direction() -> Vector2:
	return _mouse_aim_direction() if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else facing

func release_charge(direction: Vector2) -> bool:
	charged_strike = skills.has("charged_attack") and charge_time >= 0.6
	var success := perform_attack(direction)
	charged_strike = false
	charging = false
	charge_time = 0
	return success

func take_damage(amount: float, attacker: Node2D = null, is_projectile := false) -> bool:
	if controls_enabled and dash_timer > 0 and not perfect_triggered and (cards.has("light_speed") or dash_elapsed <= dash_duration * 0.5):
		perfect_triggered = true
		perfect_reward_timer = 5.0
		if skills.has("perfect_reprisal"):
			perfect_damage_timer = 5.0
		perfect_dodged.emit()
	if not controls_enabled or invulnerability > 0 or (cards.has("light_speed") and dash_timer > 0):
		return false
	if manual_charging and bool(balance.energy.damage_interrupts_charge):
		manual_charging = false
		recharge_interrupted = true
		recharge_elapsed = 0.0
	invulnerability = 0.7
	damaged.emit(amount, attacker, is_projectile)
	return true

func _update_visual(delta: float) -> void:
	var direction_index := posmod(roundi(facing.angle() / (PI / 4.0)), 8)
	visual.frame = [6,7,0,1,2,3,4,5][direction_index]
	walk_clock += delta * (18.0 if velocity.length() > 5 else 3.0)
	visual.texture = IDLE_ART
	# Per-view foot anchors keep the slightly different painted poses grounded.
	var baselines := [430.0,445.0,448.0,452.0,442.0,444.0,454.0,450.0]
	if velocity.length() > 5 and sin(walk_clock) > 0:
		visual.texture = WALK_ART
		baselines = [444.0,449.0,451.0,449.0,452.0,453.0,445.0,439.0]
	if attack_pose > 0:
		visual.texture = STRIKE_ART
		baselines = [442.0,428.0,424.0,426.0,455.0,444.0,451.0,447.0]
	visual.offset = Vector2(0, 256.0 - baselines[visual.frame])
	visual.position = Vector2.ZERO
	visual.position.y = -absf(sin(walk_clock)) * (2.8 if velocity.length() > 5 else 0.5)
	visual.rotation = sin(walk_clock) * 0.025 if velocity.length() > 5 else 0.0
	visual.scale = base_scale
	if attack_pose > 0:
		visual.position += facing * sin(attack_pose / 0.19 * PI) * 9
		visual.rotation += facing.x * -0.09
	if dash_timer > 0:
		visual.rotation = dash_direction.x * 0.13
	visual.modulate = Color(1.2, 1.5, 1.5, 0.8) if invulnerability > 0.25 else Color.WHITE

func get_primary_element_color() -> Color:
	if cards.has("lightning_attack") or cards.has("lightning_special") or cards.has("lightning_dash") or cards.has("light_speed"):
		return Color("ffe600")
	if cards.has("fire_attack") or cards.has("fire_special") or cards.has("fire_dash") or cards.has("fire_trail"):
		return Color("ff4500")
	if cards.has("water_attack") or cards.has("water_special") or cards.has("water_dash"):
		return Color("3399ff")
	if cards.has("wind_attack") or cards.has("wind_special") or cards.has("wind_dash"):
		return Color("38d978")
	if cards.has("ice_attack") or cards.has("ice_special") or cards.has("ice_dash"):
		return Color("a8f0ff")
	if cards.has("earthen_attack") or cards.has("earth_attack") or cards.has("earthen_special") or cards.has("earthen_armor") or cards.has("earth_arsenal") or cards.has("orbiting_fortress"):
		return Color("c89650")
	if cards.has("toxin_attack") or cards.has("toxin_special") or cards.has("toxin_dash"):
		return Color("88ee33")
	return Color(0.3, 0.95, 0.9, 0.8)

func _draw() -> void:
	if enemy_statuses.has("haze"):
		draw_circle(Vector2(0,-30),65,Color(.5,.45,.4,.22))
	if not enemy_statuses.is_empty():
		draw_arc(Vector2(0,-55),28,0,TAU,32,Color("c8a0ff"),3,true)
	if charging:
		draw_arc(Vector2(0,-45), 34, -PI / 2, -PI / 2 + TAU * minf(charge_time / 0.6, 1.0), 32, Color("ffce83"), 4, true)
	draw_set_transform(Vector2(0,-2), 0, Vector2(1,0.45))
	draw_circle(Vector2.ZERO, 22, Color(0,0,0,0.5))
	var elem_col := get_primary_element_color()
	draw_arc(Vector2.ZERO, 24, 0, TAU, 40, elem_col, 2, true)
	if dash_timer > 0:
		if cards.has("light_speed"):
			draw_line(-dash_direction * 15, -dash_direction * 100, Color(1.0, 0.9, 0.2, 0.8), 8, true)
			draw_line(-dash_direction * 25, -dash_direction * 80, Color(1.0, 1.0, 1.0, 0.9), 3, true)
		else:
			var trail_c := elem_col
			trail_c.a = 0.65
			draw_line(-dash_direction * 15, -dash_direction * 100, trail_c, 7, true)
			draw_line(-dash_direction * 20, -dash_direction * 75, Color.WHITE, 2.5, true)
	draw_set_transform(Vector2.ZERO)

	# Orbiting rocks when Earth cards active
	if cards.has("earthen_armor") or cards.has("earth_armor") or cards.has("earth_arsenal") or cards.has("orbiting_fortress"):
		var max_rocks := 5 if cards.has("earth_arsenal") else 3
		var t_orbit := float(Time.get_ticks_msec()) * 0.003
		for i in range(max_rocks):
			var a_orb := t_orbit + float(i) * TAU / float(max_rocks)
			var r_dist := 40.0
			var r_pos := Vector2(cos(a_orb) * r_dist, sin(a_orb) * r_dist * 0.45 - 12.0)
			var r_pts: PackedVector2Array = [
				r_pos + Vector2(-6, 4),
				r_pos + Vector2(-3, -6),
				r_pos + Vector2(5, -5),
				r_pos + Vector2(7, 3),
				r_pos + Vector2(1, 6)
			]
			draw_colored_polygon(r_pts, Color("8d6e53"))
			draw_polyline(r_pts, Color("d1a873"), 1.5)

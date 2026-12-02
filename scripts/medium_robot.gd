extends CharacterBody2D

const IDLE_ART := preload("res://art/characters/medium_v2/directions.png")
const WALK_ART := preload("res://art/characters/medium_v2/walk.png")
const STRIKE_ART := preload("res://art/characters/medium_v2/strike.png")

# Convert the pitch's real-world distances and speeds to 2D world units.
const PIXELS_PER_METER := 30.0
const GRAPPLE_RANGE := 12.0 * PIXELS_PER_METER
const GRAPPLE_SPEED := 14.0 * PIXELS_PER_METER
const GRAPPLE_COOLDOWN := 4.0
const MOMENTUM_DURATION := 1.5
const MOMENTUM_DASH_MULTIPLIER := 1.5
const GROUND_SLAM_COOLDOWN := 5.0
const GRAPPLE_SLAM_REFUND := 2.0
const SLAM_RADIUS := 3.0 * PIXELS_PER_METER
const MOMENTUM_SLAM_RADIUS := 5.0 * PIXELS_PER_METER
const SLAM_DAMAGE := 30.0
const MOMENTUM_SLAM_DAMAGE := 50.0
const MAX_ENERGY := 100.0
const BLAST_COST := 10.0
const BLAST_COOLDOWN := 0.5
const BLAST_BOOST_THRESHOLD := 75.0
const BLAST_PROPULSION_DISTANCE := 45.0
const BLAST_PROPULSION_WINDOW := 0.25
const RECHARGE_RATE := 15.0
const RECHARGE_MOVE_MULTIPLIER := 0.7

signal attack_requested(origin: Vector2, direction: Vector2, damage: float, reach: float, heavy: bool)
signal damaged(amount: float, attacker: Node2D, is_projectile: bool)
signal dashed
signal grapple_requested(direction: Vector2, distance: float)
signal ground_slam_requested(origin: Vector2, damage: float, radius: float, empowered: bool)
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
var effective_dash_duration := 0.0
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
var energy := MAX_ENERGY
var blast_cooldown := 0.0
var blast_propulsion_timer := 0.0
var recharging_energy := false
var charge_time := 0.0
var charging := false
var charged_strike := false
var perfect_reward_timer := 0.0
var perfect_damage_timer := 0.0
var dash_elapsed := 0.0
var perfect_triggered := false
var dash_charges := 1
var grapple_active := false
var grapple_target := Vector2.ZERO
var grapple_cooldown := 0.0
var momentum_timer := 0.0
var ground_slam_cooldown := 0.0
var core_cooldown := 0.0
var enemy_statuses := {}

func apply_enemy_status(effect: String, duration: float, source: Node, distance := 60.0) -> void:
	if (dash_timer > 0 and (cards.has("light_speed") or dash_elapsed <= effective_dash_duration * 0.5)) or not controls_enabled:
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
	energy = minf(MAX_ENERGY, energy + (10.0 if skills.has("energy_hit") else 5.0)*(0.6 if enemy_statuses.has("interference") else 1.0))

func spend_blast_energy() -> float:
	if not controls_enabled or blast_cooldown > 0.00001 or energy < BLAST_COST or grapple_active or dash_timer > 0.0:
		return 0.0
	var damage := 30.0 if energy >= BLAST_BOOST_THRESHOLD else 20.0
	if skills.has("charged_attack"):
		damage += 5.0
	energy -= BLAST_COST
	blast_cooldown = BLAST_COOLDOWN
	if blast_propulsion_timer > 0.0:
		move_and_collide(dash_direction * BLAST_PROPULSION_DISTANCE)
		blast_propulsion_timer = 0.0
	return damage * combat_damage_multiplier()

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

func _physics_process(delta: float) -> void:
	if controls_enabled:
		_tick_enemy_statuses(delta)
	dash_cooldown = maxf(0, dash_cooldown - delta)
	if dash_cooldown <= 0:
		dash_charges = 2 if skills.has("double_dodge") else 1
	dash_elapsed += delta
	perfect_reward_timer = maxf(0, perfect_reward_timer - delta)
	perfect_damage_timer = maxf(0, perfect_damage_timer - delta)
	grapple_cooldown = maxf(0, grapple_cooldown - delta)
	momentum_timer = maxf(0, momentum_timer - delta)
	ground_slam_cooldown = maxf(0, ground_slam_cooldown - delta)
	core_cooldown = maxf(0, core_cooldown - delta)
	attack_cooldown = maxf(0, attack_cooldown - delta)
	blast_cooldown = maxf(0.0, blast_cooldown - delta)
	blast_propulsion_timer = maxf(0.0, blast_propulsion_timer - delta)
	special_cooldown = maxf(0, special_cooldown - delta)
	invulnerability = maxf(0, invulnerability - delta)
	combo_timer = maxf(0, combo_timer - delta)
	attack_pose = maxf(0, attack_pose - delta)
	if combo_timer <= 0:
		combo = 0
	if not controls_enabled:
		clear_grapple_state()
		velocity = Vector2.ZERO
		dash_timer = 0
		blast_propulsion_timer = 0.0
		recharging_energy = false
		charging = false
		charge_time = 0
		_update_visual(delta)
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	recharging_energy = Input.is_action_pressed("energy_recharge")
	if recharging_energy:
		energy = minf(MAX_ENERGY, energy + RECHARGE_RATE * delta)
	if Input.is_action_just_pressed("dash"):
		start_dash(input)
	if Input.is_action_just_pressed("grapple") and grapple_cooldown <= 0:
		var aim := get_global_mouse_position() - global_position
		grapple_requested.emit(aim.normalized(), aim.length())
	if Input.is_action_just_pressed("core_power"):
		core_requested.emit()
	if grapple_active:
		_travel_grapple(delta)
		_update_visual(delta)
		queue_redraw()
		return
	if dash_timer > 0:
		if cards.has("light_speed"):
			velocity = Vector2.ZERO
		else:
			# Spend only the remaining dash time on the final physics step.
			velocity = dash_direction * dash_speed * minf(1.0, dash_timer / delta)
		dash_timer = maxf(0.0, dash_timer - delta)
		if dash_timer == 0.0:
			blast_propulsion_timer = BLAST_PROPULSION_WINDOW
	else:
		velocity = input * speed
		if recharging_energy:
			velocity *= RECHARGE_MOVE_MULTIPLIER
		if input.length_squared() > 0.01 and attack_pose <= 0:
			facing = input
		if skills.has("charged_attack"):
			if Input.is_action_pressed("attack"):
				charging = true
				if cards.has("electric_energy") or charge_speed_mult > 1.0:
					velocity = Vector2.ZERO
				var mult: float = 3.0 if cards.has("electric_energy") else charge_speed_mult
				charge_time = minf(1.2, charge_time + delta * mult)
			elif charging:
				release_charge(facing)
		elif Input.is_action_pressed("attack"):
			perform_attack(facing)
		if Input.is_action_just_pressed("special"):
			var direction := facing
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				direction = global_position.direction_to(get_global_mouse_position())
			perform_attack(direction, true)
	move_and_slide()
	_update_visual(delta)
	queue_redraw()

func start_grapple(direction: Vector2, distance: float = GRAPPLE_RANGE) -> bool:
	if not controls_enabled or grapple_active or grapple_cooldown > 0 or dash_timer > 0:
		return false
	if not direction.is_finite() or direction.is_zero_approx() or not is_finite(distance) or distance <= 0:
		return false
	var heading := direction.normalized()
	var reach := minf(distance, GRAPPLE_RANGE)
	# Sweep the player collider against the room's current collision mask.
	var hit := move_and_collide(heading * reach, true)
	if hit:
		reach = minf(reach, hit.get_travel().dot(heading))
		if reach <= safe_margin:
			return false
	grapple_target = global_position + heading * reach
	grapple_active = true
	grapple_cooldown = GRAPPLE_COOLDOWN
	momentum_timer = 0.0
	charging = false
	charge_time = 0.0
	facing = heading
	queue_redraw()
	return true

func _travel_grapple(delta: float) -> void:
	var motion := grapple_target - global_position
	velocity = motion.normalized() * GRAPPLE_SPEED
	var hit := move_and_collide(motion.limit_length(GRAPPLE_SPEED * delta))
	if hit or global_position.distance_squared_to(grapple_target) < 0.0001:
		clear_grapple_state()
		momentum_timer = MOMENTUM_DURATION

func clear_grapple_state() -> void:
	if not grapple_active and momentum_timer <= 0:
		return
	if grapple_active:
		velocity = Vector2.ZERO
	grapple_active = false
	momentum_timer = 0.0
	queue_redraw()

func start_ground_slam() -> bool:
	var empowered := momentum_timer > 0
	if not controls_enabled or ground_slam_cooldown > 0 or (not grapple_active and not empowered):
		return false
	if grapple_active:
		clear_grapple_state()
	ground_slam_cooldown = GROUND_SLAM_COOLDOWN
	var damage := MOMENTUM_SLAM_DAMAGE if empowered else SLAM_DAMAGE
	var radius := MOMENTUM_SLAM_RADIUS if empowered else SLAM_RADIUS
	ground_slam_requested.emit(global_position, damage * combat_damage_multiplier(), radius, empowered)
	return true

func refund_grapple_cooldown() -> void:
	grapple_cooldown = maxf(0.0, grapple_cooldown - GRAPPLE_SLAM_REFUND)

func start_dash(direction: Vector2) -> bool:
	if dash_cooldown <= 0:
		dash_charges = 2 if skills.has("double_dodge") else 1
	if not controls_enabled or grapple_active or dash_charges <= 0:
		return false
	dash_charges -= 1
	dash_elapsed = 0
	perfect_triggered = false
	charging = false
	charge_time = 0
	dash_direction = direction.normalized() if direction.length_squared() > 0.01 else facing
	facing = dash_direction
	effective_dash_duration = dash_duration * (MOMENTUM_DASH_MULTIPLIER if momentum_timer > 0 else 1.0)
	dash_timer = effective_dash_duration
	dash_cooldown = dash_recharge
	last_dash_start = global_position
	var dash_distance := dash_speed * effective_dash_duration
	if cards.has("light_speed"):
		invulnerability = maxf(invulnerability, effective_dash_duration)
		move_and_collide(dash_direction * dash_distance)
		last_dash_end = global_position
		velocity = Vector2.ZERO
	else:
		invulnerability = maxf(invulnerability, effective_dash_duration * 0.5)
		velocity = dash_direction * dash_speed
		last_dash_end = global_position + dash_direction * dash_distance
	dashed.emit()
	return true

func perform_attack(direction: Vector2, heavy := false) -> bool:
	if not controls_enabled or attack_cooldown > 0 or dash_timer > 0 or (heavy and special_cooldown > 0):
		return false
	facing = direction.normalized() if direction.length_squared() > 0.01 else facing
	combo = (combo % 3) + 1
	combo_timer = 0.95
	attack_pose = 0.19
	attack_cooldown = 0.3 if combo < 3 else 0.4
	var damage := 24.0 if combo < 3 else 36.0
	var reach := 115.0
	if heavy:
		damage = 55
		reach = 155
		attack_cooldown = 0.55
		special_cooldown = 1.8
	if charged_strike:
		damage *= 2.0
		reach = 155.0
	attack_requested.emit(global_position, facing, damage * combat_damage_multiplier(), reach, heavy)
	return true

func combat_damage_multiplier() -> float:
	return damage_multiplier * (1.25 if perfect_damage_timer > 0 else 1.0) * (0.75 if enemy_statuses.has("weaken") else 1.0)

func release_charge(direction: Vector2) -> bool:
	charged_strike = skills.has("charged_attack") and charge_time >= 0.6
	var success := perform_attack(direction)
	charged_strike = false
	charging = false
	charge_time = 0
	return success

func take_damage(amount: float, attacker: Node2D = null, is_projectile := false) -> bool:
	if controls_enabled and dash_timer > 0 and not perfect_triggered and (cards.has("light_speed") or dash_elapsed <= effective_dash_duration * 0.5):
		perfect_triggered = true
		perfect_reward_timer = 5.0
		if skills.has("perfect_reprisal"):
			perfect_damage_timer = 5.0
		perfect_dodged.emit()
	if not controls_enabled or invulnerability > 0 or (cards.has("light_speed") and dash_timer > 0):
		return false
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
	if grapple_active:
		var anchor := to_local(grapple_target)
		var hand := Vector2(0, -28)
		draw_line(hand, anchor, Color("513620"), 6.0, true)
		draw_line(hand, anchor, Color("ffce83"), 3.0, true)
		draw_circle(anchor, 6.0, Color("fff0bb"), false, 2.0, true)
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
	if momentum_timer > 0:
		draw_arc(Vector2.ZERO, 33, -PI / 2, -PI / 2 + TAU * momentum_timer / MOMENTUM_DURATION, 40, Color("ffce83"), 4, true)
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

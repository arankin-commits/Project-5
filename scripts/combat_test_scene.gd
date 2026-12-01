extends "res://scripts/roguelike_run.gd"

# ==============================================================================
# COMBAT & VISUAL TEST SANDBOX (Launched via F6 in Godot)
# Allows complete real-time configuration of:
# - Biomes (Maintenance, Factory, Boiler, Toxin Refinery)
# - All 120 unique blockout rooms
# - Enemies (33 Industrial enemies, 4 Bosses, 3 Generics, Target Dummy)
# - Enemy AI behavior (Active vs Passive training dummy, Invulnerability)
# - Cards (All 77 elemental cards + 6 weapon cards, quick build presets)
# - Elements (Fire, Lightning, Water, Ice, Wind, Earth, Toxin)
# - Skill Nodes (All 28 skill nodes from elemental skill tree)
# - Robot Type (Medium, Light, Heavy with real-time stats & visual scaling)
# - Visual testing tools (Slow-motion 0.1x-2.0x, Frame-step, Zoom, God Mode, DPS)
# ==============================================================================

const UI := preload("res://scripts/brass_ui.gd")
const ElementalCardsClass := preload("res://scripts/elemental_cards.gd")

const BIOME_KEYS: Array[String] = ["maintenance", "factory", "boiler", "toxin_refinery"]
const BIOME_NAMES: Dictionary = {
	"maintenance": "Maintenance",
	"factory": "Factory",
	"boiler": "Boiler",
	"toxin_refinery": "Toxin Refinery"
}

const INDUSTRIAL_CATALOG: Array[Dictionary] = [
	# Maintenance
	{"id": "industrial_00", "name": "Inspection Wasp", "biome": "maintenance", "size": "Small"},
	{"id": "industrial_01", "name": "Dust Mites", "biome": "maintenance", "size": "Tiny"},
	{"id": "industrial_02", "name": "Pressure Purger", "biome": "maintenance", "size": "Large"},
	{"id": "industrial_03", "name": "Spanner Guard", "biome": "maintenance", "size": "Medium"},
	{"id": "industrial_04", "name": "Foreman Node", "biome": "maintenance", "size": "Large"},
	{"id": "industrial_05", "name": "Cable Snare Unit", "biome": "maintenance", "size": "Medium"},
	{"id": "industrial_06", "name": "Phase Custodian", "biome": "maintenance", "size": "Medium"},
	{"id": "industrial_07", "name": "Signal Scrambler", "biome": "maintenance", "size": "Small"},
	# Factory
	{"id": "industrial_08", "name": "Conveyor Hound", "biome": "factory", "size": "Medium"},
	{"id": "industrial_09", "name": "Link Crawlers", "biome": "factory", "size": "Tiny"},
	{"id": "industrial_10", "name": "Gearburst Canister", "biome": "factory", "size": "Medium"},
	{"id": "industrial_11", "name": "Shearblade", "biome": "factory", "size": "Medium"},
	{"id": "industrial_12", "name": "Presswall Worker", "biome": "factory", "size": "Large"},
	{"id": "industrial_13", "name": "Torque Thief", "biome": "factory", "size": "Medium"},
	{"id": "industrial_14", "name": "Crane Hooker", "biome": "factory", "size": "Large"},
	{"id": "industrial_15", "name": "Chain Binder", "biome": "factory", "size": "Medium"},
	# Boiler
	{"id": "industrial_16", "name": "Cinder Kettle", "biome": "boiler", "size": "Small"},
	{"id": "industrial_17", "name": "Soot Torpedo", "biome": "boiler", "size": "Medium"},
	{"id": "industrial_18", "name": "Condensate Mortar", "biome": "boiler", "size": "Medium"},
	{"id": "industrial_19", "name": "Soot Midges", "biome": "boiler", "size": "Tiny"},
	{"id": "industrial_20", "name": "Spark Wisps", "biome": "boiler", "size": "Small"},
	{"id": "industrial_21", "name": "Grate Mauler", "biome": "boiler", "size": "Large"},
	{"id": "industrial_22", "name": "Ash Shunter", "biome": "boiler", "size": "Medium"},
	{"id": "industrial_23", "name": "Heat Mirage", "biome": "boiler", "size": "Medium"},
	{"id": "industrial_24", "name": "Forge Bellows", "biome": "boiler", "size": "Medium"},
	# Toxin Refinery
	{"id": "industrial_25", "name": "Corrosion Eel", "biome": "toxin_refinery", "size": "Medium"},
	{"id": "industrial_26", "name": "Rust Lice", "biome": "toxin_refinery", "size": "Tiny"},
	{"id": "industrial_27", "name": "Etch Claw", "biome": "toxin_refinery", "size": "Medium"},
	{"id": "industrial_28", "name": "Leech Harvester", "biome": "toxin_refinery", "size": "Medium"},
	{"id": "industrial_29", "name": "Vapor Walker", "biome": "toxin_refinery", "size": "Medium"},
	{"id": "industrial_30", "name": "Contamination Siren", "biome": "toxin_refinery", "size": "Medium"},
	{"id": "industrial_31", "name": "Corrosion Shellback", "biome": "toxin_refinery", "size": "Large"},
	{"id": "industrial_32", "name": "Vat Lid Warden", "biome": "toxin_refinery", "size": "Large"}
]

const BOSS_CATALOG: Array[Dictionary] = [
	{"id": "boss_maintenance", "name": "Overseer Seraph", "biome": "maintenance", "hp": 3750},
	{"id": "boss_factory", "name": "Foundry Tyrant", "biome": "factory", "hp": 5000},
	{"id": "boss_boiler", "name": "Magma Colossus", "biome": "boiler", "hp": 5000},
	{"id": "boss_toxin_refinery", "name": "Venom Coil Leviathan", "biome": "toxin_refinery", "hp": 5000}
]

const GENERIC_CATALOG: Array[Dictionary] = [
	{"id": "crawler", "name": "Crawler (Generic Melee)", "size": "Medium"},
	{"id": "brute", "name": "Brute (Generic Crusher)", "size": "Large"},
	{"id": "sentry", "name": "Sentry (Generic Turret)", "size": "Medium"}
]

const ALL_ELEMENTS: Array[String] = ["fire", "lightning", "water", "ice", "wind", "earth", "toxin"]

# --- Sandbox State ---
var in_sandbox_mode := true
var current_biome := "maintenance"
var current_room_idx := 0
var all_biome_rooms: Array = []
var current_enemy_id := "target_dummy"
var spawn_count := 1
var spawn_loc_mode := "in_front" # "in_front", "safe_point", "cursor"
var passive_ai_enabled := false
var invulnerable_enemies := false
var god_mode := false
var infinite_dash := false
var infinite_energy := false
var instant_cooldowns := false
var auto_spawn_waves := false
var room_hazards_enabled := true
var forced_primary_element := "auto"
var sandbox_time_scale := 1.0
var is_time_paused := false
var camera_zoom_factor := 0.82
var is_drawer_open := true

# --- Telemetry & DPS ---
var damage_records: Array[Dictionary] = []
var last_hit := {"damage": 0.0, "element": "none", "target": "none", "time": 0.0}
var current_dps := 0.0

# --- UI Controls ---
var sandbox_canvas: CanvasLayer
var drawer_panel: PanelContainer
var toggle_btn: Button
var telemetry_label: Label
var toast_label: Label
var toast_timer := 0.0

# UI Form Widgets
var biome_option: OptionButton
var room_option: OptionButton
var room_info_label: Label
var enemy_category_option: OptionButton
var enemy_picker_option: OptionButton
var count_spinbox: SpinBox
var robot_option: OptionButton
var robot_stats_label: Label
var primary_elem_option: OptionButton
var core_elem_checkboxes: Dictionary = {}
var card_checkboxes: Dictionary = {}
var skill_checkboxes: Dictionary = {}
var time_scale_slider: HSlider
var time_scale_label: Label
var zoom_slider: HSlider
var telemetry_rich_label: RichTextLabel
var enemy_status_label: Label

func _ready() -> void:
	super._ready()
	in_sandbox_mode = true
	# Ensure background music starts
	if has_node("/root/BackgroundMusic"):
		get_node("/root/BackgroundMusic").play_boiler()
	
	_load_all_rooms_for_biome(current_biome)
	_build_sandbox_ui()
	
	# Spawn a starter Training Dummy so combat testing is ready immediately on F6 launch
	call_deferred("_spawn_initial_training_target")

func _spawn_initial_training_target() -> void:
	spawn_custom_enemy("target_dummy", 1, "in_front")
	_show_toast("Combat Sandbox Ready! Press TAB to hide/show menu.")

func _load_all_rooms_for_biome(biome_key: String) -> void:
	var path: String = config.BIOME_DATA.get(biome_key, "res://data/blockouts/maintenance.json")
	if not FileAccess.file_exists(path):
		return
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	all_biome_rooms = parsed.get("rooms", [])

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB or event.keycode == KEY_F1 or event.keycode == KEY_QUOTELEFT:
			toggle_drawer()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_PERIOD and is_time_paused:
			step_frame()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

func _process(delta: float) -> void:
	super._process(delta)
	
	# Cheats & Sandbox Overrides
	if is_instance_valid(player):
		if god_mode:
			health = maximum_health
		if infinite_dash:
			player.dash_cooldown = 0.0
			player.dash_charges = 2
		if infinite_energy:
			player.energy = 100.0
		if instant_cooldowns:
			player.attack_cooldown = 0.0
			player.special_cooldown = 0.0
			player.grapple_cooldown = 0.0
			player.core_cooldown = 0.0
	
	# Camera zoom update
	if has_node("Camera2D"):
		$Camera2D.zoom = Vector2.ONE * camera_zoom_factor
	
	# Update DPS and telemetry
	_update_telemetry(delta)
	
	# Toast timer
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0 and is_instance_valid(toast_label):
			toast_label.hide()

func _update_telemetry(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	while not damage_records.is_empty() and damage_records[0].time < now - 3.0:
		damage_records.pop_front()
	
	var total_dmg := 0.0
	for rec in damage_records:
		total_dmg += rec.damage
	current_dps = total_dmg / 3.0
	
	var fps := Engine.get_frames_per_second()
	var living_count := 0
	var enemy_status_texts: Array[String] = []
	
	for child in enemies.get_children():
		if is_instance_valid(child) and child is CharacterBody2D and child.get("health") != null and child.health > 0:
			living_count += 1
			var e_name: String = str(child.get("display_name") if child.get("display_name") != null else child.get("kind"))
			var hp_text := "%d/%d" % [roundi(child.health), roundi(child.max_health)]
			var statuses: Array[String] = []
			var es = child.get("elemental_state")
			if es != null:
				if es.is_burning(): statuses.append("BURN")
				if es.is_wet(): statuses.append("WET")
				if es.is_frost(): statuses.append("FROST")
				if es.is_frozen(): statuses.append("FROZEN")
				if es.is_muddy(): statuses.append("MUD")
				if es.is_toxin(): statuses.append("TOXIN")
			if child.get("wall_stun_timer") != null and child.wall_stun_timer > 0.0:
				statuses.append("STUN")
			var status_str := (" [" + ", ".join(statuses) + "]") if not statuses.is_empty() else ""
			enemy_status_texts.append("• %s (%s)%s" % [e_name, hp_text, status_str])
	
	living_enemies = living_count
	
	if is_instance_valid(telemetry_label):
		var time_text := ("PAUSED" if is_time_paused else ("%.2fx" % sandbox_time_scale))
		telemetry_label.text = "FPS: %d | SPD: %s | DPS: %.1f | FOES: %d | %s" % [
			fps, time_text, current_dps, living_count, current_biome.to_upper()
		]
	
	if is_instance_valid(telemetry_rich_label) and drawer_panel.visible:
		var last_hit_text := "None"
		if last_hit.damage > 0.0:
			last_hit_text = "%.1f (%s) -> %s" % [last_hit.damage, last_hit.element.to_upper(), last_hit.target]
		
		var tele_bbcode := "[b]Real-time Performance & Telemetry:[/b]\n"
		tele_bbcode += "FPS: [color=#85ffe2]%d[/color]  |  Engine Speed: [color=#ffe080]%.2fx[/color]\n" % [fps, Engine.time_scale]
		tele_bbcode += "Rolling DPS (3s): [color=#ff3b30][b]%.1f[/b][/color]\n" % current_dps
		tele_bbcode += "Last Hit: [color=#ffd080]%s[/color]\n" % last_hit_text
		tele_bbcode += "Active Enemies in Arena: [color=#85ffe2]%d[/color]" % living_count
		telemetry_rich_label.text = tele_bbcode
	
	if is_instance_valid(enemy_status_label) and drawer_panel.visible:
		if enemy_status_texts.is_empty():
			enemy_status_label.text = "No active enemies in arena. Use Spawner tab or press [Spawn Dummy]."
		else:
			enemy_status_label.text = "\n".join(enemy_status_texts.slice(0, 8))

# ==============================================================================
# COMBAT & DAMAGE OVERRIDES
# ==============================================================================

func _on_damage(amount: float, attacker: Node2D = null, is_projectile := false) -> void:
	if god_mode:
		_effect(player.position, "ring", 45, Color("55ffff"))
		return
	super._on_damage(amount, attacker, is_projectile)

func _finish(won: bool) -> void:
	if in_sandbox_mode:
		health = maximum_health
		_effect(player.position, "ring", 140, Color("ffe080"))
		_show_toast("Player revived in Test Sandbox!")
		return
	super._finish(won)

func _on_enemy_damaged(amount: float, knockback: Vector2, element: String, enemy: CharacterBody2D) -> void:
	super._on_enemy_damaged(amount, knockback, element, enemy)
	_record_damage_dealt(amount, element, enemy)
	if invulnerable_enemies and is_instance_valid(enemy) and enemy.health <= 0:
		enemy.health = maxf(100.0, enemy.max_health)

func _record_damage_dealt(amount: float, element: String, enemy: CharacterBody2D) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	damage_records.append({"time": now, "damage": amount})
	var target_name := "Enemy"
	if is_instance_valid(enemy):
		if enemy.get("display_name") != null and not str(enemy.display_name).is_empty():
			target_name = str(enemy.display_name)
		elif enemy.get("kind") != null:
			target_name = str(enemy.kind)
	last_hit = {"damage": amount, "element": element, "target": target_name, "time": now}

func get_active_element() -> String:
	if forced_primary_element != "auto" and not forced_primary_element.is_empty():
		return forced_primary_element
	return super.get_active_element()

func _spawn_wave() -> void:
	if auto_spawn_waves:
		super._spawn_wave()
		_apply_ai_to_all_enemies()
	else:
		living_enemies = 0

# ==============================================================================
# BIOME & ROOM MANAGEMENT
# ==============================================================================

func select_biome(biome_key: String) -> void:
	if not BIOME_KEYS.has(biome_key):
		return
	current_biome = biome_key
	config.biome = biome_key
	_load_all_rooms_for_biome(biome_key)
	_populate_room_dropdown()
	load_sandbox_room(0)
	_populate_enemy_picker()
	_show_toast("Biome switched to: " + BIOME_NAMES[biome_key])

func load_sandbox_room(index: int) -> void:
	if all_biome_rooms.is_empty():
		return
	index = clampi(index, 0, all_biome_rooms.size() - 1)
	current_room_idx = index
	
	var r_data: Dictionary = all_biome_rooms[index].duplicate(true)
	r_data["final"] = false
	r_data["room_count"] = all_biome_rooms.size()
	r_data["exit_rewards"] = ["power", "hull", "dash", "cds"]
	r_data["next_preview"] = "NEXT CHAMBER"
	
	rooms = [r_data]
	visited_rooms.clear()
	_load_room(0)
	
	if is_instance_valid(room):
		room.set("hazards_enabled", room_hazards_enabled)
		if room.has_method("camera_target"):
			$Camera2D.position = room.camera_target(player.position)
		elif room.get("spawn_position") != null:
			$Camera2D.position = room.get("spawn_position")
		$Camera2D.reset_smoothing()
		$Camera2D.force_update_scroll()
	
	_update_room_info_label(r_data)
	if room_option.selected != index:
		room_option.selected = index
	
	# If waves were not auto-spawned, clear any residual enemies
	if not auto_spawn_waves:
		clear_all_enemies()

func _update_room_info_label(data: Dictionary) -> void:
	if not is_instance_valid(room_info_label):
		return
	var geom: Dictionary = data.get("geometry", {})
	var r_name: String = str(data.get("name", "Unknown"))
	var r_id: String = str(data.get("id", "mai_01"))
	var r_size: String = str(data.get("size", "medium")).to_upper()
	var motif: String = str(geom.get("motif", "standard"))
	var focus: String = str(geom.get("focus", "Combat & Arena Testing"))
	var seed_val: int = int(geom.get("seed", 0))
	
	room_info_label.text = "[%s] %s | SIZE: %s | MOTIF: %s\nSEED: %d | FOCUS: %s" % [
		r_id, r_name, r_size, motif, seed_val, focus
	]

# ==============================================================================
# ENEMY SPAWNER
# ==============================================================================

func spawn_custom_enemy(enemy_key: String, count := 1, loc_mode := "in_front") -> void:
	if not is_instance_valid(room) or not is_instance_valid(player):
		return
	
	for i in range(count):
		var enemy: CharacterBody2D
		var is_boss := false
		
		if enemy_key == "target_dummy":
			enemy = ENEMY.new()
			enemy.kind = "dummy"
			enemy.display_name = "TARGET DUMMY"
			enemy.health = 10000.0
			enemy.max_health = 10000.0
			enemy.speed = 0.0
			enemy.cooldown = 999999.0
			enemy.damage = 0.0
		elif enemy_key.begins_with("boss"):
			enemy = BIOME_BOSS.new()
			var b_biome := current_biome
			if enemy_key == "boss_maintenance": b_biome = "maintenance"
			elif enemy_key == "boss_factory": b_biome = "factory"
			elif enemy_key == "boss_boiler": b_biome = "boiler"
			elif enemy_key == "boss_toxin_refinery": b_biome = "toxin_refinery"
			enemy.configure_boss(b_biome)
			is_boss = true
			boss = enemy
		elif enemy_designs.has(enemy_key):
			enemy = INDUSTRIAL_ENEMY.new()
			enemy.design = enemy_designs[enemy_key]
			enemy.kind = enemy_key
			if enemy.has_signal("summon_requested"):
				enemy.summon_requested.connect(_spawn_summons)
		else:
			enemy = ENEMY.new()
			enemy.kind = enemy_key
		
		# Determine spawn location
		var spawn_pos: Vector2
		if loc_mode == "in_front":
			var f_dir: Vector2 = player.facing if player.facing.length_squared() > 0.01 else Vector2.RIGHT
			spawn_pos = player.position + f_dir.normalized() * (110.0 + i * 50.0)
		elif loc_mode == "cursor":
			spawn_pos = get_global_mouse_position() + Vector2(i * 35.0, 0)
		else: # safe_point
			var safe_pts: Array[Vector2] = room.call("safe_spawns", count, rng)
			spawn_pos = safe_pts[i] if i < safe_pts.size() else (player.position + Vector2(120.0 + i * 35.0, 0))
		
		enemy.position = spawn_pos
		enemy.target = player
		enemy.room = room
		enemy.defeated.connect(_on_enemy_defeated)
		if not enemy.damaged.is_connected(_on_enemy_damaged):
			enemy.damaged.connect(_on_enemy_damaged.bind(enemy))
		enemy.projectile_requested.connect(_spawn_projectile)
		enemy.impact_requested.connect(_on_impact)
		
		if is_boss and enemy.has_signal("summon_requested"):
			enemy.summon_requested.connect(_spawn_summons)
		if room is BLOCKOUT_ROOM:
			enemy.collision_mask = 9
		
		enemies.add_child(enemy)
		living_enemies += 1
		_apply_ai_to_enemy(enemy)
		_effect(enemy.position, "ring", 65, Color("ef9353"))
	
	_show_toast("Spawned %d x %s" % [count, enemy_key])

func _apply_ai_to_enemy(enemy: CharacterBody2D) -> void:
	if not is_instance_valid(enemy):
		return
	if enemy.get("kind") == "dummy" or passive_ai_enabled:
		enemy.set("speed", 0.0)
		enemy.set("cooldown", 999999.0)
		enemy.set("windup", 0.0)
	else:
		var spawn_size: String = str(enemy_designs[enemy.kind].get("size", "Medium")) if enemy_designs.has(enemy.kind) else ("Large" if enemy.kind in ["boss", "brute"] else "Medium")
		enemy.set("speed", config.get_enemy_speed_by_size(spawn_size))
		enemy.set("cooldown", 1.4)

func _apply_ai_to_all_enemies() -> void:
	for foe in enemies.get_children():
		if is_instance_valid(foe) and foe is CharacterBody2D:
			_apply_ai_to_enemy(foe)

func clear_all_enemies() -> void:
	for foe in enemies.get_children():
		foe.queue_free()
	living_enemies = 0
	boss = null
	_show_toast("All enemies cleared")

func kill_all_enemies() -> void:
	for foe in enemies.get_children():
		if is_instance_valid(foe) and foe.get("health") != null and foe.health > 0:
			foe.take_damage(999999.0, Vector2.ZERO, 0.0, "regular")
	_show_toast("Killed all active enemies")

# ==============================================================================
# ROBOT TYPE & STATS
# ==============================================================================

func set_robot_type(type: String) -> void:
	if not config.ROBOT_STATS.has(type):
		return
	config.robot_type = type
	player.appearance = type
	var stats: Dictionary = config.ROBOT_STATS[type]
	player.speed = 265.0 * stats["speed"]
	player.damage_multiplier = stats["damage"]
	player.backstab_multiplier = stats["backstab"] * (1.0 + progression.rank("backstab") * 0.2)
	maximum_health = 50.0 * stats["health"]
	health = minf(health, maximum_health)
	
	# Visual scaling and color tint by robot type
	match type:
		"light":
			player.visual.scale = player.base_scale * 0.85
			player.visual.modulate = Color(0.85, 1.15, 1.35) # Fast cyan
		"heavy":
			player.visual.scale = player.base_scale * 1.25
			player.visual.modulate = Color(1.25, 1.10, 0.85) # Armored bronze
		_:
			player.visual.scale = player.base_scale
			player.visual.modulate = Color.WHITE
	
	_update_robot_stats_ui()
	_show_toast("Robot set to: " + type.to_upper())

func _update_robot_stats_ui() -> void:
	if not is_instance_valid(robot_stats_label) or not is_instance_valid(player):
		return
	robot_stats_label.text = "HP: %d/%d  |  SPD: %.1f px/s\nDMG MULT: %.2fx  |  BACKSTAB: %.2fx\nDASH CD: %.2fs (Charges: %d)" % [
		roundi(health), roundi(maximum_health), player.speed,
		player.damage_multiplier, player.backstab_multiplier,
		player.dash_recharge, player.dash_charges
	]

# ==============================================================================
# CARDS & BUILDS
# ==============================================================================

func toggle_card(card_id: String, active: bool) -> void:
	if active:
		if not player_cards.has(card_id):
			player_cards.append(card_id)
	else:
		player_cards.erase(card_id)
	player.cards = player_cards
	player.queue_redraw()

func apply_card_preset(preset: String) -> void:
	player_cards.clear()
	match preset:
		"fire":
			player_cards = ["fire_attack", "fire_special", "fire_dash", "fire_trail", "burn_meter", "explosion", "fanning_flames", "explosive_fury", "scorched_earth", "fire_slam", "inferno"]
		"lightning":
			player_cards = ["lightning_attack", "lightning_special", "lightning_dash", "light_speed", "chain_lightning", "electric_energy", "high_voltage", "lightning_rod", "thunderstruck", "lightning_overload", "storm_caller"]
		"ice":
			player_cards = ["ice_attack", "ice_special", "ice_dash", "frost_recharge", "freeze", "snow_down", "flash_freeze", "everlasting_winter", "cold_spirit", "ice_slam", "blizzard"]
		"wind":
			player_cards = ["wind_attack", "wind_special", "wind_dash", "fleet_foot", "pinball", "gust", "wind_bomb", "come_hither", "vortex", "gale_force", "typhoon"]
		"earth":
			player_cards = ["earthen_attack", "earthen_special", "earth_armor", "earthen_armor", "rock_shot", "rocksplosion", "shotgun", "earth_bender", "orbiting_fortress", "earth_arsenal", "earthquake"]
		"water":
			player_cards = ["water_attack", "water_special", "water_dash", "rust", "wear_and_tear", "erosion", "drenched", "puddle_maker", "tidal_slam", "whirlpool", "deluge"]
		"toxin":
			player_cards = ["toxin_attack", "toxin_special", "toxin_dash", "caustic_pool", "virulent_strain", "corrosive_bile", "paralytic_venom", "noxious_cloud", "toxic_spores", "acid_spray", "pandemic"]
		"weapons":
			for wc in WEAPON_CARDS:
				player_cards.append(str(wc.id))
		"god":
			for cid in ElementalCardsClass.CARDS.keys():
				player_cards.append(cid)
			for wc in WEAPON_CARDS:
				player_cards.append(str(wc.id))
		"clear":
			player_cards.clear()
	
	player.cards = player_cards
	player.queue_redraw()
	_sync_card_checkboxes()
	_show_toast("Applied Card Preset: " + preset.to_upper())

func _sync_card_checkboxes() -> void:
	for cid in card_checkboxes:
		card_checkboxes[cid].set_pressed_no_signal(player_cards.has(cid))

# ==============================================================================
# ELEMENTS & CORES
# ==============================================================================

func toggle_core_element(elem: String, active: bool) -> void:
	if active:
		if not config.core_elements.has(elem):
			config.core_elements.append(elem)
	else:
		config.core_elements.erase(elem)
	config.refresh_elements()
	player.queue_redraw()

# ==============================================================================
# SKILL TREE NODES
# ==============================================================================

func toggle_skill_node(skill_id: String, active: bool) -> void:
	if active:
		if not progression.unlocked_skills.has(skill_id):
			progression.unlocked_skills.append(skill_id)
	else:
		if skill_id != "root":
			progression.unlocked_skills.erase(skill_id)
	_apply_all_skills()

func unlock_all_skills() -> void:
	for s_id in CoreProgression.SKILLS.keys():
		if not progression.unlocked_skills.has(s_id):
			progression.unlocked_skills.append(s_id)
	_apply_all_skills()
	_sync_skill_checkboxes()
	_show_toast("All 28 Skills Unlocked!")

func reset_skills_to_base() -> void:
	progression.unlocked_skills = ["root"]
	_apply_all_skills()
	_sync_skill_checkboxes()
	_show_toast("Skills Reset to Base Awakened")

func _apply_all_skills() -> void:
	player.configure_skills(progression.unlocked_skills)
	nanobot_healing = progression.rank("nanobots") * 5
	wall_damage_bonus = progression.rank("wall") * 0.15
	var stats: Dictionary = config.ROBOT_STATS[config.robot_type]
	player.set("backstab_multiplier", stats["backstab"] * (1.0 + progression.rank("backstab") * 0.2))
	_update_robot_stats_ui()

func _sync_skill_checkboxes() -> void:
	for s_id in skill_checkboxes:
		skill_checkboxes[s_id].set_pressed_no_signal(progression.unlocked_skills.has(s_id))

# ==============================================================================
# TIME SCALE & VISUAL TOOLS
# ==============================================================================

func set_time_scale(scale_val: float) -> void:
	sandbox_time_scale = scale_val
	if not is_time_paused:
		Engine.time_scale = scale_val
	if is_instance_valid(time_scale_label):
		time_scale_label.text = "Speed: %.2fx" % scale_val

func toggle_pause_time() -> void:
	is_time_paused = not is_time_paused
	Engine.time_scale = 0.0 if is_time_paused else sandbox_time_scale
	_show_toast("Time " + ("PAUSED" if is_time_paused else "RESUMED"))

func step_frame() -> void:
	is_time_paused = true
	Engine.time_scale = 1.0
	await get_tree().physics_frame
	Engine.time_scale = 0.0

func toggle_drawer() -> void:
	is_drawer_open = not is_drawer_open
	drawer_panel.visible = is_drawer_open
	toggle_btn.text = "⚙ TEST MENU [TAB]" if not is_drawer_open else "✕ CLOSE [TAB]"

func _show_toast(msg: String) -> void:
	if not is_instance_valid(toast_label):
		return
	toast_label.text = msg
	toast_label.show()
	toast_timer = 2.5

# ==============================================================================
# USER INTERFACE BUILDER
# ==============================================================================

func _build_sandbox_ui() -> void:
	sandbox_canvas = CanvasLayer.new()
	sandbox_canvas.name = "SandboxCanvasLayer"
	sandbox_canvas.layer = 25
	add_child(sandbox_canvas)
	
	# Top QuickBar Container
	var quick_bar := HBoxContainer.new()
	quick_bar.position = Vector2(16, 12)
	quick_bar.size = Vector2(1248, 42)
	quick_bar.add_theme_constant_override("separation", 8)
	sandbox_canvas.add_child(quick_bar)
	
	toggle_btn = Button.new()
	toggle_btn.text = "✕ CLOSE [TAB]"
	toggle_btn.custom_minimum_size = Vector2(140, 36)
	toggle_btn.add_theme_stylebox_override("normal", UI.style(Color("2d2218"), Color("ffce78")))
	toggle_btn.pressed.connect(toggle_drawer)
	quick_bar.add_child(toggle_btn)
	
	var btn_10 := Button.new()
	btn_10.text = "▶ 1.0x"
	btn_10.pressed.connect(func(): set_time_scale(1.0); is_time_paused = false; Engine.time_scale = 1.0)
	quick_bar.add_child(btn_10)
	
	var btn_025 := Button.new()
	btn_025.text = "⏯ 0.25x"
	btn_025.pressed.connect(func(): set_time_scale(0.25); is_time_paused = false; Engine.time_scale = 0.25)
	quick_bar.add_child(btn_025)
	
	var btn_01 := Button.new()
	btn_01.text = "🔍 0.1x"
	btn_01.pressed.connect(func(): set_time_scale(0.10); is_time_paused = false; Engine.time_scale = 0.10)
	quick_bar.add_child(btn_01)
	
	var btn_pause := Button.new()
	btn_pause.text = "⏸ Pause"
	btn_pause.pressed.connect(toggle_pause_time)
	quick_bar.add_child(btn_pause)
	
	var btn_step := Button.new()
	btn_step.text = "⏭ Step"
	btn_step.pressed.connect(step_frame)
	quick_bar.add_child(btn_step)
	
	var btn_dummy := Button.new()
	btn_dummy.text = "🎯 Target Dummy"
	btn_dummy.add_theme_color_override("font_color", Color("ffe080"))
	btn_dummy.pressed.connect(func(): spawn_custom_enemy("target_dummy", 1, "in_front"))
	quick_bar.add_child(btn_dummy)
	
	var btn_clear := Button.new()
	btn_clear.text = "🧹 Clear Foes"
	btn_clear.pressed.connect(clear_all_enemies)
	quick_bar.add_child(btn_clear)
	
	var btn_heal := Button.new()
	btn_heal.text = "💚 Heal"
	btn_heal.pressed.connect(func(): health = maximum_health; _show_toast("Hull Fully Restored"))
	quick_bar.add_child(btn_heal)
	
	var god_chk := CheckBox.new()
	god_chk.text = "🛡 God Mode"
	god_chk.toggled.connect(func(v): god_mode = v; _show_toast("God Mode: " + ("ON" if v else "OFF")))
	quick_bar.add_child(god_chk)
	
	# Spacer
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_bar.add_child(spacer)
	
	telemetry_label = Label.new()
	telemetry_label.text = "FPS: 60 | SPD: 1.00x | DPS: 0.0"
	telemetry_label.add_theme_font_size_override("font_size", 14)
	telemetry_label.add_theme_color_override("font_color", Color("ffd080"))
	quick_bar.add_child(telemetry_label)
	
	# Toast Notification Label
	toast_label = Label.new()
	toast_label.position = Vector2(400, 60)
	toast_label.size = Vector2(480, 32)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 15)
	toast_label.add_theme_color_override("font_color", Color("73f7e4"))
	toast_label.add_theme_stylebox_override("normal", UI.style(Color(0.05, 0.05, 0.05, 0.85), Color("73f7e4")))
	toast_label.hide()
	sandbox_canvas.add_child(toast_label)
	
	# Main Drawer Window
	drawer_panel = PanelContainer.new()
	drawer_panel.position = Vector2(16, 62)
	drawer_panel.size = Vector2(560, 640)
	var drawer_style := StyleBoxFlat.new()
	drawer_style.bg_color = Color(0.08, 0.07, 0.06, 0.95)
	drawer_style.border_color = Color("b67e39")
	drawer_style.set_border_width_all(2)
	drawer_style.set_corner_radius_all(10)
	drawer_style.set_content_margin_all(14)
	drawer_panel.add_theme_stylebox_override("panel", drawer_style)
	sandbox_canvas.add_child(drawer_panel)
	
	var main_vbox := VBoxContainer.new()
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 8)
	drawer_panel.add_child(main_vbox)
	
	# Drawer Header
	var header_hbox := HBoxContainer.new()
	var title_lbl := Label.new()
	title_lbl.text = "⚙ COMBAT & VISUAL TEST SANDBOX"
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color("ffce78"))
	header_hbox.add_child(title_lbl)
	
	var h_spacer := Control.new()
	h_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(h_spacer)
	
	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.pressed.connect(toggle_drawer)
	header_hbox.add_child(close_btn)
	main_vbox.add_child(header_hbox)
	
	# TabContainer for all categories
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(tabs)
	
	_build_tab_biome_room(tabs)
	_build_tab_enemies(tabs)
	_build_tab_robot(tabs)
	_build_tab_elements(tabs)
	_build_tab_cards(tabs)
	_build_tab_skills(tabs)
	_build_tab_visuals(tabs)

# --- TAB 1: Biome & Room ---
func _build_tab_biome_room(tabs: TabContainer) -> void:
	var tab := VBoxContainer.new()
	tab.name = "🌍 Biome & Room"
	tab.add_theme_constant_override("separation", 10)
	tabs.add_child(tab)
	
	# Biome Selection
	var b_hbox := HBoxContainer.new()
	var b_lbl := Label.new()
	b_lbl.text = "Select Biome:"
	b_lbl.custom_minimum_size = Vector2(110, 0)
	b_hbox.add_child(b_lbl)
	
	biome_option = OptionButton.new()
	biome_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in BIOME_KEYS:
		biome_option.add_item(BIOME_NAMES[key])
	biome_option.selected = BIOME_KEYS.find(current_biome)
	biome_option.item_selected.connect(func(idx): select_biome(BIOME_KEYS[idx]))
	b_hbox.add_child(biome_option)
	tab.add_child(b_hbox)
	
	# Room Selection
	var r_hbox := HBoxContainer.new()
	var r_lbl := Label.new()
	r_lbl.text = "Select Room:"
	r_lbl.custom_minimum_size = Vector2(110, 0)
	r_hbox.add_child(r_lbl)
	
	room_option = OptionButton.new()
	room_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_populate_room_dropdown()
	room_option.item_selected.connect(load_sandbox_room)
	r_hbox.add_child(room_option)
	tab.add_child(r_hbox)
	
	# Room Navigation & Rebuild buttons
	var nav_hbox := HBoxContainer.new()
	var prev_btn := Button.new()
	prev_btn.text = "◀ Prev Room"
	prev_btn.pressed.connect(func(): load_sandbox_room(current_room_idx - 1))
	nav_hbox.add_child(prev_btn)
	
	var next_btn := Button.new()
	next_btn.text = "Next Room ▶"
	next_btn.pressed.connect(func(): load_sandbox_room(current_room_idx + 1))
	nav_hbox.add_child(next_btn)
	
	var rebuild_btn := Button.new()
	rebuild_btn.text = "🔨 Rebuild Chamber"
	rebuild_btn.pressed.connect(func(): load_sandbox_room(current_room_idx))
	nav_hbox.add_child(rebuild_btn)
	tab.add_child(nav_hbox)
	
	# Room Details Panel
	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", UI.style(Color("16120e"), Color("5c4021")))
	room_info_label = Label.new()
	room_info_label.text = "Loading room metadata..."
	room_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_panel.add_child(room_info_label)
	tab.add_child(info_panel)
	
	# Toggles
	var hazards_chk := CheckBox.new()
	hazards_chk.text = "Environmental Hazards & Traps Enabled"
	hazards_chk.button_pressed = room_hazards_enabled
	hazards_chk.toggled.connect(func(v):
		room_hazards_enabled = v
		if is_instance_valid(room):
			room.set("hazards_enabled", v)
		_show_toast("Hazards: " + ("ON" if v else "OFF"))
	)
	tab.add_child(hazards_chk)
	
	var autospawn_chk := CheckBox.new()
	autospawn_chk.text = "Auto-spawn Room Waves on Load"
	autospawn_chk.button_pressed = auto_spawn_waves
	autospawn_chk.toggled.connect(func(v): auto_spawn_waves = v)
	tab.add_child(autospawn_chk)

func _populate_room_dropdown() -> void:
	if not is_instance_valid(room_option):
		return
	room_option.clear()
	for i in range(all_biome_rooms.size()):
		var r = all_biome_rooms[i]
		var r_id: String = str(r.get("id", "rm_%02d" % (i+1)))
		var r_name: String = str(r.get("name", "Chamber"))
		var r_size: String = str(r.get("size", "med"))
		var motif: String = str(r.get("geometry", {}).get("motif", ""))
		room_option.add_item("#%02d: [%s] %s (%s) %s" % [i+1, r_id, r_name, r_size, motif])
	room_option.selected = current_room_idx

# --- TAB 2: Enemies ---
func _build_tab_enemies(tabs: TabContainer) -> void:
	var tab := VBoxContainer.new()
	tab.name = "👾 Enemies"
	tab.add_theme_constant_override("separation", 8)
	tabs.add_child(tab)
	
	# Category
	var cat_hbox := HBoxContainer.new()
	var cat_lbl := Label.new()
	cat_lbl.text = "Category:"
	cat_lbl.custom_minimum_size = Vector2(90, 0)
	cat_hbox.add_child(cat_lbl)
	
	enemy_category_option = OptionButton.new()
	enemy_category_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_category_option.add_item("Current Biome Industrial Enemies")
	enemy_category_option.add_item("All 33 Industrial Enemies")
	enemy_category_option.add_item("4 Biome Bosses")
	enemy_category_option.add_item("Generic Enemies & Dummy")
	enemy_category_option.item_selected.connect(func(_idx): _populate_enemy_picker())
	cat_hbox.add_child(enemy_category_option)
	tab.add_child(cat_hbox)
	
	# Enemy Picker
	var p_hbox := HBoxContainer.new()
	var p_lbl := Label.new()
	p_lbl.text = "Enemy:"
	p_lbl.custom_minimum_size = Vector2(90, 0)
	p_hbox.add_child(p_lbl)
	
	enemy_picker_option = OptionButton.new()
	enemy_picker_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_populate_enemy_picker()
	p_hbox.add_child(enemy_picker_option)
	tab.add_child(p_hbox)
	
	# Spawn Count & Location
	var count_loc_hbox := HBoxContainer.new()
	var count_lbl := Label.new()
	count_lbl.text = "Count:"
	count_loc_hbox.add_child(count_lbl)
	
	count_spinbox = SpinBox.new()
	count_spinbox.min_value = 1
	count_spinbox.max_value = 8
	count_spinbox.value = 1
	count_spinbox.value_changed.connect(func(v): spawn_count = int(v))
	count_loc_hbox.add_child(count_spinbox)
	
	var loc_lbl := Label.new()
	loc_lbl.text = "  Location:"
	count_loc_hbox.add_child(loc_lbl)
	
	var loc_option := OptionButton.new()
	loc_option.add_item("In Front of Player")
	loc_option.add_item("Room Safe Point")
	loc_option.add_item("Mouse Cursor")
	loc_option.item_selected.connect(func(idx):
		match idx:
			0: spawn_loc_mode = "in_front"
			1: spawn_loc_mode = "safe_point"
			2: spawn_loc_mode = "cursor"
	)
	count_loc_hbox.add_child(loc_option)
	tab.add_child(count_loc_hbox)
	
	# Spawn Action Buttons
	var spawn_actions := HBoxContainer.new()
	var spawn_btn := Button.new()
	spawn_btn.text = "⚔ Spawn Selected"
	spawn_btn.add_theme_color_override("font_color", Color("ffd080"))
	spawn_btn.pressed.connect(func(): spawn_custom_enemy(current_enemy_id, spawn_count, spawn_loc_mode))
	spawn_actions.add_child(spawn_btn)
	
	var wave_btn := Button.new()
	wave_btn.text = "🌊 Spawn Room Wave"
	wave_btn.pressed.connect(func(): super._spawn_wave(); _apply_ai_to_all_enemies())
	spawn_actions.add_child(wave_btn)
	
	var kill_btn := Button.new()
	kill_btn.text = "💥 Kill All"
	kill_btn.pressed.connect(kill_all_enemies)
	spawn_actions.add_child(kill_btn)
	tab.add_child(spawn_actions)
	
	# AI Behavior Toggles
	var ai_passive_chk := CheckBox.new()
	ai_passive_chk.text = "Passive AI Mode (Enemies idle & do not attack - ideal for visual inspection)"
	ai_passive_chk.button_pressed = passive_ai_enabled
	ai_passive_chk.toggled.connect(func(v):
		passive_ai_enabled = v
		_apply_ai_to_all_enemies()
		_show_toast("Passive Training AI: " + ("ON" if v else "OFF"))
	)
	tab.add_child(ai_passive_chk)
	
	var invul_chk := CheckBox.new()
	invul_chk.text = "Invulnerable Enemies (Enemies survive with min 100 HP for endless combos)"
	invul_chk.button_pressed = invulnerable_enemies
	invul_chk.toggled.connect(func(v): invulnerable_enemies = v)
	tab.add_child(invul_chk)
	
	# Active Enemy Live Status List
	var stat_hdr := Label.new()
	stat_hdr.text = "Active Enemies in Arena & Status Procs:"
	stat_hdr.add_theme_font_size_override("font_size", 13)
	stat_hdr.add_theme_color_override("font_color", Color("ffce78"))
	tab.add_child(stat_hdr)
	
	enemy_status_label = Label.new()
	enemy_status_label.text = "No active enemies."
	enemy_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tab.add_child(enemy_status_label)

func _populate_enemy_picker() -> void:
	if not is_instance_valid(enemy_picker_option):
		return
	enemy_picker_option.clear()
	var cat_idx := enemy_category_option.selected if is_instance_valid(enemy_category_option) else 0
	
	var list: Array[Dictionary] = []
	match cat_idx:
		0: # Current Biome
			for foe in INDUSTRIAL_CATALOG:
				if foe.biome == current_biome:
					list.append(foe)
		1: # All 33
			list = INDUSTRIAL_CATALOG
		2: # Bosses
			list = BOSS_CATALOG
		3: # Generics
			list = [{"id": "target_dummy", "name": "Target Dummy (10,000 HP)", "size": "Special"}]
			list.append_array(GENERIC_CATALOG)
	
	for foe in list:
		var txt: String = "%s (%s)" % [foe.name, foe.get("size", foe.get("biome", ""))]
		enemy_picker_option.add_item(txt)
	
	if not list.is_empty():
		enemy_picker_option.selected = 0
		current_enemy_id = list[0].id
	
	if enemy_picker_option.item_selected.is_connected(_on_enemy_picker_selected):
		enemy_picker_option.item_selected.disconnect(_on_enemy_picker_selected)
	enemy_picker_option.item_selected.connect(_on_enemy_picker_selected.bind(list))

func _on_enemy_picker_selected(idx: int, list: Array[Dictionary]) -> void:
	if idx >= 0 and idx < list.size():
		current_enemy_id = list[idx].id

# --- TAB 3: Robot & Player ---
func _build_tab_robot(tabs: TabContainer) -> void:
	var tab := VBoxContainer.new()
	tab.name = "🤖 Robot & Stats"
	tab.add_theme_constant_override("separation", 10)
	tabs.add_child(tab)
	
	var r_hbox := HBoxContainer.new()
	var r_lbl := Label.new()
	r_lbl.text = "Robot Chassis:"
	r_lbl.custom_minimum_size = Vector2(110, 0)
	r_hbox.add_child(r_lbl)
	
	robot_option = OptionButton.new()
	robot_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	robot_option.add_item("Medium Robot (Standard / Balanced: 50 HP, 265 spd, 1.0x dmg)")
	robot_option.add_item("Light Robot (Speed & Crit: 30 HP, 331 spd, 0.7x dmg, 6.0x backstab)")
	robot_option.add_item("Heavy Robot (Juggernaut: 75 HP, 185 spd, 1.3x dmg)")
	robot_option.selected = ["medium", "light", "heavy"].find(config.robot_type)
	robot_option.item_selected.connect(func(idx):
		match idx:
			0: set_robot_type("medium")
			1: set_robot_type("light")
			2: set_robot_type("heavy")
	)
	r_hbox.add_child(robot_option)
	tab.add_child(r_hbox)
	
	# Stats Readout
	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", UI.style(Color("16120e"), Color("5c4021")))
	robot_stats_label = Label.new()
	stats_panel.add_child(robot_stats_label)
	tab.add_child(stats_panel)
	_update_robot_stats_ui()
	
	# Cheats & Sandbox Powers
	var cheats_title := Label.new()
	cheats_title.text = "Player Sandbox Toggles & Cheats:"
	cheats_title.add_theme_font_size_override("font_size", 13)
	cheats_title.add_theme_color_override("font_color", Color("ffce78"))
	tab.add_child(cheats_title)
	
	var god_box := CheckBox.new()
	god_box.text = "God Mode (Player takes 0 damage)"
	god_box.button_pressed = god_mode
	god_box.toggled.connect(func(v): god_mode = v)
	tab.add_child(god_box)
	
	var dash_box := CheckBox.new()
	dash_box.text = "Infinite Dash (0s cooldown between dashes)"
	dash_box.button_pressed = infinite_dash
	dash_box.toggled.connect(func(v): infinite_dash = v)
	tab.add_child(dash_box)
	
	var energy_box := CheckBox.new()
	energy_box.text = "Infinite Energy (100% Core Power ready)"
	energy_box.button_pressed = infinite_energy
	energy_box.toggled.connect(func(v): infinite_energy = v)
	tab.add_child(energy_box)
	
	var cd_box := CheckBox.new()
	cd_box.text = "Instant Attack Cooldowns (Rapid strikes)"
	cd_box.button_pressed = instant_cooldowns
	cd_box.toggled.connect(func(v): instant_cooldowns = v)
	tab.add_child(cd_box)

# --- TAB 4: Elements & Cores ---
func _build_tab_elements(tabs: TabContainer) -> void:
	var tab := VBoxContainer.new()
	tab.name = "⚡ Elements"
	tab.add_theme_constant_override("separation", 10)
	tabs.add_child(tab)
	
	var title_lbl := Label.new()
	title_lbl.text = "Active Core Elements (Power of Two / Power of Three):"
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", Color("ffce78"))
	tab.add_child(title_lbl)
	
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	
	var elem_display := {
		"fire": "🔥 Fire (Burn DoT, Explosions)",
		"lightning": "⚡ Lightning (Chain, Burst)",
		"water": "💧 Water (Wet Status, Rust)",
		"ice": "❄ Ice (Frost, Freeze, Shatter)",
		"wind": "🌪 Wind (Knockback, Wall-Stun)",
		"earth": "🪨 Earth (Rock Projectiles, Armor)",
		"toxin": "☣ Toxin (Poison DoT, Caustic)"
	}
	
	for elem in ALL_ELEMENTS:
		var chk := CheckBox.new()
		chk.text = elem_display[elem]
		chk.button_pressed = config.core_elements.has(elem)
		chk.toggled.connect(func(v): toggle_core_element(elem, v))
		grid.add_child(chk)
		core_elem_checkboxes[elem] = chk
	tab.add_child(grid)
	
	# Primary attack override
	var pri_hbox := HBoxContainer.new()
	var pri_lbl := Label.new()
	pri_lbl.text = "Attack Slash Color / VFX:"
	pri_lbl.custom_minimum_size = Vector2(170, 0)
	pri_hbox.add_child(pri_lbl)
	
	primary_elem_option = OptionButton.new()
	primary_elem_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	primary_elem_option.add_item("Auto (Determined by equipped cards)")
	for elem in ALL_ELEMENTS:
		primary_elem_option.add_item(elem.capitalize())
	primary_elem_option.add_item("Regular / Physical Cyan")
	primary_elem_option.item_selected.connect(func(idx):
		if idx == 0:
			forced_primary_element = "auto"
		elif idx <= ALL_ELEMENTS.size():
			forced_primary_element = ALL_ELEMENTS[idx - 1]
		else:
			forced_primary_element = "regular"
		player.queue_redraw()
		_show_toast("Attack VFX Element: " + forced_primary_element.to_upper())
	)
	pri_hbox.add_child(primary_elem_option)
	tab.add_child(pri_hbox)

# --- TAB 5: Cards & Builds ---
func _build_tab_cards(tabs: TabContainer) -> void:
	var tab := VBoxContainer.new()
	tab.name = "🃏 Cards"
	tab.add_theme_constant_override("separation", 6)
	tabs.add_child(tab)
	
	# Presets
	var preset_lbl := Label.new()
	preset_lbl.text = "Quick Elemental Build Presets:"
	preset_lbl.add_theme_font_size_override("font_size", 12)
	preset_lbl.add_theme_color_override("font_color", Color("ffce78"))
	tab.add_child(preset_lbl)
	
	var preset_grid := GridContainer.new()
	preset_grid.columns = 4
	preset_grid.add_theme_constant_override("h_separation", 6)
	preset_grid.add_theme_constant_override("v_separation", 4)
	
	var presets := [
		["🔥 Fire", "fire"], ["⚡ Lightning", "lightning"], ["❄ Ice", "ice"], ["🌪 Wind", "wind"],
		["🪨 Earth", "earth"], ["💧 Water", "water"], ["☣ Toxin", "toxin"], ["🗡 Weapons", "weapons"],
		["✨ God Build", "god"], ["❌ Clear", "clear"]
	]
	for p in presets:
		var btn := Button.new()
		btn.text = p[0]
		btn.pressed.connect(func(): apply_card_preset(p[1]))
		preset_grid.add_child(btn)
	tab.add_child(preset_grid)
	
	# Filter Row
	var filter_hbox := HBoxContainer.new()
	var filter_lbl := Label.new()
	filter_lbl.text = "Filter by Element:"
	filter_hbox.add_child(filter_lbl)
	
	var card_filter_opt := OptionButton.new()
	card_filter_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_filter_opt.add_item("Show All Cards (83 Cards)")
	card_filter_opt.add_item("⚡ Lightning Cards (11)")
	card_filter_opt.add_item("🔥 Fire Cards (11)")
	card_filter_opt.add_item("❄ Ice Cards (11)")
	card_filter_opt.add_item("🌪 Wind Cards (11)")
	card_filter_opt.add_item("🪨 Earth Cards (11)")
	card_filter_opt.add_item("💧 Water Cards (11)")
	card_filter_opt.add_item("☣ Toxin Cards (11)")
	card_filter_opt.add_item("🗡 Weapon Cards (6)")
	filter_hbox.add_child(card_filter_opt)
	tab.add_child(filter_hbox)

	# Scrollable Card List
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 330)
	
	var card_list := VBoxContainer.new()
	card_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card_list)
	tab.add_child(scroll)
	
	var card_item_nodes: Dictionary = {}
	
	# Add all 77 elemental cards + 6 weapon cards
	for cid in ElementalCardsClass.CARDS.keys():
		var c: Dictionary = ElementalCardsClass.CARDS[cid]
		var chk := CheckBox.new()
		chk.text = "[%s] %s (%s)" % [str(c.rarity).to_upper(), c.name, c.element.capitalize()]
		chk.tooltip_text = str(c.description)
		chk.button_pressed = player_cards.has(cid)
		chk.toggled.connect(func(v): toggle_card(cid, v))
		card_list.add_child(chk)
		card_checkboxes[cid] = chk
		card_item_nodes[cid] = {"node": chk, "category": c.element}
	
	# Weapon cards
	for wc in WEAPON_CARDS:
		var w_id: String = str(wc.id)
		var chk := CheckBox.new()
		chk.text = "[%s] %s (Weapon)" % [str(wc.rarity).to_upper(), wc.name]
		chk.tooltip_text = str(wc.description)
		chk.button_pressed = player_cards.has(w_id)
		chk.toggled.connect(func(v): toggle_card(w_id, v))
		card_list.add_child(chk)
		card_checkboxes[w_id] = chk
		card_item_nodes[w_id] = {"node": chk, "category": "weapons"}

	card_filter_opt.item_selected.connect(func(idx):
		var target_cat := ""
		match idx:
			1: target_cat = "lightning"
			2: target_cat = "fire"
			3: target_cat = "ice"
			4: target_cat = "wind"
			5: target_cat = "earth"
			6: target_cat = "water"
			7: target_cat = "toxin"
			8: target_cat = "weapons"
		for cid in card_item_nodes:
			var info: Dictionary = card_item_nodes[cid]
			info.node.visible = (target_cat.is_empty() or info.category == target_cat)
	)

# --- TAB 6: Skill Tree ---
func _build_tab_skills(tabs: TabContainer) -> void:
	var tab := VBoxContainer.new()
	tab.name = "🌳 Skills"
	tab.add_theme_constant_override("separation", 6)
	tabs.add_child(tab)
	
	var btn_hbox := HBoxContainer.new()
	var unlock_all_btn := Button.new()
	unlock_all_btn.text = "🌟 Unlock All Skills"
	unlock_all_btn.pressed.connect(unlock_all_skills)
	btn_hbox.add_child(unlock_all_btn)
	
	var reset_skills_btn := Button.new()
	reset_skills_btn.text = "🌱 Reset to Base (Awakened)"
	reset_skills_btn.pressed.connect(reset_skills_to_base)
	btn_hbox.add_child(reset_skills_btn)
	tab.add_child(btn_hbox)
	
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 390)
	
	var skill_list := VBoxContainer.new()
	skill_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(skill_list)
	tab.add_child(scroll)
	
	for sid in CoreProgression.SKILLS.keys():
		var s: Dictionary = CoreProgression.SKILLS[sid]
		var chk := CheckBox.new()
		chk.text = "%s (%s)" % [s.name, sid]
		chk.tooltip_text = str(s.description)
		chk.button_pressed = progression.unlocked_skills.has(sid)
		chk.toggled.connect(func(v): toggle_skill_node(sid, v))
		skill_list.add_child(chk)
		skill_checkboxes[sid] = chk

# --- TAB 7: Visuals & Tools ---
func _build_tab_visuals(tabs: TabContainer) -> void:
	var tab := VBoxContainer.new()
	tab.name = "👁 Visuals & Telemetry"
	tab.add_theme_constant_override("separation", 10)
	tabs.add_child(tab)
	
	# Time Scale Slider
	var t_hbox := HBoxContainer.new()
	time_scale_label = Label.new()
	time_scale_label.text = "Engine Speed: 1.00x"
	time_scale_label.custom_minimum_size = Vector2(160, 0)
	t_hbox.add_child(time_scale_label)
	
	time_scale_slider = HSlider.new()
	time_scale_slider.min_value = 0.05
	time_scale_slider.max_value = 2.0
	time_scale_slider.step = 0.05
	time_scale_slider.value = 1.0
	time_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_scale_slider.value_changed.connect(set_time_scale)
	t_hbox.add_child(time_scale_slider)
	tab.add_child(t_hbox)
	
	# Camera Zoom Slider
	var z_hbox := HBoxContainer.new()
	var z_lbl := Label.new()
	z_lbl.text = "Camera Zoom:"
	z_lbl.custom_minimum_size = Vector2(160, 0)
	z_hbox.add_child(z_lbl)
	
	zoom_slider = HSlider.new()
	zoom_slider.min_value = 0.4
	zoom_slider.max_value = 1.8
	zoom_slider.step = 0.05
	zoom_slider.value = 0.82
	zoom_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom_slider.value_changed.connect(func(v): camera_zoom_factor = v)
	z_hbox.add_child(zoom_slider)
	
	var rst_zoom := Button.new()
	rst_zoom.text = "Reset"
	rst_zoom.pressed.connect(func(): camera_zoom_factor = 0.82; zoom_slider.value = 0.82)
	z_hbox.add_child(rst_zoom)
	tab.add_child(z_hbox)
	
	# Collision & Screen Shake
	var debug_chk := CheckBox.new()
	debug_chk.text = "Show Collision & Room Boundaries (F3 Debug)"
	debug_chk.button_pressed = debug_enabled
	debug_chk.toggled.connect(func(v):
		debug_enabled = v
		if is_instance_valid(room):
			room.set("debug_enabled", v)
	)
	tab.add_child(debug_chk)
	
	# Telemetry readout card
	var tele_card := PanelContainer.new()
	tele_card.add_theme_stylebox_override("panel", UI.style(Color("13100c"), Color("b67e39")))
	telemetry_rich_label = RichTextLabel.new()
	telemetry_rich_label.bbcode_enabled = true
	telemetry_rich_label.custom_minimum_size = Vector2(0, 150)
	telemetry_rich_label.text = "Telemetry loading..."
	tele_card.add_child(telemetry_rich_label)
	tab.add_child(tele_card)

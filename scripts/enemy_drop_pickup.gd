class_name EnemyDropPickup
extends Node2D

## World pickup rendering a salvaged 3D GLB body part or weapon dropped on enemy explosion.

const PACK_DIR := "res://characters/enemies/iron_enemy_drop_models/"
const MANIFEST_PATH := PACK_DIR + "manifest.json"
const SHINE := preload("res://scripts/hades_shine.gd")
const DROP_VISUAL_SCALE := 1.5
const DROP_VIEWPORT_SIZE := 192
static var drop_catalog: Array[Dictionary] = []
static var by_enemy_id: Dictionary = {}
static var catalog_loaded := false

var drop_info: Dictionary = {}
var category := "equipment"
var settle_timer := 0.35
var bob_clock := 0.0
var collected := false
var pivot_3d: Node3D
var viewport: SubViewport
var sprite: Sprite2D

static func _ensure_catalog() -> void:
	if catalog_loaded:
		return
	catalog_loaded = true
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not (parsed is Dictionary):
		return
	for entry in parsed.get("assets", []):
		if not (entry is Dictionary):
			continue
		var rel_file := str(entry.get("file", ""))
		if rel_file.is_empty():
			continue
		var full_path := PACK_DIR + rel_file
		if not FileAccess.file_exists(full_path):
			continue
		var item: Dictionary = entry.duplicate(true)
		item["path"] = full_path
		drop_catalog.append(item)
		var eid := int(entry.get("source_enemy_id", 0))
		if not by_enemy_id.has(eid):
			by_enemy_id[eid] = []
		by_enemy_id[eid].append(item)

static func pick_drop_for_enemy(enemy_model_id: int, rng: RandomNumberGenerator) -> Dictionary:
	_ensure_catalog()
	if drop_catalog.is_empty():
		return {}
	var pool: Array = by_enemy_id.get(enemy_model_id, [])
	if pool.is_empty():
		pool = drop_catalog
	var idx := rng.randi_range(0, pool.size() - 1) if rng != null else randi_range(0, pool.size() - 1)
	return pool[idx]

func setup(info: Dictionary, scatter_offset := Vector2.ZERO) -> void:
	drop_info = info.duplicate(true)
	category = str(info.get("category", "equipment"))
	z_index = 2
	var glb_path := str(info.get("path", ""))
	if not glb_path.is_empty() and ResourceLoader.exists(glb_path):
		viewport = SubViewport.new()
		viewport.size = Vector2i(DROP_VIEWPORT_SIZE, DROP_VIEWPORT_SIZE)
		viewport.transparent_bg = true
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		add_child(viewport)
		var world := Node3D.new()
		viewport.add_child(world)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0, 0, 0, 0)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color("d8e6f5")
		env.environment.ambient_light_energy = 1.15
		world.add_child(env)
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-48, 30, 0)
		light.light_energy = 1.2
		world.add_child(light)
		var cam := Camera3D.new()
		cam.position = Vector3(0, 0.85, 2.2)
		cam.look_at_from_position(cam.position, Vector3.ZERO, Vector3.UP)
		world.add_child(cam)
		pivot_3d = Node3D.new()
		world.add_child(pivot_3d)
		var scene_res := load(glb_path) as PackedScene
		if scene_res != null:
			var mesh_root := scene_res.instantiate()
			pivot_3d.add_child(mesh_root)
			var bounds := AABB()
			var first := true
			for mesh in mesh_root.find_children("*", "MeshInstance3D", true, false):
				var box: AABB = mesh.global_transform * mesh.get_aabb()
				bounds = box if first else bounds.merge(box)
				first = false
			var max_dim := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
			var norm_scale := 1.15 / maxf(max_dim, 0.01)
			mesh_root.scale *= norm_scale
			mesh_root.position = -bounds.get_center() * norm_scale
		sprite = Sprite2D.new()
		sprite.texture = viewport.get_texture()
		sprite.position = Vector2(0, -28)
		sprite.scale = Vector2(DROP_VISUAL_SCALE, DROP_VISUAL_SCALE)
		add_child(sprite)
	if scatter_offset.length_squared() > 1.0:
		var tw := create_tween()
		tw.tween_property(self, "position", position + scatter_offset, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

func _process(delta: float) -> void:
	settle_timer = maxf(0.0, settle_timer - delta)
	bob_clock += delta
	if is_instance_valid(pivot_3d):
		pivot_3d.rotation.y += delta * 2.2
	if is_instance_valid(sprite):
		sprite.position.y = -28.0 + sin(bob_clock * 4.2) * 5.0
	queue_redraw()

func _draw() -> void:
	var is_weapon := category in ["equipment", "armed_arms"]
	var shine_col := Color("ffd058") if is_weapon else Color("73f7e4")
	SHINE.draw_shine(self, Vector2.ZERO, bob_clock, shine_col, 1.2, 1.35, true)

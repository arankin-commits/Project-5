extends Node2D
## Live GLB rendering inside the existing 2D collision and sorting system.
static var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/model_visuals.json"))
var actor: CharacterBody2D
var source_sprite: Sprite2D
var viewport: SubViewport
var display: Sprite2D
var pivot: Node3D
var model: Node3D
var animator: AnimationPlayer
var clips: Dictionary = {}
var current_clip := ""
var model_id := 0
var is_player := false
var original_scale := Vector2.ONE
var visible_height := 95.0
var ground_drag := true
var reaction_time := 0.0
var reaction_clip := ""
var pose_time := 0.0
var rest_pose: Dictionary = {}
var track_targets: Dictionary = {}
var blend_from: Dictionary = {}
var blend_time := 1.0

func _ready() -> void:
	actor = get_parent()
	source_sprite = actor.visual
	original_scale = source_sprite.scale
	viewport = SubViewport.new()
	viewport.size = Vector2i(256,256)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	pivot = Node3D.new()
	world.add_child(pivot)
	var path: String = catalog.player
	if not is_player:
		var entry: Dictionary = catalog.enemy_models[str(model_id)]
		path = entry.path
		clips = entry.clips.duplicate()
		ground_drag = entry.ground_drag
	model = (load(path) as PackedScene).instantiate()
	pivot.add_child(model)
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var bounds := AABB()
	var first := true
	for mesh in meshes:
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	# Wide flying rigs need to fit by their footprint, not just torso height.
	var extent := maxf(bounds.size.y, maxf(bounds.size.x, bounds.size.z)*0.9)
	var factor := 2.0 / maxf(extent,0.01)
	model.scale *= factor
	model.position = Vector3(-bounds.get_center().x,-bounds.position.y,-bounds.get_center().z)*factor
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animator = players[0]
		# Component rigs contain rotated, non-uniformly scaled parts. Build
		# local TRS explicitly: the stock mixer applies these scale tracks
		# across parent axes, turning long limbs into horizontal strips.
		animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for part in model.find_children("*", "Node3D", true, false):
			rest_pose[part] = {"position":part.position,"rotation":part.basis.orthonormalized().get_rotation_quaternion(),"scale":part.scale}
		var animation_root := animator.get_node(animator.root_node)
		# Loop only locomotion/idle. Attack and reaction clips remain one-shots.
		for key in animator.get_animation_list():
			var animation := animator.get_animation(key)
			animation.loop_mode = Animation.LOOP_LINEAR if str(key) in ["Idle","Walk","Run","Slow_Flight","Fast_Flight","Energy_Recharge","Passive_Blade_Rotation"] else Animation.LOOP_NONE
			var targets: Array = []
			for index in animation.get_track_count():
				var track_path := animation.track_get_path(index)
				targets.append(animation_root.get_node_or_null(NodePath(track_path.get_concatenated_names())))
			track_targets[str(key)] = targets
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0,0,0,0)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("d6e1f0")
	environment.environment.ambient_light_energy = 0.7
	world.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45,-35,0)
	light.light_energy = 1.6
	world.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.8
	world.add_child(camera)
	camera.position = Vector3(0,4,6)
	camera.look_at(Vector3(0,1,0))
	camera.current = true
	display = Sprite2D.new()
	display.texture = viewport.get_texture()
	display.centered = false
	display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var size_factor := visible_height / (256.0*2.0/4.8)
	display.scale = Vector2.ONE*size_factor
	display.position = -camera.unproject_position(Vector3.ZERO)*size_factor
	add_child(display)
	source_sprite.hide()
	if is_player:
		actor.ranged_requested.connect(func(_origin, _direction, _shot):
			react("Energy_Cannon_Fire", animator.get_animation("Energy_Cannon_Fire").length))
		actor.damaged.connect(func(_amount, _attacker, _projectile):
			reaction_time = 0.35
			reaction_clip = "Stagger")
	play("Idle")

func react(clip: String, duration: float) -> void:
	reaction_clip = clip
	reaction_time = duration
	play(clip, true)

func play(clip: String, restart := false) -> void:
	if animator == null:
		return
	if not animator.has_animation(clip):
		clip = "Idle"
	if clip != current_clip or restart:
		blend_from.clear()
		for part in rest_pose:
			blend_from[part] = {"position":part.position,"rotation":part.basis.orthonormalized().get_rotation_quaternion(),"scale":part.scale}
		current_clip = clip
		pose_time = 0.0
		blend_time = 0.0
		advance_pose(0.0)

func advance_pose(delta: float) -> void:
	if animator == null or current_clip.is_empty():
		return
	var animation := animator.get_animation(current_clip)
	pose_time += delta
	blend_time = minf(1.0,blend_time+delta/0.06)
	var time := fmod(pose_time,animation.length) if animation.loop_mode == Animation.LOOP_LINEAR else minf(pose_time,animation.length)
	var pose: Dictionary = rest_pose.duplicate(true)
	for index in animation.get_track_count():
		var part = track_targets[current_clip][index]
		if part == null or not pose.has(part) or animation.track_get_key_count(index) == 0:
			continue
		match animation.track_get_type(index):
			Animation.TYPE_POSITION_3D:
				pose[part].position = animation.position_track_interpolate(index,time)
			Animation.TYPE_ROTATION_3D:
				pose[part].rotation = animation.rotation_track_interpolate(index,time)
			Animation.TYPE_SCALE_3D:
				pose[part].scale = animation.scale_track_interpolate(index,time)
			Animation.TYPE_BLEND_SHAPE:
				var path := animation.track_get_path(index)
				var shape_name := str(path.get_subname(path.get_subname_count()-1))
				var shape_index: int = part.find_blend_shape_by_name(shape_name)
				if shape_index >= 0:
					part.set_blend_shape_value(shape_index,animation.blend_shape_track_interpolate(index,time))
	for part in pose:
		var values: Dictionary = pose[part]
		var previous: Dictionary = blend_from.get(part,values)
		var rotation: Quaternion = previous.rotation.slerp(values.rotation,blend_time)
		var local_scale: Vector3 = previous.scale.lerp(values.scale,blend_time)
		var position_3d: Vector3 = previous.position.lerp(values.position,blend_time)
		part.transform = Transform3D(Basis(rotation)*Basis.from_scale(local_scale),position_3d)

func _process(delta: float) -> void:
	if not is_instance_valid(actor) or animator == null:
		return
	source_sprite.hide()
	var direction: Vector2 = actor.facing
	pivot.rotation.y = atan2(direction.x,direction.y*2.0)
	display.modulate = source_sprite.modulate
	# Preserve summon shrink effects while leaving the 3D model grounded.
	scale = source_sprite.scale / original_scale
	var clip := "Idle"
	reaction_time = maxf(0.0,reaction_time-delta)
	if is_player:
		var run := actor.get_parent().get_parent()
		if is_instance_valid(run) and run.get("state") == "result" and float(run.get("health")) <= 0:
			clip = "Shutdown"
		elif actor.manual_charging:
			clip = "Energy_Recharge"
		elif actor.dash_timer > 0:
			clip = "Dash"
		elif reaction_time > 0:
			clip = reaction_clip
		elif actor.attack_pose > 0:
			clip = "Energy_Cannon_Fire"
		elif actor.velocity.length_squared() > 25:
			clip = "Run" if actor.velocity.length() > actor.speed*1.1 else "Walk"
	else:
		if actor.dying or actor.is_dead:
			clip = "Shutdown"
		elif reaction_time > 0:
			clip = reaction_clip
		elif actor.is_in_knockback and ground_drag:
			clip = "Grapple_Drag" if actor.hooked else "Stagger"
		elif actor.wall_stun_timer > 0 or actor.state == "recover":
			clip = "Stagger"
		elif actor.state in ["windup","charge","ability"] or actor.release_timer > 0:
			var attacks: Array = []
			for key in clips:
				if key not in ["idle","walk","run","dash","stagger","shutdown","drag","slow","fast","retrieve"] and clips[key] not in ["Slow_Flight","Fast_Flight"]:
					attacks.append(clips[key])
			clip = str(attacks[posmod(actor.move_index,attacks.size())]) if not attacks.is_empty() else "Dash"
		elif actor.velocity.length_squared() > 25:
			clip = "Walk" if animator.has_animation("Walk") else "Slow_Flight"
	play(clip)
	advance_pose(delta)

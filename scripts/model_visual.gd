extends Node2D
## Live GLB rendering inside the existing 2D collision and sorting system.
static var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/model_visuals.json"))
var actor: CharacterBody2D
var source_sprite: Sprite2D
var viewport: SubViewport
var cast_shadow: Sprite2D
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
var reaction_speed := 1.0
var pose_time := 0.0
var rest_pose: Dictionary = {}
var track_targets: Dictionary = {}
var blend_from: Dictionary = {}
var blend_time := 1.0
var last_attack_generation := -1

func _ready() -> void:
	actor = get_parent()
	source_sprite = actor.visual
	original_scale = source_sprite.scale
	viewport = SubViewport.new()
	var render_size := 384
	viewport.size = Vector2i(render_size,render_size)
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
	if is_player:
		preload("res://scripts/vanguard_finish.gd").apply(meshes)
	else:
		preload("res://scripts/enemy_art_pass.gd").apply(model,model_id)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0,0,0,0)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("d6e1f0")
	environment.environment.ambient_light_energy = 0.7 if is_player else 0.42
	world.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45,-35,0)
	light.light_energy = 1.6
	if not is_player:
		light.light_color = Color("ffe4ba")
	world.add_child(light)
	if not is_player:
		var rim := DirectionalLight3D.new()
		rim.rotation_degrees = Vector3(-25,145,0)
		rim.light_color = Color("ff9b52")
		rim.light_energy = 0.65
		world.add_child(rim)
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
	# Mirror the rendered rig to match the blueprint's arm layout.
	# Reflecting the model itself also reverses its lighting normals.
	display.flip_h = is_player
	display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var size_factor := visible_height / (float(render_size)*2.0/4.8)
	display.scale = Vector2.ONE*size_factor
	display.position = -camera.unproject_position(Vector3.ZERO)*size_factor
	# Project the animated silhouette onto the courtyard plane at the feet.
	cast_shadow = Sprite2D.new()
	cast_shadow.texture = display.texture
	cast_shadow.centered = false
	cast_shadow.flip_h = display.flip_h
	cast_shadow.texture_filter = display.texture_filter
	cast_shadow.self_modulate = Color(0.12,0.065,0.13,0.53)
	cast_shadow.transform = Transform2D(Vector2(0.90,0.02),Vector2(-0.34,0.17),Vector2.ZERO) * display.transform
	add_child(cast_shadow)
	var contour := ShaderMaterial.new()
	contour.shader = preload("res://scripts/vanguard_outline.gdshader")
	display.material = contour
	add_child(display)
	source_sprite.hide()
	if is_player:
		actor.ranged_requested.connect(func(_origin, _direction, _shot):
			react("Energy_Cannon_Fire", animator.get_animation("Energy_Cannon_Fire").length))
		actor.damaged.connect(func(_amount, attacker, is_projectile):
			if not is_projectile and attacker != null and actor.dash_timer <= 0:
				var stagger_len := animator.get_animation("Stagger").length if animator.has_animation("Stagger") else 0.48
				react("Stagger", stagger_len))
	play("Idle")

func react(clip: String, duration: float) -> void:
	reaction_clip = clip
	reaction_time = duration
	reaction_speed = (animator.get_animation(clip).length / maxf(duration, 0.01)) if (clip == "Grapple_Launch_Retract" and animator != null and animator.has_animation(clip) and duration > 0.0) else 1.0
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

func advance_pose(delta: float, sample_time := -1.0) -> void:
	if animator == null or current_clip.is_empty():
		return
	var animation := animator.get_animation(current_clip)
	if sample_time >= 0.0:
		pose_time = sample_time
	else:
		pose_time += delta * (reaction_speed if reaction_time > 0.0 and current_clip == reaction_clip else 1.0)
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

func _enemy_attack_clip() -> String:
	var move: Dictionary = actor.current_move
	if move.has("animation_slot"):
		return clips[move.animation_slot]
	var kind := str(actor.get("attack_kind"))
	if kind in ["sidestep", "backstep", "regroup"]:
		return str(clips.get("dash", "Dash"))
	var combo_clip := str(clips.get("combo", ""))
	var bash_clip := str(clips.get("bash", ""))
	if kind == "supercharge" and not bash_clip.is_empty():
		return bash_clip
	if actor.state == "charge" or kind == "dash":
		for candidate in [bash_clip, combo_clip]:
			if not candidate.is_empty() and ("Dash" in candidate or "Dive" in candidate or "Lunge" in candidate or candidate == "Shield_Run"):
				return candidate
		return str(clips.get("dash", "Dash"))
	if kind == "guard" and not bash_clip.is_empty():
		return bash_clip
	if kind == "combo":
		if "Pike_Three" in bash_clip:
			return bash_clip
		return combo_clip if not combo_clip.is_empty() else bash_clip
	if kind == "cone" and not bash_clip.is_empty() and int(actor.move_index) > 0:
		if "Dash" not in bash_clip and bash_clip != "Arc_Drone_Supercharge":
			return bash_clip
	if not combo_clip.is_empty():
		return combo_clip
	if not bash_clip.is_empty():
		return bash_clip
	return str(clips.get("dash", "Dash"))

# The attack clock drives the baked weapon pose even when a tell is slowed or held.
func _attack_sample_time(move: Dictionary) -> float:
	var contact := float(move.contact_frame_seconds)
	if actor.state == "windup":
		var progress := clampf(1.0 - actor.windup / maxf(0.001, float(move.tell)), 0.0, 1.0)
		return lerpf(float(move.get("animation_start", 0.0)), contact, progress)
	var elapsed: float = actor.attack_elapsed
	var last_beat := 0.0
	var last_sample := contact
	for beat in move.get("animation_beats", []):
		var next_beat := float(beat[0])
		var next_sample := float(beat[1])
		if elapsed < next_beat:
			return lerpf(last_sample, next_sample, inverse_lerp(last_beat, next_beat, elapsed))
		last_beat = next_beat
		last_sample = next_sample
	return minf(last_sample + elapsed - last_beat, float(move.get("animation_end", INF)))

func _enemy_locomotion_clip() -> String:
	var speed_len: float = actor.velocity.length()
	var base_speed := float(actor.get("speed"))
	var fast_move: bool = speed_len >= 285.0 or (base_speed > 0.0 and speed_len > base_speed * 1.1)
	if fast_move:
		var run_clip := str(clips.get("run", ""))
		if not run_clip.is_empty() and animator.has_animation(run_clip):
			return run_clip
	var walk_clip := str(clips.get("walk", ""))
	if not walk_clip.is_empty() and animator.has_animation(walk_clip):
		return walk_clip
	return "Walk" if animator.has_animation("Walk") else "Slow_Flight"

func _process(delta: float) -> void:
	if not is_instance_valid(actor) or animator == null:
		return
	source_sprite.hide()
	var direction: Vector2 = actor.facing
	pivot.rotation.y = atan2(direction.x,direction.y*2.0)
	if is_player:
		pivot.rotation.y *= -1.0
	display.modulate = source_sprite.modulate
	cast_shadow.modulate.a = display.modulate.a
	# Preserve summon shrink effects while leaving the 3D model grounded.
	scale = source_sprite.scale / original_scale
	var clip := "Idle"
	var restart := false
	var sample_time := -1.0
	reaction_time = maxf(0.0,reaction_time-delta)
	if is_player:
		var parent := actor.get_parent()
		var run := parent.get_parent() if parent != null else null
		if is_instance_valid(run) and run.get("state") == "result" and float(run.get("health")) <= 0:
			clip = "Shutdown"
		elif actor.manual_charging:
			clip = "Energy_Recharge"
		elif actor.enemy_statuses.has("reel"):
			clip = "Grapple_Drag"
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
		elif float(actor.get("grapple_drag_timer") if actor.get("grapple_drag_timer") != null else 0.0) > 0.0:
			clip = "Grapple_Drag" if ground_drag else ("Slow_Flight" if animator.has_animation("Slow_Flight") else "Stagger")
		elif reaction_time > 0:
			clip = reaction_clip
		elif actor.is_in_knockback and ground_drag:
			clip = "Grapple_Drag" if actor.hooked else "Stagger"
		elif actor.wall_stun_timer > 0:
			clip = "Stagger"
		elif actor.state in ["windup","charge","ability"] or actor.release_timer > 0:
			clip = _enemy_attack_clip()
			if actor.current_move.has("contact_frame_seconds"):
				sample_time = _attack_sample_time(actor.current_move)
			var gen: int = int(actor.get("attack_generation"))
			if gen != last_attack_generation:
				last_attack_generation = gen
				restart = true
		elif model_id == 12 and animator.has_animation("Passive_Blade_Rotation"):
			clip = "Passive_Blade_Rotation"
		elif actor.velocity.length_squared() > 25:
			clip = _enemy_locomotion_clip()
	play(clip, restart)
	advance_pose(delta, sample_time)

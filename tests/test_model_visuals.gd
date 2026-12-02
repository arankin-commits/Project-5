extends SceneTree

var failures := 0
func _initialize() -> void:
	call_deferred("run_checks")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func run_checks() -> void:
	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage
	var backdrop := ColorRect.new()
	backdrop.size = Vector2(1280,720)
	backdrop.color = Color("242732")
	stage.add_child(backdrop)
	var designs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/industrial.json"))
	var visuals := preload("res://scripts/model_visual.gd")
	var used: Array = []
	var actors: Array = []
	for key in designs:
		var id: int = int(visuals.catalog.industrial_mapping[key])
		if used.has(id):
			continue
		used.append(id)
		var enemy = load("res://scripts/industrial_enemy.gd").new()
		enemy.design = designs[key]
		enemy.active = false
		stage.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.set_process(false)
		enemy.position = Vector2(100 + ((id-1)%6)*210,110+((id-1)/6)*115)
		enemy.facing = Vector2(0.3,1)
		actors.append(enemy)
		var view = enemy.get_node("ModelVisual")
		check(ResourceLoader.exists(visuals.catalog.enemy_models[str(id)].art_reference),"Missing supplied art reference")
		check(view.model.get_meta("reference_art_model",0) == id,"Enemy missing reference art pass")
		check(view.animator != null,"Missing animation player: %d" % id)
		for clip in view.clips.values():
			check(view.animator.has_animation(clip),"Missing clip %s on %d" % [clip,id])
			view.play(clip)
			var animation: Animation = view.animator.get_animation(clip)
			for fraction in [0.2,0.5,0.9]:
				view.pose_time = animation.length*fraction
				view.advance_pose(0.1)
				var sample: float = fmod(view.pose_time,animation.length) if animation.loop_mode == Animation.LOOP_LINEAR else minf(view.pose_time,animation.length)
				for track in animation.get_track_count():
					if animation.track_get_type(track) == Animation.TYPE_SCALE_3D:
						var expected: Vector3 = animation.scale_track_interpolate(track,sample)
						var part: Node3D = view.track_targets[clip][track]
						check(part.scale.abs().is_equal_approx(expected.abs()),"Scale axes distorted in %d / %s" % [id,clip])
		for move in enemy.moves:
			enemy.current_move = move
			enemy.attack_kind = move.kind
			enemy.state = "windup"
			enemy.windup = float(move.tell) * 0.5
			view._process(1.0)
			var clip_name: String = view.clips[move.animation_slot]
			var start := float(move.get("animation_start", 0.0))
			var contact := float(move.contact_frame_seconds)
			check(view.current_clip == clip_name and contact <= view.animator.get_animation(clip_name).length, "Invalid contact pose for " + str(move.name))
			check(is_equal_approx(view.pose_time, lerpf(start, contact, 0.5)), "Windup outran the attack clock for " + str(move.name))
			enemy.state = "ability"
			enemy.attack_elapsed = 0.0
			view._process(0.016)
			check(is_equal_approx(view.pose_time, contact), "Release missed the contact pose for " + str(move.name))
			for beat in move.get("animation_beats", []):
				enemy.attack_elapsed = beat[0]
				view._process(0.016)
				check(is_equal_approx(view.pose_time, beat[1]), "Follow-up missed its pose for " + str(move.name))
		enemy.state = "chase"
		view.play("Idle")
		view.advance_pose(0.1)
		check(view.ground_drag == view.animator.has_animation("Grapple_Drag"),"Flying/ground drag mismatch")
		var label := Label.new()
		label.text = "%02d %s" % [id,visuals.catalog.enemy_models[str(id)].name]
		label.position = enemy.position+Vector2(-85,4)
		label.add_theme_font_size_override("font_size",13)
		stage.add_child(label)
	check(used.size()==30,"Not all 30 models mapped to gameplay")
	var player = load("res://scripts/medium_robot.gd").new()
	stage.add_child(player)
	player.set_physics_process(false)
	player.position = Vector2(640,690)
	var view = player.get_node("ModelVisual")
	for clip in ["Idle","Walk","Run","Dash","Energy_Recharge","Energy_Cannon_Fire","Shutdown"]:
		check(view.animator.has_animation(clip),"Missing player clip " + clip)
	for i in 10:
		await process_frame
	if "--capture-models" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://reviews/model-roster.png")
	player.manual_charging = true
	view._process(0)
	check(view.current_clip == "Energy_Recharge","Recharge animation not routed")
	player.manual_charging = false
	player.dash_timer = 0.1
	view._process(0)
	check(view.current_clip == "Dash","Dash animation not routed")
	for actor in actors:
		actor.wall_stun_timer = 0.2
		actor.get_node("ModelVisual")._process(0)
		check(actor.get_node("ModelVisual").current_clip == "Stagger","Stagger animation not routed")
	stage.free()
	await process_frame
	print("MODEL_VISUAL_FAILURES=",failures)
	quit(failures)

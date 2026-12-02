extends SceneTree
var failures := 0

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage
	var bg := ColorRect.new()
	bg.size = Vector2(1280,720)
	bg.color = Color("252734")
	stage.add_child(bg)
	var actor = load("res://scripts/medium_robot.gd").new()
	stage.add_child(actor)
	actor.position = Vector2(640,490)
	actor.set_physics_process(false)
	var view = actor.get_node("ModelVisual")
	view.set_process(false)
	view.scale = Vector2.ONE * 3
	var mesh: Node3D = view.model.find_child("tube_009",true,false)
	for clip in ["Idle","Walk","Idle","Energy_Cannon_Fire","Idle","Energy_Recharge","Idle","Dash","Idle"]:
		view.play(clip)
		for i in 40:
			view.advance_pose(1.0/60.0)
			await process_frame
		# This limb is long only along its local Z axis. Parent-axis scaling
		# made its X axis ~21 times longer and created the reported stripes.
		if not is_equal_approx(mesh.basis.x.length(),1.0) or not is_equal_approx(mesh.basis.y.length(),1.0):
			failures += 1
			push_error("Distorted local scale after " + clip)
	if "--capture-poses" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://reviews/model-pose-transitions.png")
		for pose in [["Energy_Cannon_Fire",0.09,"robot-shooting"],["Grapple_Launch_Retract",0.28,"robot-grappling"]]:
			view.play(pose[0],true)
			view.advance_pose(pose[1])
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://reviews/"+pose[2]+".png")
	stage.free()
	await process_frame
	print("MODEL_POSE_FAILURES=",failures)
	quit(failures)

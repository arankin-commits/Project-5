extends SceneTree

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage
	var background := ColorRect.new()
	background.color = Color("352c30")
	background.size = Vector2(1280,720)
	stage.add_child(background)
	var angles := [0,45,90,135,180,225,270,315]
	for i in angles.size():
		var player = preload("res://scripts/medium_robot.gd").new()
		stage.add_child(player)
		player.set_physics_process(false)
		player.set_process(false)
		var view = player.get_node("ModelVisual")
		view.set_process(false)
		view.pivot.rotation.y = -deg_to_rad(angles[i])
		view.play("Walk")
		view.advance_pose(0.16)
		player.scale = Vector2.ONE * 2.65
		player.position = Vector2(160 + (i % 4) * 320, 300 + floori(i / 4.0) * 345)
		var label := Label.new()
		label.text = ["Front","Front quarter","Side","Rear quarter","Rear","Rear quarter","Side","Front quarter"][i]
		label.position = player.position + Vector2(-90,20)
		label.size.x = 180
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stage.add_child(label)
	for frame in 6:
		await process_frame
		await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png("res://reviews/vanguard-turnaround.png")
	stage.free()
	quit(error)

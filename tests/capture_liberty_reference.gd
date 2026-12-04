extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var ship = load("res://scenes/FlyingLibertyMainHall.tscn").instantiate()
	root.add_child(ship)
	await process_frame
	ship.overview = true
	ship.player.hide()
	for d in 4:
		ship.build_deck(d)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://reviews/liberty-reference-deck-%d.png" % (d+1))
	ship.queue_free()
	await process_frame
	quit()

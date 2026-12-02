extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	change_scene_to_file("res://scenes/ui/BootScreen.tscn")
	await scene_changed
	var boot = current_scene
	assert(boot.stage == 0)
	boot._next()
	assert(boot.stage == 1)
	boot._next()
	assert(boot.stage == 2 and boot.video.is_playing())
	await create_timer(1.0).timeout
	assert(boot.video.get_stream_position() > 0)
	boot._next()
	await scene_changed
	assert(current_scene.name == "StartScreen")
	print("BOOT_FLOW_OK")
	quit()

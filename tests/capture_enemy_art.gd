extends SceneTree
func _initialize() -> void:
	call_deferred("capture_all")
func capture_all() -> void:
	var catalog: Dictionary = preload("res://scripts/model_visual.gd").catalog
	var designs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/industrial.json"))
	for first in [1,6,11,16,21,26]:
		var stage := Node2D.new()
		root.add_child(stage)
		current_scene = stage
		var bg := ColorRect.new()
		bg.size = Vector2(1280,720)
		bg.color = Color("211e23")
		stage.add_child(bg)
		var art := TextureRect.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = load(catalog.enemy_models[str(first)].art_reference)
		atlas.region = Rect2(28,125,1625,350)
		art.texture = atlas
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.position = Vector2(15,45)
		art.size = Vector2(1250,270)
		stage.add_child(art)
		var heading := Label.new()
		heading.text = "SUPPLIED REFERENCE / ENEMIES %02d–%02d" % [first,first+4]
		heading.position = Vector2(24,10)
		stage.add_child(heading)
		var caption := Label.new()
		caption.text = "LIVE ANIMATED MODELS / REFERENCE ART PASS"
		caption.position = Vector2(24,340)
		stage.add_child(caption)
		for id in range(first,first+5):
			var key := ""
			for candidate in catalog.industrial_mapping:
				if int(catalog.industrial_mapping[candidate]) == id:
					key = candidate
					break
			var enemy = load("res://scripts/industrial_enemy.gd").new()
			enemy.design = designs[key]
			enemy.active = false
			stage.add_child(enemy)
			enemy.set_physics_process(false)
			enemy.set_process(false)
			enemy.position = Vector2(128+(id-first)*256,635)
			enemy.facing = Vector2(0.65,1)
			var view = enemy.get_node("ModelVisual")
			enemy.visual.scale *= 200.0 / view.visible_height
			var label := Label.new()
			label.text = catalog.enemy_models[str(id)].name
			label.position = Vector2(18+(id-first)*256,655)
			label.size.x = 220
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			stage.add_child(label)
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://reviews/enemy-art-%02d-%02d.png" % [first,first+4])
		stage.free()
		await process_frame
	print("ENEMY_ART_COMPARISONS=6")
	# Validate the same art at normal gameplay scale against an actual room.
	root.get_node("CoreProgression").persistence_enabled = false
	root.get_node("SaveSlots").active_slot = 0
	root.get_node("SaveSlots").restoring = false
	root.get_node("RunConfig").start_run("medium",{})
	var run = load("res://scenes/RoguelikeRun.tscn").instantiate()
	root.add_child(run)
	current_scene = run
	run._load_room(0)
	for enemy in run.enemies.get_children():
		enemy.active = false
		enemy.set_physics_process(false)
	run.player.controls_enabled = false
	var camera: Camera2D = run.get_node("Camera2D")
	camera.position = run.player.position
	camera.reset_smoothing()
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://reviews/enemy-art-gameplay.png")
	run.free()
	await process_frame
	quit()

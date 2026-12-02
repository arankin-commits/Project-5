extends SceneTree

const ENEMY := preload("res://scripts/industrial_enemy.gd")
const PLAYER := preload("res://scripts/medium_robot.gd")
const ATTACK := preload("res://scripts/industrial_attack.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/industrial.json"))
	var canvas := Node2D.new()
	root.add_child(canvas)
	current_scene = canvas
	var floor_art := Sprite2D.new()
	floor_art.texture = preload("res://tutorial/tower_approach.png")
	floor_art.region_enabled = true
	floor_art.region_rect = Rect2(203,440,645,363)
	floor_art.centered = false
	floor_art.scale = Vector2(1280.0/645,720.0/363)
	canvas.add_child(floor_art)
	var enemies: Array = []
	for i in 6:
		var id: int = [3,18,7,24,26,5][i]
		var enemy := ENEMY.new()
		enemy.design = catalog["industrial_%02d" % id]
		enemy.position = Vector2(108+(i%3)*422,205+floori(i/3.0)*325)
		var player := PLAYER.new()
		player.position = enemy.position+Vector2(172,27)
		canvas.add_child(player)
		player.set_physics_process(false)
		enemy.target = player
		canvas.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.move_index = -1
		enemy._begin_attack()
		enemy.windup = float(enemy.current_move.tell) * 0.2
		enemies.append(enemy)
		var label := Label.new()
		label.text = "%s   /   %s" % [enemy.design.name,enemy.current_move.name]
		label.position = enemy.position+Vector2(-72,92)
		label.add_theme_constant_override("outline_size",6)
		canvas.add_child(label)
	for frame in 5:
		await process_frame
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://reviews/industrial_ability_warnings.png")
	for enemy in enemies:
		enemy._release_attack()
		enemy.attack_elapsed = 7.0 / 60.0
	# Freeze shortly after release so projectiles and brief swings share one frame.
	for item in canvas.get_children():
		if item is ATTACK:
			item.set_physics_process(false)
			for step in 7:
				item._physics_process(1.0/60.0)
	for frame in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://reviews/industrial_ability_active.png")
	canvas.free()
	quit()

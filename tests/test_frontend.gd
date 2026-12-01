extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func capture(file: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://reviews/" + file + ".png")

func _run() -> void:
	var saves = root.get_node("SaveSlots")
	saves.directory = "res://reviews/menu-flow-test"
	for slot in range(1,4):
		saves.delete_slot(slot)
	DirAccess.make_dir_recursive_absolute(saves.directory)
	var progress = root.get_node("CoreProgression")
	progress.persistence_enabled = true
	check(saves.select_slot(1) == OK,"Create slot failed")
	progress.xp = 321
	progress.save_progress()
	check(saves.select_slot(2) == OK,"Create second slot failed")
	progress.xp = 17
	progress.save_progress()
	saves.select_slot(1)
	check(progress.xp == 321,"Slot progress leaked or failed to reload")
	saves.select_slot(2)
	check(progress.xp == 17,"Second slot did not persist")
	check(not saves.is_slot_empty(1), "Slot 1 should not be empty")
	check(saves.is_slot_empty(3), "Slot 3 should be empty")
	check(saves.delete_slot(2) == OK, "delete_slot(2) should succeed")
	check(saves.is_slot_empty(2), "Slot 2 should now be empty after delete")
	var screen = load("res://scenes/ui/StartScreen.tscn").instantiate()
	root.add_child(screen)
	current_scene = screen
	await capture("frontend-title")
	screen.show_slots()
	check(screen.page == "slots","Play did not open slot selection")
	screen._confirm_delete(1)
	check(screen.delete_modal != null, "Delete confirmation modal should be visible")
	screen._close_delete_modal()
	check(screen.delete_modal == null, "Delete confirmation modal should close")
	await capture("frontend-slots")
	screen._settings()
	check(screen.settings_menu.visible,"Settings did not open")
	await capture("menu-options-reference")
	screen.settings_menu._draw_tab("Audio")
	await capture("menu-options-audio")
	screen.settings_menu.back()
	check(not screen.settings_menu.visible,"Settings back failed")
	screen._choose(1)
	await scene_changed
	check(current_scene.name == "FlyingLibertyMainHall","Slot did not enter ship")
	change_scene_to_file("res://scenes/ui/StartScreen.tscn")
	await scene_changed
	var start = current_scene
	start._choose(3)
	check(start.page == "difficulty", "Empty slot must open difficulty selection")
	await capture("menu-difficulty")
	start._set_difficulty("hard",3)
	await capture("menu-difficulty-hard")
	start._begin_new()
	await scene_changed
	check(current_scene.name == "RoguelikeRun","Empty slot did not enter roguelike")
	check(root.get_node("RunConfig").difficulty == "hard", "Difficulty not applied")
	check(not saves.is_slot_empty(3), "New zero-progress save must be occupied")
	check(saves.info(3).dives == 1, "First dive must be counted")
	current_scene._load_room(1)
	var saved_room: int = current_scene.room_index
	saves.select_slot(3)
	check(root.get_node("RunConfig").difficulty == "hard", "Difficulty not persisted")
	change_scene_to_file("res://scenes/RoguelikeRun.tscn")
	await scene_changed
	check(current_scene.room_index == saved_room, "Checkpoint did not restore room")
	root.get_node("RunConfig").difficulty = "daemon"
	current_scene._finish(false)
	await scene_changed
	check(saves.is_slot_empty(3), "Hardcore death must remove save")
	for slot in range(1,4):
		saves.delete_slot(slot)
	print("FRONTEND_FAILURES=",failures)
	quit(1 if failures else 0)

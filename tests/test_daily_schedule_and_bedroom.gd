extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAILURE: " + message)
	else:
		print("  PASS: " + message)

func _run() -> void:
	print("--- Running test_daily_schedule_and_bedroom.gd ---")
	var progress = root.get_node("CoreProgression")
	var saves = root.get_node("SaveSlots")
	var config = root.get_node("RunConfig")
	progress.persistence_enabled = true
	saves.delete_slot(3)
	saves.select_slot(3)
	config.reset_daily_schedule()
	config.runs_completed = 0
	root.get_node("ShipCrew").return_count = 0

	# 1. Verify MainHall BedroomDoor1 opens FlyingLibertyBedroom + Day/Time HUD + no Menu [Esc] button
	change_scene_to_file("res://scenes/FlyingLibertyMainHall.tscn")
	await scene_changed
	await process_frame
	var hall = current_scene
	var ship_menu = hall.get_node("ShipMenu")
	var time_hud = ship_menu.get_node("ShipTimeHUD")
	check(time_hud.schedule_label.text == "DAY 1  |  8:00 AM", "Upper-right HUD must show DAY 1 | 8:00 AM")
	var has_menu_btn := false
	for child in ship_menu.get_children():
		if child is Control:
			for sub in child.get_children():
				if sub is Button and sub.text.contains("Menu"):
					has_menu_btn = true
	check(not has_menu_btn, "Ship HUD must NOT show Menu [Esc] button")
	var door1 = hall.get_node("Doors/BedroomDoor1")
	check(door1.target_scene == "res://scenes/FlyingLibertyBedroom.tscn", "BedroomDoor1 must point to FlyingLibertyBedroom.tscn")
	door1.activate(hall)
	await scene_changed
	await process_frame
	check(current_scene.name == "FlyingLibertyBedroom", "First door on right hallway did not open Bedroom scene")
	var bedroom = current_scene
	check(bedroom.get_node("BedroomArtwork").texture.resource_path.ends_with("Steampunk Bronze Bedroom Workshop.png"), "Bedroom scene must use Steampunk Bronze Bedroom Workshop.png")
	check(bedroom.get_node_or_null("Interactions/DeskChairSeat") != null and bedroom.get_node_or_null("Interactions/BedroomBed") != null, "Bedroom must include rest seats")

	# 2. Check No button on Pass Time does not advance time
	var bed = bedroom.get_node("Interactions/BedroomBed")
	bed.activate(bedroom)
	await process_frame
	var bed_hud = bedroom.get_node("ShipMenu/ShipTimeHUD")
	check(bed_hud.prompt_overlay.visible and bed_hud.prompt_question.text == "Would you like to pass the time?", "Seat must ask 'Would you like to pass the time?'")
	bed_hud.confirm_no()
	await process_frame
	check(not bed_hud.prompt_overlay.visible and config.current_time == "8:00 AM" and config.current_day == 1, "Selecting No must close prompt without advancing time")

	# 3. RunHUD must NOT have Menu [Esc] button
	var test_run = load("res://scenes/RoguelikeRun.tscn").instantiate()
	root.add_child(test_run)
	await process_frame
	var run_menu_btn := false
	for ch in test_run.hud.get_children():
		if ch is Control:
			for sub in ch.get_children():
				if sub is Button and sub.text.contains("Menu"):
					run_menu_btn = true
	check(not run_menu_btn, "RunHUD must NOT show Menu [Esc] button")
	test_run.queue_free()
	await process_frame

	# 4. Complete first run (8:00 AM) -> enters NeedsRest; first blocked attempt shows Vira dialogue
	check(config.start_run("medium", {}), "8:00 AM run must start cleanly")
	config.end_run()
	config.sync_return_pending = false
	check(config.needs_rest and config.runs_completed_today == 1 and config.completed_run_opportunities == ["8:00 AM"], "Completing run must set NeedsRest and record 8:00 AM slot")
	check(not config.start_run("medium", {}), "Exploit check: cannot start another run while NeedsRest is active")

	change_scene_to_file("res://scenes/FlyingLibertySyncChamber.tscn")
	await scene_changed
	await process_frame
	var sync_room = current_scene
	sync_room.open_run_setup()
	await process_frame
	check(sync_room.npc_controller.dialogue.active, "First post-run blocked dive must show Vira intro dialogue")
	check(sync_room.npc_controller.dialogue.dialogue_text.text.begins_with("What are you doing? You know need to rest your brain after a dive"), "First-run handler text mismatch")
	sync_room.npc_controller.dialogue.close()
	await process_frame

	# Second blocked attempt before resting must use Josh internal dialogue
	sync_room.open_run_setup()
	await process_frame
	check(sync_room.npc_controller.dialogue.dialogue_text.text == "I need to get some rest before heading back in.", "Subsequent rest-blocked dialogue must match Josh line")
	sync_room.npc_controller.dialogue.close()
	await process_frame

	# 5. Rest in Bedroom -> fades, plays sit animation, advances to 12:00 PM, clears NeedsRest WITHOUT opening Skill Tree
	change_scene_to_file("res://scenes/FlyingLibertyBedroom.tscn")
	await scene_changed
	await process_frame
	bedroom = current_scene
	bed_hud = bedroom.get_node("ShipMenu/ShipTimeHUD")
	bedroom.get_node("Interactions/DeskChairSeat").activate(bedroom)
	await process_frame
	bed_hud.confirm_yes()
	await process_frame
	check(bedroom.player.visual.animation == "sit", "Resting Yes must trigger sitting animation")
	await create_timer(1.25).timeout
	check(config.current_time == "12:00 PM" and not config.needs_rest and config.runs_missed_today == 0, "Resting after completed run must advance to 12:00 PM with 0 missed runs")
	check(config.can_start_run(), "Player must be able to start next run after resting WITHOUT needing the skill tree")

	# 6. Skip 12:00 PM run -> records 1 missed run, advances to 4:00 PM
	bedroom.get_node("Interactions/DeskChairSeat").activate(bedroom)
	await process_frame
	bed_hud.confirm_yes()
	await create_timer(1.25).timeout
	check(config.current_time == "4:00 PM" and config.runs_missed_today == 1 and config.skipped_run_opportunities == ["12:00 PM"], "Resting without running at 12:00 PM must record 1 missed run and advance to 4:00 PM")

	# Skip 4:00 PM run -> records 2 missed runs, advances to 8:00 PM
	bedroom.get_node("Interactions/DeskChairSeat").activate(bedroom)
	await process_frame
	bed_hud.confirm_yes()
	await create_timer(1.25).timeout
	check(config.current_time == "8:00 PM" and config.runs_missed_today == 2, "Advancing from 4:00 PM must arrive at 8:00 PM with 2 missed runs")

	# 7. At 8:00 PM, prompt must ask 'Would you like to end the day?' & skipping 8:00 PM adds 3rd missed run -> Day 2 runs_missed_yesterday = 3
	bedroom.get_node("Interactions/DeskChairSeat").activate(bedroom)
	await process_frame
	check(bed_hud.prompt_question.text == "Would you like to end the day?", "8:00 PM seat prompt must ask 'Would you like to end the day?'")
	bed_hud.confirm_yes()
	await create_timer(1.25).timeout
	check(config.current_day == 2 and config.current_time == "8:00 AM" and config.runs_missed_yesterday == 3 and config.runs_missed_today == 0 and config.runs_completed_today == 0, "Ending day must increment day, reset to 8:00 AM, and carry missed runs to yesterday")

	# 8. Missed-run restriction blocks skipping an uncompleted slot & displays plural message
	bedroom.get_node("Interactions/DeskChairSeat").activate(bedroom)
	await process_frame
	check(not bed_hud.prompt_overlay.visible and bedroom.get("panel") != null or config.is_blocked_by_yesterday_missed_runs(), "Yesterday missed runs must block unnecessary rest")
	var plural_res: Dictionary = config.attempt_rest()
	check(not plural_res.allowed and plural_res.message == "I've gotten enough rest. I've already missed 3 runs yesterday. I need to step it up.", "Plural missed-run message mismatch")

	# Singular message check (runs_missed_yesterday == 1)
	config.runs_missed_yesterday = 1
	var singular_res: Dictionary = config.attempt_rest()
	check(not singular_res.allowed and singular_res.message == "I've gotten enough rest. I already missed 1 run yesterday. I need to step it up.", "Singular missed-run message mismatch")

	# Completing available run MUST allow mandatory rest despite missed_yesterday
	check(config.start_run("medium", {}), "Day 2 8:00 AM run must start")
	config.end_run()
	config.sync_return_pending = false
	var post_run_rest: Dictionary = config.attempt_rest()
	check(post_run_rest.allowed and config.needs_rest, "Mandatory rest after run must NOT be blocked by missed_yesterday")

	# 9. Save/reload persistence anti-exploit check
	saves.save_current()
	config.reset_daily_schedule()
	saves.select_slot(3)
	check(config.current_day == 2 and config.current_time == "8:00 AM" and config.needs_rest and config.runs_missed_yesterday == 1 and config.completed_run_opportunities == ["8:00 AM"], "Reloading save must preserve day, time, NeedsRest, completed slots, and missed yesterday")
	check(not config.start_run("medium", {}), "Reloaded save must still enforce NeedsRest and completed slot lock")

	# 10. NPC catalog character names & roles
	var catalog = preload("res://scripts/npc_catalog.gd").NPCS
	check(catalog.engineer.name == "May" and catalog.cyber_security.name == "Andrew" and catalog.pilot.name == "Varun" and catalog.copilot.name == "Daijsha" and catalog.cook.name == "Cassandra" and catalog.handler.name == "Vira" and catalog.mechanic.name == "Irusha" and catalog.old_man.name == "Leroy" and catalog.kids.name == "James & Sarah", "All updated character names must be present in npc_catalog")

	saves.delete_slot(3)
	progress.persistence_enabled = false
	print("DAILY_SCHEDULE_CHECKS=", checks, " FAILURES=", failures)
	quit(1 if failures else 0)

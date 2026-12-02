extends Control

const UI = preload("res://scripts/brass_ui.gd")
var canvas: Control
var settings_menu: Control
var page := "title"
var status: Label
var delete_modal: Control = null

func _ready() -> void:
	get_tree().paused = false
	get_node("/root/BackgroundMusic").play_ship()
	canvas = Control.new()
	add_child(canvas)
	resized.connect(_fit)
	_fit()
	show_title()
	settings_menu = preload("res://scripts/front_options.gd").new()
	add_child(settings_menu)
	settings_menu.resume_requested.connect(func(): settings_menu.hide())
	settings_menu.front_end = true

func _fit() -> void:
	UI.fit(canvas, size)

func _clear() -> void:
	delete_modal = null
	for child in canvas.get_children():
		canvas.remove_child(child)
		child.queue_free()

func show_title() -> void:
	_clear()
	page = "title"
	UI.picture(canvas, "res://HUD/menu/start screen.png", Rect2(0,0,1280,720))
	for entry in [["Start", Rect2(339,320,348,65), show_slots], ["Options", Rect2(358,398,320,55), _settings], ["Exit", Rect2(358,465,320,57), _quit]]:
		var b := UI.menu_button(canvas, entry[0], entry[1], entry[2])
		b.tooltip_text = entry[0]
		b.add_theme_font_size_override("font_size", 30)
		if entry[0] == "Start":
			b.grab_focus()
	if OS.has_feature("debug"):
		UI.button(canvas, "Combat sandbox", Rect2(1000,660,250,40), func(): get_tree().change_scene_to_file("res://scenes/CombatTestScene.tscn"))

func show_slots() -> void:
	_clear()
	page = "slots"
	UI.picture(canvas, "res://HUD/menu/save screen.png", Rect2(0,0,1280,720))
	var panel := Panel.new()
	panel.position = Vector2(370,228)
	panel.size = Vector2(540,320)
	panel.add_theme_stylebox_override("panel", UI.style(Color("100e10")))
	canvas.add_child(panel)
	var saves = get_node("/root/SaveSlots")
	for i in range(1,4):
		var y := 240 + (i-1)*80
		var data: Dictionary = saves.info(i)
		var empty: bool = saves.is_slot_empty(i)
		var summary := "%02d   Empty save slot" % i
		if not empty:
			summary = "%02d   %s\nDay %d  |  Total dives: %d  |  %s" % [i,data.location,data.days,data.dives,data.difficulty]
		var b := UI.button(canvas,summary,Rect2(382,y,420,70),_choose.bind(i))
		b.add_theme_font_size_override("font_size",16)
		if i == 1:
			b.grab_focus()
		if not empty:
			UI.button(canvas,"Delete",Rect2(810,y,88,70),_confirm_delete.bind(i)).add_theme_font_size_override("font_size",16)
	UI.button(canvas,"Back",Rect2(390,485,120,45),show_title)
	status = UI.label(canvas,"Autosaves at room entrances",Rect2(525,490,370,30),16)

var pending_slot := 0
var selected_difficulty := "standard"

func show_difficulty(slot: int) -> void:
	_clear()
	page = "difficulty"
	pending_slot = slot
	UI.picture(canvas,"res://HUD/menu/Diffiuclty Selection.png",Rect2(0,0,1280,720))
	var keys: Array = get_node("/root/RunConfig").DIFFICULTIES.keys()
	var rows := [Rect2(320,166,642,80),Rect2(320,248,642,65),Rect2(320,315,642,62),Rect2(320,378,642,92),Rect2(320,471,642,88)]
	for i in keys.size():
		var difficulty: Dictionary = get_node("/root/RunConfig").DIFFICULTIES[keys[i]]
		var chosen: bool = keys[i] == selected_difficulty
		var button := UI.menu_button(canvas, "", rows[i], _set_difficulty.bind(keys[i],slot), chosen)
		var title := UI.label(button, ("Selected: " if chosen else "") + str(difficulty.name), Rect2(18,4,602,30), 24)
		title.add_theme_font_override("font", button.get_theme_font("font"))
		var description := UI.label(button, str(difficulty.description), Rect2(18,35,602,rows[i].size.y-38), 14)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.clip_text = true
		description.size = Vector2(602, rows[i].size.y-38)
		button.tooltip_text = difficulty.description
		button.add_theme_font_size_override("font_size", 26)
		if chosen:
			button.grab_focus()
	_art_button(Rect2(495,574,160,45),_begin_new).tooltip_text = "Confirm difficulty"
	_art_button(Rect2(676,574,143,45),show_slots).tooltip_text = "Back"
	status = UI.label(canvas,"",Rect2(330,650,650,40),16)

func _art_button(rect: Rect2, action: Callable) -> Button:
	var button := UI.button(canvas,"",rect,action)
	for state in ["normal","pressed"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover",UI.style(Color(1,0.7,0.1,0.08),Color("ffd478")))
	button.add_theme_stylebox_override("focus",UI.style(Color(0,0,0,0),Color("ffd478")))
	return button

func _set_difficulty(key: String, slot: int) -> void:
	selected_difficulty = key
	show_difficulty(slot)

func _begin_new() -> void:
	var saves = get_node("/root/SaveSlots")
	var error: Error = saves.select_slot(pending_slot)
	if error != OK:
		status.text = error_string(error)
		return
	var config = get_node("/root/RunConfig")
	config.difficulty = selected_difficulty
	config.start_run("medium",{})
	saves.checkpoint = {"scene":"res://scenes/RoguelikeRun.tscn", "location":"Maintenance Sector", "run":{}}
	saves.save_current()
	get_node("/root/SceneLoader").go("res://scenes/RoguelikeRun.tscn")

func _confirm_delete(slot: int) -> void:
	if is_instance_valid(delete_modal):
		_close_delete_modal()
	
	for child in canvas.get_children():
		if child is Button:
			child.disabled = true
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.01, 0.015, 0.82)
	shade.size = Vector2(1280, 720)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	delete_modal = shade
	canvas.add_child(shade)
	
	var panel := Panel.new()
	panel.position = Vector2(360, 220)
	panel.size = Vector2(560, 280)
	panel.add_theme_stylebox_override("panel", UI.style(Color("1e1713"), Color("ff7b6b")))
	shade.add_child(panel)
	
	var title := UI.label(panel, "DELETE SAVE FILE %d?" % slot, Rect2(0, 25, 560, 38), 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("ff7b6b"))
	
	var desc := UI.label(panel, "This will permanently delete this save file,\nincluding all unlocked skills, XP, and expedition stats.\nThis action cannot be undone.", Rect2(30, 80, 500, 75), 18)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_color_override("font_color", Color("ffe2ad"))
	
	var cancel_btn := UI.button(panel, "Cancel", Rect2(60, 185, 190, 52), _close_delete_modal)
	cancel_btn.grab_focus()
	
	var confirm_btn := UI.button(panel, "Delete File", Rect2(310, 185, 190, 52), func():
		_close_delete_modal()
		_delete_slot(slot)
	)
	confirm_btn.add_theme_font_size_override("font_size", 20)
	confirm_btn.add_theme_color_override("font_color", Color("ffb3a6"))
	confirm_btn.add_theme_stylebox_override("normal", UI.style(Color("3b1414"), Color("c43d33")))
	confirm_btn.add_theme_stylebox_override("hover", UI.style(Color("5e1b1b"), Color("ff6b5e")))
	confirm_btn.add_theme_stylebox_override("pressed", UI.style(Color("7a2020"), Color("ffa89e")))

func _close_delete_modal() -> void:
	if is_instance_valid(delete_modal):
		if delete_modal.get_parent() != null:
			delete_modal.get_parent().remove_child(delete_modal)
		delete_modal.queue_free()
		delete_modal = null
	for child in canvas.get_children():
		if child is Button:
			child.disabled = false

func _delete_slot(slot: int) -> void:
	var saves = get_node("/root/SaveSlots")
	var error: Error = saves.delete_slot(slot)
	if error != OK:
		if status != null:
			status.text = "Failed to delete slot %d: %s" % [slot, error_string(error)]
		return
	show_slots()
	if status != null:
		status.text = "Save file %d has been deleted." % slot

func _choose(slot: int) -> void:
	if is_instance_valid(delete_modal):
		return
	var saves = get_node("/root/SaveSlots")
	if saves.is_slot_empty(slot):
		selected_difficulty = "standard"
		show_difficulty(slot)
		return
	var error: Error = saves.select_slot(slot)
	if error != OK:
		status.text = "Could not load save: " + error_string(error)
		return
	get_node("/root/SceneLoader").go(saves.checkpoint.get("scene","res://scenes/FlyingLibertyMainHall.tscn"))

func _settings() -> void:
	settings_menu.show_settings()

func _quit() -> void:
	get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)):
		if is_instance_valid(delete_modal):
			_close_delete_modal()
		elif settings_menu.visible:
			settings_menu.back()
		elif page == "difficulty":
			show_slots()
		elif page == "slots":
			show_title()
		get_viewport().set_input_as_handled()

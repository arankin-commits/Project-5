extends CanvasLayer
class_name ShipTimeHUD

const UI := preload("res://scripts/brass_ui.gd")

var hud_panel: PanelContainer
var schedule_label: Label
var rest_status_label: Label
var prompt_overlay: CenterContainer
var prompt_panel: PanelContainer
var prompt_question: Label
var yes_button: Button
var no_button: Button
var fade_rect: ColorRect

var resting := false
var active_room: Node = null
var active_seat_pos := Vector2.ZERO
var active_seat_facing := Vector2.DOWN
var saved_player_pos := Vector2.ZERO
var restore_controls := true
var handled_frame := -1

func _ready() -> void:
	name = "ShipTimeHUD"
	layer = 40
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	hud_panel = PanelContainer.new()
	hud_panel.name = "SchedulePanel"
	hud_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	hud_panel.offset_left = -275
	hud_panel.offset_top = 18
	hud_panel.offset_right = -24
	hud_panel.offset_bottom = 86
	hud_panel.add_theme_stylebox_override("panel", UI.style(Color("141c20"), Color("b48b50")))
	root.add_child(hud_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	hud_panel.add_child(vbox)

	schedule_label = Label.new()
	schedule_label.name = "DayTimeLabel"
	schedule_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	schedule_label.add_theme_font_size_override("font_size", 20)
	schedule_label.add_theme_color_override("font_color", Color("ffe4ad"))
	vbox.add_child(schedule_label)

	rest_status_label = Label.new()
	rest_status_label.name = "RestStatusLabel"
	rest_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rest_status_label.add_theme_font_size_override("font_size", 13)
	rest_status_label.add_theme_color_override("font_color", Color("9cd8d0"))
	vbox.add_child(rest_status_label)

	prompt_overlay = CenterContainer.new()
	prompt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt_overlay.hide()
	root.add_child(prompt_overlay)

	prompt_panel = PanelContainer.new()
	prompt_panel.custom_minimum_size = Vector2(460, 190)
	prompt_panel.add_theme_stylebox_override("panel", UI.style(Color("131d22"), Color("b48b50")))
	prompt_overlay.add_child(prompt_panel)

	var p_box := VBoxContainer.new()
	p_box.add_theme_constant_override("separation", 22)
	prompt_panel.add_child(p_box)

	prompt_question = Label.new()
	prompt_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_question.add_theme_font_size_override("font_size", 24)
	prompt_question.add_theme_color_override("font_color", Color("ffe4ad"))
	p_box.add_child(prompt_question)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	p_box.add_child(btn_row)

	yes_button = Button.new()
	yes_button.text = "Yes"
	yes_button.custom_minimum_size = Vector2(140, 48)
	yes_button.add_theme_stylebox_override("normal", UI.style(Color("1a2a2f"), Color("8ecfc5")))
	yes_button.add_theme_stylebox_override("hover", UI.style(Color("264147"), Color("ffca78")))
	yes_button.add_theme_stylebox_override("focus", UI.style(Color("264147"), Color("7ae3de")))
	yes_button.add_theme_font_size_override("font_size", 20)
	yes_button.pressed.connect(confirm_yes)
	btn_row.add_child(yes_button)

	no_button = Button.new()
	no_button.text = "No"
	no_button.custom_minimum_size = Vector2(140, 48)
	no_button.add_theme_stylebox_override("normal", UI.style(Color("221814"), Color("9f7845")))
	no_button.add_theme_stylebox_override("hover", UI.style(Color("422c20"), Color("ffca78")))
	no_button.add_theme_stylebox_override("focus", UI.style(Color("422c20"), Color("7ae3de")))
	no_button.add_theme_font_size_override("font_size", 20)
	no_button.pressed.connect(confirm_no)
	btn_row.add_child(no_button)

	fade_rect = ColorRect.new()
	fade_rect.name = "FadeRect"
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)

	var config = get_node_or_null("/root/RunConfig")
	if config != null and config.has_signal("schedule_changed"):
		config.schedule_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var config = get_node_or_null("/root/RunConfig")
	if config == null:
		return
	schedule_label.text = "DAY %d  |  %s" % [int(config.current_day), str(config.current_time)]
	if bool(config.needs_rest):
		rest_status_label.text = "NEEDS REST  (FIND A SEAT)"
		rest_status_label.add_theme_color_override("font_color", Color("ffb86c"))
	else:
		rest_status_label.text = "DIVE READY (%d/%d TODAY)" % [int(config.runs_completed_today), int(config.MAX_RUNS_PER_DAY)]
		rest_status_label.add_theme_color_override("font_color", Color("9cd8d0"))

func is_modal_open() -> bool:
	return prompt_overlay.visible or resting or handled_frame == Engine.get_process_frames()

func request_rest(room: Node, sit_pos: Vector2, sit_facing := Vector2.DOWN) -> void:
	if prompt_overlay.visible or resting:
		return
	var config = get_node_or_null("/root/RunConfig")
	if config == null or not config.has_method("attempt_rest"):
		return
	var result: Dictionary = config.attempt_rest()
	if not bool(result.get("allowed", false)):
		var msg := str(result.get("message", ""))
		if room != null and room.get("npc_controller") != null and room.npc_controller.dialogue != null:
			room.npc_controller.dialogue.open("josh", room.player, [{"speaker": "JOSH", "portrait": "josh", "text": msg}])
		elif room != null and room.has_method("show_message"):
			room.show_message("JOSH", msg)
		return
	active_room = room
	active_seat_pos = sit_pos
	active_seat_facing = sit_facing
	if room != null and "player" in room and is_instance_valid(room.player):
		saved_player_pos = room.player.position
		restore_controls = bool(room.player.controls_enabled)
		room.player.controls_enabled = false
		room.player.velocity = Vector2.ZERO
	prompt_question.text = str(result.get("prompt", "Would you like to pass the time?"))
	prompt_overlay.show()
	yes_button.grab_focus()

func confirm_no() -> void:
	if not prompt_overlay.visible or resting:
		return
	prompt_overlay.hide()
	handled_frame = Engine.get_process_frames()
	if active_room != null and "player" in active_room and is_instance_valid(active_room.player):
		active_room.player.controls_enabled = restore_controls
	active_room = null

func confirm_yes() -> void:
	if not prompt_overlay.visible or resting:
		return
	prompt_overlay.hide()
	resting = true
	var player: Node = active_room.player if active_room != null and "player" in active_room else null
	if is_instance_valid(player) and player.has_method("play_sit_animation"):
		player.play_sit_animation(active_seat_pos, active_seat_facing)
	var config = get_node_or_null("/root/RunConfig")
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", 1.0, 0.4)
	tween.tween_callback(func():
		if config != null and config.has_method("confirm_rest"):
			config.confirm_rest()
		_refresh()
	)
	tween.tween_interval(0.25)
	tween.tween_callback(func():
		if is_instance_valid(player) and player.has_method("stand_from_sit"):
			player.stand_from_sit(saved_player_pos)
	)
	tween.tween_property(fade_rect, "color:a", 0.0, 0.4)
	tween.tween_callback(func():
		if is_instance_valid(player):
			player.controls_enabled = restore_controls
		resting = false
		handled_frame = Engine.get_process_frames()
		active_room = null
	)

func _unhandled_input(event: InputEvent) -> void:
	if prompt_overlay.visible and event.is_action_pressed("ui_cancel"):
		confirm_no()
		get_viewport().set_input_as_handled()

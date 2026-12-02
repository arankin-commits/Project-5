extends Control

signal resume_requested
signal give_up_requested
signal quit_requested

const UI = preload("res://scripts/brass_ui.gd")
var front_end := false
var frame: TextureRect
var page := "menu"
var stack: VBoxContainer
var title: Label
var settings: Node
var can_give_up := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings = get_node("/root/GameSettings")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.025, 0.03, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(400, 620)
	var style := StyleBoxTexture.new()
	style.texture = preload("res://HUD/In-game menu reference/menu reference.png")
	style.content_margin_left = 56
	style.content_margin_right = 56
	style.content_margin_top = 80
	style.content_margin_bottom = 75
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 16)
	panel.add_child(stack)
	hide()

func _page(id: String, heading: String) -> void:
	page = id
	for child in stack.get_children():
		stack.remove_child(child)
		child.queue_free()
	title = Label.new()
	title.text = heading
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("ffdea5"))
	stack.add_child(title)
	show()

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 62
	button.add_theme_stylebox_override("normal", UI.style(Color("171511")))
	button.add_theme_stylebox_override("disabled", UI.style(Color("171511"),Color("614f37")))
	button.add_theme_stylebox_override("hover", UI.style(Color("49321c"), Color("ffca78")))
	button.add_theme_stylebox_override("focus", UI.style(Color(0,0,0,0), Color("7ae3de")))
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(action)
	stack.add_child(button)
	return button

func show_menu() -> void:
	_page("menu", "IN-GAME MENU")
	_button("Resume", resume_requested.emit).grab_focus()
	_button("Settings", show_settings)
	_button("Controls", show_controls)
	var give_up := _button("Give Up", give_up_requested.emit)
	give_up.disabled = not can_give_up
	if not can_give_up:
		give_up.tooltip_text = "Give Up is available during a roguelite run."
	_button("Quit", func():
		quit()

	)

func quit() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("build_deck"):
		get_node("/root/SaveSlots").save_ship(scene)
	get_node("/root/SaveSlots").save_current()
	var config = get_node_or_null("/root/RunConfig")
	if config != null:
		config.active = false
		config.sync_return_pending = false
	quit_requested.emit()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/StartScreen.tscn")

func back() -> void:
	if front_end:
		settings.save()
		resume_requested.emit()
		return
	if page == "menu":
		resume_requested.emit()
	else:
		if page == "settings":
			settings.save()
		show_menu()

func show_settings() -> void:
	_page("settings", "SETTINGS")
	var volume_label := Label.new()
	volume_label.text = "Master volume: %d%%" % roundi(settings.volume * 100)
	stack.add_child(volume_label)
	var slider := HSlider.new()
	slider.name = "Volume"
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = settings.volume * 100
	slider.custom_minimum_size.y = 40
	slider.value_changed.connect(func(value: float):
		settings.volume = value / 100.0
		AudioServer.set_bus_volume_linear(0, settings.volume)
		volume_label.text = "Master volume: %d%%" % roundi(value)
	)
	stack.add_child(slider)
	var fullscreen_toggle := CheckButton.new()
	fullscreen_toggle.text = "Fullscreen"
	fullscreen_toggle.button_pressed = settings.fullscreen
	fullscreen_toggle.toggled.connect(func(enabled: bool):
		settings.fullscreen = enabled
		settings.apply()
	)
	stack.add_child(fullscreen_toggle)
	var shake_toggle := CheckButton.new()
	shake_toggle.text = "Screen shake"
	shake_toggle.button_pressed = settings.screen_shake
	shake_toggle.toggled.connect(func(enabled: bool): settings.screen_shake = enabled)
	stack.add_child(shake_toggle)
	_button("Back", back)
	slider.grab_focus()

func show_controls() -> void:
	_page("controls", "CONTROLS")
	var instructions := Label.new()
	instructions.text = "Move                 WASD / Arrow keys\n\nStrike / Grapple Left mouse / J (based on active arm)\n\nHeavy / Slam     Right mouse / K (Slam on Grapple arm)\n\nDash                  Space\n\nInteract              E\n\nSwitch arms       Q\n\nRecharge           Hold R\n\nInventory           Tab\n\nCore burst         F (25 energy)\n\nMenu / Back      Esc"
	instructions.add_theme_font_size_override("font_size", 17)
	stack.add_child(instructions)
	_button("Back", back).grab_focus()

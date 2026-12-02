extends CanvasLayer

var player: CharacterBody2D
var status: Label
var panel: PanelContainer
var details: Label
var opened := false
var shade: ColorRect

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	status = Label.new()
	status.position = Vector2(24, 103)
	status.add_theme_font_size_override("font_size", 17)
	status.add_theme_color_override("font_color",Color("ffe2ad"))
	add_child(status)
	shade = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0,0,0,0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.hide()
	panel = PanelContainer.new()
	panel.position = Vector2(330,170)
	panel.size = Vector2(620,350)
	panel.add_theme_stylebox_override("panel", preload("res://scripts/brass_ui.gd").style(Color("171417")))
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	details = Label.new()
	details.add_theme_font_size_override("font_size",20)
	column.add_child(details)
	var close := Button.new()
	close.text = "Close inventory [Tab / Esc]"
	close.pressed.connect(close_inventory)
	column.add_child(close)
	panel.hide()

func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	var data: Dictionary = player.weapon_data()
	var ammo := "%d / %d rounds" % [player.weapon_state().ammo,data.ammo_capacity] if data.kind == "bullet" else ("Grapple arm" if data.kind == "grapple" else "Energy weapon")
	status.text = "%s  |  %s  |  Energy %d/%d%s" % [data.name,ammo,player.energy,player.maximum_energy,"  /  RECHARGING" if player.manual_charging else ""]
	if opened:
		details.text = "INVENTORY\n\nEnergy: %d / %d\n" % [player.energy,player.maximum_energy]
		for id in player.equipped_weapons:
			var weapon: Dictionary = player.balance.weapons[id]
			var rounds: int = int(player.weapon_states.get(id,{}).get("ammo",weapon.initial_ammo))
			var spec_label: String = " (%s)" % str(weapon.get("special_name", "")) if not str(weapon.get("special_name", "")).is_empty() else ""
			details.text += "\n%s%s\n  Basic: %.0f energy | Special%s: %.0f energy%s\n" % ["> " if id == player.equipped_weapons[player.equipped_index] else "",weapon.name,weapon.energy_cost,spec_label,weapon.special_energy_cost," | Ammo: %d/%d" % [rounds,weapon.ammo_capacity] if weapon.kind == "bullet" else ""]
		details.text += "\nQ switches arms. Mouse attacks use the selected arm.\nHold R to recharge; movement reduced to 70%.\n"

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory") and not event.is_echo():
		if opened:
			close_inventory()
		elif not get_tree().paused and player.controls_enabled:
			opened = true
			player.manual_charging = false
			player.charging = false
			panel.show()
			shade.show()
			get_tree().paused = true
		get_viewport().set_input_as_handled()
	elif opened and event.is_action_pressed("ui_cancel"):
		close_inventory()
		get_viewport().set_input_as_handled()

func close_inventory() -> void:
	if opened:
		opened = false
		panel.hide()
		shade.hide()
		get_tree().paused = false

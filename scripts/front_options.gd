extends Control

signal resume_requested
const UI = preload("res://scripts/brass_ui.gd")
var front_end := true
var canvas: Control
var settings: Node
var tab := "Gameplay"
var serif: SystemFont

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings = get_node("/root/GameSettings")
	canvas = Control.new()
	add_child(canvas)
	serif = SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])
	resized.connect(func(): UI.fit(canvas,size))
	UI.fit(canvas,size)
	hide()

func show_settings() -> void:
	show()
	_draw_tab("Gameplay")

func _hit(rect: Rect2, action: Callable, hint: String) -> Button:
	var b := UI.button(canvas,"",rect,action)
	b.tooltip_text = hint
	for state in ["normal","pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover",UI.style(Color(1,0.7,0.1,0.08),Color("ffd478")))
	b.add_theme_stylebox_override("focus",UI.style(Color(0,0,0,0),Color("ffd478")))
	return b

func _text(value: String, rect: Rect2, font_size := 24) -> Label:
	var label := UI.label(canvas,value,rect,font_size)
	label.add_theme_font_override("font",serif)
	label.add_theme_color_override("font_color",Color("fff5dd"))
	return label

func _cover(rect: Rect2) -> void:
	var cover := ColorRect.new()
	cover.position = rect.position
	cover.size = rect.size
	cover.color = Color("101011")
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(cover)

func _draw_tab(value: String) -> void:
	tab = value
	for child in canvas.get_children():
		canvas.remove_child(child)
		child.queue_free()
	UI.picture(canvas,"res://HUD/menu/options screen.png",Rect2(0,0,1280,720))
	var tabs := ["Gameplay","Audio","Display","Controls","Accessibility"]
	for i in tabs.size():
		var rect := Rect2(321,226 if i == 0 else 288+(i-1)*53,258,49)
		var b := _hit(rect,_draw_tab.bind(tabs[i]),tabs[i])
		if tabs[i] == tab:
			b.grab_focus()
			if i > 0:
				b.add_theme_stylebox_override("normal",UI.style(Color(0.65,0.03,0.03,0.23),Color("ffd478")))
	_hit(Rect2(662,628,82,38),back,"Back")
	if tab == "Gameplay":
		_gameplay()
	else:
		_cover(Rect2(603,216,350,292))
		match tab:
			"Audio": _audio()
			"Display": _display()
			"Controls": _controls()
			"Accessibility":
				_text("Accessibility",Rect2(620,225,310,40),28)
				_toggle("Screen Shake",300,settings.screen_shake,func(): settings.screen_shake = not settings.screen_shake)

func _gameplay() -> void:
	# Keep the authored labels, icons and layout. Only live values replace art.
	_cover(Rect2(684,264,223,30))
	var config = get_node("/root/RunConfig")
	var difficulty: String = config.DIFFICULTIES[config.difficulty].name if get_node("/root/SaveSlots").active_slot > 0 else "Standard"
	var label := _text(difficulty,Rect2(684,264,223,30),24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hit(Rect2(639,259,310,43),func(): pass,"Choose difficulty when creating a save. Existing save difficulty is fixed.")
	_check(Rect2(918,321,31,30),settings.screen_shake,func(): settings.screen_shake = not settings.screen_shake)
	_check(Rect2(918,361,31,30),settings.damage_numbers,func(): settings.damage_numbers = not settings.damage_numbers)
	# These reference entries have no gameplay system yet; make that explicit.
	for entry in [["Tutorial tips will be available when tips are added.",Rect2(918,401,31,30)],["Auto-equip is unavailable until equipment is implemented.",Rect2(918,441,31,30)]]:
		_cover(entry[1])
		var disabled := _hit(entry[1],func(): pass,entry[0])
		disabled.add_theme_stylebox_override("normal",UI.style(Color("101011"),Color("66542d")))
		_text("—",Rect2(entry[1].position,Vector2(31,30)),18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _check(rect: Rect2, checked: bool, action: Callable) -> void:
	_cover(rect.grow(1))
	var button := _hit(rect,func():
		action.call()
		settings.apply()
		_draw_tab(tab),"Toggle setting")
	button.add_theme_stylebox_override("normal",UI.style(Color("0d1010"),Color("dfb247")))
	if checked:
		var mark := _text("✓",rect.grow(4),30)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.add_theme_color_override("font_color",Color("ffe381"))

func _toggle(label: String, y: float, checked: bool, action: Callable) -> void:
	_text(label,Rect2(620,y,275,35),25)
	_check(Rect2(918,y,31,30),checked,action)

func _audio() -> void:
	_text("Master Volume",Rect2(620,225,310,40),28)
	var value := _text("%d%%" % roundi(settings.volume*100),Rect2(620,280,310,35),25)
	var slider := HSlider.new()
	slider.name = "Volume"
	slider.position = Vector2(620,335)
	slider.size = Vector2(310,38)
	slider.max_value = 100
	slider.step = 1
	slider.value = settings.volume*100
	slider.add_theme_stylebox_override("slider",UI.style(Color("151212"),Color("ba8c35")))
	slider.add_theme_stylebox_override("grabber_area",UI.style(Color("872b21"),Color("ffd478")))
	slider.value_changed.connect(func(v: float):
		settings.volume = v/100.0
		settings.apply()
		value.text = "%d%%" % roundi(v))
	canvas.add_child(slider)

func _display() -> void:
	_text("Display",Rect2(620,225,310,40),28)
	_toggle("Fullscreen",300,settings.fullscreen,func(): settings.fullscreen = not settings.fullscreen)

func _controls() -> void:
	_text("Controls",Rect2(620,218,310,35),28)
	_text("Move     WASD / Arrow keys\nStrike     Left mouse / J\nHeavy     Right mouse / K\nDash      Space\nInteract  E\nGrapple  F\nCore       Q\nBack       Esc",Rect2(620,264,320,245),20)

func back() -> void:
	settings.save()
	hide()
	resume_requested.emit()

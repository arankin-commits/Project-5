extends Control

const UI = preload("res://scripts/brass_ui.gd")
var canvas: Control
var stage := -1
var timer := 0.0
var video: VideoStreamPlayer

func _ready() -> void:
	get_node("/root/BackgroundMusic").stop()
	canvas = Control.new()
	add_child(canvas)
	resized.connect(func(): UI.fit(canvas,size))
	UI.fit(canvas,size)
	_next()

func _next() -> void:
	stage += 1
	timer = 0
	for child in canvas.get_children():
		canvas.remove_child(child)
		child.queue_free()
	if stage < 2:
		UI.picture(canvas,"res://HUD/menu/Logo Screen HD.png" if stage == 0 else "res://HUD/menu/02_sound_advisory.png",Rect2(0,0,1280,720))
	elif stage == 2:
		video = VideoStreamPlayer.new()
		video.size = Vector2(1280,720)
		video.expand = true
		video.stream = load("res://HUD/menu/Iron_Daemon_Motion_Comic_Final.ogv")
		canvas.add_child(video)
		video.finished.connect(_next)
		video.play()
		UI.button(canvas,"Skip",Rect2(1100,650,120,45),_next)
	else:
		set_process(false)
		get_node("/root/SceneLoader").go("res://scenes/ui/StartScreen.tscn")

func _process(delta: float) -> void:
	timer += delta
	if stage < 2 and timer >= (2.5 if stage == 0 else 3.5):
		_next()

func _unhandled_input(event: InputEvent) -> void:
	if stage <= 2 and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		_next()
		get_viewport().set_input_as_handled()

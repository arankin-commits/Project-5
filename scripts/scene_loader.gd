extends CanvasLayer

const UI = preload("res://scripts/brass_ui.gd")
# Add production key art paths and tip strings here when available.
const KEY_ART: Array[String] = []
const TIPS: Array[String] = []
var target := ""
var overlay: Control
var progress: ProgressBar

func go(path: String) -> void:
	if not target.is_empty():
		return
	target = path
	get_tree().paused = false
	layer = 100
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color("100d12")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var canvas := Control.new()
	overlay.add_child(canvas)
	UI.fit(canvas,get_viewport().get_visible_rect().size)
	if not KEY_ART.is_empty():
		UI.picture(canvas,KEY_ART.pick_random(),Rect2(0,0,1280,720))
	UI.label(canvas,"LOADING",Rect2(90,570,1000,50),32)
	if not TIPS.is_empty():
		UI.label(canvas,TIPS.pick_random(),Rect2(90,520,1100,40),20)
	progress = ProgressBar.new()
	progress.position = Vector2(90,640)
	progress.size = Vector2(1100,12)
	progress.show_percentage = false
	canvas.add_child(progress)
	var error := ResourceLoader.load_threaded_request(path)
	if error != OK:
		_fail(error_string(error))

func _process(_delta: float) -> void:
	if target.is_empty():
		return
	var values: Array = []
	var state := ResourceLoader.load_threaded_get_status(target,values)
	if not values.is_empty():
		progress.value = float(values[0])*100
	if state == ResourceLoader.THREAD_LOAD_LOADED:
		var scene: PackedScene = ResourceLoader.load_threaded_get(target)
		target = ""
		var completed_overlay := overlay
		get_tree().change_scene_to_packed(scene)
		await get_tree().scene_changed
		completed_overlay.queue_free()
	elif state == ResourceLoader.THREAD_LOAD_FAILED or state == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_fail("Unable to load scene")

func _fail(message: String) -> void:
	target = ""
	UI.label(overlay,message,Rect2(80,200,900,50),24)
	UI.button(overlay,"Back to start",Rect2(80,280,240,60),func():
		overlay.queue_free()
		get_tree().change_scene_to_file("res://scenes/ui/StartScreen.tscn"))

extends Node2D
## The reference layout runs north from a landing pad to the tower entrance.
const APPROACH := preload("res://tutorial/tower_approach.png")
const EXIT_RADIUS := 180.0
const LANDING := Vector2(768, 2450)
const EXIT := Vector2(768, 380)
var show_controls := false
var lettering := SystemFont.new()
var impact := 0.0:
	set(value):
		impact = maxf(0.0, value)
		set_process(impact > 0.0)
		queue_redraw()

func _ready() -> void:
	z_index = -10
	set_process(false)
	lettering.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"])
	lettering.font_weight = 700
	_add_environment()
	for rect in [Rect2(175,320,40,2320), Rect2(1320,320,40,2320), Rect2(175,2600,1185,40), Rect2(175,240,1185,40)]:
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		body.position = rect.get_center()
		body.add_child(shape)
		add_child(body)

# Register the painted threshold, landing hub and south rail to their gameplay
# coordinates. Adjacent strips share vertices and use the illustration once.
func _add_environment() -> void:
	var source_rows := [0, 218, 278, 1233, 1350, 1484]
	var world_rows := [-80, 280, EXIT.y, LANDING.y, 2600, 2868]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(source_rows.size() - 1):
		for corner in [Vector2i(0,0), Vector2i(1,0), Vector2i(1,1), Vector2i(0,0), Vector2i(1,1), Vector2i(0,1)]:
			var index: int = row + corner.y
			surface.set_uv(Vector2(corner.x, float(source_rows[index]) / APPROACH.get_height()))
			surface.add_vertex(Vector3(768.0 + (corner.x - 0.5) * 1920.0, world_rows[index], 0))
	var art := MeshInstance2D.new()
	art.mesh = surface.commit()
	art.texture = APPROACH
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.show_behind_parent = true
	add_child(art)

func _process(delta: float) -> void:
	impact -= delta

const PAINT := Color("f5c98e")
const SHADOW := Color("422a2c")
const GUIDE_ROWS := [
	[2120, "WASD", "MOVE", "LMB / RMB", "ATTACK / SPECIAL"],
	[1660, "ESC", "MENU", "SPACE", "DASH"],
	[1200, "E", "INTERACT", "TAB", "INVENTORY"],
	[740, "Q", "SWITCH ARMS", "HOLD R", "RECHARGE ENERGY"],
]

func _caption(center: Vector2, words: String, size: int) -> void:
	var origin := center - Vector2(170, 0)
	draw_string_outline(lettering, origin, words, HORIZONTAL_ALIGNMENT_CENTER, 340, size, 3, SHADOW)
	draw_string(lettering, origin, words, HORIZONTAL_ALIGNMENT_CENTER, 340, size, PAINT)

func _key(center: Vector2, words: String) -> void:
	var half_width := maxf(23.0, lettering.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x * 0.5 + 14.0)
	var h := half_width
	var contour := PackedVector2Array([Vector2(-h,-15), Vector2(-h+4,-20), Vector2(h-4,-20), Vector2(h,-15), Vector2(h+3,14), Vector2(h-2,19), Vector2(-h+2,19), Vector2(-h-3,14), Vector2(-h,-15)])
	for i in contour.size():
		contour[i] += center
	draw_colored_polygon(contour.slice(0,-1), Color(0.15,0.09,0.10,0.54))
	draw_polyline(contour, PAINT, 2.5, true)
	_caption(center + Vector2(0,8), words, 23)

func _guide(center: Vector2, binding: String, action: String) -> void:
	if binding == "WASD":
		_key(center - Vector2(0,43), "W")
		for i in 3:
			_key(center + Vector2((i-1)*55,0), ["A","S","D"][i])
	else:
		_key(center, binding)
	_caption(center + Vector2(0,55), action, 25)

func _draw() -> void:
	if show_controls:
		for row in GUIDE_ROWS:
			_guide(Vector2(425, row[0]), row[1], row[2])
			_guide(Vector2(1105, row[0]), row[3], row[4])
	_caption(EXIT + Vector2(0,58), "E   /   ENTER TOWER", 22)
	if impact > 0.0:
		draw_set_transform(LANDING, 0, Vector2(1,0.49))
		var age := 1.0 - impact
		for i in 34:
			var direction := Vector2.from_angle(i * TAU / 34.0 + 0.05 * sin(i * 2.7))
			var radius := 23.0 + sqrt(age) * (110.0 + 22.0 * sin(i * 3.2))
			draw_circle(direction * radius, 7 + age * 12 + 4 * sin(i * 2.1), Color(0.75,0.57,0.50,impact*0.65), true,-1,true)

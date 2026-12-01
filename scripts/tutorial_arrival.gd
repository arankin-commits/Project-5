extends Node2D
## The reference layout runs north from a landing pad to the tower entrance.
const LANDING := Vector2(768, 4650)
const EXIT := Vector2(768, 380)
var show_controls := false
var impact := 0.0

func _ready() -> void:
	z_index = -10
	for rect in [Rect2(175,320,40,4720), Rect2(1320,320,40,4720), Rect2(175,5000,1185,40), Rect2(175,240,1185,40)]:
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		body.position = rect.get_center()
		body.add_child(shape)
		add_child(body)

func _process(delta: float) -> void:
	impact = maxf(0.0, impact - delta)
	queue_redraw()

func _text(at: Vector2, text: String, size := 28) -> void:
	draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 400, size, Color("edc68e"))

func _draw() -> void:
	draw_rect(Rect2(-2000,-2000,5500,9500), Color("141219"))
	draw_rect(Rect2(175,240,1185,4800),Color("59473c"))
	for y in range(300,5000,120):
		for x in range(220,1320,110):
			var shade := 0.015 * float((x * 7 + y * 3) % 5)
			draw_rect(Rect2(x,y,106,116),Color(0.22+shade,0.20+shade,0.22+shade))
			for offset in [Vector2(7,7),Vector2(98,108)]:
				draw_circle(Vector2(x,y)+offset,2,Color("9a7854"))
		for x in [200,1340]:
			draw_rect(Rect2(x-14,y,28,115),Color("b27b3e"))
			draw_line(Vector2(x-12,y+20),Vector2(x+12,y+44),Color("27252b"),9)
	for y in range(500,4900,500):
		for x in [250,1285]:
			draw_rect(Rect2(x-25,y-60,50,90),Color("181a22"))
			draw_rect(Rect2(x-18,y-54,36,60),Color("a67846"))
			draw_rect(Rect2(x-8,y-46,16,44),Color("ffcd83"))
			draw_circle(Vector2(x,y-25),45,Color(1,.55,.2,.07))
	for x in [560,976]:
		draw_line(Vector2(x,550),Vector2(x,4500),Color("a87847"),5)
	draw_set_transform(LANDING,0,Vector2(1,.55))
	draw_circle(Vector2.ZERO,185,Color("1f2229"))
	draw_arc(Vector2.ZERO,185,0,TAU,96,Color("c99554"),9)
	draw_arc(Vector2.ZERO,155,0,TAU,96,Color("8a6946"),3)
	for i in 12:
		var direction := Vector2.from_angle(i*TAU/12)
		draw_line(direction*160,direction*181,Color("e3b169"),8)
	if impact > 0:
		draw_arc(Vector2.ZERO,190+(1-impact)*180,0,TAU,64,Color(0.9,.75,.55,impact),12)
	draw_set_transform(Vector2.ZERO)
	_text(Vector2(568,4820),"SYNC / LANDING ZONE",23)
	# Layered brass portal and recessed red-lit tower doors.
	draw_rect(Rect2(440,40,656,300),Color("16151c"))
	for x in [455,1000]:
		draw_rect(Rect2(x,0,80,360),Color("6d4b32"))
		draw_rect(Rect2(x+12,0,56,340),Color("ae7a40"))
		draw_rect(Rect2(x+26,70,12,200),Color("ff673f"))
	draw_rect(Rect2(570,80,396,250),Color("b88140"))
	draw_rect(Rect2(590,100,356,230),Color("2b2329"))
	draw_line(Vector2(768,110),Vector2(768,325),Color("ff6744"),8)
	_text(Vector2(568,65),"THE TOWER",36)
	_text(Vector2(568,420),"E  /  ENTER TOWER",24)
	if show_controls:
		for entry in [[Vector2(220,4240),"W A S D","MOVE"],[Vector2(900,4250),"LEFT / RIGHT MOUSE","ATTACK / SPECIAL"],[Vector2(220,3300),"ESC","MENU"],[Vector2(900,3300),"SPACE","DASH"],[Vector2(220,2250),"E","INTERACT"],[Vector2(900,2250),"TAB","INVENTORY"],[Vector2(900,1200),"HOLD R","RECHARGE ENERGY"],[Vector2(220,1200),"Q","SWAP WEAPONS"]]:
			var at: Vector2 = entry[0]
			draw_line(at+Vector2(30,20),at+Vector2(370,20),Color("9b7852"),3)
			_text(at,entry[1],27)
			_text(at+Vector2(0,60),entry[2],22)

extends RefCounted

const INK := Color("35212c")
const GOLD := Color("d58a46")
const LIGHT := Color("ffe2a8")

static func stroke(canvas: CanvasItem, start: Vector2, end: Vector2, pigment: Color, width: float) -> void:
	canvas.draw_line(start,end,INK,width+2.5,true)
	canvas.draw_line(start,end,pigment,width,true)

static func boundary(canvas: CanvasItem, center: Vector2, radius: float, start: float, end: float, pigment: Color) -> void:
	if radius < 1.0:
		return
	canvas.draw_arc(center,radius,start,end,48,INK,5.0,true)
	canvas.draw_arc(center,radius,start,end,48,pigment,2.5,true)
	# Inward registration marks keep the outer line on the actual danger radius.
	var count := maxi(2,roundi((end-start)*radius/42.0))
	for i in count:
		var normal := Vector2.from_angle(lerpf(start,end,(i+0.5)/count))
		canvas.draw_line(center+normal*maxf(0,radius-6),center+normal*radius,pigment,2,true)

static func plate(canvas: CanvasItem, points: PackedVector2Array, pigment: Color) -> void:
	canvas.draw_colored_polygon(points,pigment)
	var edge := points.duplicate()
	edge.append(points[0])
	canvas.draw_polyline(edge,INK,.24,true)

static func round_art(canvas: CanvasItem, at: Vector2, direction: Vector2, style: String, radius: float, tint: Color) -> void:
	canvas.draw_set_transform(at,direction.angle(),Vector2.ONE*radius)
	match style:
		"rocket":
			plate(canvas,PackedVector2Array([Vector2(-3.8,0),Vector2(-1.1,-0.55),Vector2(-1.3,.54)]),tint)
			plate(canvas,PackedVector2Array([Vector2(-1.7,-1),Vector2(-.5,-.75),Vector2(.65,-.6),Vector2(1.3,0),Vector2(.65,.6),Vector2(-.5,.75),Vector2(-1.7,1),Vector2(-1.3,0)]),GOLD)
			canvas.draw_line(Vector2(-.55,-.27),Vector2(.6,-.27),LIGHT,.28,true)
		"gear":
			var teeth := PackedVector2Array()
			for i in 24:
				var extent := 1.4 if i%3 != 0 else .94
				teeth.append(Vector2.from_angle(i*TAU/24.0)*extent)
			plate(canvas,teeth,GOLD)
			canvas.draw_circle(Vector2.ZERO,.58,INK,true,-1,true)
			canvas.draw_circle(Vector2.ZERO,.28,LIGHT,true,-1,true)
		"venom":
			plate(canvas,PackedVector2Array([Vector2(-2.1,0),Vector2(-.35,-.75),Vector2(.54,-.8),Vector2(1,.05),Vector2(.45,.84),Vector2(-.35,.68)]),tint)
			canvas.draw_circle(Vector2(.16,-.28),.23,LIGHT,true,-1,true)
		"tesla", "orb":
			canvas.draw_circle(Vector2.ZERO,1.05,INK,true,-1,true)
			canvas.draw_circle(Vector2.ZERO,.82,tint,true,-1,true)
			canvas.draw_polyline(PackedVector2Array([Vector2(-2.9,.2),Vector2(-1.5,-.4),Vector2(-1.8,.28),Vector2(.28,-.12)]),LIGHT,.28,true)
		_:
			var tail := 5.8 if style in ["beam","rail","dart"] else (2.0 if style == "scatter" else 3.8)
			var points := PackedVector2Array([Vector2(-tail,.08),Vector2(-.5,-.68),Vector2(.65,-.45),Vector2(1.25,0),Vector2(.35,.55),Vector2(-.6,.6)])
			canvas.draw_colored_polygon(points,INK)
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(-tail*.82,.05),Vector2(-.35,-.44),Vector2(1.02,0),Vector2(-.25,.39)]),tint)
			canvas.draw_line(Vector2(-.8,-.12),Vector2(.59,-.1),LIGHT,.25,true)
	canvas.draw_set_transform(Vector2.ZERO)

static func sweep(canvas: CanvasItem, angle: float, half: float, radius: float, tint: Color, flame: bool, age: float) -> void:
	if flame:
		for i in 7:
			var axis := Vector2.from_angle(angle + lerpf(-half*.81,half*.81,i/6.0))
			var side := axis.orthogonal()
			var reach := radius*(.82+.16*sin(age*20+i*2.2))
			var width := minf(12.0,reach*.12)
			var root := Vector2.ZERO
			canvas.draw_colored_polygon(PackedVector2Array([root,axis*reach*.48+side*width,axis*reach*.69+side*width*.3,axis*reach,axis*reach*.62-side*width*.75]),Color("e95828d0"))
			canvas.draw_colored_polygon(PackedVector2Array([root,axis*reach*.42+side*width*.48,axis*reach*.75,axis*reach*.37-side*width*.35]),LIGHT)
	else:
		var ribbon := PackedVector2Array()
		for i in 19:
			ribbon.append(Vector2.from_angle(angle+lerpf(-half,half,i/18.0))*radius*.94)
		for i in range(17,0,-1):
			var t := i/18.0
			ribbon.append(Vector2.from_angle(angle+lerpf(-half,half,t))*radius*(.94-.16*sin(PI*t)))
		canvas.draw_colored_polygon(ribbon,tint)

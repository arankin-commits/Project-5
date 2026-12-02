extends RefCounted
## Palette and fittings from the six supplied Foundry reference sheets.
const FINISH := preload("res://scripts/vanguard_finish.gd")
const INSIGNIA := preload("res://art/enemies/foundry_gear_insignia.svg")
const FOUNDRY_PIGMENTS := {
	"#ae7437": "#b5773c", "#30262c": "#352b30", "#e0c39a": "#e6c89d",
	"#e3a34f": "#f0b25e", "#615057": "#55464a", "#742a2b": "maroon",
	"#ad713b": "#ad713b", "#e6c89d": "#e6c89d",
}

static func finish_material(source: Material) -> Material:
	var key := source.resource_name
	if "Emissive" in key:
		return FINISH.material("#ff542b_Emissive")
	return FINISH.material(FOUNDRY_PIGMENTS.get(key, "#b5773c"))

static func apply(model: Node3D, model_id: int) -> void:
	var armor: Array = []
	var dark: Array = []
	var all_parts: Array = []
	var overall := AABB()
	var first := true
	for part in model.find_children("*","MeshInstance3D",true,false):
		var part_box: AABB = part.transform * part.get_aabb()
		overall = part_box if first else overall.merge(part_box)
		first = false
		all_parts.append({"part":part,"box":part_box})
		for surface in part.mesh.get_surface_count():
			var source: Material = part.get_active_material(surface)
			if source == null:
				continue
			var key := source.resource_name
			part.set_surface_override_material(surface,finish_material(source))
			if "30262c" in key:
				dark.append({"part":part,"box":part_box,"area":part_box.size.x*part_box.size.y})
			if "e0c39a" in key or "e6c89d" in key or "742a2b" in key:
				var box: AABB = part.transform * part.get_aabb()
				if box.size.x > 0.09 and box.size.y > 0.09:
					armor.append({"part":part,"box":box,"area":box.size.x*box.size.y})
	armor.sort_custom(func(a,b): return a.area > b.area)
	# Only the large armor plates receive insignias; do not cover joints or eyes.
	for index in mini(4,armor.size()):
		var entry: Dictionary = armor[index]
		var part: MeshInstance3D = entry.part
		var box: AABB = entry.box
		var diameter := minf(box.size.x,box.size.y)*0.48
		var anchor := Vector3(box.get_center().x,box.get_center().y,box.end.z+0.005)
		var badge := MeshInstance3D.new()
		badge.name = "ReferenceGearInsignia"
		var plate := QuadMesh.new()
		plate.size = Vector2.ONE*diameter
		badge.mesh = plate
		var decal := StandardMaterial3D.new()
		decal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		decal.alpha_scissor_threshold = 0.3
		decal.albedo_texture = INSIGNIA
		decal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		decal.cull_mode = BaseMaterial3D.CULL_DISABLED
		badge.material_override = decal
		part.add_child(badge)
		badge.transform = part.transform.affine_inverse() * Transform3D(Basis.IDENTITY,anchor)
		for corner in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),Vector2(1,1)]:
			var rivet := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = clampf(diameter*0.08,0.006,0.018)
			sphere.height = sphere.radius*2
			sphere.radial_segments = 6
			sphere.rings = 3
			rivet.mesh = sphere
			rivet.material_override = FINISH.material("#b5773c")
			part.add_child(rivet)
			rivet.transform = part.transform.affine_inverse()*Transform3D(Basis.IDENTITY,anchor+Vector3(corner.x*box.size.x*0.35,corner.y*box.size.y*0.35,0.002))
	model.set_meta("reference_art_model",model_id)
	add_signature_fittings(model_id,armor,dark,all_parts,overall)

static func fitting(part: Node3D, mesh: Mesh, material: Material, position: Vector3, basis := Basis.IDENTITY) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "ReferenceFitting"
	node.mesh = mesh
	node.material_override = material
	part.add_child(node)
	node.transform = part.transform.affine_inverse()*Transform3D(basis,position)
	return node

static func box(part: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	fitting(part,mesh,material,at)

static func disk(part: Node3D, at: Vector3, radius: float, depth: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = depth
	mesh.radial_segments = 16
	fitting(part,mesh,material,at,Basis(Vector3.RIGHT,PI/2))

static func add_signature_fittings(id: int, armor: Array, dark: Array, parts: Array, bounds: AABB) -> void:
	if armor.is_empty():
		return
	var brass := FINISH.material("#b5773c")
	var ivory := FINISH.material("#e6c89d")
	var iron := FINISH.material("#352b30")
	var red := FINISH.material("#ff542b_Emissive")
	var maroon := FINISH.material("maroon")
	var humanoid := id not in [9,11,12,13,14,26,27,28,29,30]
	var height := bounds.size.y
	var entry: Dictionary = armor[0]
	if humanoid:
		var torso_score := INF
		for candidate in armor:
			var cb: AABB = candidate.box
			var score := absf(cb.get_center().x)*3.0 + absf(cb.get_center().y-(bounds.position.y+height*0.62))
			if score < torso_score:
				torso_score = score
				entry = candidate
	var torso: Node3D = entry.part
	var plate: AABB = entry.box
	var center := plate.get_center()
	var front := plate.end.z+0.012
	if humanoid:
		# The sheets show a dark boiler housing with vertical hot slots below
		# the cream chest plate; keep the insignia above the glowing vents.
		var w := minf(plate.size.x*0.56,height*0.18)
		var h := height*0.10
		var vent := Vector3(center.x,plate.position.y-h*0.15,front)
		box(torso,vent,Vector3(w+0.028,h+0.026,0.035),brass)
		box(torso,vent+Vector3(0,0,0.022),Vector3(w,h,0.02),iron)
		for bar in 3:
			box(torso,vent+Vector3((bar-1)*w*0.26,0,0.037),Vector3(w*0.11,h*0.8,0.013),red)
		# Visor slits and headgear follow the animated head, not the torso.
		var head: Dictionary = parts[0]
		var best := INF
		for candidate in parts:
			var head_box: AABB = candidate.box
			var at := head_box.get_center()
			var score := absf(at.x-bounds.get_center().x)+absf(at.y-(bounds.position.y+height*0.90))
			if score < best and head_box.size.x > height*0.06:
				best = score
				head = candidate
		var hb: AABB = head.box
		var hp: Node3D = head.part
		var face := Vector3(hb.get_center().x,hb.get_center().y,hb.end.z+0.008)
		box(hp,face,Vector3(height*0.10,height*0.09,0.025),iron)
		for bar in 2:
			box(hp,face+Vector3((bar-0.5)*height*0.028,0,0.020),Vector3(height*0.013,height*0.065,0.012),red)
		for side in [-1,1]:
			var target := Vector3(side*height*0.16,hb.get_center().y-height*0.11,center.z)
			var shoulder: Dictionary = parts[0]
			var nearest := INF
			for candidate in parts:
				var cb: AABB = candidate.box
				var distance := cb.get_center().distance_to(target)
				if distance < nearest:
					nearest = distance
					shoulder = candidate
			var shell := SphereMesh.new()
			shell.radius = height*0.085
			shell.height = height*0.105
			shell.radial_segments = 12
			shell.rings = 6
			var shell_pos: Vector3 = shoulder.box.get_center()+Vector3(0,height*0.018,0)
			fitting(shoulder.part,shell,ivory,shell_pos)
		if id in [16,20]:
			var hat := CylinderMesh.new()
			hat.bottom_radius = height*0.11
			hat.top_radius = height*0.035
			hat.height = height*0.045
			hat.radial_segments = 8
			fitting(hp,hat,brass,Vector3(hb.get_center().x,hb.end.y+height*0.018,hb.get_center().z))
		if id in [4,10,15,16,20,21,23]:
			var banner_pos := Vector3(center.x,plate.position.y-height*0.15,front+0.018)
			box(torso,banner_pos,Vector3(height*0.16,height*0.30,0.018),brass)
			box(torso,banner_pos+Vector3(0,0,0.014),Vector3(height*0.14,height*0.28,0.012),maroon)
			var badge := QuadMesh.new()
			badge.size = Vector2.ONE*height*0.10
			var print_material := StandardMaterial3D.new()
			print_material.albedo_texture = INSIGNIA
			print_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			fitting(torso,badge,print_material,banner_pos+Vector3(0,height*0.035,0.025))
		if id in [2,7,17,19,22,24,25]:
			var chimney := CylinderMesh.new()
			chimney.top_radius = height*0.035
			chimney.bottom_radius = height*0.035
			chimney.height = height*0.25
			fitting(torso,chimney,iron,Vector3(center.x-height*0.12,plate.end.y+height*0.02,plate.position.z))
			var gauge := Vector3(center.x+height*0.10,plate.end.y+height*0.05,front)
			disk(torso,gauge,height*0.055,0.025,brass)
			disk(torso,gauge+Vector3(0,0,0.016),height*0.043,0.01,ivory)
			box(torso,gauge+Vector3(0,height*0.013,0.025),Vector3(height*0.005,height*0.037,0.005),iron)
	if id == 5 and not dark.is_empty():
		dark.sort_custom(func(a,b): return a.area > b.area)
		var shield: Node3D = dark[0].part
		var sb: AABB = dark[0].box
		for side in [-1,1]:
			var pos := Vector3(sb.get_center().x+side*sb.size.x*0.33,sb.get_center().y,sb.end.z+0.015)
			box(shield,pos,Vector3(sb.size.x*0.09,sb.size.y*0.85,0.025),brass)
			box(shield,pos+Vector3(0,0,0.020),Vector3(sb.size.x*0.035,sb.size.y*0.55,0.01),red)
	if id in [27,30]:
		# Reference drone optics: black recessed lenses with a hot red iris.
		var lens := Vector3(center.x,center.y,front)
		disk(torso,lens,minf(plate.size.x,plate.size.y)*0.25,0.045,brass)
		disk(torso,lens+Vector3(0,0,0.025),minf(plate.size.x,plate.size.y)*0.20,0.02,iron)
		disk(torso,lens+Vector3(0,0,0.04),minf(plate.size.x,plate.size.y)*0.11,0.01,red)
	if id in [11,13,14,26,28,29]:
		var wings := 0
		for panel in armor:
			var wb: AABB = panel.box
			if absf(wb.get_center().x) < height*0.15 or wb.size.x < height*0.10:
				continue
			var edge := Vector3(wb.get_center().x,wb.position.y+wb.size.y*0.18,wb.end.z+0.008)
			box(panel.part,edge,Vector3(wb.size.x*0.70,maxf(0.006,height*0.008),0.008),red)
			wings += 1
			if wings >= 4:
				break

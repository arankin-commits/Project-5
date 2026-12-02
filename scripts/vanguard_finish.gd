extends RefCounted

const PAINT := preload("res://scripts/vanguard_paint.gdshader")
# Shadow, reflected light, local color and edge highlight from the tower painting.
# Keys are the authored GLB materials, shared by the original rig and fitted armor.
const PALETTES := {
	"maroon": ["271723","4d2433","852d37","bd6046"],
	"#e6c89d": ["563d43","ab7763","edbc88","ffedc9"],
	"#b5773c": ["38202c","94502e","da8c3f","ffd58d"],
	"#ad713b": ["331f2b","754233","b66b36","f3ae62"],
	"#f0b25e": ["4b2d34","aa602e","eea34c","ffe5a6"],
	"#352b30": ["1b141f","382a35","51404a","936e64"],
	"#55464a": ["231a28","42313f","66505b","a6847c"],
	"#65545a": ["211a26","392d37","50444c","877076"],
	"#ff542b": ["661b23","ba3028","fa5229","ffa554"],
	"#ff542b_Emissive": ["681927","ce2729","ff4024","ffc15d"],
}

static var finishes: Dictionary = {}

static func apply(meshes: Array) -> void:
	for part: MeshInstance3D in meshes:
		for index in part.mesh.get_surface_count():
			var source := part.get_active_material(index)
			if not source or not PALETTES.has(source.resource_name):
				continue
			var key := source.resource_name
			part.set_surface_override_material(index,material(key, true))

static func material(key: String, mirrored := false) -> ShaderMaterial:
	var cache_key := key + ("_mirrored" if mirrored else "")
	if not finishes.has(cache_key):
		var finish := ShaderMaterial.new()
		finish.shader = PAINT
		var slots := ["shade","half_tone","pigment","glint"]
		for i in slots.size():
			finish.set_shader_parameter(slots[i],Color(PALETTES[key][i]))
		finish.set_shader_parameter("enamel",key == "#e6c89d")
		finish.set_shader_parameter("luminous",key.ends_with("_Emissive"))
		finish.set_shader_parameter("key_x",0.49 if mirrored else -0.49)
		finishes[cache_key] = finish
	return finishes[cache_key]

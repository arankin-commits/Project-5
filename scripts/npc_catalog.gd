extends RefCounted

const KEY_BLACK_SHADER := preload("res://scripts/key_black.gdshader")

const NPCS := {
	"pilot": {"name":"Varun", "role":"Pilot", "appearance":"Aviator outfit and glasses, curly hair", "file":"Pilot", "anchor":Vector2(205,965), "scale":0.13, "key_black":true, "split":[Vector2(490,0),Vector2(490,350),Vector2(385,650),Vector2(360,1086)], "lines":["Varun: Engines steady. I'll keep the Flying Liberty in the air.", "Come back in one piece. I'd rather fly you home than lose your signal."]},
	"copilot": {"name":"Daijsha", "role":"Copilot", "appearance":"Black, likes music", "file":"Copilot", "anchor":Vector2(200,960), "scale":0.13, "split":[Vector2(390,0),Vector2(390,700),Vector2(315,900),Vector2(315,1086)], "lines":["Daijsha: Charts checked, and I queued a new track for later.", "Varun watches the horizon. I keep the beat and watch everything else."]},
	"handler": {"name":"Vira", "role":"Handler", "appearance":"Older woman, not elderly, stern", "file":"Handler", "anchor":Vector2(290,1015), "scale":0.13, "split":[Vector2(490,0),Vector2(490,1086)], "lines":["Your signal is stable. The sync chamber brings you back when a dive ends.", "Rest your mind between drops and prepare before reconnecting."]},
	"cook": {"name":"Cassandra", "role":"Cook", "appearance":"Older woman, not elderly, strict but playful", "file":"Cook", "anchor":Vector2(250,1015), "scale":0.13, "key_black":true, "split":[Vector2(470,0),Vector2(470,1086)], "lines":["Sit down and eat when you can. Nobody dives well hungry.", "And tell James and Sarah to quit bickering near my oven!"]},
	"kids": {"name":"James & Sarah", "role":"Kids", "appearance":"Boy (James) and girl (Sarah) sitting on the stools eating; similar looking, not twins, bicker a lot", "file":"Kids", "anchor":Vector2(210,785), "scale":0.18, "split":[Vector2(420,0),Vector2(420,700),Vector2(375,860),Vector2(350,1086)], "lines":["James: Bet I could steer a giant robot faster than Sarah!", "Sarah: You can't even steer your spoon without spilling, James."]},
	"old_man": {"name":"Leroy", "role":"Sleeping Guy", "appearance":"Old guy, grey hair, beard, asleep on the couch with a newspaper over his face", "file":"Sleeping old man", "anchor":Vector2(300,825), "scale":0.23, "split":[Vector2(620,0),Vector2(620,470),Vector2(560,620),Vector2(420,830),Vector2(350,1086)], "lines":["...Hmm? If the ship is still in the clouds, it can wait.", "Wake me when Cassandra's tea is ready. Not a minute before."]},
	"engineer": {"name":"May", "role":"The Engineer", "appearance":"Bright red hair; builds and upgrades robots using blueprints collected during runs", "file":"engineer", "anchor":Vector2(250,980), "scale":0.16, "split":[Vector2(470,0),Vector2(470,530),Vector2(390,680),Vector2(390,1086)], "lines":["Bring me blueprints from your dives and I can upgrade your robots!", "The skill terminal's ready whenever you want to tune your cores."]},
	"mechanic": {"name":"Irusha", "role":"Mechanic", "appearance":"Repairs the ship", "file":"Mechanic", "anchor":Vector2(230,980), "scale":0.15, "key_black":true, "split":[Vector2(420,0),Vector2(420,540),Vector2(395,1086)], "lines":["Hull rivets are holding, and I'm clearing space for more deck rooms.", "Leave the ship repairs to me. Focus on coming back intact."]},
	"cyber_security": {"name":"Andrew", "role":"Cybersecurity", "appearance":"Lanky, black hair, bags under eyes; protects the player connection to the robot so it can't be tracked", "file":"Cyber Security", "anchor":Vector2(230,1025), "scale":0.13, "split":[Vector2(430,0),Vector2(430,730),Vector2(365,900),Vector2(365,1086)], "lines":["I've routed your link through twelve relays so it can't be traced."]},
	"info_broker": {"name":"Info Broker", "role":"Info Broker", "appearance":"Not seen physically; finds information for a price", "file":"Info Broker", "anchor":Vector2(235,845), "scale":0.15, "split":[Vector2(460,0),Vector2(460,1086)], "lines":["Information has a way of finding its audience—for the right price."]},
	"josh": {"name":"Josh", "file":"res://characters/MC/Main Character.png", "anchor":Vector2(205,965), "scale":0.13, "split":[Vector2(450,0),Vector2(450,1086)]},
	"main_character": {"name":"Josh", "file":"res://characters/MC/Main Character.png", "anchor":Vector2(205,965), "scale":0.13, "split":[Vector2(450,0),Vector2(450,1086)]}
}

static func get_lines(id: String) -> Array:
	var tree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var config = tree.root.get_node_or_null("RunConfig")
		if config != null and config.has_method("get_npc_dialogue"):
			var custom: Array = config.get_npc_dialogue(id)
			if custom.size() > 0:
				return custom
	return NPCS[id].lines if NPCS.has(id) and NPCS[id].has("lines") else []

static func visual(id: String, portrait := false) -> Polygon2D:
	var data: Dictionary = NPCS[id]
	var points := PackedVector2Array()
	if portrait:
		for point in data.split:
			points.append(point)
		points.append(Vector2(1448,1086))
		points.append(Vector2(1448,0))
	else:
		points.append(Vector2.ZERO)
		for point in data.split:
			points.append(point)
		points.append(Vector2(0,1086))
	var art := Polygon2D.new()
	var file_path: String = str(data.file)
	if not file_path.begins_with("res://"):
		file_path = "res://characters/NPCS/" + file_path + ".png"
	art.texture = load(file_path)
	art.polygon = points
	art.uv = points
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if data.get("key_black", false):
		# These three supplied sheets are RGB; key their black matte at draw time.
		var material := ShaderMaterial.new()
		material.shader = KEY_BLACK_SHADER
		art.material = material
	return art

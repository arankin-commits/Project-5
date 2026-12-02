class_name ArchProgression
extends RefCounted

## XP and currency coordination connecting Dodge, SkillTree, and HUD.

var xp := 0
var special_items := 0
var core_progression: Node
var skill_tree := preload("res://scripts/architecture/SkillTree.gd").new()
var hud_controller: RefCounted

func bind(progression_node: Node, hud_ref: RefCounted = null) -> void:
	core_progression = progression_node
	hud_controller = hud_ref
	skill_tree.bind(progression_node)
	sync_from_core()

func sync_from_core() -> void:
	if is_instance_valid(core_progression):
		xp = int(core_progression.get("xp"))
		special_items = int(core_progression.get("special_items"))
	if hud_controller != null and hud_controller.has_method("on_progression_updated"):
		hud_controller.on_progression_updated(xp, special_items)

func award(xp_delta: int, item_delta := 0) -> void:
	if is_instance_valid(core_progression) and core_progression.has_method("award"):
		core_progression.award(xp_delta, item_delta)
	sync_from_core()

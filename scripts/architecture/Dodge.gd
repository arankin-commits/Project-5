class_name ArchDodge
extends RefCounted

## Dash and perfect dodge controller interacting with Player, Progression, and SkillTree.

var skill_tree: RefCounted
var progression: RefCounted

func bind(tree: RefCounted, prog: RefCounted = null) -> void:
	skill_tree = tree
	progression = prog

func max_charges(player: CharacterBody2D) -> int:
	var fallback: Array[String] = []
	if is_instance_valid(player) and player.get("skills") != null:
		fallback.assign(player.skills)
	if skill_tree != null and skill_tree.has_skill("double_dodge", fallback):
		return 2
	return 2 if fallback.has("double_dodge") else 1

func on_perfect_dodge(player: CharacterBody2D) -> void:
	if not is_instance_valid(player):
		return
	player.perfect_reward_timer = 5.0
	var fallback: Array[String] = []
	if player.get("skills") != null:
		fallback.assign(player.skills)
	if (skill_tree != null and skill_tree.has_skill("perfect_reprisal", fallback)) or fallback.has("perfect_reprisal"):
		player.perfect_damage_timer = 5.0
	if progression != null:
		progression.sync_from_core()

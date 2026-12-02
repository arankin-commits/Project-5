class_name ArchSkillTree
extends RefCounted

## Upgrades and unlocked skills adapter connected to CoreProgression and Dodge.

var progression_source: Node

func bind(progression: Node) -> void:
	progression_source = progression

func unlocked_skills(fallback: Array[String] = []) -> Array[String]:
	if is_instance_valid(progression_source) and progression_source.get("unlocked_skills") != null:
		var list: Array[String] = []
		list.assign(progression_source.unlocked_skills)
		return list
	return fallback

func has_skill(skill_id: String, fallback: Array[String] = []) -> bool:
	return unlocked_skills(fallback).has(skill_id)

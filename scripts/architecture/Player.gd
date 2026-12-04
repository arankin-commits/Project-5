class_name ArchPlayer
extends RefCounted

## Player coordinator holding EnergyBlast, EnergyRecharge, Grapple, GroundSlam, and Dodge subsystems.

var actor: CharacterBody2D
var energy_blast := preload("res://scripts/architecture/EnergyBlast.gd").new()
var energy_recharge := preload("res://scripts/architecture/EnergyRecharge.gd").new()
var grapple := preload("res://scripts/architecture/Grapple.gd").new()
var ground_slam := preload("res://scripts/architecture/GroundSlam.gd").new()
var dodge := preload("res://scripts/architecture/Dodge.gd").new()

func bind(player_node: CharacterBody2D, prog: RefCounted = null) -> void:
	actor = player_node
	var tree: RefCounted = prog.skill_tree if prog != null else preload("res://scripts/architecture/SkillTree.gd").new()
	dodge.bind(tree, prog)

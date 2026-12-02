class_name ArchMain
extends RefCounted

## Top-level game coordinator wiring WaveManager, HUD, Player, Progression, and SkillTree.

var run_node: Node2D
var wave_manager := preload("res://scripts/architecture/WaveManager.gd").new()
var hud := preload("res://scripts/architecture/HUD.gd").new()
var progression := preload("res://scripts/architecture/Progression.gd").new()
var player := preload("res://scripts/architecture/Player.gd").new()

func bind(owner_run: Node2D, hud_node: CanvasLayer, player_node: CharacterBody2D, core_progression: Node) -> void:
	run_node = owner_run
	hud.bind(hud_node)
	wave_manager.bind(owner_run, hud)
	progression.bind(core_progression, hud)
	player.bind(player_node, progression)

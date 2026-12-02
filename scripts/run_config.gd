extends Node

const ROBOT_STATS := {
	"heavy": {"speed": 0.7, "health": 1.5, "damage": 1.3, "backstab": 2.0},
	"light": {"speed": 1.25, "health": 0.6, "damage": 0.7, "backstab": 6.0},
	"medium": {"speed": 1.0, "health": 1.0, "damage": 1.0, "backstab": 2.0}
}

const DIFFICULTIES := {
	"baby": {"name":"Baby mode", "description":"For those who wish to come home and relax from a stressful workday on a roguelite. Enemies are much weaker.", "strength":0.5},
	"standard": {"name":"Standard", "description":"The base difficulty of the game", "strength":1.0},
	"hard": {"name":"Hard", "description":"For those who want an actual challenge. Enemies are stronger", "strength":1.5},
	"buckley": {"name":"Buckley’s Chance", "description":"For those tired of playing roguelites, we present the roguelike mode or hardcore for the uncultured swine. There are no permanent upgrades once you die that’s it.", "strength":1.0},
	"daemon": {"name":"Daemon", "description":"For the psychopaths that would actually choose to do this. Enemies are stronger and there are no permanent upgrades once you die that’s it.", "strength":1.5}
}
var difficulty := "standard"
var total_dives := 0

func hardcore() -> bool:
	return difficulty in ["buckley", "daemon"]

func enemy_strength() -> float:
	return float(DIFFICULTIES.get(difficulty, DIFFICULTIES.standard).strength)

var robot_type := "medium"
const ROUTES := {
	"above_ground": ["storage", "flying_ship_gallery", "executive", "summit_chambers"],
	"below_ground": ["maintenance", "factory", "boiler", "toxin_refinery"]
}
const BIOME_DATA := {
	"maintenance": "res://data/blockouts/maintenance.json",
	"factory": "res://data/blockouts/factory.json",
	"boiler": "res://data/blockouts/boiler.json",
	"toxin_refinery": "res://data/blockouts/toxin_refinery.json"
}
var route := "below_ground"
var biome := "maintenance"
var modifiers := {
	"overclocked_enemies": false,
	"reinforcements": false,
	"fragile_frame": false
}
signal schedule_changed

const TIME_SLOTS := ["8:00 AM", "12:00 PM", "4:00 PM", "8:00 PM"]
const MAX_RUNS_PER_DAY := 4

var active := false
var run_seed := 0
var best_room := 0
var victories := 0
var runs_completed := 0
var skill_tree_opened_after_run := false
var sync_return_pending := false
var current_day := 1
var current_time_slot := 0
var current_time := "8:00 AM"
var current_run_opportunity := "8:00 AM"
var runs_completed_today := 0
var runs_missed_today := 0
var runs_missed_yesterday := 0
var needs_rest := false
var completed_run_opportunities: Array = []
var skipped_run_opportunities: Array = []
var first_run_rest_dialogue_shown := false
# Standard elements catalog: const ELEMENTS := ["fire", "water", "lightning", "ice", "wind", "earth"]
const BASE_ELEMENTS := ["fire", "water", "lightning", "ice", "wind", "earth"]
var ELEMENTS: Array = ["fire", "water", "lightning", "ice", "wind", "earth"]
var core_elements: Array = []
var core_limit := 1
var trap_buff_active := false
var shop_rewards_count := 0
const MAX_SHOP_REWARDS := 2

func get_all_elements() -> Array[String]:
	var list: Array[String] = ["fire", "water", "lightning", "ice", "wind", "earth"]
	var loop = Engine.get_main_loop()
	if loop != null and loop is SceneTree and loop.root != null and loop.root.has_node("CoreProgression"):
		var prog = loop.root.get_node("CoreProgression")
		if prog.has_skill("toxin_mastery"):
			list.append("toxin")
	return list

func refresh_elements() -> void:
	ELEMENTS = get_all_elements()

func start_run(selected_robot: String, selected_modifiers: Dictionary, selected_route := "below_ground") -> bool:
	if not can_start_run():
		return false
	if not ROBOT_STATS.has(selected_robot) or not ROUTES.has(selected_route):
		return false
	var first: String = ROUTES[selected_route][0]
	if not BIOME_DATA.has(first):
		return false
	route = selected_route
	biome = first
	robot_type = selected_robot
	for key in modifiers:
		modifiers[key] = bool(selected_modifiers.get(key, false))
	total_dives += 1
	active = true
	core_elements.clear()
	refresh_elements()
	core_limit = get_node("/root/CoreProgression").core_capacity()
	sync_return_pending = false
	trap_buff_active = false
	shop_rewards_count = 0
	run_seed = randi()
	return true

func next_biome() -> String:
	var path: Array = ROUTES[route]
	var index := path.find(biome)
	return str(path[index+1]) if index >= 0 and index+1 < path.size() else ""

func end_run() -> void:
	var was_active := active
	if was_active:
		get_node("/root/ShipCrew").returned_from_run()
		runs_completed += 1
		needs_rest = true
		if not completed_run_opportunities.has(current_run_opportunity):
			completed_run_opportunities.append(current_run_opportunity)
		runs_completed_today = completed_run_opportunities.size()
	active = false
	sync_return_pending = true
	trap_buff_active = false
	shop_rewards_count = 0
	schedule_changed.emit()
	get_node("/root/SaveSlots").save_current()

func reset_daily_schedule() -> void:
	current_day = 1
	current_time_slot = 0
	current_time = TIME_SLOTS[0]
	current_run_opportunity = TIME_SLOTS[0]
	runs_completed_today = 0
	runs_missed_today = 0
	runs_missed_yesterday = 0
	needs_rest = false
	completed_run_opportunities.clear()
	skipped_run_opportunities.clear()
	first_run_rest_dialogue_shown = false
	schedule_changed.emit()

func is_slot_completed() -> bool:
	return completed_run_opportunities.has(current_run_opportunity)

func is_last_slot_of_day() -> bool:
	return current_time_slot >= TIME_SLOTS.size() - 1

func can_start_run() -> bool:
	return not needs_rest and runs_completed_today < MAX_RUNS_PER_DAY and not is_slot_completed()

func is_sync_machine_locked() -> bool:
	return not can_start_run()

func is_blocked_by_yesterday_missed_runs() -> bool:
	return runs_missed_yesterday > 0 and not needs_rest and not is_slot_completed()

func get_missed_yesterday_message() -> String:
	if runs_missed_yesterday == 1:
		return "I've gotten enough rest. I already missed 1 run yesterday. I need to step it up."
	return "I've gotten enough rest. I've already missed %d runs yesterday. I need to step it up." % runs_missed_yesterday

func attempt_rest() -> Dictionary:
	if is_blocked_by_yesterday_missed_runs():
		return {"allowed": false, "reason": "missed_yesterday", "message": get_missed_yesterday_message()}
	var is_end := is_last_slot_of_day()
	return {
		"allowed": true,
		"is_end_of_day": is_end,
		"prompt": "Would you like to end the day?" if is_end else "Would you like to pass the time?"
	}

func confirm_rest() -> Dictionary:
	var check := attempt_rest()
	if not bool(check.get("allowed", false)):
		return check
	var skipped := false
	if not needs_rest and not is_slot_completed():
		skipped = true
		if not skipped_run_opportunities.has(current_run_opportunity):
			skipped_run_opportunities.append(current_run_opportunity)
		runs_missed_today = skipped_run_opportunities.size()
	if bool(check.get("is_end_of_day", false)):
		runs_missed_yesterday = runs_missed_today
		current_day += 1
		current_time_slot = 0
		current_time = TIME_SLOTS[0]
		current_run_opportunity = TIME_SLOTS[0]
		runs_completed_today = 0
		runs_missed_today = 0
		completed_run_opportunities.clear()
		skipped_run_opportunities.clear()
		needs_rest = false
	else:
		current_time_slot = mini(current_time_slot + 1, TIME_SLOTS.size() - 1)
		current_time = TIME_SLOTS[current_time_slot]
		current_run_opportunity = TIME_SLOTS[current_time_slot]
		needs_rest = false
	schedule_changed.emit()
	var saves = get_node_or_null("/root/SaveSlots")
	if saves != null and saves.has_method("save_current"):
		saves.save_current()
	return {"allowed": true, "is_end_of_day": bool(check.get("is_end_of_day", false)), "skipped": skipped}

func get_sync_blocked_dialogue() -> Array:
	if get_runs_completed() <= 1 and not first_run_rest_dialogue_shown:
		first_run_rest_dialogue_shown = true
		var saves = get_node_or_null("/root/SaveSlots")
		if saves != null and saves.has_method("save_current"):
			saves.save_current()
		return [
			{
				"speaker": "VIRA",
				"portrait": "handler",
				"text": "What are you doing? You know need to rest your brain after a dive; you know this. Why don't you go explore the ship? We haven't been here for long. Also, the red-haired mechanic, May. The engineering room is out the door on the left."
			}
		]
	return [
		{
			"speaker": "JOSH",
			"portrait": "josh",
			"text": "I need to get some rest before heading back in."
		}
	]

func get_runs_completed() -> int:
	var crew = get_node_or_null("/root/ShipCrew")
	var crew_returns: int = crew.return_count if crew != null else 0
	return maxi(runs_completed, crew_returns)

func mark_skill_tree_opened() -> void:
	if not skill_tree_opened_after_run:
		skill_tree_opened_after_run = true
		var saves = get_node_or_null("/root/SaveSlots")
		if saves != null and saves.has_method("save_current"):
			saves.save_current()

func get_npc_dialogue(npc_id: String) -> Array:
	if get_runs_completed() >= 1 and not skill_tree_opened_after_run:
		match npc_id:
			"handler":
				return [
					{
						"speaker": "VIRA",
						"portrait": "handler",
						"text": "What are you doing? You know need to rest your brain after a dive; you know this. Why don't you go explore the ship? We haven't been here for long. Also, the red-haired mechanic, May. The engineering room is out the door on the left."
					}
				]
			"mechanic":
				return [
					{
						"speaker": "IRUSHA",
						"portrait": "mechanic",
						"text": "Heya Josh. May’s been bugging me all day about this machine of hers; why don’t you go talk to her?"
					}
				]
			"engineer":
				return [
					{
						"speaker": "MAY",
						"portrait": "engineer",
						"text": "Why hello there, my fellow bipedal primate, I have used my grand ingenuity to create that machine in the middle of the room. What machine, you ask? The large one in front of your face. Well, pray tell, what does it do? I’m glad you asked, my meat-headed companion; this machine is able to strengthen the core of your combat robots. All you need to do is fight, and this puppy’ll do the rest. Through an automated telemetry acquisition system, it continuously receives, processes, and analyzes combat data transmitted from your robot, cataloging everything from energy consumption and elemental output to combat efficiency and core performance. Using advanced adaptive algorithms, it identifies structural inefficiencies…"
					},
					{
						"speaker": "JOSH",
						"portrait": "josh",
						"text": "As much as I would love to hear more about the.. Intricacies of this machine of yours, how about we keep it short?"
					},
					{
						"speaker": "MAY",
						"portrait": "engineer",
						"text": "Fine. Do fight. Get strong. Was that short enough?"
					},
					{
						"speaker": "JOSH",
						"portrait": "josh",
						"text": "Very funny. I’ll listen to the whole rundown later. Just give the synopsis."
					},
					{
						"speaker": "MAY",
						"portrait": "engineer",
						"text": "Basically, the power you siphon from enemies can be used to strengthen your robot cores; it’s easier shown than told. Why don’t you walk over there and test it out?"
					}
				]
	elif skill_tree_opened_after_run:
		match npc_id:
			"engineer":
				return [
					{
						"speaker": "MAY",
						"portrait": "engineer",
						"text": "Sooooooooo what you’d think? Impressive right. Genius even."
					},
					{
						"speaker": "JOSH",
						"portrait": "josh",
						"text": "Yeah, I gotta admit it’s impressive. This’ll be a big help, thanks."
					},
					{
						"speaker": "MAY",
						"portrait": "engineer",
						"text": "No problem, just make sure to find some aether cores or, even better, some Lancrest blueprints. Oh, if only he wasn’t so evil."
					}
				]
	return []

func consume_sync_return() -> bool:
	var pending := sync_return_pending
	sync_return_pending = false
	return pending

func max_health() -> int:
	return roundi(50 * ROBOT_STATS[robot_type]["health"]) - (30 if modifiers["fragile_frame"] else 0)

func robot_stats() -> Dictionary:
	return ROBOT_STATS[robot_type]

func is_element_reward(reward: String) -> bool:
	refresh_elements()
	return reward.begins_with("core_") and ELEMENTS.has(reward.trim_prefix("core_"))

func available_elements() -> Array[String]:
	refresh_elements()
	var available: Array[String] = []
	if core_elements.size() < core_limit:
		for element in ELEMENTS:
			if not core_elements.has(element):
				available.append(element)
	return available

func pick_element(element: String) -> bool:
	if not available_elements().has(element):
		return false
	core_elements.append(element)
	return true

func enemy_count() -> int:
	return 5 if modifiers["reinforcements"] else 3

const BASE_MEDIUM_ROBOT_SPEED := 265.0

func enemy_speed() -> float:
	return 130.0 if modifiers["overclocked_enemies"] else 104.0

func get_base_enemy_speed_by_size(size_category: String) -> float:
	var base_medium := BASE_MEDIUM_ROBOT_SPEED
	var heavy_speed := base_medium * ROBOT_STATS["heavy"]["speed"]
	match size_category.to_lower().strip_edges():
		"tiny":
			return base_medium * 1.25
		"small":
			return base_medium * 1.15
		"medium":
			return base_medium
		"large":
			return heavy_speed
		_:
			return base_medium

func get_enemy_speed_by_size(size_category: String) -> float:
	var base_spd := get_base_enemy_speed_by_size(size_category)
	var mult: float = (enemy_speed() / 104.0)
	return base_spd * mult

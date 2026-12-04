extends CockpitInteractable
class_name SeatInteractable

@export var sit_position := Vector2.ZERO
@export var sit_facing := Vector2.DOWN

func activate(room: Node) -> void:
	if room == null:
		return
	var time_hud = room.get_node_or_null("ShipTimeHUD")
	if time_hud == null:
		var ship_menu = room.get_node_or_null("ShipMenu")
		if ship_menu != null:
			time_hud = ship_menu.get_node_or_null("ShipTimeHUD")
	if time_hud != null and time_hud.has_method("request_rest"):
		var seat := sit_position if sit_position != Vector2.ZERO else global_position
		time_hud.request_rest(room, seat, sit_facing)

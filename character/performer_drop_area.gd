
extends Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("instrument_name")


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var performer = get_parent()

	if not performer is MelodiaPerformer:
		push_warning("DropArea parent is not a MelodiaPerformer.")
		return

	var song_screen = get_tree().get_first_node_in_group(
		"song_screen_controller"
	)

	if song_screen == null:
		push_warning("Song screen controller not found.")
		return

	song_screen.assign_to_performer(
		performer,
		str(data["instrument_name"])
	)

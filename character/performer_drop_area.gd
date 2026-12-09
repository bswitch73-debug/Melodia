
extends Control

var song_screen = get_tree().get_first_node_in_group(
	"song_screen_controller"
)
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("instrument_name")


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var performer = get_parent()

	var song_screen = get_tree().get_first_node_in_group("song_screen")

	if song_screen == null:
		push_warning("Song screen not found.")
		return

	song_screen.assign_to_performer(
		performer,
		str(data["instrument_name"])
	)

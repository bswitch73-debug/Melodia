
extends Button


func _get_drag_data(_at_position: Vector2) -> Variant:
	var performer = get_parent().get_parent().get_parent()

	if not performer is MelodiaPerformer:
		return null

	if not performer.has_instrument():
		return null

	var instrument_name = performer.assigned_instrument_name

	var preview := duplicate() as Button
	preview.disabled = true
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.modulate.a = 0.85

	set_drag_preview(preview)

	return {
		"instrument_name": instrument_name
	}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		if not get_viewport().gui_is_drag_successful():
			var performer = get_parent().get_parent().get_parent()

			var song_screen = get_tree().get_first_node_in_group(
				"song_screen_controller"
			)

			if song_screen != null and performer.has_instrument():
				song_screen.remove_from_performer(performer)

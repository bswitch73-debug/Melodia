
extends Button


func _get_drag_data(_at_position: Vector2) -> Variant:
	# Get the performer that owns this button.
	var performer = get_parent().get_parent().get_parent()

	if not performer is MelodiaPerformer:
		return null

	if not performer.has_instrument():
		return null

	# Get the assigned instrument name from the performer.
	var instrument_name: String = performer.assigned_instrument_name

	if instrument_name.is_empty():
		return null

	# Create a preview with the same dimensions as this button.
	var preview := Button.new()

	preview.text = text
	preview.icon = icon
	preview.theme = theme
	preview.custom_minimum_size = size
	preview.size = size

	preview.disabled = true
	preview.focus_mode = Control.FOCUS_NONE
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.modulate.a = 0.85

	set_drag_preview(preview)

	return {
		"instrument_name": instrument_name
	}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:

		# If the instrument wasn't dropped onto a valid target,
		# return it to its original instrument list position.
		if not get_viewport().gui_is_drag_successful():

			var performer = get_parent().get_parent().get_parent()

			if not performer is MelodiaPerformer:
				return

			var song_screen = get_tree().get_first_node_in_group(
				"song_screen_controller"
			)

			if song_screen != null and performer.has_instrument():
				song_screen.remove_from_performer(performer)

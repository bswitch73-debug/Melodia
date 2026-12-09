extends Button

func _get_drag_data(_at_position: Vector2) -> Variant:
	var instrument_name: String = str(
		get_meta("instrument_name", "")
	)

	if instrument_name.is_empty():
		return null

	# Create a visual copy to follow the pointer.
	var preview := duplicate() as Button
	preview.disabled = true
	preview.focus_mode = Control.FOCUS_NONE
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.modulate.a = 0.85

	set_drag_preview(preview)

	return {"instrument_name": instrument_name}

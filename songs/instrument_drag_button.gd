extends Button

func _get_drag_data(_at_position: Vector2) -> Variant:
	var instrument_name: String = str(
		get_meta("instrument_name", "")
	)

	if instrument_name.is_empty():
		return null

	return {"instrument_name": instrument_name}


extends Button

var dragged_instrument_name: String = ""


func _get_drag_data(_at_position: Vector2) -> Variant:

	var performer = get_parent().get_parent().get_parent()

	if not performer is MelodiaPerformer:
		return null

	if not performer.has_instrument():
		return null

	dragged_instrument_name = performer.assigned_instrument_name

	if dragged_instrument_name.is_empty():
		return null

	var preview := Button.new()

	preview.text = text
	preview.custom_minimum_size = size
	preview.size = size

	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		preview.add_theme_stylebox_override(
			style_name,
			StyleBoxEmpty.new()
		)

	preview.add_theme_color_override("font_color", Color.WHITE)

	preview.disabled = true
	preview.focus_mode = Control.FOCUS_NONE
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE

	set_drag_preview(preview)

	return {
		"instrument_name": dragged_instrument_name,
		"source_performer_id": performer.get_instance_id()
	}


# Allow dropping directly onto the instrument-name button.

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("instrument_name")


func _drop_data(_at_position: Vector2, data: Variant) -> void:

	var performer = get_parent().get_parent().get_parent()

	if not performer is MelodiaPerformer:
		return

	var song_screen = get_tree().get_first_node_in_group(
		"song_screen_controller"
	)

	if song_screen == null:
		return

	song_screen.assign_to_performer(
		performer,
		str(data["instrument_name"])
	)


func _notification(what: int) -> void:

	if what != NOTIFICATION_DRAG_END:
		return

	if dragged_instrument_name.is_empty():
		return

	var dragged_name := dragged_instrument_name
	dragged_instrument_name = ""

	if get_viewport().gui_is_drag_successful():
		return

	var performer = get_parent().get_parent().get_parent()

	if not performer is MelodiaPerformer:
		return

	var song_screen = get_tree().get_first_node_in_group(
		"song_screen_controller"
	)

	if song_screen != null:
		song_screen.remove_from_performer(performer, dragged_name)

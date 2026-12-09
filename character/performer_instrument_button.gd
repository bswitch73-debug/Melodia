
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

	# Preview only this assigned instrument button.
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
		"instrument_name": dragged_instrument_name,
		"source_performer_id": performer.get_instance_id()
	}


func _notification(what: int) -> void:
	if what != NOTIFICATION_DRAG_END:
		return

	if dragged_instrument_name.is_empty():
		return

	var dragged_name := dragged_instrument_name
	dragged_instrument_name = ""

	# Keep the instrument if it was successfully dropped.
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

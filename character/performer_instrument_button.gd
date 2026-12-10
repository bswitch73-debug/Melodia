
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
	preview.icon = icon
	preview.theme = theme
	preview.custom_minimum_size = size
	preview.size = size

	copy_button_styles(self, preview)

	preview.disabled = true
	preview.focus_mode = Control.FOCUS_NONE
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.modulate.a = 0.85

	set_drag_preview(preview)

	return {
		"instrument_name": dragged_instrument_name,
		"source_performer_id": performer.get_instance_id()
	}


func copy_button_styles(source: Button, target: Button) -> void:
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := source.get_theme_stylebox(style_name)

		if style != null:
			target.add_theme_stylebox_override(
				style_name,
				style.duplicate()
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

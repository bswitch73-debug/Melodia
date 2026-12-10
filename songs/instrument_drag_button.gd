
extends Button


func _get_drag_data(_at_position: Vector2) -> Variant:
	var instrument_name: String = str(
		get_meta("instrument_name", "")
	)

	if instrument_name.is_empty():
		return null

	var preview := Button.new()

	preview.text = text
	preview.icon = icon
	preview.theme = theme
	preview.custom_minimum_size = size
	preview.size = size

	copy_button_styles(self, preview)

	preview.add_theme_color_override(
		"font_color",
		get_theme_color("font_color")
	)
	preview.add_theme_color_override(
		"font_hover_color",
		get_theme_color("font_hover_color")
	)
	preview.add_theme_color_override(
		"font_pressed_color",
		get_theme_color("font_pressed_color")
	)

	preview.disabled = true
	preview.focus_mode = Control.FOCUS_NONE
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE

	set_drag_preview(preview)

	return {
		"instrument_name": instrument_name
	}


func copy_button_styles(source: Button, target: Button) -> void:
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style: StyleBox = source.get_theme_stylebox(style_name)

		if style != null:
			target.add_theme_stylebox_override(
				style_name,
				style.duplicate()
			)


class_name MelodiaPerformer
extends Control

var assigned_instrument_name: String = ""
var assigned_instrument: ChirpInstrument = null

var default_circle_style: StyleBoxFlat

@onready var instrument_button: Button = $DropArea/button/Button
@onready var character_circle: Panel = $CharacterCircle


func _ready() -> void:

	character_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	character_circle.z_index = -1

	# Save the original circle style.
	var current_style := character_circle.get_theme_stylebox("panel") as StyleBoxFlat

	if current_style != null:
		default_circle_style = current_style.duplicate()
	else:
		default_circle_style = StyleBoxFlat.new()

	# Random starting colour.
	var color_palette: Array[Color] = [
		Color("#9B59B6"),
		Color("#3498DB"),
		Color("#2ECC71"),
		Color("#E67E22"),
		Color("#E84393"),
		Color("#1ABC9C"),
		Color("#F1C40F"),
		Color("#E74C3C"),
		Color("#808080"),
		Color("#A9A9A9"),
		Color("#C0C0C0"),
		Color("#795548"),
		Color("#34495E")
	]

	default_circle_style.bg_color = color_palette.pick_random()

	# Empty character has no border or shadow.
	default_circle_style.set_border_width_all(0)
	default_circle_style.shadow_size = 0
	default_circle_style.shadow_offset = Vector2.ZERO

	character_circle.add_theme_stylebox_override(
		"panel",
		default_circle_style.duplicate()
	)


func assign_instrument(
	instrument_name: String,
	instrument: ChirpInstrument
) -> void:

	assigned_instrument_name = instrument_name
	assigned_instrument = instrument

	instrument_button.text = instrument_name
	instrument_button.show()


func copy_instrument_style(source: Button) -> void:

	# Copy instrument button appearance.
	instrument_button.theme = source.theme

	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:

		var style := source.get_theme_stylebox(style_name)

		if style != null:
			instrument_button.add_theme_stylebox_override(
				style_name,
				style.duplicate()
			)

	# Get the instrument button's main colour.
	var source_style := source.get_theme_stylebox("normal") as StyleBoxFlat

	if source_style == null:
		return

	# Start with the original circle shape.
	var circle_style := default_circle_style.duplicate()

	# Use the instrument's colour.
	circle_style.bg_color = source_style.bg_color

	# Add a 3px border.
	circle_style.set_border_width_all(3)
	circle_style.border_color = source_style.border_color

	# Add shadow.
	circle_style.shadow_color = source_style.shadow_color
	circle_style.shadow_size = 30
	circle_style.shadow_offset = Vector2.ZERO

	character_circle.add_theme_stylebox_override(
		"panel",
		circle_style
	)


func clear_instrument() -> void:

	assigned_instrument_name = ""
	assigned_instrument = null

	instrument_button.hide()
	instrument_button.text = ""

	# Remove copied instrument button styles.
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		instrument_button.remove_theme_stylebox_override(style_name)

	# Restore original random colour, no border or shadow.
	character_circle.add_theme_stylebox_override(
		"panel",
		default_circle_style.duplicate()
	)


func has_instrument() -> bool:
	return assigned_instrument != null

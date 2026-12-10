
class_name MelodiaPerformer
extends Control

var assigned_instrument_name: String = ""
var assigned_instrument: ChirpInstrument = null

@onready var instrument_button: Button = $DropArea/button/Button


func assign_instrument(
	instrument_name: String,
	instrument: ChirpInstrument
) -> void:
	assigned_instrument_name = instrument_name
	assigned_instrument = instrument

	instrument_button.text = instrument_name
	instrument_button.show()


func copy_instrument_style(source: Button) -> void:
	instrument_button.theme = source.theme

	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := source.get_theme_stylebox(style_name)

		if style != null:
			instrument_button.add_theme_stylebox_override(
				style_name,
				style.duplicate()
			)


func clear_instrument() -> void:
	assigned_instrument_name = ""
	assigned_instrument = null

	instrument_button.hide()
	instrument_button.text = ""

	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		instrument_button.remove_theme_stylebox_override(style_name)


func has_instrument() -> bool:
	return assigned_instrument != null

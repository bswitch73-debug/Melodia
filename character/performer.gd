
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


func clear_instrument() -> void:
	assigned_instrument_name = ""
	assigned_instrument = null

	instrument_button.hide()
	instrument_button.text = ""


func has_instrument() -> bool:
	return assigned_instrument != null

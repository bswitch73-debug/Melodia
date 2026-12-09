class_name MelodiaPerformer
extends Control

var assigned_instrument_name: String = ""
var assigned_instrument: ChirpInstrument = null


func assign_instrument(
	instrument_name: String,
	instrument: ChirpInstrument
) -> void:
	assigned_instrument_name = instrument_name
	assigned_instrument = instrument


func clear_instrument() -> void:
	assigned_instrument_name = ""
	assigned_instrument = null


func has_instrument() -> bool:
	return assigned_instrument != null

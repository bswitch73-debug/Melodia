extends Control

var song_event: ChirpEvent = preload("res://resources/Edwan_Permich_Tropical.tres")
var song_playback: ChirpEventInstance

var kick: ChirpInstrument
var percs: ChirpInstrument
var bass: ChirpInstrument
var harp: ChirpInstrument
var choir: ChirpInstrument
var grand_piano: ChirpInstrument
var noise: ChirpInstrument

var original_volume: float = 0
var muted_volume: float = -80

func _ready() -> void:
	song_playback = Chirp.create_instance(song_event)
	instruments()
	start_song()

func start_song() -> void:
	if song_playback != null:
		song_playback.start()

func stop_song() -> void:
	if song_playback != null:
		song_playback.stop()

func instruments() -> void:
	kick = song_event.instruments[0]
	percs = song_event.instruments[1]
	bass = song_event.instruments[2]
	harp = song_event.instruments[3]
	choir = song_event.instruments[4]
	grand_piano = song_event.instruments[5]
	noise = song_event.instruments[6]


func mute_instrument(instrument: ChirpInstrument) -> void:
	if instrument != null:
		instrument.volume_db = muted_volume

func unmute_instrument(instrument: ChirpInstrument) -> void:
	if instrument != null:
		instrument.volume_db = original_volume

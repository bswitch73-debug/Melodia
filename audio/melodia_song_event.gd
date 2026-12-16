extends ChirpEvent
class_name MelodiaSongEvent

# Metadata copied from the SongCredit resource in each audio folder.
@export var song_name: String = ""
@export var artist: String = ""
@export var genre: String = ""
@export var bpm: float = 120.0
@export var end_bar: int = 1

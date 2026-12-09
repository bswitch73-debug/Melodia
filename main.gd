
extends CanvasLayer

@onready var playButton: Button = $screen/HBoxContainer/VBoxContainer/PlayButton
@onready var SettingsButton: Button = $screen/HBoxContainer/VBoxContainer/SettingsButton
@onready var CreditsButton: Button = $screen/HBoxContainer/VBoxContainer/CreditsButton

@onready var PlayContainer: Container = $screen/HBoxContainer/PlayContainer
@onready var SettingsContainer: Container = $screen/HBoxContainer/SettingsContainer
@onready var CreditsContainer: Container = $screen/HBoxContainer/CreditsContainer
@onready var song_grid: GridContainer = $screen/HBoxContainer/PlayContainer/GridContainer


var songs: Dictionary = {
	"Tropical": preload("res://resources/Edwan_Permich_Tropical.tres")
}


func _ready() -> void:
	for child in song_grid.get_children():
		if child is Button:
			child.pressed.connect(song_name.bind(child.text))


func song_name(name: String) -> void:
	if not songs.has(name):
		push_warning("Song not found: " + name)
		return

	get_tree().set_meta("selected_song", songs[name])

	var error := get_tree().change_scene_to_file(
		"res://songs/SongScreen.tscn"
	)

	if error != OK:
		push_error("Could not open the song screen. Error: " + str(error))


func _on_play_button_pressed() -> void:
	PlayContainer.visible = true
	SettingsContainer.visible = false
	CreditsContainer.visible = false


func _on_settings_button_pressed() -> void:
	PlayContainer.visible = false
	SettingsContainer.visible = true
	CreditsContainer.visible = false


func _on_credits_button_pressed() -> void:
	PlayContainer.visible = false
	SettingsContainer.visible = false
	CreditsContainer.visible = true

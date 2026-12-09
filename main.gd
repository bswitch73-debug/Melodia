
extends CanvasLayer

@onready var playButton: Button = $screen/HBoxContainer/VBoxContainer/PlayButton
@onready var SettingsButton: Button = $screen/HBoxContainer/VBoxContainer/SettingsButton
@onready var CreditsButton: Button = $screen/HBoxContainer/VBoxContainer/CreditsButton

@onready var PlayContainer: Container = $screen/HBoxContainer/PlayContainer
@onready var SettingsContainer: Container = $screen/HBoxContainer/SettingsContainer
@onready var CreditsContainer: Container = $screen/HBoxContainer/CreditsContainer

@onready var song_grid: GridContainer = $screen/HBoxContainer/PlayContainer/GridContainer
@onready var example_button: Button = $screen/HBoxContainer/PlayContainer/GridContainer/ExampleButton

const SONG_DIRECTORY := "res://resources/"
const SONG_SCREEN_PATH := "res://songs/SongScreen.tscn"

var songs: Dictionary = {}


func _ready() -> void:
	# Keep the example button as a hidden template.
	example_button.hide()

	load_songs()


# Find all .tres song resources.
func load_songs() -> void:

	songs.clear()

	# Remove previously generated buttons.
	for child in song_grid.get_children():

		if child != example_button:
			child.queue_free()

	var song_paths: Array[String] = []

	collect_song_files(SONG_DIRECTORY, song_paths)

	song_paths.sort()

	# Create one button for every valid song.
	for song_path in song_paths:

		var loaded_resource: Resource = ResourceLoader.load(song_path)

		if loaded_resource == null:
			continue

		if not loaded_resource is ChirpEvent:
			continue

		var song: ChirpEvent = loaded_resource

		var song_name := song.resource_name

		if song_name.is_empty():
			song_name = song_path.get_file().get_basename()
			song_name = song_name.replace("_", " ").capitalize()

		songs[song_path] = song

		# Duplicate the example button.
		var new_button := example_button.duplicate() as Button

		new_button.name = "SongButton_" + str(songs.size())
		new_button.text = song_name

		# Connect this button to its own song.
		new_button.pressed.connect(
			song_selected.bind(song_path)
		)

		song_grid.add_child(new_button)
		new_button.show()

	if songs.is_empty():
		push_warning("No valid ChirpEvent songs found in " + SONG_DIRECTORY)


# Recursively scan folders for .tres files.
func collect_song_files(
	directory_path: String,
	output: Array[String]
) -> void:

	var directory := DirAccess.open(directory_path)

	if directory == null:
		push_warning("Could not open folder: " + directory_path)
		return

	directory.list_dir_begin()

	while true:

		var file_name := directory.get_next()

		if file_name.is_empty():
			break

		if file_name.begins_with("."):
			continue

		var full_path := directory_path.path_join(file_name)

		if directory.current_is_dir():

			collect_song_files(full_path, output)

		elif file_name.get_extension().to_lower() == "tres":

			output.append(full_path)

	directory.list_dir_end()


# Open the selected song.
func song_selected(song_path: String) -> void:

	if not songs.has(song_path):
		push_warning("Song not found: " + song_path)
		return

	var selected_song: ChirpEvent = songs[song_path]

	get_tree().set_meta("selected_song", selected_song)

	var error := get_tree().change_scene_to_file(
		SONG_SCREEN_PATH
	)

	if error != OK:
		push_error("Could not open Song Screen. Error: " + str(error))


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

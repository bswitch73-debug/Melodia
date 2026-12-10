
extends CanvasLayer

@onready var playButton: Button = $screen/HBoxContainer/VBoxContainer/PlayButton
@onready var SettingsButton: Button = $screen/HBoxContainer/VBoxContainer/SettingsButton
@onready var CreditsButton: Button = $screen/HBoxContainer/VBoxContainer/CreditsButton

@onready var PlayContainer: Container = $screen/HBoxContainer/PlayContainer
@onready var SettingsContainer: Container = $screen/HBoxContainer/SettingsContainer
@onready var CreditsContainer: Container = $screen/HBoxContainer/CreditsContainer

@onready var song_grid: GridContainer = $screen/HBoxContainer/PlayContainer/Panel/MarginContainer/GridContainer
@onready var example_button: Button = $screen/HBoxContainer/PlayContainer/Panel/MarginContainer/GridContainer/ExampleButton


# --------------------------------------------------
# SONG DISCOVERY
# --------------------------------------------------

const SONG_DIRECTORY := "res://resources/"
const SONG_SCREEN_PATH := "res://songs/SongScreen.tscn"

var songs: Dictionary = {}


# --------------------------------------------------
# SONG PREVIEW SETTINGS
# --------------------------------------------------

const HOVER_PREVIEW_DELAY := 1.5
const PREVIEW_BARS := 9
const PREVIEW_FADE_IN := 0.6

var hover_timer: Timer
var hovered_song_path: String = ""

var preview_instance: ChirpEventInstance
var preview_song_path: String = ""

var preview_tween: Tween


# --------------------------------------------------
# READY
# --------------------------------------------------

func _ready() -> void:

	# Keep the example button as a hidden template.
	example_button.hide()

	# Create hover timer.
	hover_timer = Timer.new()
	hover_timer.wait_time = HOVER_PREVIEW_DELAY
	hover_timer.one_shot = true
	add_child(hover_timer)

	hover_timer.timeout.connect(_on_hover_timer_timeout)

	# Find and create song buttons.
	load_songs()


# --------------------------------------------------
# SONG DISCOVERY
# --------------------------------------------------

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

		if not (loaded_resource is ChirpEvent):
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

		# Clicking opens the song.
		new_button.pressed.connect(
			song_selected.bind(song_path)
		)

		# Hovering starts the preview countdown.
		new_button.mouse_entered.connect(
			_on_song_button_mouse_entered.bind(song_path)
		)

		new_button.mouse_exited.connect(
			_on_song_button_mouse_exited.bind(song_path)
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


# --------------------------------------------------
# HOVER PREVIEW
# --------------------------------------------------

func _on_song_button_mouse_entered(song_path: String) -> void:

	# Stop any previous preview when moving to another song.
	stop_preview()

	hovered_song_path = song_path

	hover_timer.stop()
	hover_timer.start()


func _on_song_button_mouse_exited(song_path: String) -> void:

	if hovered_song_path != song_path:
		return

	hovered_song_path = ""

	# Cancel countdown only.
	# An already-playing preview continues.
	hover_timer.stop()


# Called after hovering for 1.5 seconds.
func _on_hover_timer_timeout() -> void:

	if hovered_song_path.is_empty():
		return

	if not songs.has(hovered_song_path):
		return

	var song: ChirpEvent = songs[hovered_song_path]

	# Create a separate playback instance.
	preview_instance = Chirp.create_instance(song)

	if preview_instance == null:
		push_warning("Could not create song preview.")
		return

	preview_song_path = hovered_song_path

	# Start at zero volume.
	preview_instance.volume = 0.0

	# Listen to the song timeline.
	preview_instance.timeline_beat.connect(
		_on_preview_timeline_beat
	)

	# Start playing.
	preview_instance.start()

	# Smooth fade-in.
	preview_tween = create_tween()

	preview_tween.tween_property(
		preview_instance,
		"volume",
		1.0,
		PREVIEW_FADE_IN
	)


# --------------------------------------------------
# PREVIEW BAR COUNTING AND FADE OUT
# --------------------------------------------------

func _on_preview_timeline_beat(
	bar: int,
	beat: int,
	_position: float,
	tempo: float,
	time_signature: Vector2i
) -> void:

	# Begin fading at the beginning of bar 9.
	if bar == PREVIEW_BARS and beat == 1:

		if preview_instance == null:
			return

		# Calculate one bar using the song's own BPM.
		var beats_per_bar := float(time_signature.x)
		var safe_tempo := maxf(tempo, 1.0)

		var bar_duration := (
			beats_per_bar * 60.0 / safe_tempo
		)

		# Cancel fade-in if it is still running.
		if preview_tween != null and preview_tween.is_running():
			preview_tween.kill()

		# Smooth fade-out across the ninth bar.
		preview_tween = create_tween()

		preview_tween.tween_property(
			preview_instance,
			"volume",
			0.0,
			bar_duration
		)

		preview_tween.tween_callback(_finish_preview)


# Finish and release the preview.
func _finish_preview() -> void:

	if preview_instance != null:

		preview_instance.stop(false)
		preview_instance.release()

		preview_instance = null

	preview_song_path = ""
	preview_tween = null


# Stop the preview immediately when required.
func stop_preview() -> void:

	if preview_tween != null and preview_tween.is_running():
		preview_tween.kill()

	if preview_instance != null:

		preview_instance.stop(false)
		preview_instance.release()

		preview_instance = null

	preview_song_path = ""
	preview_tween = null


# --------------------------------------------------
# OPEN SELECTED SONG
# --------------------------------------------------

func song_selected(song_path: String) -> void:

	# Stop preview before opening Song Screen.
	hover_timer.stop()

	hovered_song_path = ""

	stop_preview()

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


# --------------------------------------------------
# MENU BUTTONS
# --------------------------------------------------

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


# --------------------------------------------------
# CLEANUP
# --------------------------------------------------

func _exit_tree() -> void:

	if hover_timer != null:
		hover_timer.stop()

	stop_preview()

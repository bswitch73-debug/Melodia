
extends CanvasLayer

# --------------------------------------------------
# NODE REFERENCES
# --------------------------------------------------

@onready var playButton: Button = $screen/HBoxContainer/VBoxContainer/PlayButton
@onready var SettingsButton: Button = $screen/HBoxContainer/VBoxContainer/SettingsButton
@onready var CreditsButton: Button = $screen/HBoxContainer/VBoxContainer/CreditsButton

@onready var PlayContainer: Container = $screen/HBoxContainer/PlayContainer
@onready var SettingsContainer: Container = $screen/HBoxContainer/SettingsContainer
@onready var CreditsContainer: Container = $screen/HBoxContainer/CreditsContainer

@onready var song_scroll: ScrollContainer = $screen/HBoxContainer/PlayContainer/Panel/MarginContainer/ScrollContainer

@onready var song_grid: GridContainer = $screen/HBoxContainer/PlayContainer/Panel/MarginContainer/ScrollContainer/GridContainer

@onready var example_button: Button = $screen/HBoxContainer/PlayContainer/Panel/MarginContainer/ScrollContainer/GridContainer/ExampleButton


# --------------------------------------------------
# GRID SETTINGS
# --------------------------------------------------

const MIN_BUTTON_WIDTH := 240.0
const GRID_HORIZONTAL_SEPARATION := 9.0


# --------------------------------------------------
# HOVER PREVIEW SETTINGS
# --------------------------------------------------

const HOVER_PREVIEW_DELAY := 1.5

var hover_timer: Timer
var hovered_song_path: String = ""

var preview_is_playing := false

@onready var rate_panel = $rate

# --------------------------------------------------
# READY
# --------------------------------------------------

func _ready() -> void:

	# Keep the example button as a hidden template.
	example_button.hide()

	# Update grid columns when the available width changes.
	song_scroll.resized.connect(_on_song_scroll_resized)

	# Calculate the initial number of columns.
	call_deferred("update_grid_columns")

	# Create hover timer.
	hover_timer = Timer.new()
	hover_timer.wait_time = HOVER_PREVIEW_DELAY
	hover_timer.one_shot = true

	add_child(hover_timer)

	hover_timer.timeout.connect(_on_hover_timer_timeout)

	# Find and create song buttons.
	load_songs()


# --------------------------------------------------
# RESPONSIVE GRID
# --------------------------------------------------

func _on_song_scroll_resized() -> void:

	call_deferred("update_grid_columns")


func update_grid_columns() -> void:

	var available_width := song_scroll.size.x

	if available_width <= 0.0:
		return

	var calculated_columns := int(floor(
		(available_width + GRID_HORIZONTAL_SEPARATION) /
		(MIN_BUTTON_WIDTH + GRID_HORIZONTAL_SEPARATION)
	))

	song_grid.columns = maxi(1, calculated_columns)


# --------------------------------------------------
# LOAD SONGS
# --------------------------------------------------

func load_songs() -> void:

	# Remove previously generated song buttons.
	for child in song_grid.get_children():

		if child != example_button:
			child.queue_free()

	var directory := DirAccess.open("res://resources/")

	if directory == null:
		push_warning("Could not open res://resources/")
		return

	scan_song_directory("res://resources/")


func scan_song_directory(path: String) -> void:

	var directory := DirAccess.open(path)

	if directory == null:
		return

	directory.list_dir_begin()

	var file_name := directory.get_next()

	while file_name != "":

		var full_path := path.path_join(file_name)

		if directory.current_is_dir():

			if not file_name.begins_with("."):
				scan_song_directory(full_path + "/")

		elif file_name.get_extension().to_lower() == "tres":

			create_song_button(full_path)

		file_name = directory.get_next()

	directory.list_dir_end()


# --------------------------------------------------
# CREATE SONG BUTTONS
# --------------------------------------------------

func create_song_button(song_path: String) -> void:

	var song_resource = load(song_path)

	if song_resource == null:
		return

	if not song_resource is ChirpEvent:
		return

	# Duplicate the example button.
	var new_button := example_button.duplicate() as Button

	if new_button == null:
		return

	new_button.name = song_path.get_file().get_basename()

	# Display the song name.
	new_button.text = song_path.get_file().get_basename()

	# Connect button signals.
	new_button.pressed.connect(
		song_selected.bind(song_path)
	)

	new_button.mouse_entered.connect(
		_on_song_mouse_entered.bind(song_path)
	)

	new_button.mouse_exited.connect(
		_on_song_mouse_exited.bind(song_path)
	)

	# Add button to the grid.
	song_grid.add_child(new_button)

	new_button.show()
	
		# Connect the LikeButton inside this song card.
	var card_like_button := new_button.get_node_or_null("LikeButton") as TextureButton

	if card_like_button != null:
		card_like_button.pressed.connect(
			_on_song_like_button_pressed.bind(song_path)
		)


# --------------------------------------------------
# SONG SELECTION
# --------------------------------------------------

func song_selected(song_path: String) -> void:

	stop_song_preview()

	# Save selected song path.
	Global.selected_song_path = song_path

	# Open song screen.
	get_tree().change_scene_to_file(
        "res://songs/SongScreen.tscn"
	)


# --------------------------------------------------
# HOVER PREVIEW
# --------------------------------------------------

func _on_song_mouse_entered(song_path: String) -> void:

	hovered_song_path = song_path

	hover_timer.stop()
	hover_timer.start()


func _on_song_mouse_exited(song_path: String) -> void:

	if hovered_song_path == song_path:

		hovered_song_path = ""

		hover_timer.stop()

		stop_song_preview()


func _on_hover_timer_timeout() -> void:

	if hovered_song_path == "":
		return

	start_song_preview(hovered_song_path)


func start_song_preview(song_path: String) -> void:

	if preview_is_playing:
		stop_song_preview()

	var song_resource = load(song_path)

	if song_resource == null:
		return

	if not song_resource is ChirpEvent:
		return

	preview_is_playing = true

	# --------------------------------------------------
	# KEEP YOUR EXISTING PREVIEW PLAYBACK CODE HERE.
	# --------------------------------------------------


func stop_song_preview() -> void:

	hover_timer.stop()

	preview_is_playing = false

	# --------------------------------------------------
	# KEEP YOUR EXISTING PREVIEW STOP/FADING CODE HERE.
	# --------------------------------------------------


# --------------------------------------------------
# MENU NAVIGATION
# --------------------------------------------------

func _on_song_like_button_pressed(song_path: String) -> void:
	stop_song_preview()
	rate_panel.open_panel(song_path)

func _on_play_button_pressed() -> void:

	PlayContainer.show()
	SettingsContainer.hide()
	CreditsContainer.hide()


func _on_settings_button_pressed() -> void:

	PlayContainer.hide()
	SettingsContainer.show()
	CreditsContainer.hide()


func _on_credits_button_pressed() -> void:

	PlayContainer.hide()
	SettingsContainer.hide()
	CreditsContainer.show()


func _on_add_characters_button_pressed() -> void:
	pass # Replace with function body.

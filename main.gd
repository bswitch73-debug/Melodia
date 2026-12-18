
extends CanvasLayer


# --------------------------------------------------
# NODE REFERENCES
# --------------------------------------------------

@onready var screen: Control = $screen

@onready var playButton: Button = $screen/HBoxContainer/VBoxContainer/PlayButton
@onready var SettingsButton: Button = $screen/HBoxContainer/VBoxContainer/SettingsButton
@onready var CreditsButton: Button = $screen/HBoxContainer/VBoxContainer/CreditsButton
@onready var AddCharactersButton: Button = $screen/HBoxContainer/VBoxContainer/AddCharactersButton

@onready var PlayContainer: Container = $screen/HBoxContainer/PlayContainer
@onready var SettingsContainer: Container = $screen/HBoxContainer/SettingsContainer
@onready var CreditsContainer: Container = $screen/HBoxContainer/CreditsContainer

@onready var song_scroll: ScrollContainer = $screen/HBoxContainer/PlayContainer/Panel/MarginContainer/ScrollContainer
@onready var song_grid: GridContainer = $screen/HBoxContainer/PlayContainer/Panel/MarginContainer/ScrollContainer/GridContainer
@onready var example_button: Button = $screen/HBoxContainer/PlayContainer/Panel/MarginContainer/ScrollContainer/GridContainer/ExampleButton
@onready var preview_label: Label = $screen/HBoxContainer/VBoxContainer/preview

var song_events_by_path: Dictionary = {}
var song_resource_paths_by_path: Dictionary = {}
var genre_grids: Dictionary = {}
var discovered_songs: Array[Dictionary] = []

@onready var rate_panel = $rate


# --------------------------------------------------
# LOCKED SONG SETTINGS
# --------------------------------------------------

@export var locked_song_paths: Array[String] = []
@export var enable_random_song_locks: bool = true

const RANDOM_LOCK_PERCENTAGE := 0.80
const SONG_LOCK_SAVE_PATH := "user://song_locks.cfg"

const LOCKED_SONG_OPACITY := 0.70


# --------------------------------------------------
# GRID SETTINGS
# --------------------------------------------------

const MIN_BUTTON_WIDTH := 240.0
const GRID_HORIZONTAL_SEPARATION := 9.0
const GRID_VERTICAL_SEPARATION := 19.0
const BUTTON_WIDTH := 240.0
const BUTTON_HEIGHT := 200.0


# --------------------------------------------------
# PREVIEW SETTINGS
# --------------------------------------------------

const HOVER_PREVIEW_DELAY := 1.5

const PREVIEW_DURATION := 20.0
const PREVIEW_GAP := 3.0

const PREVIEW_FADE_IN := 0.8
const PREVIEW_FADE_OUT := 0.8

var hover_timer: Timer
var preview_duration_timer: Timer
var preview_gap_timer: Timer

var hovered_song_path: String = ""

var preview_song_instance: ChirpEventInstance = null
var preview_fade_tween: Tween

var preview_song_paths: Array[String] = []
var preview_resource_loading := false
var preview_loading_path: String = ""

var pending_preview_path: String = ""

var preview_is_playing := false
var preview_transition_running := false


# --------------------------------------------------
# ADMOB SETTINGS
# --------------------------------------------------

const USE_TEST_ADS := true

const TEST_REWARDED_AD_UNIT_ID := "ca-app-pub-3940256099942544/5224354917"
# Set this to the rewarded ad unit ID from your AdMob account before release.
# Keep USE_TEST_ADS enabled during development and device testing.
const LIVE_REWARDED_AD_UNIT_ID := ""

var ads_initialized := false

var rewarded_ad: RewardedAd = null
var rewarded_ad_loader: RewardedAdLoader = null

var rewarded_ad_is_loading := false

var pending_reward_type: String = ""
var pending_reward_id: String = ""

var reward_was_earned := false

var character_cooldown_timer: Timer


# --------------------------------------------------
# READY
# --------------------------------------------------

func _ready() -> void:

	# Hide the menu only while the song list is scanned.
	screen.hide()
	example_button.hide()

	song_scroll.resized.connect(_on_song_scroll_resized)

	call_deferred("update_grid_columns")

	# Hover timer.
	hover_timer = Timer.new()
	hover_timer.wait_time = HOVER_PREVIEW_DELAY
	hover_timer.one_shot = true
	add_child(hover_timer)

	hover_timer.timeout.connect(_on_hover_timer_timeout)

	# Twenty-second preview timer.
	preview_duration_timer = Timer.new()
	preview_duration_timer.wait_time = PREVIEW_DURATION
	preview_duration_timer.one_shot = true
	add_child(preview_duration_timer)

	preview_duration_timer.timeout.connect(_on_preview_duration_timeout)

	# Three-second gap timer.
	preview_gap_timer = Timer.new()
	preview_gap_timer.wait_time = PREVIEW_GAP
	preview_gap_timer.one_shot = true
	add_child(preview_gap_timer)

	preview_gap_timer.timeout.connect(_on_preview_gap_timeout)

	# Reward signals.
	if not Global.reward_unlocked.is_connected(_on_reward_unlocked):
		Global.reward_unlocked.connect(_on_reward_unlocked)

	if not Global.rewarded_ad_requested.is_connected(_on_rewarded_ad_requested):
		Global.rewarded_ad_requested.connect(_on_rewarded_ad_requested)

	update_character_button()

	_initialize_rewarded_ads()

	load_songs()
	screen.show()

	_setup_button_feedback(self)

	# Start a random preview after the songs have been loaded.
	call_deferred("_start_initial_random_preview")




# --------------------------------------------------
# INITIAL RANDOM PREVIEW
# --------------------------------------------------

func _start_initial_random_preview() -> void:

	if preview_song_paths.is_empty():
		print("No unlocked songs available for preview.")
		return

	var random_path := _get_random_preview_path()

	if random_path != "":
		# Track the initial song so the next automatic preview can avoid repeating it.
		pending_preview_path = random_path
		_play_preview(random_path)


func _get_random_preview_path() -> String:

	if preview_song_paths.is_empty():
		return ""

	if preview_song_paths.size() == 1:
		return preview_song_paths[0]

	var choices := preview_song_paths.duplicate()

	if preview_song_instance != null:
		choices.erase(pending_preview_path)

	if choices.is_empty():
		choices = preview_song_paths.duplicate()

	return choices.pick_random()


# --------------------------------------------------
# ADMOB INITIALIZATION
# --------------------------------------------------

func _initialize_rewarded_ads() -> void:

	if OS.get_name() != "Android":
		print("AdMob only works in the Android export.")
		return

	var init_listener := OnInitializationCompleteListener.new()

	init_listener.on_initialization_complete = func(status: InitializationStatus) -> void:

		ads_initialized = true

		print("AdMob SDK initialized successfully.")

		_load_rewarded_ad()

	MobileAds.initialize(init_listener)


func _get_rewarded_ad_unit_id() -> String:

	if USE_TEST_ADS:
		return TEST_REWARDED_AD_UNIT_ID

	return LIVE_REWARDED_AD_UNIT_ID


# --------------------------------------------------
# LOAD REWARDED AD
# --------------------------------------------------

func _load_rewarded_ad() -> void:

	if OS.get_name() != "Android":
		return

	if not ads_initialized:
		return

	if rewarded_ad_is_loading:
		return

	if is_instance_valid(rewarded_ad):
		return

	var unit_id := _get_rewarded_ad_unit_id()

	if unit_id.is_empty():
		push_warning("No rewarded ad unit ID is configured. Add the live rewarded unit ID in main.gd.")
		pending_reward_type = ""
		pending_reward_id = ""
		return

	rewarded_ad_is_loading = true

	rewarded_ad_loader = RewardedAdLoader.new()

	var load_callback := RewardedAdLoadCallback.new()

	load_callback.on_ad_failed_to_load = func(error: LoadAdError) -> void:

		rewarded_ad_is_loading = false

		print("Rewarded ad failed to load.")
		print("Error code: ", error.code)
		print("Error message: ", error.message)

		pending_reward_type = ""
		pending_reward_id = ""

	load_callback.on_ad_loaded = func(ad: RewardedAd) -> void:

		rewarded_ad_is_loading = false

		rewarded_ad = ad

		print("Rewarded test ad loaded successfully.")

		if pending_reward_type != "":
			_show_rewarded_ad()

	rewarded_ad_loader.load(
		unit_id,
		AdRequest.new(),
		load_callback
	)


# --------------------------------------------------
# PLAYER REQUESTS AN AD
# --------------------------------------------------

func _on_rewarded_ad_requested(
	reward_type: String,
	reward_id: String
) -> void:

	if OS.get_name() != "Android":
		print("Rewarded ads are only available in the Android export.")
		return

	if pending_reward_type != "":
		print("An ad request is already waiting.")
		return

	# Keep the request while the SDK initializes or the ad loads.
	pending_reward_type = reward_type
	pending_reward_id = reward_id
	reward_was_earned = false

	if not ads_initialized:
		print("AdMob is initializing. The reward request has been queued.")
		return

	if is_instance_valid(rewarded_ad):
		_show_rewarded_ad()
	else:
		print("Rewarded ad is not ready. Loading one.")
		_load_rewarded_ad()


# --------------------------------------------------
# SHOW REWARDED AD
# --------------------------------------------------

func _show_rewarded_ad() -> void:

	if not is_instance_valid(rewarded_ad):
		_load_rewarded_ad()
		return

	var reward_listener := OnUserEarnedRewardListener.new()

	reward_listener.on_user_earned_reward = func(item: RewardedItem) -> void:

		if reward_was_earned:
			return

		reward_was_earned = true

		print("Player earned the reward.")

		Global.grant_rewarded_unlock(
			pending_reward_type,
			pending_reward_id
		)

		pending_reward_type = ""
		pending_reward_id = ""

	var fullscreen_callback := FullScreenContentCallback.new()

	fullscreen_callback.on_ad_dismissed_full_screen_content = func() -> void:

		print("Rewarded ad dismissed.")

		_cleanup_rewarded_ad()

	fullscreen_callback.on_ad_failed_to_show_full_screen_content = func(error: AdError) -> void:

		print("Rewarded ad failed to show: ", error.message)

		_cleanup_rewarded_ad()

	rewarded_ad.full_screen_content_callback = fullscreen_callback

	rewarded_ad.show(reward_listener)


# --------------------------------------------------
# CLEAN UP AFTER AD
# --------------------------------------------------

func _cleanup_rewarded_ad() -> void:

	if is_instance_valid(rewarded_ad):

		rewarded_ad.destroy()
		rewarded_ad = null

	if not reward_was_earned:

		pending_reward_type = ""
		pending_reward_id = ""

	reward_was_earned = false

	_load_rewarded_ad()


# --------------------------------------------------
# RESPONSIVE GRID
# --------------------------------------------------

func _on_song_scroll_resized() -> void:

	call_deferred("update_grid_columns")


func update_grid_columns() -> void:

	var available_width := song_scroll.size.x

	if available_width <= 0.0:
		return

	# Calculate columns from the available width. The grid and cards fill
	# horizontally, but every card keeps the fixed 250-pixel height.
	var calculated_columns := maxi(1, int(floor(
		(available_width + GRID_HORIZONTAL_SEPARATION) /
		(MIN_BUTTON_WIDTH + GRID_HORIZONTAL_SEPARATION)
	)))

	song_grid.columns = 1
	song_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	song_grid.size_flags_vertical = 0

	for genre_grid_value in genre_grids.values():

		var genre_grid := genre_grid_value as GridContainer
		if not is_instance_valid(genre_grid):
			continue

		genre_grid.columns = calculated_columns
		genre_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		genre_grid.size_flags_vertical = 0

		for song_button in genre_grid.get_children():

			if song_button is Button:
				var button := song_button as Button
				button.custom_minimum_size = Vector2(BUTTON_WIDTH, BUTTON_HEIGHT)
				button.custom_maximum_size = Vector2(BUTTON_WIDTH, BUTTON_HEIGHT)
				button.size_flags_horizontal = 0
				button.size_flags_vertical = 0

# --------------------------------------------------
# LOAD SONGS
# --------------------------------------------------

func load_songs() -> void:

	preview_song_paths.clear()
	song_events_by_path.clear()
	song_resource_paths_by_path.clear()
	genre_grids.clear()
	discovered_songs.clear()

	for child in song_grid.get_children():
		if child != example_button:
			child.queue_free()

	# Songs are discovered from manually authored Chirp resources in res://resources/.
	scan_song_directory("res://resources")

	discovered_songs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var genre_a := str(a.get("genre", "Uncategorized")).to_lower()
		var genre_b := str(b.get("genre", "Uncategorized")).to_lower()
		if genre_a != genre_b:
			return genre_a < genre_b
		return str(a.get("name", "")).to_lower() < str(b.get("name", "")).to_lower()
	)

	# Restore the saved random locks, or generate them on the first launch.
	_load_or_generate_song_locks()

	for song_data in discovered_songs:
		create_song_button(song_data)

	call_deferred("update_grid_columns")


func _load_or_generate_song_locks() -> void:

	# Inspector toggle: disable automatic random locks without deleting the save.
	if not enable_random_song_locks:
		locked_song_paths.clear()
		return

	var available_paths: Array[String] = []

	for song_data in discovered_songs:
		var path := str(song_data.get("path", ""))
		if not path.is_empty() and not available_paths.has(path):
			available_paths.append(path)

	var config := ConfigFile.new()
	var load_error := config.load(SONG_LOCK_SAVE_PATH)
	var has_saved_locks := (
		load_error == OK
		and config.has_section_key("song_locks", "locked_paths")
	)

	var saved_paths: Array = []

	if has_saved_locks:
		saved_paths = config.get_value("song_locks", "locked_paths", [])
		locked_song_paths.clear()

		for saved_path in saved_paths:
			var path := str(saved_path)
			if available_paths.has(path) and not locked_song_paths.has(path):
				locked_song_paths.append(path)

	else:
		locked_song_paths.clear()

	# Keep existing saved locks. If new songs were added, randomly lock enough
	# additional songs to maintain the configured percentage.
	var target_locked_count := int(ceil(
		float(available_paths.size()) * RANDOM_LOCK_PERCENTAGE
	))

	var candidates: Array[String] = []

	for path in available_paths:
		if not locked_song_paths.has(path):
			candidates.append(path)

	candidates.shuffle()

	while locked_song_paths.size() < target_locked_count and not candidates.is_empty():
		locked_song_paths.append(candidates.pop_back())

	_save_song_locks()


func _save_song_locks() -> void:

	var config := ConfigFile.new()
	config.set_value("song_locks", "locked_paths", locked_song_paths)

	var error := config.save(SONG_LOCK_SAVE_PATH)
	if error != OK:
		push_error("Could not save random song locks. Error: " + str(error))


func scan_song_directory(path: String) -> void:

	# The resources folder contains the manually authored Chirp events.
	# Each event must have a matching folder under res://audio.
	var directory := DirAccess.open(path)
	if directory == null:
		push_warning("Could not open Chirp resources folder: " + path)
		return

	for file_name in directory.get_files():
		var extension := file_name.get_extension().to_lower()
		if extension != "tres" and extension != "res":
			continue

		var chirp_path := path.path_join(file_name)
		# Identify text-based Chirp resources from their header without loading audio.
		if not _is_chirp_event_resource(chirp_path):
			continue

		var song_folder_name := file_name.get_basename()
		var audio_folder_path := _find_matching_audio_folder(song_folder_name)
		if audio_folder_path.is_empty():
			push_warning(
				"No matching audio folder for Chirp resource: " + song_folder_name
			)
			continue

		var info_path := audio_folder_path.path_join("info.tres")
		if not ResourceLoader.exists(info_path):
			push_warning("Missing info.tres in: " + audio_folder_path)
			continue

		var credit_resource = load(info_path)
		if not credit_resource is SongCredit:
			push_warning("info.tres is not a SongCredit resource: " + info_path)
			continue

		var credit := credit_resource as SongCredit
		var display_name := credit.name.strip_edges()
		if display_name.is_empty():
			display_name = song_folder_name

		var genre := credit.ganre.strip_edges()
		if genre.is_empty():
			genre = "Uncategorized"

		song_resource_paths_by_path[audio_folder_path] = chirp_path

		discovered_songs.append({
			"path": audio_folder_path,
			"resource_path": chirp_path,
			"name": display_name,
			"artist": credit.artist.strip_edges(),
			"genre": genre
		})

	# Also search subfolders in case you organize Chirp resources into folders.
	for subfolder_name in directory.get_directories():
		scan_song_directory(path.path_join(subfolder_name))


func _is_chirp_event_resource(resource_path: String) -> bool:
	# Godot .tres files are text, so their script class can be checked cheaply.
	if resource_path.get_extension().to_lower() == "tres":
		var file := FileAccess.open(resource_path, FileAccess.READ)
		if file == null:
			push_warning("Could not read resource header: " + resource_path)
			return false

		# The gd_resource header contains script_class when one is assigned.
		for _line_index in range(10):
			if file.eof_reached():
				break
			var header_line := file.get_line()
			if header_line.begins_with("["):
				return header_line.contains('script_class="ChirpEvent"')

		return false

	# Binary .res files have no readable text header, so inspect their script.
	# This fallback is only used for .res files.
	var resource := ResourceLoader.load(
		resource_path,
		"Resource",
		ResourceLoader.CACHE_MODE_IGNORE
	) as Resource
	if resource == null or resource.get_script() == null:
		return false

	return resource.get_script().get_global_name() == "ChirpEvent"


func _find_matching_audio_folder(song_folder_name: String) -> String:

	var audio_directory := DirAccess.open("res://audio")
	if audio_directory == null:
		push_warning("Could not open res://audio")
		return ""

	# The match is exact and case-sensitive: resource filename without
	# extension must equal the audio folder name.
	for folder_name in audio_directory.get_directories():
		if folder_name == song_folder_name:
			return "res://audio".path_join(folder_name)

	return ""


# --------------------------------------------------
# SONG LOCK CHECK
# --------------------------------------------------

func is_song_locked(song_path: String) -> bool:

	if not locked_song_paths.has(song_path):
		return false

	return not Global.is_song_unlocked(song_path)


# --------------------------------------------------
# CREATE SONG BUTTONS
# --------------------------------------------------

func _get_or_create_genre_grid(genre: String) -> GridContainer:

	if genre_grids.has(genre):
		return genre_grids[genre] as GridContainer

	var section := VBoxContainer.new()
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.size_flags_vertical = 0

	var heading := Label.new()
	heading.text = genre
	heading.add_theme_font_size_override("font_size", 28)
	heading.add_theme_color_override("font_color", Color.WHITE)
	section.add_child(heading)

	var grid := GridContainer.new()
	grid.name = "SongGrid"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = 0
	grid.add_theme_constant_override("h_separation", int(GRID_HORIZONTAL_SEPARATION))
	grid.add_theme_constant_override("v_separation", 19)
	section.add_child(grid)

	song_grid.add_child(section)
	genre_grids[genre] = grid
	return grid


func create_song_button(song_data: Dictionary) -> void:

	var song_path := str(song_data.get("path", ""))
	var song_name := str(song_data.get("name", "Untitled"))
	var artist := str(song_data.get("artist", "Unknown artist"))
	var genre := str(song_data.get("genre", "Uncategorized"))
	# Song metadata is discovered without loading the Chirp audio resource.
	# The event is loaded asynchronously only when a preview or song is requested.
	if song_path.is_empty():
		return

	var new_button := example_button.duplicate() as Button
	if new_button == null:
		return

	new_button.name = song_name.validate_node_name()
	new_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	new_button.custom_minimum_size = Vector2(BUTTON_WIDTH, BUTTON_HEIGHT)
	new_button.custom_maximum_size = Vector2(BUTTON_WIDTH, BUTTON_HEIGHT)
	new_button.size_flags_horizontal = 0
	new_button.size_flags_vertical = 0

	var locked := is_song_locked(song_path)
	new_button.text = song_name + ("  🔒" if locked else "")
	new_button.modulate = Color(1.0, 1.0, 1.0, LOCKED_SONG_OPACITY) if locked else Color.WHITE

	# Artist credit sits at the bottom of every song card.
	var artist_label := Label.new()
	artist_label.text = artist if not artist.is_empty() else "Unknown artist"
	artist_label.anchor_left = 0.0
	artist_label.anchor_top = 1.0
	artist_label.anchor_right = 1.0
	artist_label.anchor_bottom = 1.0
	artist_label.offset_left = 8.0
	artist_label.offset_top = -34.0
	artist_label.offset_right = -8.0
	artist_label.offset_bottom = -6.0
	artist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	artist_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	artist_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	artist_label.add_theme_font_size_override("font_size", 18)
	artist_label.add_theme_color_override("font_color", Color.BLACK)
	new_button.add_child(artist_label)

	if not locked and not preview_song_paths.has(song_path):
		preview_song_paths.append(song_path)

	new_button.set_meta("song_path", song_path)
	new_button.set_meta("is_locked", locked)
	new_button.set_meta("song_genre", genre)

	new_button.pressed.connect(song_selected.bind(song_path))
	new_button.mouse_entered.connect(_on_song_mouse_entered.bind(song_path))
	new_button.mouse_exited.connect(_on_song_mouse_exited.bind(song_path))

	var genre_grid := _get_or_create_genre_grid(genre)
	genre_grid.add_child(new_button)

	_setup_button_feedback(new_button)
	new_button.show()

	var card_like_button := new_button.get_node_or_null("LikeButton") as TextureButton
	if card_like_button != null:
		card_like_button.pressed.connect(_on_song_like_button_pressed.bind(song_path))


# --------------------------------------------------
# SONG SELECTION
# --------------------------------------------------

func song_selected(song_path: String) -> void:

	if is_song_locked(song_path):

		stop_song_preview(false)

		Global.request_song_unlock(song_path)

		return

	stop_song_preview(false)

	Global.selected_song_path = song_path
	Global.selected_song_event = null
	Global.selected_song_resource_path = str(song_resource_paths_by_path.get(song_path, ""))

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

		# Do not stop the preview when the mouse leaves.
		# The song continues until its 20-second timer ends.


func _on_hover_timer_timeout() -> void:

	if hovered_song_path == "":
		return

	if is_song_locked(hovered_song_path):
		return

	request_song_preview(hovered_song_path)


# --------------------------------------------------
# REQUEST A SONG PREVIEW
# --------------------------------------------------

func request_song_preview(song_path: String) -> void:

	if is_song_locked(song_path):
		return

	if preview_song_instance != null and pending_preview_path == song_path:
		return

	pending_preview_path = song_path

	# If a transition is already happening, keep the latest request.
	if preview_transition_running:
		return

	preview_transition_running = true

	preview_duration_timer.stop()
	preview_gap_timer.stop()

	if preview_song_instance != null:

		_fade_out_current_preview()

	else:

		# No current song: wait three seconds before starting.
		preview_gap_timer.start(PREVIEW_GAP)


# --------------------------------------------------
# PLAY A PREVIEW
# --------------------------------------------------

func _process(_delta: float) -> void:

	if not preview_resource_loading:
		return

	var status := ResourceLoader.load_threaded_get_status(preview_loading_path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var event := ResourceLoader.load_threaded_get(preview_loading_path) as ChirpEvent
		var song_path := preview_loading_path
		preview_resource_loading = false
		preview_loading_path = ""
		if event == null:
			preview_transition_running = false
			push_warning("Could not load preview Chirp event.")
			return
		event.set_meta("song_name", song_path.get_file())
		song_events_by_path[song_path] = event
		_start_preview_event(song_path, event)
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		preview_resource_loading = false
		preview_loading_path = ""
		preview_transition_running = false
		push_warning("Could not load preview Chirp event.")


func _play_preview(song_path: String) -> void:

	if song_path == "":
		preview_transition_running = false
		return

	if is_song_locked(song_path):
		preview_transition_running = false
		return

	var event := song_events_by_path.get(song_path) as ChirpEvent

	if event == null:
		var resource_path := str(song_resource_paths_by_path.get(song_path, ""))
		if resource_path.is_empty():
			push_warning("Could not find Chirp resource for: " + song_path)
			preview_transition_running = false
			return
		var request_error := ResourceLoader.load_threaded_request(resource_path)
		if request_error != OK and request_error != ERR_BUSY:
			push_warning("Could not start loading preview: " + resource_path)
			preview_transition_running = false
			return
		preview_loading_path = resource_path
		preview_resource_loading = true
		return

	_start_preview_event(song_path, event)


func _start_preview_event(song_path: String, event: ChirpEvent) -> void:

	if event.sheet_mode != ChirpEvent.SheetMode.TIMELINE:
		push_warning("Preview requires a TIMELINE ChirpEvent.")
		preview_transition_running = false
		return

	var instance: ChirpEventInstance = Chirp.create_instance(event)

	if instance == null:
		push_warning("Could not create preview instance.")
		preview_transition_running = false
		return

	preview_song_instance = instance

	var preview_name := str(event.get_meta("song_name", ""))
	if preview_name.is_empty():
		preview_name = song_path.get_file()
	preview_label.text = preview_name

	instance.volume = 0.0
	instance.start()

	if not instance.is_playing():

		instance.release()
		preview_song_instance = null
		preview_transition_running = false
		return

	preview_is_playing = true
	preview_transition_running = false

	# Fade in every preview.
	if is_instance_valid(preview_fade_tween):
		preview_fade_tween.kill()

	preview_fade_tween = create_tween()

	preview_fade_tween.tween_property(
		instance,
		"volume",
		1.0,
		PREVIEW_FADE_IN
	)

	# Start the 20-second timer after the preview begins.
	preview_duration_timer.start(PREVIEW_DURATION)


# --------------------------------------------------
# FADE OUT CURRENT PREVIEW
# --------------------------------------------------

func _fade_out_current_preview() -> void:

	var instance := preview_song_instance

	if instance == null:
		preview_gap_timer.start(PREVIEW_GAP)
		return

	if not instance.is_valid():

		preview_song_instance = null
		preview_is_playing = false

		preview_gap_timer.start(PREVIEW_GAP)
		return

	# Cancel any fade-in that is still running.
	if is_instance_valid(preview_fade_tween):
		preview_fade_tween.kill()

	var fade_out_tween := create_tween()

	fade_out_tween.tween_property(
		instance,
		"volume",
		0.0,
		PREVIEW_FADE_OUT
	)

	fade_out_tween.finished.connect(
		func() -> void:

			if instance.is_valid():

				instance.stop(false)
				instance.release()

			if preview_song_instance == instance:
				preview_song_instance = null

			preview_is_playing = false

			# Wait three seconds after fading out.
			preview_gap_timer.start(PREVIEW_GAP)
	)


# --------------------------------------------------
# PREVIEW TIMER FINISHED
# --------------------------------------------------

func _on_preview_duration_timeout() -> void:

	if preview_transition_running:
		return

	# Select another random unlocked song.
	var next_song := _get_random_preview_path()

	if next_song == "":
		return

	# Avoid selecting the same song if possible.
	if next_song == pending_preview_path and preview_song_paths.size() > 1:

		var choices := preview_song_paths.duplicate()
		choices.erase(next_song)

		if not choices.is_empty():
			next_song = choices.pick_random()

	pending_preview_path = next_song
	preview_transition_running = true

	_fade_out_current_preview()


# --------------------------------------------------
# THREE-SECOND GAP FINISHED
# --------------------------------------------------

func _on_preview_gap_timeout() -> void:

	if pending_preview_path == "":
		pending_preview_path = _get_random_preview_path()

	if pending_preview_path == "":
		preview_transition_running = false
		return

	var next_path := pending_preview_path

	_play_preview(next_path)


# --------------------------------------------------
# STOP PREVIEW
# --------------------------------------------------

func stop_song_preview(fade_out: bool = false) -> void:

	hover_timer.stop()
	preview_duration_timer.stop()
	preview_gap_timer.stop()

	pending_preview_path = ""
	preview_transition_running = false

	if preview_song_instance == null:
		preview_is_playing = false
		preview_label.text = "Preview: —"
		return

	var instance := preview_song_instance
	preview_song_instance = null

	preview_is_playing = false
	preview_label.text = "Preview: —"

	if is_instance_valid(preview_fade_tween):
		preview_fade_tween.kill()

	if not instance.is_valid():
		return

	if not fade_out:

		instance.stop(false)
		instance.release()
		return

	var tween := create_tween()

	tween.tween_property(
		instance,
		"volume",
		0.0,
		PREVIEW_FADE_OUT
	)

	tween.finished.connect(
		func() -> void:

			if instance.is_valid():
				instance.stop(false)
				instance.release()
	)


# --------------------------------------------------
# REWARDED AD UNLOCKS
# --------------------------------------------------

func _on_add_characters_button_pressed() -> void:

	if Global.characters_unlocked:
		return

	Global.request_character_unlock()


func _on_reward_unlocked(
	reward_type: String,
	reward_id: String
) -> void:

	match reward_type:

		"characters":
			update_character_button()

		"song":
			load_songs()


func update_character_button() -> void:

	if not is_node_ready():
		return

	Global.refresh_character_unlock_state()

	var remaining := int(
		Global.character_ad_cooldown_until -
		Time.get_unix_time_from_system()
	)

	if remaining > 0:

		AddCharactersButton.hide()

		if character_cooldown_timer == null:

			character_cooldown_timer = Timer.new()
			character_cooldown_timer.one_shot = true

			add_child(character_cooldown_timer)

			character_cooldown_timer.timeout.connect(
				_on_character_cooldown_finished
			)

		character_cooldown_timer.start(float(remaining))

	else:

		if character_cooldown_timer != null:
			character_cooldown_timer.stop()

		AddCharactersButton.show()
		AddCharactersButton.text = "Add Characters"
		AddCharactersButton.disabled = false


func _on_character_cooldown_finished() -> void:

	update_character_button()


# --------------------------------------------------
# LIKE BUTTON
# --------------------------------------------------

func _on_song_like_button_pressed(song_path: String) -> void:

	stop_song_preview(true)

	rate_panel.open_panel(song_path)


# --------------------------------------------------
# MENU NAVIGATION
# --------------------------------------------------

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


# --------------------------------------------------
# BUTTON HOVER AND PRESS FEEDBACK
# --------------------------------------------------

func _setup_button_feedback(node: Node) -> void:

	if node is BaseButton:

		var button := node as BaseButton

		if not button.has_meta("feedback_setup"):

			button.set_meta("feedback_setup", true)

			var normal_style := button.get_theme_stylebox("normal")

			if normal_style is StyleBoxFlat:

				var hover_style := normal_style.duplicate() as StyleBoxFlat
				hover_style.bg_color = hover_style.bg_color.darkened(0.08)

				var pressed_style := normal_style.duplicate() as StyleBoxFlat
				pressed_style.bg_color = pressed_style.bg_color.darkened(0.15)

				button.add_theme_stylebox_override("hover", hover_style)
				button.add_theme_stylebox_override("pressed", pressed_style)

			else:

				button.mouse_entered.connect(
					_on_button_hover.bind(button)
				)

				button.mouse_exited.connect(
					_on_button_unhover.bind(button)
				)

				button.button_down.connect(
					_on_button_down.bind(button)
				)

				button.button_up.connect(
					_on_button_up.bind(button)
				)

	for child in node.get_children():
		_setup_button_feedback(child)


func _on_button_hover(button: BaseButton) -> void:
	button.modulate = Color(0.88, 0.88, 0.88, 1.0)


func _on_button_unhover(button: BaseButton) -> void:
	button.modulate = Color.WHITE


func _on_button_down(button: BaseButton) -> void:
	button.modulate = Color(0.78, 0.78, 0.78, 1.0)


func _on_button_up(button: BaseButton) -> void:
	button.modulate = Color.WHITE

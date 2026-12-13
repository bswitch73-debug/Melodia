
extends CanvasLayer


# --------------------------------------------------
# NODE REFERENCES
# --------------------------------------------------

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

@onready var rate_panel = $rate


# --------------------------------------------------
# LOCKED SONG SETTINGS
# --------------------------------------------------

@export var locked_song_paths: Array[String] = []

const LOCKED_SONG_OPACITY := 0.70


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


# --------------------------------------------------
# ADMOB TEST SETTINGS
# --------------------------------------------------

# Keep true while developing.
const USE_TEST_ADS := true

# Google's official Android rewarded test ad unit.
const TEST_REWARDED_AD_UNIT_ID := "ca-app-pub-3940256099942544/5224354917"

var rewarded_ad: RewardedAd = null
var rewarded_ad_loader: RewardedAdLoader = null

var rewarded_ad_is_loading := false

var pending_reward_type: String = ""
var pending_reward_id: String = ""

var reward_was_earned := false


# --------------------------------------------------
# READY
# --------------------------------------------------

func _ready() -> void:

	example_button.hide()

	song_scroll.resized.connect(_on_song_scroll_resized)

	call_deferred("update_grid_columns")

	hover_timer = Timer.new()
	hover_timer.wait_time = HOVER_PREVIEW_DELAY
	hover_timer.one_shot = true

	add_child(hover_timer)

	hover_timer.timeout.connect(_on_hover_timer_timeout)

	# Listen for successful unlocks.
	if not Global.reward_unlocked.is_connected(_on_reward_unlocked):
		Global.reward_unlocked.connect(_on_reward_unlocked)

	# Listen for requests to watch an ad.
	if not Global.rewarded_ad_requested.is_connected(_on_rewarded_ad_requested):
		Global.rewarded_ad_requested.connect(_on_rewarded_ad_requested)

	update_character_button()

	_initialize_rewarded_ads()

	load_songs()


# --------------------------------------------------
# ADMOB INITIALIZATION
# --------------------------------------------------

func _initialize_rewarded_ads() -> void:

	if OS.get_name() != "Android":
		print("AdMob is available when running the Android export.")
		return

	if not USE_TEST_ADS:
		print("Test ads are disabled. Production ads are not configured.")
		return

	MobileAds.initialize()

	print("AdMob initialized. Loading rewarded test ad.")

	_load_rewarded_ad()


func _get_rewarded_ad_unit_id() -> String:

	if USE_TEST_ADS:
		return TEST_REWARDED_AD_UNIT_ID

	return ""


# --------------------------------------------------
# LOAD REWARDED AD
# --------------------------------------------------

func _load_rewarded_ad() -> void:

	if OS.get_name() != "Android":
		return

	if rewarded_ad_is_loading:
		return

	if is_instance_valid(rewarded_ad):
		return

	var unit_id := _get_rewarded_ad_unit_id()

	if unit_id.is_empty():
		push_warning("No rewarded ad unit ID is configured.")
		return

	rewarded_ad_is_loading = true

	rewarded_ad_loader = RewardedAdLoader.new()

	var load_callback := RewardedAdLoadCallback.new()

	load_callback.on_ad_failed_to_load = func(error: LoadAdError) -> void:

		rewarded_ad_is_loading = false

		print("Rewarded ad failed to load: ", error.message)

		if pending_reward_type != "":
			print("The player can try requesting the reward again.")


	load_callback.on_ad_loaded = func(ad: RewardedAd) -> void:

		rewarded_ad_is_loading = false

		rewarded_ad = ad

		print("Rewarded test ad loaded successfully.")

		# If the player requested an unlock while loading,
		# show the ad now.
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

	if pending_reward_type != "":
		print("An ad request is already waiting.")
		return

	pending_reward_type = reward_type
	pending_reward_id = reward_id

	reward_was_earned = false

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
		print("Reward amount: ", item.amount)
		print("Reward type: ", item.type)

		# Grant the unlock only after Google's reward callback.
		Global.grant_rewarded_unlock(
			pending_reward_type,
			pending_reward_id
		)

		pending_reward_type = ""
		pending_reward_id = ""


	# Handle the ad closing or failing to show.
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

	# If the player did not earn the reward,
	# do not unlock anything.
	if not reward_was_earned:

		pending_reward_type = ""
		pending_reward_id = ""

	reward_was_earned = false

	# Load another ad for the next request.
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

	var calculated_columns := int(floor(
		(available_width + GRID_HORIZONTAL_SEPARATION) /
		(MIN_BUTTON_WIDTH + GRID_HORIZONTAL_SEPARATION)
	))

	song_grid.columns = maxi(1, calculated_columns)


# --------------------------------------------------
# LOAD SONGS
# --------------------------------------------------
func load_songs() -> void:
	for child in song_grid.get_children():
		if child != example_button:
			child.queue_free()

	scan_song_directory("res://resources")


func scan_song_directory(path: String) -> void:
	var entries := ResourceLoader.list_directory(path)

	if entries.is_empty():
		push_warning("No resources found in: " + path)
		return

	for entry in entries:
		if entry.ends_with("/"):
			var folder_name := entry.trim_suffix("/")
			scan_song_directory(path.path_join(folder_name))

		elif entry.get_extension().to_lower() == "tres":
			var song_path := path.path_join(entry)
			create_song_button(song_path)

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
# SONG LOCK CHECK
# --------------------------------------------------

func is_song_locked(song_path: String) -> bool:

	if not locked_song_paths.has(song_path):
		return false

	return not Global.is_song_unlocked(song_path)


# --------------------------------------------------
# CREATE SONG BUTTONS
# --------------------------------------------------

func create_song_button(song_path: String) -> void:

	var song_resource = load(song_path)

	if song_resource == null:
		return

	if not song_resource is ChirpEvent:
		return

	var new_button := example_button.duplicate() as Button

	if new_button == null:
		return

	new_button.name = song_path.get_file().get_basename()

	var song_name := song_path.get_file().get_basename()

	var locked := is_song_locked(song_path)

	if locked:

		new_button.text = song_name + "  🔒"

		new_button.modulate = Color(
			1.0,
			1.0,
			1.0,
			LOCKED_SONG_OPACITY
		)

	else:

		new_button.text = song_name
		new_button.modulate = Color.WHITE

	new_button.set_meta("song_path", song_path)
	new_button.set_meta("is_locked", locked)

	new_button.pressed.connect(
		song_selected.bind(song_path)
	)

	new_button.mouse_entered.connect(
		_on_song_mouse_entered.bind(song_path)
	)

	new_button.mouse_exited.connect(
		_on_song_mouse_exited.bind(song_path)
	)

	song_grid.add_child(new_button)

	new_button.show()

	# Connect the LikeButton inside the song card.
	var card_like_button := new_button.get_node_or_null("LikeButton") as TextureButton

	if card_like_button != null:

		card_like_button.pressed.connect(
			_on_song_like_button_pressed.bind(song_path)
		)


# --------------------------------------------------
# SONG SELECTION
# --------------------------------------------------

func song_selected(song_path: String) -> void:

	# Locked songs cannot start.
	if is_song_locked(song_path):

		stop_song_preview()

		Global.request_song_unlock(song_path)

		return

	stop_song_preview()

	Global.selected_song_path = song_path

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

	# Do not preview locked songs.
	if is_song_locked(hovered_song_path):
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

	# Keep your existing preview playback code here.


func stop_song_preview() -> void:

	if hover_timer != null:
		hover_timer.stop()

	preview_is_playing = false

	# Keep your existing preview stop/fading code here.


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

	if Global.characters_unlocked:

		AddCharactersButton.text = "Characters Unlocked"
		AddCharactersButton.disabled = true

	else:

		AddCharactersButton.text = "Add Characters"
		AddCharactersButton.disabled = false


# --------------------------------------------------
# LIKE BUTTON
# --------------------------------------------------

func _on_song_like_button_pressed(song_path: String) -> void:

	stop_song_preview()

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

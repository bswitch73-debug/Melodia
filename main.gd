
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
const PREVIEW_BARS := 9
const PREVIEW_FADE_IN := 0.6
const PREVIEW_FADE_OUT := 0.8
const PREVIEW_STOP_FADE := 0.35

var hover_timer: Timer
var hovered_song_path: String = ""
var preview_is_playing := false

var preview_song_instance: ChirpEventInstance = null
var preview_fade_tween: Tween
var preview_beats_played: int = 0
var preview_target_beats: int = 0


# --------------------------------------------------
# ADMOB SETTINGS
# --------------------------------------------------

const USE_TEST_ADS := true
const TEST_REWARDED_AD_UNIT_ID := "ca-app-pub-3940256099942544/5224354917"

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

	example_button.hide()

	song_scroll.resized.connect(_on_song_scroll_resized)
	call_deferred("update_grid_columns")

	hover_timer = Timer.new()
	hover_timer.wait_time = HOVER_PREVIEW_DELAY
	hover_timer.one_shot = true
	add_child(hover_timer)

	hover_timer.timeout.connect(_on_hover_timer_timeout)

	if not Global.reward_unlocked.is_connected(_on_reward_unlocked):
		Global.reward_unlocked.connect(_on_reward_unlocked)

	if not Global.rewarded_ad_requested.is_connected(_on_rewarded_ad_requested):
		Global.rewarded_ad_requested.connect(_on_rewarded_ad_requested)

	update_character_button()
	_initialize_rewarded_ads()
	load_songs()

	_setup_button_feedback(self)


# --------------------------------------------------
# ADMOB INITIALIZATION
# --------------------------------------------------

func _initialize_rewarded_ads() -> void:

	if OS.get_name() != "Android":
		print("AdMob only works in the Android export.")
		return

	if not USE_TEST_ADS:
		print("Test ads are disabled.")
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

	return ""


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
		push_warning("No rewarded ad unit ID is configured.")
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

	if not ads_initialized:
		print("AdMob has not initialized yet.")
		return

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
			var folder_path := path.path_join(folder_name)

			scan_song_directory(folder_path)

		elif entry.get_extension().to_lower() == "tres":

			var song_path := path.path_join(entry)
			create_song_button(song_path)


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
	_setup_button_feedback(new_button)
	new_button.show()

	var card_like_button := new_button.get_node_or_null("LikeButton") as TextureButton

	if card_like_button != null:

		card_like_button.pressed.connect(
			_on_song_like_button_pressed.bind(song_path)
		)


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

	if is_song_locked(hovered_song_path):
		return

	# Only start one preview. Pass the hovered song path.
	start_song_preview(hovered_song_path)


func start_song_preview(song_path: String) -> void:

	# Stop any currently playing preview first.
	stop_song_preview(false)

	var song_resource = load(song_path)

	if song_resource == null:
		push_warning("Could not load preview: " + song_path)
		return

	if not song_resource is ChirpEvent:
		push_warning("The selected resource is not a ChirpEvent.")
		return

	var event := song_resource as ChirpEvent

	if event.sheet_mode != ChirpEvent.SheetMode.TIMELINE:
		push_warning("Preview requires a TIMELINE ChirpEvent.")
		return

	var instance: ChirpEventInstance = Chirp.create_instance(event)

	if instance == null:
		push_warning("Could not create preview instance.")
		return

	preview_song_instance = instance
	preview_beats_played = 0
	preview_target_beats = 0

	instance.volume = 0.0

	instance.timeline_beat.connect(
		_on_preview_timeline_beat.bind(instance)
	)

	instance.stopped.connect(
		_on_preview_instance_stopped.bind(instance)
	)

	instance.start()

	if not instance.is_playing():

		instance.release()
		preview_song_instance = null
		return

	preview_is_playing = true

	preview_fade_tween = create_tween()
	preview_fade_tween.tween_property(
		instance,
		"volume",
		1.0,
		PREVIEW_FADE_IN
	)


func _on_preview_timeline_beat(
	_bar: int,
	_beat: int,
	_position: float,
	_tempo: float,
	time_signature: Vector2i,
	instance: ChirpEventInstance
) -> void:

	if instance != preview_song_instance:
		return

	if not instance.is_valid():
		return

	preview_beats_played += 1

	if preview_target_beats == 0:

		var beats_per_bar := maxi(time_signature.x, 1)
		preview_target_beats = PREVIEW_BARS * beats_per_bar

	if preview_beats_played >= preview_target_beats:

		stop_song_preview(true, PREVIEW_FADE_OUT)


func stop_song_preview(
	fade_out: bool = true,
	fade_duration: float = PREVIEW_STOP_FADE
) -> void:

	if hover_timer != null:
		hover_timer.stop()

	var instance := preview_song_instance

	preview_song_instance = null
	preview_is_playing = false
	preview_beats_played = 0
	preview_target_beats = 0

	if instance == null:
		return

	if not instance.is_valid():
		return

	if is_instance_valid(preview_fade_tween):
		preview_fade_tween.kill()

	if not fade_out:

		instance.stop(false)
		instance.release()
		return

	# Use a separate tween so a new preview cannot cancel this fade.
	var fade_tween := create_tween()

	fade_tween.tween_property(
		instance,
		"volume",
		0.0,
		fade_duration
	)

	fade_tween.finished.connect(
		func() -> void:

			if instance.is_valid():
				instance.stop(false)
				instance.release()
	)


func _on_preview_instance_stopped(
	instance: ChirpEventInstance
) -> void:

	if instance == preview_song_instance:

		preview_song_instance = null
		preview_is_playing = false

	if instance.is_valid():
		instance.release()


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

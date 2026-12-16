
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

const SONG_EVENT_SCRIPT = preload("res://audio/melodia_song_event.gd")
const AUDIO_EXTENSIONS := ["mp3", "ogg", "wav"]

var song_events_by_path: Dictionary = {}
var genre_grids: Dictionary = {}
var discovered_songs: Array[Dictionary] = []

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

var pending_preview_path: String = ""

var preview_is_playing := false
var preview_transition_running := false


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

	# Keep the menu hidden until every bundled audio file has been loaded
	# and briefly decoded by the audio engine.
	screen.hide()
	var loading_overlay := _create_loading_overlay()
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

	await _preload_all_audio_files(loading_overlay)

	load_songs()
	screen.show()
	loading_overlay.queue_free()

	_setup_button_feedback(self)

	# Start a random preview after the songs have been loaded.
	call_deferred("_start_initial_random_preview")




# --------------------------------------------------
# STARTUP AUDIO PRELOAD
# --------------------------------------------------

func _create_loading_overlay() -> Control:
	var overlay := ColorRect.new()
	overlay.name = "AudioLoadingScreen"
	overlay.color = Color(0.025, 0.025, 0.035, 1.0)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 100
	add_child(overlay)

	var label := Label.new()
	label.name = "LoadingLabel"
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.text = "Loading audio..."
	overlay.add_child(label)
	return overlay


func _collect_audio_paths(path: String, output: Array[String]) -> void:
	var entries := ResourceLoader.list_directory(path)
	for entry in entries:
		if entry.ends_with("/"):
			_collect_audio_paths(path.path_join(entry.trim_suffix("/")), output)
			continue

		if entry.get_extension().to_lower() in AUDIO_EXTENSIONS:
			output.append(path.path_join(entry))


func _preload_all_audio_files(overlay: Control) -> void:
	var audio_paths: Array[String] = []
	_collect_audio_paths("res://audio", audio_paths)
	audio_paths.sort()

	var loading_label := overlay.get_node("LoadingLabel") as Label
	# Use a dedicated muted bus so preloading cannot be heard at all.
	var preload_bus_name: StringName = &"MelodiaPreloadMute"
	AudioServer.add_bus()
	var preload_bus_index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(preload_bus_index, preload_bus_name)
	AudioServer.set_bus_send(preload_bus_index, &"Master")
	AudioServer.set_bus_mute(preload_bus_index, true)

	var silent_player := AudioStreamPlayer.new()
	silent_player.name = "SilentAudioPreloader"
	silent_player.bus = preload_bus_name
	add_child(silent_player)

	print("Starting audio preload: ", audio_paths.size(), " files.")

	for index in range(audio_paths.size()):
		var audio_path := audio_paths[index]
		loading_label.text = "Loading audio %d / %d\n%s" % [
			index + 1,
			audio_paths.size(),
			audio_path.get_file()
		]
		await get_tree().process_frame

		var stream := load(audio_path) as AudioStream
		if stream == null:
			push_warning("Audio preload failed: " + audio_path)
			continue

		# Exercise the stream decoder while the player is effectively muted.
		silent_player.stop()
		silent_player.stream = stream
		silent_player.play()
		await get_tree().create_timer(2.0).timeout
		silent_player.stop()

	silent_player.stop()
	silent_player.free()
	AudioServer.remove_bus(preload_bus_index)
	print("Audio preload finished. Loaded ", audio_paths.size(), " audio files.")


# --------------------------------------------------
# INITIAL RANDOM PREVIEW
# --------------------------------------------------

func _start_initial_random_preview() -> void:

	if preview_song_paths.is_empty():
		print("No unlocked songs available for preview.")
		return

	var random_path := _get_random_preview_path()

	if random_path != "":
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

	var calculated_columns := maxi(1, int(floor(
		(available_width + GRID_HORIZONTAL_SEPARATION) /
		(MIN_BUTTON_WIDTH + GRID_HORIZONTAL_SEPARATION)
	)))

	# The outer grid holds genre sections; each genre has its own song grid.
	song_grid.columns = 1
	for genre_grid in genre_grids.values():
		if is_instance_valid(genre_grid):
			genre_grid.columns = calculated_columns


# --------------------------------------------------
# LOAD SONGS
# --------------------------------------------------

func load_songs() -> void:

	preview_song_paths.clear()
	song_events_by_path.clear()
	genre_grids.clear()
	discovered_songs.clear()

	for child in song_grid.get_children():
		if child != example_button:
			child.queue_free()

	# Songs are now discovered from audio/<song folder>/ rather than resources/.
	scan_song_directory("res://audio")

	discovered_songs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var genre_a := str(a.get("genre", "Uncategorized")).to_lower()
		var genre_b := str(b.get("genre", "Uncategorized")).to_lower()
		if genre_a != genre_b:
			return genre_a < genre_b
		return str(a.get("name", "")).to_lower() < str(b.get("name", "")).to_lower()
	)

	for song_data in discovered_songs:
		create_song_button(song_data)

	call_deferred("update_grid_columns")


func scan_song_directory(path: String) -> void:

	var entries := ResourceLoader.list_directory(path)
	if entries.is_empty():
		return

	var subfolders: Array[String] = []
	var audio_paths: Array[String] = []
	var credit: SongCredit = null

	for entry in entries:
		if entry.ends_with("/"):
			subfolders.append(path.path_join(entry.trim_suffix("/")))
			continue

		var extension := entry.get_extension().to_lower()
		var entry_path := path.path_join(entry)

		if extension in AUDIO_EXTENSIONS:
			audio_paths.append(entry_path)
		elif extension == "tres":
			var metadata_resource = load(entry_path)
			if metadata_resource is SongCredit:
				credit = metadata_resource as SongCredit

	# A valid song folder has its SongCredit .tres and at least one audio stem.
	if credit != null and not audio_paths.is_empty():
		audio_paths.sort()
		var event := _build_chirp_event(credit, audio_paths, path)
		if event != null:
			discovered_songs.append({
				"path": path,
				"name": credit.name.strip_edges() if not credit.name.strip_edges().is_empty() else path.get_file(),
				"artist": credit.artist.strip_edges(),
				"genre": credit.ganre.strip_edges() if not credit.ganre.strip_edges().is_empty() else "Uncategorized",
				"event": event
			})
		return

	# Keep searching nested folders until a song folder is found.
	for subfolder in subfolders:
		scan_song_directory(subfolder)


func _build_chirp_event(credit: SongCredit, audio_paths: Array[String], folder_path: String) -> ChirpEvent:

	var event := SONG_EVENT_SCRIPT.new() as ChirpEvent
	if event == null:
		push_error("Could not create Melodia Chirp event.")
		return null

	var bpm := maxf(credit.bpm.to_float(), 1.0)
	var end_bar := maxi(credit.end_bar.to_int(), 1)

	# The event and every sound block use the same BEATS-based timeline.
	# Bar 1 starts at beat 0; the end of bar N is beat (N - 1) * 4.
	const BEATS_PER_BAR := 4
	var loop_end_beat := float(maxi(end_bar - 1, 0) * BEATS_PER_BAR)
	var loop_duration_seconds := loop_end_beat * 60.0 / bpm

	event.resource_name = credit.name
	event.set("song_name", credit.name)
	event.set("artist", credit.artist)
	event.set("genre", credit.ganre)
	event.set("bpm", bpm)
	event.set("end_bar", end_bar)
	event.sheet_mode = ChirpEvent.SheetMode.TIMELINE
	event.timeline_units = ChirpEvent.TimelineUnits.BEATS

	# Every stem starts at beat 0 and its timeline block ends exactly
	# at the loop-region boundary. Do not let it play past the loop.
	for audio_path in audio_paths:
		var stream = load(audio_path) as AudioStream
		if stream == null:
			push_warning("Could not load audio file: " + audio_path)
			continue

		var stream_duration := stream.get_length()
		var is_vocal := audio_path.get_file().get_basename().to_lower() == "vocal"
		var vocal_needs_loop := (
			is_vocal
			and stream_duration > 0.0
			and stream_duration < loop_duration_seconds - 0.05
		)

		if stream_duration > 0.0 and absf(stream_duration - loop_duration_seconds) > 0.05:
			push_warning(
				"Stem length does not match the loop region: " + audio_path
				+ " | audio: " + str(snappedf(stream_duration, 0.001)) + "s"
				+ " | loop: " + str(snappedf(loop_duration_seconds, 0.001)) + "s"
			)

		var instrument := ChirpInstrument.new()
		instrument.kind = ChirpInstrument.Kind.SOUND
		instrument.streams.append(stream)
		instrument.start = 0.0
		instrument.length = loop_end_beat
		instrument.async_playback = false

		# A short Vocal stem must repeat while its timeline block is inside
		# the song's loop region. The timeline still decides when it starts
		# and when it stops; this does not detach it from the timeline.
		if vocal_needs_loop:
			instrument.loop = true
			print(
				"Short vocal stem will loop inside the timeline region: ",
				audio_path,
				" | vocal: ", snappedf(stream_duration, 0.001), "s",
				" | region: ", snappedf(loop_duration_seconds, 0.001), "s"
			)

		event.instruments.append(instrument)

	if event.instruments.is_empty():
		push_warning("No playable audio stems were found in: " + credit.name)
		return null

	var tempo_marker := ChirpMarker.new()
	tempo_marker.kind = ChirpMarker.Kind.TEMPO
	tempo_marker.position = 0.0
	tempo_marker.bpm = bpm
	tempo_marker.beats_per_bar = BEATS_PER_BAR
	tempo_marker.beat_unit = 4
	event.markers.append(tempo_marker)

	var loop_marker := ChirpMarker.new()
	loop_marker.kind = ChirpMarker.Kind.LOOP_REGION
	loop_marker.position = 0.0
	loop_marker.end = loop_end_beat
	event.markers.append(loop_marker)

	print(
		"Loop configured: bar 1 to bar ", end_bar,
		" | BPM: ", bpm,
		" | duration: ", snappedf(loop_duration_seconds, 0.001), " seconds",
		" | end beat: ", loop_end_beat
	)

	# Save a real .tres copy in the app's writable data folder.
	# The APK's res:// files are read-only, so this generated copy cannot be committed to Git.
	var generated_directory := "user://save/generated_chirp_events"
	var absolute_directory := ProjectSettings.globalize_path(generated_directory)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute_directory)

	if directory_error == OK or directory_error == ERR_ALREADY_EXISTS:
		var generated_path := generated_directory.path_join(
			folder_path.get_file().validate_filename() + ".tres"
		)
		var save_error := ResourceSaver.save(event, generated_path)
		if save_error != OK:
			push_warning("Could not save generated Chirp resource: " + generated_path)
	else:
		push_warning("Could not create generated Chirp resource folder.")

	return event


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

	var heading := Label.new()
	heading.text = genre
	heading.add_theme_font_size_override("font_size", 28)
	heading.add_theme_color_override("font_color", Color.WHITE)
	section.add_child(heading)

	var grid := GridContainer.new()
	grid.name = "SongGrid"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	var event := song_data.get("event") as ChirpEvent

	if song_path.is_empty() or event == null:
		return

	song_events_by_path[song_path] = event

	var new_button := example_button.duplicate() as Button
	if new_button == null:
		return

	new_button.name = song_name.validate_node_name()
	new_button.alignment = HORIZONTAL_ALIGNMENT_CENTER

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
	Global.selected_song_event = song_events_by_path.get(song_path) as ChirpEvent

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

func _play_preview(song_path: String) -> void:

	if song_path == "":
		preview_transition_running = false
		return

	if is_song_locked(song_path):
		preview_transition_running = false
		return

	var event := song_events_by_path.get(song_path) as ChirpEvent

	if event == null:
		push_warning("Could not find generated Chirp event for: " + song_path)
		preview_transition_running = false
		return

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

	var preview_name := str(event.get("song_name"))
	if preview_name.is_empty():
		preview_name = song_path.get_file().get_basename()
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

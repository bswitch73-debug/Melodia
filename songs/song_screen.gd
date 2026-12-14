
extends Control

# Song

var song_event: ChirpEvent
var song_playback: ChirpEventInstance


# Instrument discovery

var instruments: Array[Dictionary] = []
var instruments_by_name: Dictionary = {}


# Instrument playback

const QUANTIZE_EVERY_BARS: int = 2

var muted_volume: float = -80.0
var volume_fade_duration: float = 0.20

var instrument_volumes: Dictionary = {}
var instrument_tweens: Dictionary = {}

var requested_instruments: Dictionary = {}
var active_instruments: Dictionary = {}


# Instrument buttons

var instrument_buttons: Array[Button] = []
var buttons_by_instrument_id: Dictionary = {}


# Performers

var performers: Array[MelodiaPerformer] = []

const DEFAULT_CHARACTER_REDUCTION: int = 2
const PERFORMERS_PER_ROW: int = 5


# Instrument rows

@onready var instrument_grid: HBoxContainer = $MainLayout/MarginContainer/HBoxContainer/VBoxContainer/InstrumentGrid

@onready var instrument_grid_2: HBoxContainer = $MainLayout/MarginContainer/HBoxContainer/VBoxContainer/InstrumentGrid2

@onready var instrument_grid_3: HBoxContainer = $MainLayout/MarginContainer/HBoxContainer/VBoxContainer/InstrumentGrid3


# Performer rows

@onready var performer_rows: Array[HBoxContainer] = [
	$MainLayout/Control2/MarginContainer/VBoxContainer/PerformerArea,
	$MainLayout/Control2/MarginContainer/VBoxContainer/PerformerArea2,
	$MainLayout/Control2/MarginContainer/VBoxContainer/PerformerArea3
]


# Initialization

func _ready() -> void:

	add_to_group("song_screen_controller")
	add_to_group("song_screen")

	# Allow character shadows to draw outside the container.
	$MainLayout/MarginContainer/HBoxContainer.clip_contents = false

	# Prevent parent containers from intercepting mouse input.
	$MainLayout/MarginContainer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$MainLayout/MarginContainer/HBoxContainer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$MainLayout/MarginContainer/HBoxContainer/VBoxContainer.mouse_filter = Control.MOUSE_FILTER_IGNORE

	load_song()

	if song_event == null:
		push_error("Song event could not be loaded.")
		return

	if song_event.sheet_mode != ChirpEvent.SheetMode.TIMELINE:
		push_error("Song must use TIMELINE mode.")
		return

	song_playback = Chirp.create_instance(song_event)

	if song_playback == null:
		push_error("Could not create song playback instance.")
		return

	song_playback.timeline_beat.connect(_on_timeline_beat)

	discover_instruments(song_event)

	for info in instruments:

		var instrument: ChirpInstrument = info["instrument"]

		Chirp.create_instrument_capture(instrument)

	prepare_performers()

	prepare_instrument_buttons()

	set_colors()


# Song loading

func load_song() -> void:

	var selected_song_path: String = Global.selected_song_path

	if selected_song_path.is_empty():
		push_error("No song path was selected from the Main screen.")
		return

	var loaded_song = load(selected_song_path)

	if loaded_song == null:
		push_error("Could not load song: " + selected_song_path)
		return

	if not loaded_song is ChirpEvent:
		push_error("Selected resource is not a ChirpEvent: " + selected_song_path)
		return

	song_event = loaded_song as ChirpEvent

	print("Successfully loaded song: ", selected_song_path)


# Random button colours

func set_colors() -> void:

	var color_palette: Array[Color] = [
		Color("#9B59B6"),
		Color("#3498DB"),
		Color("#2ECC71"),
		Color("#E67E22"),
		Color("#E84393"),
		Color("#1ABC9C"),
		Color("#F1C40F"),
		Color("#E74C3C"),
		Color("#808080"),
		Color("#A9A9A9"),
		Color("#C0C0C0"),
		Color("#696969"),
		Color("#95A5A6"),
		Color("#D3D3D3"),
		Color("#795548"),
		Color("#34495E")
	]

	for button in instrument_buttons:

		var base_color: Color = color_palette.pick_random()
		var dark_color: Color = base_color.darkened(0.20)

		var normal_source := button.get_theme_stylebox("normal")
		var hover_source := button.get_theme_stylebox("hover")
		var pressed_source := button.get_theme_stylebox("pressed")

		if normal_source == null:
			continue

		if hover_source == null:
			hover_source = normal_source

		if pressed_source == null:
			pressed_source = normal_source

		var normal_style := normal_source.duplicate() as StyleBoxFlat
		var hover_style := hover_source.duplicate() as StyleBoxFlat
		var pressed_style := pressed_source.duplicate() as StyleBoxFlat

		if normal_style == null or hover_style == null or pressed_style == null:
			continue

		normal_style.bg_color = base_color
		normal_style.border_color = dark_color
		normal_style.shadow_color = dark_color

		hover_style.bg_color = base_color.lightened(0.10)
		hover_style.border_color = dark_color
		hover_style.shadow_color = dark_color

		pressed_style.bg_color = base_color.darkened(0.10)
		pressed_style.border_color = dark_color
		pressed_style.shadow_color = dark_color

		button.add_theme_stylebox_override("normal", normal_style)
		button.add_theme_stylebox_override("hover", hover_style)
		button.add_theme_stylebox_override("pressed", pressed_style)


# Audio reactivity

func _process(_delta: float) -> void:

	for info in instruments:

		var instrument: ChirpInstrument = info["instrument"]
		var audio_level := Chirp.get_instrument_audio_level(instrument)

		for performer in performers:

			if performer.assigned_instrument == instrument:

				performer.set_audio_level(audio_level)
				break


# Middle-out button order

func get_middle_out_order(row: HBoxContainer) -> Array[Button]:

	var result: Array[Button] = []
	var buttons: Array[Button] = []

	for child in row.get_children():

		if child is Button:
			buttons.append(child)

	var count := buttons.size()

	if count == 0:
		return result

	var middle := floori(float(count) / 2.0)

	# Start from the centre.
	if count % 2 == 1:

		result.append(buttons[middle])

	else:

		result.append(buttons[middle - 1])
		result.append(buttons[middle])

	# Move outward from the centre.
	for distance in range(1, count):

		var left := middle - distance
		var right := middle + distance

		if left >= 0 and left < count:

			if not result.has(buttons[left]):
				result.append(buttons[left])

		if right >= 0 and right < count:

			if not result.has(buttons[right]):
				result.append(buttons[right])

	return result


# Song playback

func start_song() -> void:

	if song_playback == null:
		return

	for info in instruments:

		var instrument: ChirpInstrument = info["instrument"]

		instrument.volume_db = muted_volume

		var instrument_id := instrument.get_instance_id()

		active_instruments[instrument_id] = false

	song_playback.start()


func stop_song() -> void:

	if song_playback != null:
		song_playback.stop(false)

	for performer in performers:
		performer.set_audio_level(0.0)

	for instrument_id in instrument_tweens:

		var tween: Tween = instrument_tweens[instrument_id]

		if is_instance_valid(tween):
			tween.kill()

	instrument_tweens.clear()

	requested_instruments.clear()
	active_instruments.clear()

	for info in instruments:

		var instrument: ChirpInstrument = info["instrument"]
		var instrument_id := instrument.get_instance_id()

		instrument.volume_db = muted_volume

		if buttons_by_instrument_id.has(instrument_id):

			var button: Button = buttons_by_instrument_id[instrument_id]
			button.modulate = Color.WHITE


func _exit_tree() -> void:

	stop_song()

	for info in instruments:

		var instrument: ChirpInstrument = info["instrument"]
		var instrument_id := instrument.get_instance_id()

		instrument.volume_db = instrument_volumes.get(
			instrument_id,
			0.0
		)

	Chirp.remove_instrument_captures()


# Instrument discovery

func discover_instruments(event: ChirpEvent) -> void:

	instruments.clear()
	instruments_by_name.clear()

	if event == null:
		return

	for index in range(event.instruments.size()):

		var instrument: ChirpInstrument = event.instruments[index]

		if instrument == null:
			continue

		var sound_names: Array[String] = []
		var sound_paths: Array[String] = []

		for stream in instrument.streams:

			if stream == null:
				continue

			var path := stream.resource_path
			var sound_name := path.get_file().get_basename()

			if sound_name.is_empty():
				sound_name = stream.resource_name

			if not sound_name.is_empty():

				sound_names.append(sound_name)
				sound_paths.append(path)

		var info := {
			"instrument": instrument,
			"index": index,
			"kind": instrument.kind,
			"sound_names": sound_names,
			"sound_paths": sound_paths,
			"programmer_key": instrument.programmer_key,
			"nested_event": instrument.event
		}

		instruments.append(info)

		for sound_name in sound_names:
			register_instrument_name(sound_name, info)

		if not instrument.programmer_key.is_empty():

			register_instrument_name(
				instrument.programmer_key,
				info
			)

		var display_name := get_instrument_name(instrument, index)
		register_instrument_name(display_name, info)

		instrument_volumes[instrument.get_instance_id()] = instrument.volume_db


func register_instrument_name(
	instrument_name: String,
	info: Dictionary
) -> void:

	var key := instrument_name.to_lower().strip_edges()

	if key.is_empty():
		return

	if not instruments_by_name.has(key):
		instruments_by_name[key] = []

	if not instruments_by_name[key].has(info):
		instruments_by_name[key].append(info)


# Instrument searching

func find_instrument(sound_name: String) -> ChirpInstrument:

	var key := sound_name.to_lower().strip_edges()

	if not instruments_by_name.has(key):
		return null

	var results: Array = instruments_by_name[key]

	if results.is_empty():
		return null

	return results[0]["instrument"]


func search_instruments(query: String) -> Array[Dictionary]:

	var results: Array[Dictionary] = []
	var search := query.to_lower()

	for info in instruments:

		var found := false

		for sound_name in info["sound_names"]:

			if sound_name.to_lower().contains(search):
				found = true
				break

		if not found:

			if info["programmer_key"].to_lower().contains(search):
				found = true

		if found:
			results.append(info)

	return results


# Instrument name generation

func get_instrument_name(
	instrument: ChirpInstrument,
	index: int
) -> String:

	if instrument.kind == ChirpInstrument.Kind.PROGRAMMER:

		if not instrument.programmer_key.is_empty():
			return instrument.programmer_key.capitalize()

	if instrument.kind == ChirpInstrument.Kind.EVENT:

		if instrument.event != null:

			if not instrument.event.resource_name.is_empty():
				return instrument.event.resource_name.capitalize()

	if not instrument.streams.is_empty():

		var stream := instrument.streams[0]

		if stream != null:

			var sound_name := stream.resource_path.get_file().get_basename()

			if sound_name.is_empty():
				sound_name = stream.resource_name

			if not sound_name.is_empty():
				return sound_name.replace("_", " ").capitalize()

	return "Instrument %d" % (index + 1)


# Performer preparation

func prepare_performers() -> void:

	performers.clear()

	var all_performers: Array[MelodiaPerformer] = []

	for row in performer_rows:

		for child in row.get_children():

			if child is MelodiaPerformer:
				all_performers.append(child)

	var character_reduction: int = 0 if Global.characters_unlocked else DEFAULT_CHARACTER_REDUCTION

	var required_count: int = maxi(
		instruments.size() - character_reduction,
		0
	)

	var removal_order: Array[MelodiaPerformer] = []

	# Characters are removed from the second row,
	# then the third row, then the first row.
	for row_index in [1, 2, 0]:

		var row: HBoxContainer = performer_rows[row_index]
		var row_performers: Array[MelodiaPerformer] = []

		for child in row.get_children():

			if child is MelodiaPerformer:
				row_performers.append(child)

		row_performers.reverse()
		removal_order.append_array(row_performers)

	var removed_performers: Array[MelodiaPerformer] = []

	var remove_count: int = maxi(
		all_performers.size() - required_count,
		0
	)

	for index in range(remove_count):

		if index < removal_order.size():

			var performer = removal_order[index]

			removed_performers.append(performer)
			performer.queue_free()

	for performer in all_performers:

		if removed_performers.has(performer):
			continue

		performer.clear_instrument()
		performers.append(performer)

	for index in range(performers.size()):

		var performer: MelodiaPerformer = performers[index]

		var target_row_index: int = floori(
			float(index) / float(PERFORMERS_PER_ROW)
		)

		target_row_index = mini(
			target_row_index,
			performer_rows.size() - 1
		)

		var target_row: HBoxContainer = performer_rows[target_row_index]

		if performer.get_parent() != target_row:
			performer.reparent(target_row)

	print(
		"Song instruments: ", instruments.size(),
		" | Character reduction: ", character_reduction,
		" | Characters available: ", performers.size()
	)


# Instrument button preparation

func prepare_instrument_buttons() -> void:

	instrument_buttons.clear()
	buttons_by_instrument_id.clear()

	requested_instruments.clear()
	active_instruments.clear()

	# Collect all buttons in normal visual order.
	var grids: Array[HBoxContainer] = [
		instrument_grid,
		instrument_grid_2,
		instrument_grid_3
	]

	for grid in grids:

		for child in grid.get_children():

			if child is Button:

				var button := child as Button

				instrument_buttons.append(button)

				# Buttons receive their own mouse input.
				button.mouse_filter = Control.MOUSE_FILTER_STOP

	# Build the removal order:
	# SECOND ROW -> THIRD ROW -> FIRST ROW.
	var removal_order: Array[Button] = []

	removal_order.append_array(
		get_middle_out_order(instrument_grid_2)
	)

	removal_order.append_array(
		get_middle_out_order(instrument_grid_3)
	)

	removal_order.append_array(
		get_middle_out_order(instrument_grid)
	)

	# Work out how many buttons must disappear.
	var hide_count: int = maxi(
		instrument_buttons.size() - instruments.size(),
		0
	)

	var hidden_buttons: Array[Button] = []

	for index in range(hide_count):

		if index >= removal_order.size():
			break

		var button: Button = removal_order[index]

		button.hide()
		button.disabled = true

		button.remove_meta("instrument")
		button.remove_meta("instrument_name")
		button.remove_meta("instrument_id")

		hidden_buttons.append(button)

	# Assign instruments to the remaining buttons.
	var instrument_index := 0

	for button in instrument_buttons:

		if hidden_buttons.has(button):
			continue

		if instrument_index >= instruments.size():

			button.hide()
			button.disabled = true
			continue

		var info: Dictionary = instruments[instrument_index]

		var instrument: ChirpInstrument = info["instrument"]

		if instrument == null:

			button.hide()
			button.disabled = true
			instrument_index += 1
			continue

		var display_name := get_instrument_name(
			instrument,
			instrument_index
		)

		var instrument_id := instrument.get_instance_id()

		button.text = display_name

		button.set_meta("instrument_name", display_name)
		button.set_meta("instrument", instrument)
		button.set_meta("instrument_id", instrument_id)

		requested_instruments[instrument_id] = false
		active_instruments[instrument_id] = false

		buttons_by_instrument_id[instrument_id] = button

		button.modulate = Color.WHITE
		button.show()
		button.disabled = false

		instrument_index += 1

	print(
		"Total instruments: ", instruments.size(),
		" | Visible buttons: ", instrument_index,
		" | Hidden buttons: ", hidden_buttons.size()
	)


# Drag-and-drop assignment

func assign_to_performer(
	performer: MelodiaPerformer,
	instrument_name: String
) -> void:

	if not performers.has(performer):
		push_warning("Performer does not belong to this song screen.")
		return

	var instrument: ChirpInstrument = find_instrument(instrument_name)

	if instrument == null:
		push_warning("Instrument not found: " + instrument_name)
		return

	var instrument_id := instrument.get_instance_id()

	if performer.assigned_instrument == instrument:
		return

	# Check whether another performer owns this instrument.
	for other in performers:

		if other != performer and other.assigned_instrument == instrument:

			other.clear_instrument()
			set_performer_idle(other)

	# Remove the target performer's previous instrument.
	if performer.has_instrument():

		var previous: ChirpInstrument = performer.assigned_instrument
		var previous_name := performer.assigned_instrument_name
		var previous_id := previous.get_instance_id()

		requested_instruments[previous_id] = false
		active_instruments[previous_id] = false

		fade_instrument_volume(previous, muted_volume)

		set_instrument_button_visible(previous_name, true)
		set_performer_idle(performer)

	# Assign the new instrument.
	performer.assign_instrument(instrument_name, instrument)

	for button in instrument_buttons:

		if str(button.get_meta("instrument_name", "")) == instrument_name:

			performer.copy_instrument_style(button)
			break

	requested_instruments[instrument_id] = true

	set_instrument_button_visible(instrument_name, false)

	if song_playback == null or not song_playback.is_playing():

		start_song()

	else:

		if active_instruments.get(instrument_id, false):

			set_performer_animation(performer, instrument_name)

	print(
		instrument_name,
		" assigned to ",
		performer.name
	)


# Instrument tray visibility

func set_instrument_button_visible(
	instrument_name: String,
	should_be_visible: bool
) -> void:

	for button in instrument_buttons:

		if str(button.get_meta("instrument_name", "")) == instrument_name:

			button.visible = should_be_visible


# Check requested instruments

func has_requested_instruments() -> bool:

	for instrument_id in requested_instruments:

		if requested_instruments[instrument_id]:
			return true

	return false


# Musical synchronization

func _on_timeline_beat(
	bar: int,
	beat: int,
	_position: float,
	_tempo: float,
	_time_signature: Vector2i
) -> void:

	if beat != 1:
		return

	if (bar - 1) % QUANTIZE_EVERY_BARS != 0:
		return

	activate_requested_instruments()


# Activate requested instruments

func activate_requested_instruments() -> void:

	for info in instruments:

		var instrument: ChirpInstrument = info["instrument"]
		var instrument_id := instrument.get_instance_id()

		var is_requested: bool = requested_instruments.get(
			instrument_id,
			false
		)

		var is_active: bool = active_instruments.get(
			instrument_id,
			false
		)

		if is_requested and not is_active:

			active_instruments[instrument_id] = true

			unmute_instrument(instrument)

			for performer in performers:

				if performer.assigned_instrument == instrument:

					set_performer_animation(
						performer,
						performer.assigned_instrument_name
					)

			if buttons_by_instrument_id.has(instrument_id):

				var button: Button = buttons_by_instrument_id[instrument_id]
				button.modulate = Color.WHITE


# Instrument mute

func mute_instrument(instrument: ChirpInstrument) -> void:

	if instrument == null:
		return

	var instrument_id := instrument.get_instance_id()

	active_instruments[instrument_id] = false

	fade_instrument_volume(instrument, muted_volume)


# Instrument unmute

func unmute_instrument(instrument: ChirpInstrument) -> void:

	if instrument == null:
		return

	var instrument_id := instrument.get_instance_id()

	var target_volume: float = instrument_volumes.get(
		instrument_id,
		0.0
	)

	fade_instrument_volume(instrument, target_volume)


# Smooth volume transitions

func fade_instrument_volume(
	instrument: ChirpInstrument,
	target_volume: float
) -> void:

	if instrument == null:
		return

	var instrument_id := instrument.get_instance_id()

	var previous_tween: Tween = instrument_tweens.get(instrument_id)

	if is_instance_valid(previous_tween):
		previous_tween.kill()

	var tween := create_tween()

	instrument_tweens[instrument_id] = tween

	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		instrument,
		"volume_db",
		target_volume,
		volume_fade_duration
	)


# Remove instrument from performer

func remove_from_performer(
	performer: MelodiaPerformer,
	expected_instrument_name: String = ""
) -> void:

	if not performers.has(performer):
		return

	if not performer.has_instrument():
		return

	if not expected_instrument_name.is_empty():

		if performer.assigned_instrument_name != expected_instrument_name:
			return

	var instrument: ChirpInstrument = performer.assigned_instrument
	var instrument_name := performer.assigned_instrument_name
	var instrument_id := instrument.get_instance_id()

	requested_instruments[instrument_id] = false
	active_instruments[instrument_id] = false

	fade_instrument_volume(instrument, muted_volume)

	performer.clear_instrument()

	set_performer_idle(performer)
	set_instrument_button_visible(instrument_name, true)


# Animation selection

func get_animation_for_instrument(instrument_name: String) -> String:

	var instrument_lowercase := instrument_name.to_lower()

	if "piano" in instrument_lowercase:
		return "piano_play"

	if "kick" in instrument_lowercase or "drum" in instrument_lowercase:
		return "drum_play"

	if "perc" in instrument_lowercase:
		return "percussion_play"

	if "bass" in instrument_lowercase:
		return "bass_play"

	if "harp" in instrument_lowercase:
		return "harp_play"

	if "choir" in instrument_lowercase:
		return "sing"

	return "idle"


# Performer animation communication

func set_performer_animation(
	_performer: MelodiaPerformer,
	_instrument_name: String
) -> void:
	pass


func set_performer_idle(_performer: MelodiaPerformer) -> void:
	pass


# Back button

func _on_back_button_pressed() -> void:

	stop_song()

	get_tree().change_scene_to_file("res://main.tscn")

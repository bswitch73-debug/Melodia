class_name MelodiaPerformer
extends Control

var assigned_instrument_name: String = ""
var assigned_instrument: ChirpInstrument = null

# The visible instrument button is also the character circle.
var default_circle_style: StyleBoxFlat

var target_audio_level: float = 0.0
var smoothed_audio_level: float = 0.0

@export var audio_scale_amount: float = 0.30
@export var audio_attack_speed: float = 22.0
@export var audio_release_speed: float = 10.0

@onready var instrument_button: Button = $DropArea/button/Button


func _ready() -> void:
	resized.connect(_update_responsive_parts)

	instrument_button.mouse_filter = Control.MOUSE_FILTER_STOP
	instrument_button.focus_mode = Control.FOCUS_NONE

	_create_default_circle_style()
	_apply_button_style(default_circle_style)

	instrument_button.text = ""
	instrument_button.hide()

	_update_responsive_parts()


func _create_default_circle_style() -> void:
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
		Color("#795548"),
		Color("#34495E")
	]

	default_circle_style = StyleBoxFlat.new()
	default_circle_style.bg_color = color_palette.pick_random()
	default_circle_style.set_border_width_all(0)
	default_circle_style.shadow_size = 0
	default_circle_style.shadow_offset = Vector2.ZERO

	# Keep the character button circular.
	default_circle_style.set_corner_radius_all(100)


func _process(delta: float) -> void:
	pivot_offset = size / 2.0

	var speed := audio_attack_speed
	if target_audio_level < smoothed_audio_level:
		speed = audio_release_speed

	smoothed_audio_level = lerpf(
		smoothed_audio_level,
		target_audio_level,
		1.0 - exp(-speed * delta)
	)

	var scale_amount := 1.0 + smoothed_audio_level * audio_scale_amount
	scale = Vector2.ONE * scale_amount


func _update_responsive_parts() -> void:
	if not is_instance_valid(instrument_button):
		return

	var circle_size := maxf(minf(size.x, size.y) - 2.0, 1.0)

	instrument_button.custom_minimum_size = Vector2(circle_size, circle_size)
	instrument_button.size = Vector2(circle_size, circle_size)
	instrument_button.position = Vector2(
		(size.x - circle_size) * 0.5,
		(size.y - circle_size) * 0.5
	)

	instrument_button.add_theme_font_size_override(
		"font_size",
		clampi(floori(circle_size * 0.24), 8, 16)
	)


func _apply_button_style(style: StyleBoxFlat) -> void:
	# Separate duplicates prevent hover/pressed styles from modifying each other.
	instrument_button.add_theme_stylebox_override("normal", style.duplicate())
	instrument_button.add_theme_stylebox_override("hover", style.duplicate())
	instrument_button.add_theme_stylebox_override("pressed", style.duplicate())
	instrument_button.add_theme_stylebox_override("disabled", style.duplicate())
	instrument_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	instrument_button.add_theme_color_override("font_color", Color.WHITE)
	instrument_button.add_theme_color_override("font_hover_color", Color.WHITE)
	instrument_button.add_theme_color_override("font_pressed_color", Color.WHITE)
	instrument_button.add_theme_color_override("font_disabled_color", Color.WHITE)


func assign_instrument(
	instrument_name: String,
	instrument: ChirpInstrument
) -> void:
	assigned_instrument_name = instrument_name
	assigned_instrument = instrument

	instrument_button.text = instrument_name
	instrument_button.show()

	_apply_button_style(default_circle_style)


func copy_instrument_style(source: Button) -> void:
	if not is_instance_valid(source):
		return

	var source_style := source.get_theme_stylebox("normal") as StyleBoxFlat
	if source_style == null:
		return

	var character_style := source_style.duplicate() as StyleBoxFlat

	# Use the instrument's colour, with a darker outline and shadow.
	character_style.set_corner_radius_all(100)
	character_style.set_border_width_all(3)
	character_style.border_color = source_style.bg_color.darkened(0.22)
	character_style.shadow_color = source_style.bg_color.darkened(0.28)
	character_style.shadow_size = 8
	character_style.shadow_offset = Vector2(0, 3)

	_apply_button_style(character_style)


func set_audio_level(level: float) -> void:
	if not has_instrument():
		target_audio_level = 0.0
		return

	target_audio_level = clampf(level, 0.0, 1.0)


func clear_instrument() -> void:
	assigned_instrument_name = ""
	assigned_instrument = null

	target_audio_level = 0.0
	smoothed_audio_level = 0.0
	scale = Vector2.ONE

	instrument_button.text = ""
	instrument_button.hide()

	if default_circle_style != null:
		_apply_button_style(default_circle_style)


func has_instrument() -> bool:
	return assigned_instrument != null

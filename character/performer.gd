
class_name MelodiaPerformer
extends Control

var assigned_instrument_name: String = ""
var assigned_instrument: ChirpInstrument = null

var default_circle_style: StyleBoxFlat

var target_audio_level: float = 0.0
var smoothed_audio_level: float = 0.0

@export var audio_scale_amount: float = 0.30
@export var audio_attack_speed: float = 22.0
@export var audio_release_speed: float = 10.0

@onready var instrument_button: Button = $DropArea/button/Button
@onready var character_circle: Panel = $CharacterCircle


func _ready() -> void:
	resized.connect(_update_responsive_parts)
	character_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	character_circle.z_index = -1
	instrument_button.mouse_filter = Control.MOUSE_FILTER_STOP

	_update_responsive_parts()

	var current_style := character_circle.get_theme_stylebox("panel") as StyleBoxFlat

	if current_style != null:
		default_circle_style = current_style.duplicate()
	else:
		default_circle_style = StyleBoxFlat.new()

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

	default_circle_style.bg_color = color_palette.pick_random()
	default_circle_style.set_border_width_all(0)
	default_circle_style.shadow_size = 0
	default_circle_style.shadow_offset = Vector2.ZERO

	character_circle.add_theme_stylebox_override(
		"panel",
		default_circle_style.duplicate()
	)

	make_button_text_only()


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
	if not is_instance_valid(character_circle) or not is_instance_valid(instrument_button):
		return

	var circle_size := minf(size.x, size.y)
	character_circle.size = Vector2(circle_size, circle_size)
	character_circle.position = Vector2(
		(size.x - circle_size) * 0.5,
		(size.y - circle_size) * 0.5
	)

	var button_width := maxf(size.x - 4.0, 1.0)
	var button_height := clampf(size.y * 0.42, 18.0, 34.0)
	instrument_button.custom_minimum_size = Vector2(button_width, button_height)
	instrument_button.size = Vector2(button_width, button_height)
	instrument_button.position = Vector2(
		(size.x - button_width) * 0.5,
		(size.y - button_height) * 0.5
	)
	instrument_button.add_theme_font_size_override(
		"font_size",
		clampi(floori(button_height * 0.58), 9, 18)
	)


func make_button_text_only() -> void:
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		instrument_button.add_theme_stylebox_override(
			style_name,
			StyleBoxEmpty.new()
		)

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

	make_button_text_only()


func copy_instrument_style(source: Button) -> void:
	make_button_text_only()

	var source_style := source.get_theme_stylebox("normal") as StyleBoxFlat

	if source_style == null:
		return

	var circle_style := default_circle_style.duplicate()
	circle_style.bg_color = source_style.bg_color

	circle_style.set_border_width_all(3)
	circle_style.border_color = source_style.border_color

	circle_style.shadow_color = source_style.shadow_color
	circle_style.shadow_size = 30
	circle_style.shadow_offset = Vector2.ZERO

	character_circle.add_theme_stylebox_override(
		"panel",
		circle_style
	)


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

	instrument_button.hide()
	instrument_button.text = ""

	character_circle.add_theme_stylebox_override(
		"panel",
		default_circle_style.duplicate()
	)


func has_instrument() -> bool:
	return assigned_instrument != null

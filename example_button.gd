extends Button

func _ready() -> void:
	give_random_light_color(self)


func give_random_light_color(button: Button) -> void:

	var light_colors: Array[Color] = [
		Color("#FFB3BA"),
		Color("#FFDFBA"),
		Color("#FFFFBA"),
		Color("#BAFFC9"),
		Color("#BAE1FF"),
		Color("#D7BAFF"),
		Color("#FFC8DD"),
		Color("#CDEAC0"),
		Color("#BDE0FE"),
		Color("#E2C2FF"),
		Color("#FDE2E4"),
		Color("#FFF1C1"),
		Color("#D0F4DE"),
		Color("#C9E4FF")
	]

	var base_color: Color = light_colors.pick_random()
	var darker_color: Color = base_color.darkened(0.22)

	var normal := StyleBoxFlat.new()
	normal.bg_color = base_color
	normal.border_color = darker_color
	normal.shadow_color = darker_color

	normal.set_border_width_all(3)
	normal.shadow_size = 8
	normal.shadow_offset = Vector2(0, 3)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = base_color.lightened(0.08)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = base_color.darkened(0.05)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)

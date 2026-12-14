extends Button

func give_random_light_color(button: Button) -> void:

	var light_colors: Array[Color] = [
		Color("#FFB3BA"), # Light pink
		Color("#FFDFBA"), # Light peach
		Color("#FFFFBA"), # Light yellow
		Color("#BAFFC9"), # Light green
		Color("#BAE1FF"), # Light blue
		Color("#D7BAFF"), # Light purple
		Color("#FFC8DD"), # Pink
		Color("#CDEAC0"), # Mint
		Color("#BDE0FE"), # Sky blue
		Color("#E2C2FF"), # Lavender
		Color("#FDE2E4"), # Pale rose
		Color("#FFF1C1"), # Cream
		Color("#D0F4DE"), # Pale mint
		Color("#C9E4FF")  # Pale blue
	]

	var base_color: Color = light_colors.pick_random()

	var normal := StyleBoxFlat.new()
	normal.bg_color = base_color
	normal.shadow_color = base_color
	normal.border_color = base_color.lightened(0.10)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = base_color.lightened(0.08)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = base_color.darkened(0.05)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)

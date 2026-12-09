extends CanvasLayer

@onready var playButton: Button = $screen/HBoxContainer/VBoxContainer/PlayButton
@onready var SettingsButton: Button = $screen/HBoxContainer/VBoxContainer/SettingsButton
@onready var CreditsButton: Button = $screen/HBoxContainer/VBoxContainer/CreditsButton

@onready var PlayContainer: Container = $screen/HBoxContainer/PlayContainer
@onready var SettingsContainer: Container = $screen/HBoxContainer/SettingsContainer
@onready var CreditsContainer: Container = $screen/HBoxContainer/CreditsContainer

var songs: Dictionary

func _ready() -> void:
	song_names(null)

func song_names(name):
	pass

func _on_play_button_pressed() -> void:
	PlayContainer.visible = true
	SettingsContainer.visible = false
	CreditsContainer.visible = false

func _on_settings_button_pressed() -> void:
	PlayContainer.visible = false
	SettingsContainer.visible = true
	CreditsContainer.visible = false

func _on_credits_button_pressed() -> void:
	PlayContainer.visible = false
	SettingsContainer.visible = false
	CreditsContainer.visible = true


extends Panel

# Set this when your community website is ready.
const COMMUNITY_URL := ""

const LIKE_SELECTED_COLOR := Color(0.35, 0.85, 0.45, 1.0)
const DISLIKE_SELECTED_COLOR := Color(0.9, 0.35, 0.35, 1.0)

var selected_rating: int = 0
var current_song_name: String = ""

var like_base_color: Color
var dislike_base_color: Color

@onready var community_button: Button = $MarginContainer/VBoxContainer/community

@onready var like_button: TextureButton = $MarginContainer/VBoxContainer/like/LikeButton
@onready var dislike_button: TextureButton = $MarginContainer/VBoxContainer/like/DislikeButton

@onready var like_color_rect: ColorRect = $MarginContainer/VBoxContainer/like/LikeButton/ColorRect
@onready var dislike_color_rect: ColorRect = $MarginContainer/VBoxContainer/like/DislikeButton/ColorRect

@onready var comment_input: TextEdit = $MarginContainer/VBoxContainer/Button/comment/TextEdit


func _ready() -> void:
	hide()

	# Remember the original colors from the scene.
	like_base_color = like_color_rect.color
	dislike_base_color = dislike_color_rect.color

	reset_rating()


# Call this when a song's rating button is clicked.
func open_panel(song_name: String = "") -> void:
	current_song_name = song_name
	comment_input.clear()

	reset_rating()
	show()


func reset_rating() -> void:
	selected_rating = 0
	update_rating_visuals()


func _on_like_button_pressed() -> void:
	if selected_rating == 1:
		selected_rating = 0
	else:
		selected_rating = 1

	update_rating_visuals()


func _on_dislike_button_pressed() -> void:
	if selected_rating == -1:
		selected_rating = 0
	else:
		selected_rating = -1

	update_rating_visuals()


func update_rating_visuals() -> void:
	# Restore both original colors.
	like_color_rect.color = like_base_color
	dislike_color_rect.color = dislike_base_color

	# Highlight the selected option.
	if selected_rating == 1:
		like_color_rect.color = LIKE_SELECTED_COLOR

	elif selected_rating == -1:
		dislike_color_rect.color = DISLIKE_SELECTED_COLOR


func _on_community_pressed() -> void:
	if COMMUNITY_URL.is_empty():
		OS.alert(
			"The community website has not been connected yet.",
			"Community"
		)
		return

	OS.shell_open(COMMUNITY_URL)


func _on_cancel_pressed() -> void:
	comment_input.clear()
	reset_rating()
	hide()


func _on_send_pressed() -> void:
	var comment := comment_input.text.strip_edges()

	if selected_rating == 0 and comment.is_empty():
		OS.alert(
			"Choose Like or Dislike, or write a comment.",
			"Nothing to send"
		)
		return

	# Online submission needs a backend URL and database.
	OS.alert(
		"Online feedback is not connected yet. Your feedback has not been sent.",
		"Not connected"
	)

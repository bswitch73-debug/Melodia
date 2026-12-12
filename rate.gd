
extends Panel

# Set this when your community website is ready.
const COMMUNITY_URL := ""

var selected_rating: int = 0
var current_song_name: String = ""

@onready var community_button: Button = $MarginContainer/VBoxContainer/community
@onready var like_button: TextureButton = $MarginContainer/VBoxContainer/like/LikeButton
@onready var dislike_button: TextureButton = $MarginContainer/VBoxContainer/like/DislikeButton
@onready var comment_input: TextEdit = $MarginContainer/VBoxContainer/Button/comment/TextEdit


func _ready() -> void:
	hide()
	reset_rating()


# Call this when a song's rating button is clicked.
func open_panel(song_name: String = "") -> void:
	current_song_name = song_name
	comment_input.clear()
	reset_rating()
	show()


func reset_rating() -> void:
	selected_rating = 0

	like_button.modulate = Color.WHITE
	dislike_button.modulate = Color.WHITE


func _on_community_pressed() -> void:
	if COMMUNITY_URL.is_empty():
		OS.alert(
			"The community website has not been connected yet.",
			"Community"
		)
		return

	OS.shell_open(COMMUNITY_URL)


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
	like_button.modulate = Color.WHITE
	dislike_button.modulate = Color.WHITE

	if selected_rating == 1:
		like_button.modulate = Color(0.5, 1.0, 0.5)

	elif selected_rating == -1:
		dislike_button.modulate = Color(1.0, 0.5, 0.5)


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
	# This prevents pretending that feedback was submitted.
	OS.alert(
		"Online feedback is not connected yet. Your feedback has not been sent.",
		"Not connected"
	)


extends Node

signal rewarded_ad_requested(reward_type: String, reward_id: String)
signal reward_unlocked(reward_type: String, reward_id: String)

var selected_song_path: String = ""

var characters_unlocked: bool = false
var unlocked_songs: Array[String] = []

const SAVE_PATH := "user://melodia_unlocks.cfg"


func _ready() -> void:
	load_unlocks()


# Request an ad to unlock all characters.
func request_character_unlock() -> void:

	if characters_unlocked:
		return

	rewarded_ad_requested.emit("characters", "")


# Request an ad to unlock one song.
func request_song_unlock(song_path: String) -> void:

	if is_song_unlocked(song_path):
		return

	rewarded_ad_requested.emit("song", song_path)


# Check whether a song is unlocked.
func is_song_unlocked(song_path: String) -> bool:

	return unlocked_songs.has(song_path)


# Call this only after the ad provider confirms the reward.
func grant_rewarded_unlock(
	reward_type: String,
	reward_id: String
) -> void:

	match reward_type:

		"characters":

			characters_unlocked = true

		"song":

			if not unlocked_songs.has(reward_id):
				unlocked_songs.append(reward_id)

		_:

			push_warning("Unknown reward type: " + reward_type)
			return

	save_unlocks()

	reward_unlocked.emit(reward_type, reward_id)


# Save unlocks.
func save_unlocks() -> void:

	var config := ConfigFile.new()

	config.set_value(
		"unlocks",
		"characters_unlocked",
		characters_unlocked
	)

	config.set_value(
		"unlocks",
		"unlocked_songs",
		unlocked_songs
	)

	var error := config.save(SAVE_PATH)

	if error != OK:
		push_error("Could not save unlocks.")


# Load unlocks.
func load_unlocks() -> void:

	var config := ConfigFile.new()

	if config.load(SAVE_PATH) != OK:
		return

	characters_unlocked = config.get_value(
		"unlocks",
		"characters_unlocked",
		false
	)

	var saved_songs: Array = config.get_value(
		"unlocks",
		"unlocked_songs",
		[]
	)

	unlocked_songs.clear()

	for song in saved_songs:
		unlocked_songs.append(str(song))

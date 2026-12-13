
extends Node


# --------------------------------------------------
# SIGNALS
# --------------------------------------------------

signal rewarded_ad_requested(reward_type: String, reward_id: String)
signal reward_unlocked(reward_type: String, reward_id: String)


# --------------------------------------------------
# GLOBAL VARIABLES
# --------------------------------------------------

var selected_song_path: String = ""

var characters_unlocked: bool = false
var unlocked_songs: Array[String] = []


# --------------------------------------------------
# SAVE SETTINGS
# --------------------------------------------------

const SAVE_PATH := "user://melodia_unlocks.cfg"


func _ready() -> void:

	load_unlocks()


# --------------------------------------------------
# REQUEST CHARACTER UNLOCK
# --------------------------------------------------

func request_character_unlock() -> void:

	if characters_unlocked:
		return

	rewarded_ad_requested.emit("characters", "")


# --------------------------------------------------
# REQUEST SONG UNLOCK
# --------------------------------------------------

func request_song_unlock(song_path: String) -> void:

	if is_song_unlocked(song_path):
		return

	rewarded_ad_requested.emit("song", song_path)


# --------------------------------------------------
# CHECK SONG UNLOCK
# --------------------------------------------------

func is_song_unlocked(song_path: String) -> bool:

	return unlocked_songs.has(song_path)


# --------------------------------------------------
# GRANT REWARD
# --------------------------------------------------

# Only call this after the AdMob reward callback confirms
# that the player earned the reward.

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


# --------------------------------------------------
# SAVE UNLOCKS
# --------------------------------------------------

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


# --------------------------------------------------
# LOAD UNLOCKS
# --------------------------------------------------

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


extends Node

signal rewarded_ad_requested(reward_type: String, reward_id: String)
signal reward_unlocked(reward_type: String, reward_id: String)

var selected_song_path: String = ""
var selected_song_event: ChirpEvent = null
var selected_song_resource_path: String = ""
var characters_unlocked: bool = false
var character_ad_cooldown_until: int = 0
var unlocked_songs: Array[String] = []

const SAVE_PATH := "user://save/unlocks.cfg"
const LEGACY_SAVE_PATH := "user://melodia_unlocks.cfg"
const CHARACTER_AD_COOLDOWN_SECONDS := 5 * 60 * 60


func _ready() -> void:
	load_unlocks()


func request_character_unlock() -> void:
	refresh_character_unlock_state()
	if is_character_reward_on_cooldown():
		return

	rewarded_ad_requested.emit("characters", "")


func is_character_reward_on_cooldown() -> bool:
	return Time.get_unix_time_from_system() < character_ad_cooldown_until


func refresh_character_unlock_state() -> bool:
	var should_be_unlocked := is_character_reward_on_cooldown()
	if characters_unlocked != should_be_unlocked:
		characters_unlocked = should_be_unlocked
		save_unlocks()
	return characters_unlocked


func request_song_unlock(song_path: String) -> void:
	if is_song_unlocked(song_path):
		return

	rewarded_ad_requested.emit("song", song_path)


func is_song_unlocked(song_path: String) -> bool:
	return unlocked_songs.has(song_path)


func grant_rewarded_unlock(
	reward_type: String,
	reward_id: String
) -> void:

	match reward_type:
		"characters":
			characters_unlocked = true
			character_ad_cooldown_until = int(
				Time.get_unix_time_from_system()
			) + CHARACTER_AD_COOLDOWN_SECONDS

		"song":
			if not unlocked_songs.has(reward_id):
				unlocked_songs.append(reward_id)

		_:
			push_warning("Unknown reward type: " + reward_type)
			return

	save_unlocks()
	reward_unlocked.emit(reward_type, reward_id)


func save_unlocks() -> void:
	var save_directory := ProjectSettings.globalize_path("user://save")
	var directory_error := DirAccess.make_dir_recursive_absolute(save_directory)
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("Could not create save directory.")
		return

	var config := ConfigFile.new()

	config.set_value(
		"unlocks",
		"characters_unlocked",
		characters_unlocked
	)

	config.set_value(
		"unlocks",
		"character_ad_cooldown_until",
		character_ad_cooldown_until
	)

	config.set_value(
		"unlocks",
		"unlocked_songs",
		unlocked_songs
	)

	var error := config.save(SAVE_PATH)

	if error != OK:
		push_error("Could not save unlocks.")


func load_unlocks() -> void:
	var config := ConfigFile.new()
	var load_error := config.load(SAVE_PATH)
	var needs_migration := false

	# Read the legacy file first. Do not save defaults over it before
	# its existing unlock data has been copied into memory.
	if load_error != OK:
		load_error = config.load(LEGACY_SAVE_PATH)
		if load_error != OK:
			characters_unlocked = false
			character_ad_cooldown_until = 0
			unlocked_songs.clear()
			return
		needs_migration = true

	character_ad_cooldown_until = int(
		config.get_value(
			"unlocks",
			"character_ad_cooldown_until",
			0
		)
	)

	# The character reward remains active for the full cooldown period,
	# including after the app is closed and reopened.
	characters_unlocked = is_character_reward_on_cooldown()

	var saved_songs: Array = config.get_value(
		"unlocks",
		"unlocked_songs",
		[]
	)

	unlocked_songs.clear()

	for song in saved_songs:
		unlocked_songs.append(str(song))

	if needs_migration:
		save_unlocks()

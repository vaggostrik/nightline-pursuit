class_name MusicPlayer
extends Node

## Soundtrack manager for "The Midnight League".
## menu.ogg loops on TITLE/GARAGE/TRACK, race.ogg takes over the moment the
## countdown starts, and the menus switch back after the finish screen.
## Both OGGs are forced to loop in code so import settings cannot desync.

const MENU_TRACK_PATH: String = "res://music/menu.ogg"
const RACE_TRACK_PATH: String = "res://music/race.ogg"
const MIN_LINEAR_VOLUME: float = 0.0009
const VOLUME_OFFSET_DB: float = -4.0

enum Track { NONE, MENU, RACE }

var _player: AudioStreamPlayer
var _menu_stream: AudioStream
var _race_stream: AudioStream
var _track: Track = Track.NONE
var _enabled: bool = true
var _volume_percent: float = 70.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		return
	_menu_stream = _load_looping_track(MENU_TRACK_PATH)
	_race_stream = _load_looping_track(RACE_TRACK_PATH)
	_player = AudioStreamPlayer.new()
	_player.name = "MusicStreamPlayer"
	add_child(_player)
	_apply_volume()
	_play_track(_track)


func _load_looping_track(path: String) -> AudioStream:
	var stream := load(path) as AudioStream
	if stream == null:
		push_error("Music: missing soundtrack file %s" % path)
		return null
	if "loop" in stream:
		stream.set("loop", true)
	return stream


func play_menu() -> void:
	_play_track(Track.MENU)


func play_race() -> void:
	_play_track(Track.RACE)


func stop_music() -> void:
	_play_track(Track.NONE)


func set_music_enabled(enabled: bool) -> void:
	if _enabled == enabled:
		return
	_enabled = enabled
	_play_track(_track)


func set_music_volume(percent: float) -> void:
	_volume_percent = clampf(percent, 0.0, 100.0)
	_apply_volume()


func get_track() -> Track:
	return _track


func _play_track(track: Track) -> void:
	_track = track
	if _player == null:
		return
	var stream: AudioStream = null
	if _enabled:
		match track:
			Track.MENU:
				stream = _menu_stream
			Track.RACE:
				stream = _race_stream
	if stream != null and _player.stream == stream and _player.playing:
		return
	_player.stop()
	if stream == null:
		_player.stream = null
		return
	_player.stream = stream
	_player.play()


func _apply_volume() -> void:
	if _player == null:
		return
	if _volume_percent <= 0.0:
		_player.volume_db = -60.0
		return
	var linear := clampf(_volume_percent / 100.0, MIN_LINEAR_VOLUME, 1.0)
	_player.volume_db = linear_to_db(linear) + VOLUME_OFFSET_DB

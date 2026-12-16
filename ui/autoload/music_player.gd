extends Node

## Plays each side's music and crossfades between tracks.
##
## Calm plays on menus, in the build phase and after a wave; action plays while a wave
## runs. Quick play uses the saved side; players without a side hear the Light pair.
## Asking for the track that is already playing changes nothing, so menu screens never
## restart the calm theme. Pausing a battle ducks the music but keeps it audible, so
## volume changes in the pause menu can still be heard.
## Headless runs have no audio device: the crossfade state changes but nothing plays.
## The tracks come from `scripts/music.py`.

## Loaded in `_ready`: a preload would fail while a fresh checkout is still importing.
const TRACK_PATH := "res://assets/music/%s.wav"
const TRACK_NAMES: Array[String] = ["light_calm", "light_action", "dark_calm", "dark_action"]
const FADE_SECONDS := 1.0
## Full-volume music sits below the sound effects, which play at 35% of their volume.
const LEVEL := 0.4
const SILENT_DB := -80.0
## Share of the music volume kept while a battle is paused
const DUCK := 0.4

## The track playing or fading in, such as "dark_calm".
var current := ""
## Each track's stream by name.
var tracks := {}
## How many times a track started from its beginning. Tests check calm is not restarted.
var starts := 0
## Set while a battle is paused
var ducked := false:
	set(value):
		ducked = value
		_apply_volume()

var _players: Array[AudioStreamPlayer] = []
var _weights: Array[float] = [0.0, 0.0]
## Whether each player has a track running, also in headless runs.
var _running: Array[bool] = [false, false]
var _silent := false
var _front := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_silent = DisplayServer.get_name() == "headless"
	for key in TRACK_NAMES:
		var stream: AudioStreamWAV = load(TRACK_PATH % key)
		tracks[key] = stream
		# Import settings are not versioned, so loop the whole file here.
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)
	SceneManager.faction_selected.connect(_on_scene_manager_faction_selected)
	play_calm(ProgressionManager.side())


func _process(delta: float) -> void:
	advance(delta)


## "light_calm", "light_action", "dark_calm" or "dark_action". Any side but "dark" is Light.
func track_for(side: String, action: bool) -> String:
	return "%s_%s" % ["dark" if side == "dark" else "light", "action" if action else "calm"]


func play_calm(side: String) -> void:
	play(side, false)


## Crossfades to the side's calm or action track unless it is already playing.
func play(side: String, action: bool) -> void:
	var key := track_for(side, action)
	if key == current:
		return
	current = key
	var back := 1 - _front
	var player := _players[back]
	if player.stream != tracks[key]:
		player.stream = tracks[key]
		_weights[back] = 0.0
		_start(back)
	elif not _running[back]:
		_start(back)
	_front = back
	_apply_volume()


## Moves the crossfade on by `delta` seconds and applies the music volume.
func advance(delta: float) -> void:
	var step := delta / FADE_SECONDS
	for i in _players.size():
		_weights[i] = move_toward(_weights[i], 1.0 if i == _front else 0.0, step)
		if i != _front and _weights[i] == 0.0 and _running[i]:
			_running[i] = false
			_players[i].stop()
	_apply_volume()


## The linear volume of a fully faded-in track.
func gain() -> float:
	if SceneManager.music_muted:
		return 0.0
	return SceneManager.music_volume * LEVEL * (DUCK if ducked else 1.0)


## How far `key` is faded in, from 0 to 1.
func weight(key: String) -> float:
	var i := _index(key)
	return _weights[i] if i >= 0 else 0.0


func volume_db(key: String) -> float:
	var i := _index(key)
	return _players[i].volume_db if i >= 0 else SILENT_DB


func is_playing(key: String) -> bool:
	var i := _index(key)
	return i >= 0 and _running[i]


func _start(i: int) -> void:
	_running[i] = true
	starts += 1
	if not _silent:
		_players[i].play()


func _index(key: String) -> int:
	for i in _players.size():
		if _players[i].stream == tracks.get(key):
			return i
	return -1


func _apply_volume() -> void:
	for i in _players.size():
		_players[i].volume_db = maxf(linear_to_db(_weights[i] * gain()), SILENT_DB)
		_players[i].stream_paused = SceneManager.music_muted


func _on_scene_manager_faction_selected(faction: SceneManager.Faction) -> void:
	if current.ends_with("_action"):
		return
	play_calm("dark" if faction == SceneManager.Faction.DARK else "light")

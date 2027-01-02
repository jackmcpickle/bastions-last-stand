class_name BattleKeeper
extends Node

## Keeps an unfinished battle on this device, so a player who leaves, switches apps or loses
## the app to a crash can go on where they were.
##
## It saves at every wave, every few seconds in between, and when the app goes to the
## background or the screen closes. Winning or losing erases the battle at once: only what was
## never finished can be taken up again. Lessons are short and are not kept.

const EVERY := 6.0

## Set while the player has not said yet whether to go on with the battle on file
var offered := {}
## Asks them. Null once answered.
var card: ResumeCard
var _battle: BattleScreen
var _key := ""
var _since := 0.0


## Null for a lesson, or a battle a test made up.
static func adopt(battle: BattleScreen) -> BattleKeeper:
	if battle.coach or battle.map:
		return null
	var made := BattleKeeper.new()
	made.name = "Keeper"
	made._battle = battle
	made._key = BattleStore.key(battle.level, ProgressionManager.side())
	return made


## What is on file for a level, or for Endless play with null: the wave, gold and shrine, and
## how long ago it was left. Empty without one.
static func on_file(level: LevelData) -> Dictionary:
	return _about(BattleStore.read(BattleStore.key(level, ProgressionManager.side())))


static func _about(file: Dictionary) -> Dictionary:
	var saved: Dictionary = file.get("battle", {})
	if saved.get("format") != BattleSnapshot.FORMAT:
		return {}
	var state: Dictionary = saved.state
	var fighting: bool = state.get("wave_in_progress", false)
	return {
		"wave": state.get("current_wave", 0) + int(not fighting),
		"fighting": fighting,
		"gold": state.get("gold", GameState.new().gold),
		"shrine": saved.shrine.get("hp", 0),
		"shrine_max": saved.shrine.get("max_hp", 0),
		"towers": saved.get("towers", []).size(),
		"seconds": maxi(0, int(Time.get_unix_time_from_system()) - int(file.get("at", 0)))
	}


func _ready() -> void:
	var state := _battle.game_state
	offered = BattleStore.read(_key)
	if _about(offered).is_empty():
		offered = {}
	state.game_over.connect(func(_won: bool) -> void: forget())
	if not offered.is_empty():
		_battle.paused = true
		card = ResumeCard.new(_battle, _about(offered))
		add_child(card)
		card.layout(_battle.portrait)
	# After the wave has been counted and its gold paid
	state.wave_completed.connect(func(_wave: int) -> void: keep.call_deferred())
	state.wave_started.connect(func(_wave: int) -> void: keep.call_deferred())


func _process(delta: float) -> void:
	if _battle.paused or _battle.ended or _battle.untouched():
		return
	_since += delta
	if _since >= EVERY:
		keep()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			keep()
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			keep()
		NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_EXIT_TREE:
			keep()


## Saves the battle as it is now. A battle on offer is never overwritten by the untouched one
## behind the question.
func keep() -> void:
	_since = 0.0
	if not _battle or not offered.is_empty():
		return
	# With everything sold again before the first wave there is nothing to go on with
	if _battle.ended or _battle.game_state.is_game_over() or _battle.untouched():
		forget()
	else:
		var saved := BattleSnapshot.take(_battle.game_state)
		var now := int(Time.get_unix_time_from_system())
		BattleStore.write(_key, {"at": now, "held": _battle.endless.held, "battle": saved})


func forget() -> void:
	offered = {}
	BattleStore.erase(_key)


## The player's answer to the card. Going on in the middle of a wave starts paused, so they can
## look around first.
func answer(go_on: bool) -> void:
	card.queue_free()
	card = null
	_battle.paused = false
	_battle.input_grace.restart()
	var file := offered
	offered = {}
	if not go_on:
		forget()
	elif BattleSnapshot.restore(_battle.game_state, file.battle):
		_battle.endless.held = file.get("held", 0)
		_battle.paused = _battle.game_state.wave_in_progress
		_battle.describe_builds()
		MusicPlayer.play(_battle._music_side(), _battle.paused)
	else:  # From another version of the game
		forget()
		var castle := _battle.camera.center(_battle.game_state.shrine.position)
		_battle.wheel.note(castle, "That battle can't be continued")
	_battle._refresh()

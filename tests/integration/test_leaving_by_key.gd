extends GutTest

## A key that leaves a screen takes the screen out of the tree while the key is still being
## handled. GUT fails a test that logs an engine error, so pressing the key is the check.

const CODEX := preload("res://ui/screens/codex.tscn")

var _runner_scene: Node


func before_each() -> void:
	_runner_scene = get_tree().current_scene
	ProgressionManager.current_level = null


func after_each() -> void:
	var opened := get_tree().current_scene
	if opened and opened != _runner_scene:
		opened.free()
	get_tree().current_scene = _runner_scene


## Shows `screen` as the game does, so a scene change removes it.
func _show(screen: Node) -> void:
	get_tree().root.add_child(screen)
	get_tree().current_scene = screen


func _press(keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.pressed = true
	get_tree().root.push_input(key)


func _show_ended_battle() -> BattleScreen:
	var battle := FieldBattle.create()
	_show(battle)
	battle.input_grace.duration_ms = 0
	battle.ended = true
	return battle


func test_escape_closes_the_codex_cleanly() -> void:
	var codex: Node = CODEX.instantiate()
	_show(codex)

	_press(KEY_ESCAPE)

	assert_false(is_instance_valid(codex) and codex.is_inside_tree(), "The codex closed")
	await wait_process_frames(2)


func test_escape_leaves_a_finished_battle_cleanly() -> void:
	var battle := _show_ended_battle()

	_press(KEY_ESCAPE)

	assert_false(is_instance_valid(battle) and battle.is_inside_tree(), "The battle closed")
	await wait_process_frames(2)


func test_space_replays_a_finished_battle_cleanly() -> void:
	var battle := _show_ended_battle()

	_press(KEY_SPACE)

	assert_false(is_instance_valid(battle) and battle.is_inside_tree(), "The battle restarted")
	await wait_process_frames(2)

extends GutTest

const SCREEN = preload("res://ui/screens/battle_screen.tscn")

var _sandbox := ProgressionSandbox.new("user://test_portrait.save")


func before_each() -> void:
	_sandbox.enter()


func after_each() -> void:
	_sandbox.leave()


func test_portrait_controls_clear_board_and_restore_after_rotation() -> void:
	var battle = add_child_autofree(SCREEN.instantiate())
	var wide: Rect2 = battle.launch.get_rect()
	battle._toggle_add()
	battle._layout(true)
	var viewport := Rect2(Vector2.ZERO, Vector2(PortraitLayout.TALL))
	var board: Rect2 = Rect2(battle.position + BoardGeometry.origin, BoardGeometry.board.size)
	assert_true(viewport.encloses(board))
	var controls := [
		battle.launch, battle.add_button, battle.pause_button, battle.pace, battle.levels_button
	]
	var used: Array[Rect2] = [board]
	for button: Button in controls + battle.buttons.values():
		var box := button.get_global_rect()
		assert_true(viewport.encloses(box), button.text)
		for other in used:
			assert_false(box.intersects(other), button.text)
		used.append(box)
	battle.buttons.archer.pressed.emit()
	battle.build(Vector2i(2, 2))
	battle._layout(false)
	assert_eq(battle.launch.get_rect(), wide)
	assert_eq(battle.position, Vector2.ZERO)
	assert_eq(battle.game_state.towers.size(), 1)


func test_portrait_picker_confirmation_fits_the_tall_screen() -> void:
	var previous_side := SceneManager.preview_side
	var track := MusicPlayer.current
	var picker = add_child_autofree(load("res://ui/screens/team_select.tscn").instantiate())
	picker._layout(true)
	picker.pick("dark")
	var viewport := Rect2(picker.global_position, Vector2(PortraitLayout.TALL))
	for card: Control in picker.find_children("*", "FactionCard", true, false):
		assert_true(viewport.encloses(card.get_global_rect()), card.name)
	for child: Control in picker.get_node("Confirm").get_children():
		assert_true(viewport.encloses(child.get_global_rect()), child.name)
	picker.cancel()
	SceneManager.preview_side = previous_side
	MusicPlayer.play(track.get_slice("_", 0), track.ends_with("_action"))

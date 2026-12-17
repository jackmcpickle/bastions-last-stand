extends GutTest

const SCREEN = preload("res://ui/screens/battle_screen.tscn")


func test_portrait_controls_clear_board_and_restore_after_rotation() -> void:
	var battle = add_child_autofree(SCREEN.instantiate())
	var wide: Rect2 = battle.launch.get_rect()
	battle._toggle_add()
	battle._layout(true)
	var viewport := Rect2(Vector2.ZERO, Vector2(PortraitLayout.TALL))
	var board: Rect2 = Rect2(battle.position + battle.ORIGIN, battle.BOARD.size)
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
	battle._build(Vector2i(2, 2))
	battle._layout(false)
	assert_eq(battle.launch.get_rect(), wide)
	assert_eq(battle.position, Vector2.ZERO)
	assert_eq(battle.game_state.towers.size(), 1)


func test_portrait_preview_taps_switch_both_ways() -> void:
	var previous := SceneManager.preview_side
	var track := MusicPlayer.current
	var title = add_child_autofree(load("res://ui/screens/splash_screen.tscn").instantiate())
	title._layout(true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(520, 910)
	title._input(click)
	assert_eq(SceneManager.preview_side, "dark")
	click.position.x = 180
	title._input(click)
	assert_eq(SceneManager.preview_side, "light")
	SceneManager.preview_side = previous
	MusicPlayer.play(track.get_slice("_", 0), track.ends_with("_action"))

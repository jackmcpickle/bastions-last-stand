class_name BoardInput
extends RefCounted

## Turns board presses and hotkeys into battle actions through the defense wheel.
##
## A press on a tile starts a hold. Holding opens the wheel and releasing on an option
## chooses it. A quick tap selects a defense or opens the build wheel on an empty tile,
## where tapping an option chooses it. Number keys build in wheel order on the hovered
## tile; Q and E upgrade, S sells and R repairs the selection. Every action goes through
## the same battle methods and button states a click uses.

const UPGRADE_KEYS := {KEY_Q: 0, KEY_E: 1, KEY_S: 2, KEY_R: 3}
## No finger is on the board
const NO_FINGER := -1

var battle: BattleScreen
var wheel
var gestures: CameraGestures
## The touch index of the finger steering the wheel. Browsers number touches with
## `Touch.identifier`, which keeps counting up (Chrome) or is arbitrary (Safari), so the
## first finger down is rarely index 0.
var _finger := NO_FINGER


func _init(screen: BattleScreen) -> void:
	battle = screen
	wheel = screen.wheel
	gestures = CameraGestures.new(screen)
	wheel.tapped.connect(_on_wheel_tapped)
	wheel.held.connect(_on_wheel_held)
	wheel.chosen.connect(_on_wheel_chosen)
	wheel.refused.connect(_on_wheel_refused)
	wheel.dismissed.connect(_on_wheel_dismissed)
	wheel.slid.connect(gestures.grab)
	wheel.explain = explain


func pointer(event: InputEvent) -> void:
	## Mouse and touch on the board. The project emulates mouse from touch and touch from
	## mouse, so each real press also arrives as an emulated copy; skip every copy.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if gestures.take(event):
		return
	# Only the first finger down steers the wheel
	if not _steers(event):
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		battle.hover = battle.hud.tile_at(event.position)
		wheel.drag(event.position)
		battle.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			battle.choose("")
	elif (
		event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
		or event is InputEventScreenTouch
	):
		battle.hover = battle.hud.tile_at(event.position)
		battle.queue_redraw()
		if event.canceled:
			wheel.cancel()
		elif not battle.dragging:
			var shift: bool = event is InputEventMouseButton and event.shift_pressed
			_press(event.pressed, event.position, shift)


func hotkey(event: InputEventKey) -> bool:
	## True when the key is a build or upgrade hotkey, even if it was refused
	if battle.paused or battle.ended:
		return false
	# The digit row by position, so layouts such as AZERTY work without Shift
	var key: String = wheel.build_key(event.physical_keycode)
	if not key:
		key = wheel.build_key(event.keycode)
	if not key and gestures.key(event.keycode):
		return true
	if key:
		if wheel.opened and not wheel.building:
			return true
		var cell: Vector2i = battle.build_tile if wheel.opened else battle.hover
		if battle.game_state.map_data.is_in_bounds(cell):
			battle.buy_at(cell, key, event.shift_pressed)
		return true
	var selected: RefCounted = battle.selected
	if not selected or not UPGRADE_KEYS.has(event.keycode):
		return false
	var option: Button = (battle.actions + [battle.repair_button])[UPGRADE_KEYS[event.keycode]]
	if option.visible and not option.disabled:
		wheel.cancel()
		option.pressed.emit()
	elif option.visible:
		wheel.note(battle.camera.center(selected.position), explain(option))
	elif option == battle.actions[2]:
		wheel.note(battle.camera.center(selected.position), RefusalText.SELL_BETWEEN_WAVES)
	return true


func forget() -> void:
	## The board stops seeing input (pause, the leave dialog, the end), so the finger's
	## lift may never arrive. The next finger down steers.
	_finger = NO_FINGER
	gestures.forget()


## The camera took this finger over, so its lift does nothing here.
func release_finger() -> void:
	_finger = NO_FINGER


func build_refusal(cell: Vector2i, key: String) -> String:
	return RefusalText.of(Purchases.build_refusal(battle.game_state, cell, key))


func explain(option: Button) -> String:
	## Why a disabled wheel option or hotkey does nothing
	var key = wheel.items.find_key(option)
	if key != null:
		return build_refusal(battle.build_tile, key)
	var selected: RefCounted = battle.selected
	if not selected or not option.disabled:
		return ""
	var state: GameState = battle.game_state
	if option == battle.repair_button:
		return RefusalText.of(Purchases.repair_refusal(state, selected))
	return RefusalText.of(Purchases.upgrade_refusal(state, selected))


func _steers(event: InputEvent) -> bool:
	## True unless `event` comes from a finger other than the one steering the wheel
	if event is InputEventScreenDrag:
		return event.index == _finger
	if not event is InputEventScreenTouch:
		return true
	# A second finger never takes over, even with no wheel open: a press with a defense in
	# hand builds on release. The battle calls forget() when it stops passing input on.
	if event.pressed and _finger == NO_FINGER:
		_finger = event.index
		return true
	if event.index != _finger:
		return false
	if not event.pressed:
		_finger = NO_FINGER
	return true


func _press(pressed: bool, point: Vector2, shift: bool) -> void:
	var tile: Vector2i = battle.hover
	if not pressed and wheel.holding:
		wheel.release(point, shift)
		return
	if pressed and wheel.opened:
		wheel.press(point)
		return
	var covered: bool = battle.hud.covers(point)
	if covered or not battle.game_state.map_data.is_in_bounds(tile):
		if pressed and battle.selected and not covered:
			battle.choose("")
		return
	if pressed:
		var enemy: SimEnemy = battle.enemy_at(point)
		if enemy:
			battle.choose("")
			battle.inspected = enemy
			battle._refresh()
			gestures.grab(point)
			return
		if battle.choice.is_empty():
			wheel.press(point)
			return
	# Shift builds on press for repeated placement. A normal tap can slide until release.
	if not battle.choice.is_empty() and pressed == shift:
		if tile == battle.game_state.shrine.position and battle.castle.can_open():
			battle.castle.tap()
			return
		battle.build(tile, shift)


func _buildable(tile: Vector2i) -> bool:
	var state: GameState = battle.game_state
	return tile != state.shrine.position and state.map_data.can_build_wall(tile)


func _on_wheel_tapped(point: Vector2) -> void:
	## A quick tap selects a defense, opens the build wheel on an empty tile and opens the
	## talents on the castle
	var tile: Vector2i = battle.camera.tile_at(point)
	if tile == battle.game_state.shrine.position:
		battle.choose("")
		battle.castle.tap()
		return
	if battle.game_state.structure_at(tile):
		battle.build(tile)
		return
	battle.choose("")
	if _buildable(tile):
		_on_wheel_held(point)


func _on_wheel_held(point: Vector2) -> void:
	var tile: Vector2i = battle.camera.tile_at(point)
	if battle.paused or battle.ended or not battle.game_state.map_data.is_in_bounds(tile):
		return
	var structure: RefCounted = battle.game_state.structure_at(tile)
	var wheel_tile := BoardGeometry.NO_TILE if structure or not _buildable(tile) else tile
	battle.focus.open_wheel(structure, wheel_tile)
	battle._refresh()
	var center: Vector2 = battle.camera.center(tile)
	if structure:
		var actions: Array = battle.actions
		wheel.open(
			center,
			battle.camera.shown(),
			[actions[0], actions[1], battle.repair_button, actions[2]],
			false
		)
	elif battle.build_tile != BoardGeometry.NO_TILE:
		wheel.open(center, battle.camera.shown(), wheel.items.values(), true)


func _on_wheel_chosen(option: Button, keep_tool: bool) -> void:
	var key = wheel.items.find_key(option)
	if key != null:
		battle.buy_at(battle.build_tile, key, keep_tool)
	else:
		option.pressed.emit()


func _on_wheel_refused(option: Button) -> void:
	wheel.note(wheel.target, explain(option))


func _on_wheel_dismissed() -> void:
	if battle.build_tile != BoardGeometry.NO_TILE:
		battle.build_tile = BoardGeometry.NO_TILE
		battle._refresh()

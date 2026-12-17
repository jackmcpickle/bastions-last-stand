class_name BoardInput
extends RefCounted

## Turns board presses and hotkeys into battle actions through the defense wheel.
##
## A press on a tile starts a hold. Holding opens the wheel, releasing on an option
## chooses it and a quick tap selects a defense. Number keys build in wheel order on the
## hovered tile; Q and E upgrade, S sells and R repairs the selection. Every action goes
## through the same battle methods and button states a click uses.

const UPGRADE_KEYS := {KEY_Q: 0, KEY_E: 1, KEY_S: 2, KEY_R: 3}

## The battle screen. Untyped because the screen script has no class name.
var battle
var wheel


func _init(screen: Control) -> void:
	battle = screen
	wheel = screen.wheel
	wheel.tapped.connect(_on_wheel_tapped)
	wheel.held.connect(_on_wheel_held)
	wheel.chosen.connect(_on_wheel_chosen)
	wheel.refused.connect(_on_wheel_refused)
	wheel.dismissed.connect(_on_wheel_dismissed)
	wheel.explain = explain


func pointer(event: InputEvent) -> void:
	## Mouse and touch on the board. The project emulates mouse from touch and touch from
	## mouse, so each real press also arrives as an emulated copy; skip every copy.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	# Only the first finger steers the wheel
	if event is InputEventScreenDrag and event.index != 0:
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		battle.hover = battle._tile_at(event.position)
		wheel.drag(event.position)
		battle.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			battle._choose("")
	elif (
		event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
		or event is InputEventScreenTouch and event.index == 0
	):
		battle.hover = battle._tile_at(event.position)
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
	if key:
		if wheel.opened and not wheel.building:
			return true
		var cell: Vector2i = battle.build_tile if wheel.opened else battle.hover
		if battle.game_state.map_data.is_in_bounds(cell):
			battle._buy_at(cell, key, event.shift_pressed)
		return true
	var selected: RefCounted = battle.selected
	if not selected or not UPGRADE_KEYS.has(event.keycode):
		return false
	var option: Button = (battle.actions + [battle.repair_button])[UPGRADE_KEYS[event.keycode]]
	if option.visible and not option.disabled:
		wheel.cancel()
		option.pressed.emit()
	elif option.visible:
		wheel.note(battle._center(selected.position), explain(option))
	elif option == battle.actions[2]:
		wheel.note(battle._center(selected.position), "Sell between waves")
	return true


func build_refusal(cell: Vector2i, key: String) -> String:
	var state: GameState = battle.game_state
	var cost := (
		state.balance_config.wall_cost if key == "wall" else state.get_tower_data(key).base_cost
	)
	if cost > state.gold:
		return "Need %d more gold" % (cost - state.gold)
	return "Tile occupied" if state.structure_at(cell) else "Can't build here"


func explain(option: Button) -> String:
	## Why a disabled wheel option or hotkey does nothing
	var key = wheel.items.find_key(option)
	if key != null:
		return build_refusal(battle.build_tile, key)
	var selected: RefCounted = battle.selected
	var state: GameState = battle.game_state
	if not selected or not option.disabled:
		return ""
	if option == battle.repair_button:
		var short: int = selected.total_cost - state.gold
		return "Need %d more gold" % short if short > 0 else "Wall at full HP"
	var tier: int = selected.tier + 1
	if not state.kit.allows_tier(tier):
		return "Tier 3 opens on level %d" % battle.CAMPAIGN.TIER_THREE_LEVEL
	var price := Economy.upgrade_price(selected.data, tier, state.talents)
	return "Need %d more gold" % (price - state.gold)


func _press(pressed: bool, point: Vector2, shift: bool) -> void:
	var tile: Vector2i = battle.hover
	if not pressed and wheel.holding:
		wheel.release(point, shift)
		return
	if not battle.game_state.map_data.is_in_bounds(tile):
		if pressed and battle.selected:
			battle._choose("")
		return
	if pressed:
		var enemy: SimEnemy = battle._enemy_at(point)
		if enemy:
			battle._choose("")
			battle.inspected = enemy
			battle._refresh()
			return
		if battle.choice.is_empty():
			wheel.press(point)
			return
	# Shift builds on press for repeated placement. A normal tap can slide until release.
	if not battle.choice.is_empty() and pressed == shift:
		battle._build(tile, shift)


func _buildable(tile: Vector2i) -> bool:
	var state: GameState = battle.game_state
	return tile != state.shrine.position and state.map_data.can_build_wall(tile)


func _on_wheel_tapped(point: Vector2) -> void:
	## A quick tap selects a defense; on an empty tile it explains how to build
	var tile: Vector2i = battle._tile_at(point)
	if battle.game_state.structure_at(tile):
		battle._build(tile)
		return
	battle._choose("")
	if _buildable(tile):
		wheel.note(battle._center(tile), "Hold to build")


func _on_wheel_held(point: Vector2) -> void:
	var tile: Vector2i = battle._tile_at(point)
	if battle.paused or battle.ended or not battle.game_state.map_data.is_in_bounds(tile):
		return
	var structure: RefCounted = battle.game_state.structure_at(tile)
	battle.adding = false
	battle.hint = ""
	battle.inspected = null
	battle.selected = structure
	battle.build_tile = battle.NO_TILE if structure or not _buildable(tile) else tile
	battle._refresh()
	var center: Vector2 = battle._center(tile)
	if structure:
		var actions: Array = battle.actions
		wheel.open(
			center, battle.BOARD, [actions[0], actions[1], battle.repair_button, actions[2]], false
		)
		if not wheel.opened:
			wheel.note(center, "Fully upgraded · sell between waves")
	elif battle.build_tile != battle.NO_TILE:
		wheel.open(center, battle.BOARD, wheel.items.values(), true)


func _on_wheel_chosen(option: Button, keep_tool: bool) -> void:
	var key = wheel.items.find_key(option)
	if key != null:
		battle._buy_at(battle.build_tile, key, keep_tool)
	else:
		option.pressed.emit()


func _on_wheel_refused(option: Button) -> void:
	wheel.note(wheel.target, explain(option))


func _on_wheel_dismissed() -> void:
	if battle.build_tile != battle.NO_TILE:
		battle.build_tile = battle.NO_TILE
		battle._refresh()

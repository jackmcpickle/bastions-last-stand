extends GutTest

## The tower Repair button and hotkey during a wave, and the route arrows.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const MIDDLE := Vector2i(2, 6)
## On level 9 these walls shut in one gate, whose horde breaks out and heads for the cracked
## wall, while the horde from another gate walks round. They part at PARTING.
const PARTING := Vector2i(22, 7)
const CRACKED_WALL := Vector2i(17, 7)
const PARTING_WALLS: Array[Vector2i] = [
	Vector2i(22, 0),
	Vector2i(24, 0),
	Vector2i(23, 1),
	Vector2i(17, 6),
	CRACKED_WALL,
	Vector2i(17, 8),
	Vector2i(17, 9),
	Vector2i(17, 10),
	Vector2i(17, 11),
]

var _level: LevelData


func before_each() -> void:
	_level = ProgressionManager.current_level
	ProgressionManager.current_level = null


func after_each() -> void:
	ProgressionManager.current_level = _level


func _battle_with_tower() -> Control:
	var battle: Control = add_child_autofree(SCREEN.instantiate())
	battle.game_state.gold = 1000
	battle.game_state.place_tower(MIDDLE, "archer")
	battle.press_launch()
	battle.build(MIDDLE)
	return battle


func test_upgrading_a_damaged_tower_leaves_it_at_its_new_full_health() -> void:
	var battle := _battle_with_tower()
	var tower: SimTower = battle.selected
	battle.game_state.gold = 5000
	for tier in [2, 3]:
		var before := tower.max_hp
		tower.hp = 1
		tower.regen_accum_ms = 500

		battle.selection_actions.upgrades[0].pressed.emit()

		assert_eq(tower.tier, tier)
		assert_gt(tower.max_hp, before)
		assert_eq(tower.hp, tower.max_hp)
		assert_eq(tower.regen_accum_ms, 0)


func test_repair_button_follows_the_damage_during_a_wave() -> void:
	var battle := _battle_with_tower()
	var tower: SimTower = battle.selected
	var button: Button = battle.selection_actions.repair
	assert_true(button.disabled)

	for hp: int in [tower.max_hp - 1, 1]:
		tower.hp = hp
		battle._tick()
		var price := Economy.repair_price(tower)
		assert_false(button.disabled)
		assert_eq(button.text, "Repair   ·   %d g" % price)
		assert_eq(battle.repair_button.text, "Repair\n%d g" % price)

	var gold: int = battle.game_state.gold
	var due := Economy.repair_price(tower)
	button.pressed.emit()
	assert_eq(tower.hp, tower.max_hp)
	assert_eq(battle.game_state.gold, gold - due)
	assert_true(button.disabled)


func test_r_repairs_the_selected_tower_but_not_while_paused() -> void:
	var battle := _battle_with_tower()
	var tower: SimTower = battle.selected
	tower.hp = 1
	battle._refresh()

	battle.paused = true
	battle.repair_button.pressed.emit()
	assert_eq(tower.hp, 1)

	battle.paused = false
	var event := InputEventKey.new()
	event.keycode = KEY_R
	event.pressed = true
	battle._input(event)
	assert_eq(tower.hp, tower.max_hp)


func _assert_arrows_cover_every_route(battle: Control) -> void:
	var state: GameState = battle.game_state
	var headings: Dictionary = battle.painter.route_headings()
	for gate in state.map_data.spawn_points:
		var route := Siege.route(state, gate)
		assert_eq(route[-1], state.shrine.position)
		for i in route.size() - 1:
			assert_has(headings.get(route[i], []), route[i + 1] - route[i], "%s" % route[i])


func test_route_arrows_lead_from_every_gate_to_the_shrine() -> void:
	for number in [1, 5, 10]:
		ProgressionManager.current_level = ProgressionManager.campaign_levels()[number - 1]
		_assert_arrows_cover_every_route(add_child_autofree(SCREEN.instantiate()))


func test_route_arrows_show_both_ways_where_two_routes_part() -> void:
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[8]
	var battle: Control = add_child_autofree(SCREEN.instantiate())
	var state: GameState = battle.game_state
	state.gold = 1000
	for wall: Vector2i in PARTING_WALLS:
		assert_not_null(state.place_wall(wall))
	state.structure_at(CRACKED_WALL).hp = 1
	battle._refresh()

	assert_eq_deep(battle.painter.route_headings()[PARTING], [Vector2i.LEFT, Vector2i.UP])
	_assert_arrows_cover_every_route(battle)


func test_route_arrows_move_when_a_wall_blocks_the_road() -> void:
	var battle: Control = add_child_autofree(SCREEN.instantiate())
	var state: GameState = battle.game_state
	var blocked := Siege.route(state, state.map_data.spawn_points[0])[2]
	assert_true(battle.painter.route_headings().has(blocked))

	state.gold = 1000
	assert_not_null(state.place_wall(blocked))
	battle._refresh()

	assert_false(battle.painter.route_headings().has(blocked))

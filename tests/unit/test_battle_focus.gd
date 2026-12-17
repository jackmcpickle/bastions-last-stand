extends GutTest

## BattleFocus: which of tool, selection, enemy, wheel tile and hint survive each action.

const TILE := Vector2i(2, 3)

var _focus: BattleFocus
var _tower: SimTower
var _enemy: SimEnemy


func before_each() -> void:
	_focus = BattleFocus.new()
	_tower = SimTower.new()
	_tower.initialize(TestHelpers.create_basic_tower_data(), TILE, 1.0, null)
	_enemy = SimEnemy.new()


func _busy() -> void:
	## Everything set at once, so a transition shows what it clears
	_focus.choice = "archer"
	_focus.repeating = true
	_focus.adding = true
	_focus.build_tile = TILE
	_focus.hint = "Choose an empty tile"
	_focus.inspected = _enemy


func test_selecting_a_structure_stops_inspecting_an_enemy() -> void:
	_focus.inspected = _enemy

	_focus.selected = _tower

	assert_eq(_focus.selected, _tower)
	assert_null(_focus.inspected)


func test_hold_tool_takes_the_key_and_drops_selection_enemy_and_wheel() -> void:
	_busy()
	_focus.selected = _tower
	_focus.inspected = _enemy

	_focus.hold_tool("frost")

	assert_eq(_focus.choice, "frost")
	assert_null(_focus.selected)
	assert_null(_focus.inspected)
	assert_eq(_focus.build_tile, BoardGeometry.NO_TILE)
	assert_true(_focus.repeating, "keeps repeating")
	assert_true(_focus.adding, "keeps the build list")


func test_toggle_tool_twice_puts_the_tool_down() -> void:
	_focus.toggle_tool("archer")

	_focus.toggle_tool("archer")

	assert_eq(_focus.choice, "")


func test_toggle_tool_clears_repeating_hint_and_keeps_the_build_list_open() -> void:
	_busy()

	_focus.toggle_tool("cannon")

	assert_eq(_focus.choice, "cannon")
	assert_false(_focus.repeating)
	assert_eq(_focus.hint, "")
	assert_null(_focus.inspected)
	assert_true(_focus.adding)


func test_toggle_tool_with_no_key_closes_the_build_list() -> void:
	_busy()

	_focus.toggle_tool("")

	assert_false(_focus.adding)
	assert_eq(_focus.choice, "")


func test_select_puts_the_tool_down_and_keeps_the_hint() -> void:
	_busy()

	_focus.select(_tower)

	assert_eq(_focus.selected, _tower)
	assert_eq(_focus.choice, "")
	assert_false(_focus.repeating)
	assert_false(_focus.adding)
	assert_eq(_focus.build_tile, BoardGeometry.NO_TILE)
	assert_eq(_focus.hint, "Choose an empty tile")


func test_open_wheel_selects_the_structure_and_sets_the_wheel_tile() -> void:
	_busy()

	_focus.open_wheel(null, TILE)

	assert_null(_focus.selected)
	assert_eq(_focus.build_tile, TILE)
	assert_null(_focus.inspected)
	assert_eq(_focus.hint, "")
	assert_false(_focus.adding)
	assert_eq(_focus.choice, "archer", "the tool stays in hand")


func test_start_wave_keeps_watching_the_inspected_enemy() -> void:
	_busy()

	_focus.start_wave()

	assert_eq(_focus.inspected, _enemy)
	assert_eq(_focus.choice, "")
	assert_false(_focus.adding)
	assert_false(_focus.repeating)
	assert_eq(_focus.build_tile, BoardGeometry.NO_TILE)
	assert_eq(_focus.hint, "")


func test_finish_clears_everything_but_the_hint() -> void:
	_busy()
	_focus.selected = _tower
	_focus.inspected = _enemy

	_focus.finish()

	assert_eq(_focus.choice, "")
	assert_null(_focus.selected)
	assert_null(_focus.inspected)
	assert_false(_focus.adding)
	assert_false(_focus.repeating)
	assert_eq(_focus.build_tile, BoardGeometry.NO_TILE)
	assert_eq(_focus.hint, "Choose an empty tile")


func test_stop_repeating_puts_the_tool_down_and_clears_the_hint() -> void:
	_busy()

	_focus.stop_repeating()

	assert_false(_focus.repeating)
	assert_eq(_focus.choice, "")
	assert_eq(_focus.hint, "")
	assert_true(_focus.adding, "keeps the build list")


func test_drop_tool_puts_only_the_tool_down() -> void:
	_busy()

	_focus.drop_tool()

	assert_eq(_focus.choice, "")
	assert_true(_focus.repeating)
	assert_eq(_focus.hint, "Choose an empty tile")
	assert_eq(_focus.build_tile, TILE)

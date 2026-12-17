extends GutTest

## GameResult.capture copies a battle's totals and its final loadout.

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()
	_state.gold = 1000


func after_each() -> void:
	_state = null


func test_capture_copies_every_total_from_the_game_state() -> void:
	_state.shrine.hp = 40
	_state.total_gold_earned = 321
	_state.total_gold_spent = 123
	_state.enemies_killed = 7
	_state.enemies_leaked = 2
	_state.total_damage_dealt = 9000

	var result := GameResult.capture(_state, true, 6)

	assert_true(result.won)
	assert_eq(result.final_wave, 6)
	assert_eq(result.final_shrine_hp, 40)
	assert_eq(result.max_shrine_hp, _state.shrine.max_hp)
	assert_eq(result.final_gold, _state.gold)
	assert_eq(result.total_gold_earned, 321)
	assert_eq(result.total_gold_spent, 123)
	assert_eq(result.enemies_killed, 7)
	assert_eq(result.enemies_leaked, 2)
	assert_eq(result.total_damage_dealt, 9000)


func test_capture_keeps_one_entry_per_tower_even_for_the_same_type() -> void:
	var first := _state.place_tower(Vector2i(1, 1), "archer")
	var second := _state.place_tower(Vector2i(2, 1), "archer")
	second.kills = 3

	var result := GameResult.capture(_state, false, 1)

	assert_eq(result.tower_stats.size(), 2)
	assert_eq(result.tower_stats["archer@1,1"].kills, first.kills)
	assert_eq(result.tower_stats["archer@2,1"].kills, 3)
	assert_eq(result.tower_stats["archer@2,1"].pos, {"x": 2, "y": 1})


func test_capture_lists_towers_then_walls_in_the_loadout() -> void:
	_state.place_tower(Vector2i(1, 1), "archer")
	_state.place_wall(Vector2i(3, 1))

	var result := GameResult.capture(_state, false, 1)

	assert_eq(
		result.upgrade_loadout.map(func(e: Dictionary) -> String: return e.kind), ["tower", "wall"]
	)
	assert_eq(result.upgrade_loadout[1].pos, {"x": 3, "y": 1})


func test_run_all_waves_calls_before_wave_once_per_wave_played() -> void:
	var calls: Array[int] = []
	var processor := TickProcessor.new(_state)

	var result := processor.run_all_waves(
		func(_s: GameState, wave: int) -> void: calls.append(wave)
	)

	assert_eq(calls.size(), result.final_wave)
	assert_eq(calls[0], 1)

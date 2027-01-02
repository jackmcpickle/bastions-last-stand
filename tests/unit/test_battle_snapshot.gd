extends GutTest

## A battle that is saved and brought back goes on exactly as it would have.

const TICKS := 400


## Plays `number` up to round `last`, and `into` ticks into it.
func _midway(number: int, last: int, into: int) -> GameState:
	var talents := (
		BattleTalents.of("dark", {})
		if number == 0
		else CampaignHarness.skilled_talents("light", number)
	)
	var state := CampaignHarness.new_state(number, 7, talents, CampaignHarness.RANDOM_OMENS)
	var player := CampaignSkilledPlayer.new(number, 7919)
	var processor := TickProcessor.new(state)
	for round_number in range(1, last + 1):
		_choose(state)
		player.build(state, round_number)
		if round_number < last:
			processor.run_wave(round_number)
	assert_true(state.start_wave(last), "level %d round %d" % [number, last])
	for tick in into:
		processor.process_tick()
	return state


func _choose(state: GameState) -> void:
	var omens := state.omens.offer(state)
	if not omens.is_empty():
		OmenEffects.take(state, omens[0])
	var talents := state.draft.offer(state)
	if not talents.is_empty():
		state.draft.take(state, talents[0])


## Through the same bytes a file holds
func _through_a_file(saved: Dictionary) -> Dictionary:
	return bytes_to_var(var_to_bytes(saved))


func _restored(number: int, saved: Dictionary) -> GameState:
	var state := CampaignHarness.new_state(number, 99, null, CampaignHarness.RANDOM_OMENS)
	assert_true(BattleSnapshot.restore(state, _through_a_file(saved)), "level %d" % number)
	return state


func test_a_restored_battle_goes_on_tick_for_tick() -> void:
	# [level, round, ticks into it]: quick play with omens and talents, then sieges and bosses
	for row: Array in [[0, 7, 150], [0, 12, 300], [5, 6, 200], [8, 7, 250], [10, 9, 300]]:
		var original := _midway(row[0], row[1], row[2])
		assert_false(original.enemies.is_empty(), str(row))
		var saved := BattleSnapshot.take(original)
		var copy := _restored(row[0], saved)
		assert_eq(BattleSnapshot.take(copy), saved, "%s restores every field" % [row])

		var one := TickProcessor.new(original)
		var two := TickProcessor.new(copy)
		for tick in TICKS:
			assert_eq(two.process_tick(), one.process_tick())
			if tick % 50 == 0 and BattleSnapshot.take(copy) != BattleSnapshot.take(original):
				fail_test("%s parts from the original at tick %d" % [row, tick])
				break
		assert_eq(BattleSnapshot.take(copy), BattleSnapshot.take(original), str(row))


func test_a_battle_between_waves_keeps_its_break_and_its_choices() -> void:
	var state := _midway(0, 3, 0)
	_fight_on(state)
	assert_false(state.omens.offer(state).is_empty())
	state.break_ms = 7300

	var copy := _restored(0, BattleSnapshot.take(state))

	assert_eq(copy.break_ms, 7300)
	assert_eq(copy.omens.offer(copy), state.omens.offer(state), "the same cards")
	assert_false(copy.start_wave(4), "still waiting for the choice")


func _fight_on(state: GameState) -> void:
	var processor := TickProcessor.new(state)
	for tick in 10000:
		if processor.process_tick() != TickProcessor.TickResult.ONGOING:
			return


func test_a_sealed_siege_keeps_the_breach_it_chose() -> void:
	var state := CampaignHarness.new_state(4, 3)
	state.gold = 100000
	for x: int in [-4, 4]:
		for y in state.map_data.height:
			state.place_wall(Vector2i(state.shrine.position.x + x, y))
	state.start_wave(1)
	var processor := TickProcessor.new(state)
	for tick in 125:
		processor.process_tick()
	assert_true(
		state.enemies.any(func(enemy: SimEnemy) -> bool: return not enemy.breach_tiles.is_empty())
	)

	var copy := _restored(4, BattleSnapshot.take(state))
	var other := TickProcessor.new(copy)
	for tick in TICKS:
		processor.process_tick()
		other.process_tick()

	assert_eq(BattleSnapshot.take(copy), BattleSnapshot.take(state))


func test_restored_defenses_can_be_upgraded_sold_and_walked_around() -> void:
	var state := CampaignHarness.new_state(6, 3)
	state.gold = 5000
	var tile := state.shrine.position + Vector2i(2, 2)
	var tower := state.place_tower(tile, "archer")
	state.upgrade_tower(tower, "archer_marksman")
	var copy := _restored(6, BattleSnapshot.take(state))

	var again: SimTower = copy.structure_at(tile)
	assert_eq(again.data, copy.get_tower_data("archer"))
	assert_true(copy.pathfinding.is_blocked(tile))
	assert_true(copy.upgrade_tower(again, "archer_sniper"))
	again.learn(BattleTalents.of("light", {"righteousness_smite": 5}))
	assert_eq(again.tier, 3)
	assert_eq(copy.sell(again), again.total_cost)
	assert_false(copy.pathfinding.is_blocked(tile))


func test_a_snapshot_shares_nothing_with_the_battle() -> void:
	var state := _midway(5, 4, 200)
	var saved := BattleSnapshot.take(state)
	var before := var_to_bytes(saved)

	var processor := TickProcessor.new(state)
	for tick in 100:
		processor.process_tick()

	assert_eq(var_to_bytes(saved), before)


func test_what_does_not_fit_is_refused_and_changes_nothing() -> void:
	var saved := BattleSnapshot.take(_midway(5, 3, 100))
	var spoil := {
		"another map": func(data: Dictionary) -> void: data.map = "elsewhere",
		"a newer format": func(data: Dictionary) -> void: data.format = BattleSnapshot.FORMAT + 1,
		"an unknown tower": func(data: Dictionary) -> void: data.towers[0].id = "trebuchet",
		"an unknown enemy": func(data: Dictionary) -> void: data.enemies[0].id = "dragon",
		"an unknown upgrade":
		func(data: Dictionary) -> void: data.towers[0].upgrades = ["archer_ballista"],
		"a tower in the air":
		func(data: Dictionary) -> void: data.towers[0].position = Vector2i(-5, -5),
	}
	for what: String in spoil:
		var broken: Dictionary = saved.duplicate(true)
		spoil[what].call(broken)
		var state := CampaignHarness.new_state(5, 1)
		var before := BattleSnapshot.take(state)

		assert_false(BattleSnapshot.restore(state, broken), what)
		assert_eq(BattleSnapshot.take(state), before, what)
	assert_false(BattleSnapshot.restore(CampaignHarness.new_state(5, 1), {}), "nothing at all")


## After an update a field may be gone, or hold something else.
func test_fields_of_another_version_are_skipped() -> void:
	var saved := BattleSnapshot.take(_midway(5, 3, 100))
	saved.state.a_field_from_later = 5
	saved.towers[0].damage = "a lot"
	saved.enemies[0].erase("armor")
	var state := CampaignHarness.new_state(5, 1)

	assert_true(BattleSnapshot.restore(state, saved))
	assert_eq(state.towers[0].damage, SimTower.new().damage)


func test_a_late_wave_is_saved_quickly_and_small() -> void:
	var state := CampaignHarness.new_state(0, 1)
	state.gold = 1000000
	for x in range(3, 29):
		for y in [2, 3, 14, 15]:
			state.place_tower(Vector2i(x, y), "archer")
	state.current_wave = 39
	state.start_wave(40)
	state.process_spawns(10000000)
	assert_gt(state.enemies.size(), 250)

	var start := Time.get_ticks_usec()
	var bytes := var_to_bytes(BattleSnapshot.take(state))
	var spent := (Time.get_ticks_usec() - start) / 1000.0

	gut.p(
		(
			"%d enemies, %d towers: %.1f ms, %d KB"
			% [state.enemies.size(), state.towers.size(), spent, bytes.size() / 1024]
		)
	)
	assert_lt(bytes.size(), 2000000)

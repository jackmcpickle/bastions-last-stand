extends GutTest

## The campaign stays winnable with the reference build, and still needs a defense, when
## either side takes every talent to the top rank.

const BATTLE := preload("res://ui/screens/battle_screen.tscn")
const SEED := 12345
const REFERENCE_DEFENSE := [
	["archer", 2, 2],
	["archer", 6, 2],
	["cannon", 4, 1],
	["lightning", 3, 5],
	["lightning", 0, 2],
	["flame", 8, 2],
	["frost", 6, 4],
	["lightning", 0, 0],
	["lightning", 8, 0],
	["cannon", 1, 4],
	["lightning", 5, 6]
]

var _original_level: LevelData
var _original_talents: TalentProgress


func before_each() -> void:
	_original_level = ProgressionManager.current_level
	_original_talents = ProgressionManager.talents


func after_each() -> void:
	ProgressionManager.current_level = _original_level
	ProgressionManager.talents = _original_talents


## Every talent of the side at the top rank. Talents whose stats are still pending are inert.
func _max_out(side: String) -> void:
	var ranks := {}
	for talent_id: String in TalentTable.TALENTS:
		if Talents.side_of(talent_id) == side:
			ranks[talent_id] = TalentTable.COSTS.size()
	ProgressionManager.talents = TalentProgress.from_dict(
		{"current_faction": side, "talent_ranks": ranks}
	)


func _open(level: LevelData) -> GameState:
	ProgressionManager.current_level = level
	var state: GameState = add_child_autofree(BATTLE.instantiate()).game_state
	state.initialize_with_config(state.map_data, state.wave_data, state.balance_config, SEED)
	return state


func _build_reference_defense(state: GameState) -> void:
	for entry in REFERENCE_DEFENSE:
		state.place_tower(Vector2i(entry[1], entry[2]), entry[0])
	for tower in state.towers:
		for option in tower.data.upgrades:
			if state.can_upgrade_tower(tower, option.id):
				state.upgrade_tower(tower, option.id)


func _defend(state: GameState) -> Array[int]:
	var processor := TickProcessor.new(state)
	for wave in range(1, 11):
		_build_reference_defense(state)
		if not processor.run_wave(wave).success:
			return [wave, 0, 0, 0]
	return [0, state.shrine.hp, state.gold, state.enemies_killed]


func test_run_wave_maxed_side_reference_build_wins_and_empty_board_loses() -> void:
	for side in TalentTable.SIDES:
		_max_out(side)
		for level in ProgressionManager.campaign_levels():
			var state := _open(level)
			assert_eq(state.talents.side, side)

			assert_eq(_defend(state)[0], 0, "%s %s lost a wave" % [side, level.id])

			state.initialize_with_config(
				state.map_data, state.wave_data, state.balance_config, SEED
			)
			var empty := TickProcessor.new(state).run_all_waves()
			assert_false(empty.won, "%s %s should require a defense" % [side, level.id])


func test_run_wave_same_seed_and_loadout_gives_identical_results() -> void:
	_max_out("dark")
	var level: LevelData = ProgressionManager.campaign_levels()[4]

	var first := _defend(_open(level))
	var second := _defend(_open(level))

	assert_eq(first[0], 0, "the run is won")
	assert_eq(second, first, "shrine health, gold and kills")

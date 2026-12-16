extends GutTest

## A shipped enemy's affinity changes how long a tower of each side needs to kill it.

const TOWER_TILE := Vector2i(2, 2)
const ENEMY_POS := Vector2(2, 3)
const LEANING := "battering_ram"  # Weak to Light, resists Dark
const TEST_HP := 3000  # Enough health for a 20% lean to change the shot count
const SHOT_LIMIT := 2000


## Every talent of the side at the top rank, as the campaign test uses.
func _maxed(side: String) -> BattleTalents:
	var ranks := {}
	for talent_id: String in TalentTable.TALENTS:
		if Talents.side_of(talent_id) == side:
			ranks[talent_id] = TalentTable.COSTS.size()
	return BattleTalents.of(side, ranks)


## Shots one archer of the side needs to kill a stationary enemy. "" is no side.
func _shots_to_kill(side: String, data: EnemyData) -> int:
	var state := GameState.new()
	state.talents = _maxed(side)
	ContentRegistry.register(state)
	state.initialize_with_config(
		TestMap.create(), TestHelpers.create_basic_wave_data(), BalanceConfig.new(), 12345
	)
	state.gold = 100000
	var tower := state.place_tower(TOWER_TILE, "archer")
	assert_eq(tower.affinity_pct > 0, side != "", "only a chosen side deals affinity damage")
	state.register_enemy_data(data)
	var enemy := state.spawn_enemy_at_position(data.id, ENEMY_POS)
	var shots := 0
	while not enemy.is_dead() and shots < SHOT_LIMIT:
		Combat.process_tower_attacks(state, tower.attack_speed_ms)
		shots += 1
	assert_true(enemy.is_dead(), "%s archer kills %s" % [side, data.id])
	return shots


## The shipped enemy with more health, keeping its affinities or set to normal.
func _sturdy_copy(neutral: bool) -> EnemyData:
	var copy: EnemyData = load("res://resources/enemies/%s.tres" % LEANING).duplicate(true)
	copy.hp = TEST_HP
	if neutral:
		copy.id += "_neutral"
		copy.light_taken = 1000
		copy.dark_taken = 1000
	return copy


func test_light_tower_kills_light_weak_enemy_sooner_than_neutral_copy() -> void:
	assert_gt(_sturdy_copy(false).light_taken, 1000, "the shipped enemy is weak to Light")

	var weak := _shots_to_kill("light", _sturdy_copy(false))
	var neutral := _shots_to_kill("light", _sturdy_copy(true))

	assert_lt(weak, neutral)


func test_dark_tower_does_not_kill_light_weak_enemy_sooner_than_neutral_copy() -> void:
	var weak := _shots_to_kill("dark", _sturdy_copy(false))
	var neutral := _shots_to_kill("dark", _sturdy_copy(true))

	assert_gt(weak, neutral, "it resists Dark, so the Dark tower needs longer")


func test_tower_without_a_side_ignores_enemy_affinity() -> void:
	var weak := _shots_to_kill("", _sturdy_copy(false))
	var neutral := _shots_to_kill("", _sturdy_copy(true))

	assert_eq(weak, neutral)

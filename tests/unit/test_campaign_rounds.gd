extends GutTest

## Campaign structure rules, not tuning: ten rounds a level, a rush only in a rush stage's
## finale, and smash rounds wherever breakers march.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")


func _level(wave_start: int) -> LevelData:
	var level := LevelData.new()
	level.wave_start = wave_start
	return level


func _first_level(rush: bool) -> LevelData:
	for index in CAMPAIGN.STAGES.size():
		if CAMPAIGN.STAGES[index].get("rush", false) == rush:
			return _level(index * CAMPAIGN.ROUNDS + 1)
	return null


func test_level_number_counts_ten_rounds_a_level() -> void:
	assert_eq(CAMPAIGN.ROUNDS, 10)
	# [first wave, level]
	var rows: Array = [[1, 1], [9, 1], [10, 1], [11, 2], [20, 2], [21, 3]]
	for row: Array in rows:
		assert_eq(CAMPAIGN.level_number(_level(row[0])), row[1], "wave %d" % row[0])


func test_waves_for_level_has_one_wave_per_round() -> void:
	var waves := CAMPAIGN.waves_for_level(_level(1))

	assert_eq(waves.waves.size(), CAMPAIGN.ROUNDS)


func test_waves_for_rush_stage_rushes_only_the_final_round() -> void:
	var level := _first_level(true)
	assert_not_null(level, "a stage has a rush")

	var rushes: Array = CAMPAIGN.waves_for_level(level).waves.map(
		func(wave: SingleWaveData) -> bool: return wave.is_rush
	)

	var expected := []
	expected.resize(CAMPAIGN.ROUNDS)
	expected.fill(false)
	expected[-1] = true
	assert_eq(rushes, expected)


func test_waves_for_other_stages_never_rush() -> void:
	var waves := CAMPAIGN.waves_for_level(_first_level(false))

	for wave: SingleWaveData in waves.waves:
		assert_false(wave.is_rush, "round %d" % wave.wave_number)


func test_waves_with_breakers_are_smash_rounds() -> void:
	var smash_rounds := 0
	for index in CAMPAIGN.STAGES.size():
		for wave: SingleWaveData in CAMPAIGN.waves_for_level(_level(index * 10 + 1)).waves:
			assert_eq(wave.is_smash, "breaker" in wave.get_enemy_types())
			if wave.is_smash:
				smash_rounds += 1

	assert_gt(smash_rounds, 0, "the campaign has breaker rounds")

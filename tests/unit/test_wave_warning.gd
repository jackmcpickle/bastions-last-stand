extends GutTest

## Warnings before a wave about stealth, wall breakers and flyers.


func _threats(number: int, wave: int) -> Array[Dictionary]:
	var state := CampaignHarness.new_state(number, 1)
	return WaveWarning.threats(state, state.wave_data.get_wave(wave))


func _kinds(threats: Array[Dictionary]) -> Array:
	return threats.map(func(threat: Dictionary) -> String: return threat.kind)


func test_first_round_of_a_level_never_warns_of_wall_breakers() -> void:
	for number in range(0, CampaignHarness.LEVELS + 1):
		assert_does_not_have(_kinds(_threats(number, 1)), "wall_breaker", "level %d" % number)


func test_a_threat_is_new_only_in_its_first_wave() -> void:
	var second := _threats(2, 2)
	var third := _threats(2, 3)

	assert_eq(_kinds(second), ["wall_breaker"])
	assert_true(second[0].fresh)
	assert_string_starts_with(WaveWarning.title(second[0]), "NEW")
	assert_false(third[0].fresh)
	assert_eq(WaveWarning.title(third[0]), "Wall breakers x1")


func test_a_finale_with_all_three_warns_of_all_three() -> void:
	assert_eq(_kinds(_threats(6, 10)), ["stealth", "wall_breaker", "flying"])


func test_counts_every_enemy_that_breaks_walls() -> void:
	var state := CampaignHarness.new_state(10, 1)
	var wave := state.wave_data.get_wave(10)
	var expected := 0
	for spawn in wave.spawns:
		if spawn.enemy_id in ["breaker", "battering_ram", "siege_golem"]:
			expected += spawn.count

	var threats := WaveWarning.threats(state, wave)

	assert_eq(threats[0].count, expected)

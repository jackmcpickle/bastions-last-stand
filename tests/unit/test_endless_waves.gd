extends GutTest

## Quick play's endless waves, checked up to wave LAST.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const LAST := 100

var _waves: WaveData


func before_each() -> void:
	_waves = CAMPAIGN.waves_for_level(null)


func _gold(wave: SingleWaveData) -> int:
	var total := 0
	for group in wave.spawns:
		if group.enemy_id not in EndlessWaves.BOSSES:
			var data: EnemyData = load("res://resources/enemies/%s.tres" % group.enemy_id)
			total += data.gold_value * group.count
	return total * wave.bounty_share / 1000


func _crowd(wave: SingleWaveData) -> int:
	var total := 0
	for group in wave.spawns:
		if group.enemy_id not in EndlessWaves.BOSSES:
			total += group.count
	return total


func test_only_quick_play_is_endless() -> void:
	assert_true(_waves.is_endless())
	assert_false(CAMPAIGN.waves_for_level(CampaignHarness.level(1)).is_endless())


func test_every_wave_to_a_hundred_has_more_and_tougher_enemies() -> void:
	for number in range(2, LAST + 1):
		var before := _waves.get_wave(number - 1)
		var wave := _waves.get_wave(number)

		assert_eq(wave.wave_number, number)
		assert_gt(_crowd(wave), _crowd(before), "wave %d" % number)
		assert_gt(wave.hp_multiplier, before.hp_multiplier, "wave %d" % number)


func test_waves_take_about_as_long_and_pay_slowly_more() -> void:
	var tenth := _waves.get_wave(10)
	var last := _waves.get_wave(LAST)
	var length := tenth.spawn_interval_ms * _crowd(tenth)

	assert_almost_eq(float(last.spawn_interval_ms * _crowd(last)) / length, 1.0, 0.05)
	assert_between(float(_gold(last)) / _gold(tenth), 1.0, 2.0)


func test_a_new_boss_leads_every_tenth_wave_and_later_brings_company() -> void:
	var led := {}
	for number in range(11, LAST + 1):
		for group in _waves.get_wave(number).spawns:
			if group.enemy_id in EndlessWaves.BOSSES:
				led[number] = [group.enemy_id, group.count]

	assert_eq(led.keys(), [20, 30, 40, 50, 60, 70, 80, 90, 100])
	assert_eq(led[20], ["frost_wyrm", 1])
	assert_eq(led[60], ["swarm_queen", 2])


func test_a_battle_goes_on_after_the_tenth_wave() -> void:
	var state := CampaignHarness.new_state(0, 1)
	watch_signals(state)
	state.current_wave = 10
	state.wave_in_progress = true
	state.complete_wave()

	assert_signal_not_emitted(state, "game_over")
	assert_true(state.start_wave(11))


func test_wave_one_hundred_can_be_played_to_its_end() -> void:
	var state := CampaignHarness.new_state(0, 1)
	state.shrine.max_hp = 100000000
	state.shrine.hp = state.shrine.max_hp

	var result := TickProcessor.new(state).run_wave(LAST)

	assert_true(result.success)
	assert_gt(state.enemies_leaked, 500)

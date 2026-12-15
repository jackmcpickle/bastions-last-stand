extends GutTest

const HUB := preload("res://ui/screens/main_hub.tscn")
const BATTLE := preload("res://ui/screens/battle_screen.tscn")

var original_level: LevelData
var original_unlocks: Array[String]
var original_scores: Dictionary


func before_each() -> void:
	original_level = ProgressionManager.current_level
	original_unlocks = ProgressionManager.unlocked_levels
	original_scores = ProgressionManager.completed_levels
	ProgressionManager.unlocked_levels = ["ch1_lv1"]
	ProgressionManager.completed_levels = {}


func after_each() -> void:
	ProgressionManager.current_level = original_level
	ProgressionManager.unlocked_levels = original_unlocks
	ProgressionManager.completed_levels = original_scores


func test_first_visit_and_progress() -> void:
	var hub = add_child_autofree(HUB.instantiate())
	assert_false(hub.get_node("ch1_lv1").disabled)
	assert_true(hub.get_node("ch1_lv2").disabled)
	assert_false(hub.get_node("QuickPlay").disabled)
	ProgressionManager.completed_levels["ch1_lv1"] = {"normal": 3}
	ProgressionManager.unlock_next_level("ch1_lv1")
	var second = add_child_autofree(HUB.instantiate())
	assert_eq(second.cleared, 1)
	assert_false(second.get_node("ch1_lv2").disabled)
	assert_true(second.get_node("ch1_lv3").disabled)


func test_chapter_boundary_and_last_level() -> void:
	var levels := ProgressionManager.campaign_levels()
	assert_null(ProgressionManager.next_level(levels[2]))
	ProgressionManager.unlocked_levels.append("ch2_lv1")
	assert_eq(ProgressionManager.next_level(levels[2]), levels[3])
	assert_null(ProgressionManager.next_level(levels.back()))


func test_campaign_ramps_each_round_and_restores_quick_play() -> void:
	var start := 1
	for level in ProgressionManager.campaign_levels():
		ProgressionManager.current_level = level
		var battle = add_child_autofree(BATTLE.instantiate())
		var state: GameState = battle.game_state
		assert_eq(level.wave_start, start)
		assert_eq(level.wave_end, start + 9)
		start += 10
		assert_eq(state.wave_data.get_total_waves(), 10)
		var previous: SingleWaveData
		for number in range(1, 11):
			var wave := state.wave_data.get_wave(number)
			assert_eq(wave.wave_number, number)
			if previous:
				assert_gt(wave.get_total_enemy_count(), previous.get_total_enemy_count(), level.id)
				assert_lt(wave.spawn_interval_ms, previous.spawn_interval_ms, level.id)
				assert_gt(wave.hp_multiplier, previous.hp_multiplier, level.id)
			for spawn in wave.spawns:
				assert_not_null(battle.art.get(spawn.enemy_id))
				assert_gt(spawn.count, 0)
			previous = wave
	ProgressionManager.current_level = null
	var quick = add_child_autofree(BATTLE.instantiate())
	assert_eq(quick.game_state.wave_data.get_total_waves(), 10)
	assert_eq(quick.game_state.wave_data.get_wave(10).hp_multiplier, 1.0)
	assert_true("swarm_queen" in quick.game_state.wave_data.get_wave(10).get_enemy_types())


func test_final_boss_only_appears_in_round_ten_and_reinforcements_scale() -> void:
	ProgressionManager.current_level = ProgressionManager.campaign_levels().back()
	var battle = add_child_autofree(BATTLE.instantiate())
	var state: GameState = battle.game_state
	for number in range(1, 10):
		assert_false("iron_colossus" in state.wave_data.get_wave(number).get_enemy_types())
	assert_true(state.start_wave(10))
	state.process_spawns(100)
	assert_eq(state.enemies[0].id, "iron_colossus")
	assert_eq(state.enemies[0].hp, state.get_enemy_data("iron_colossus").hp * 3)
	var reinforcement := state.spawn_enemy_at_position("grunt", Vector2(1, 2))
	assert_eq(reinforcement.hp, state.get_enemy_data("grunt").hp * 3)


func test_campaign_can_be_defended_and_requires_building() -> void:
	# Exercise the live balance profile without awarding stars or writing a save.
	for level in ProgressionManager.campaign_levels():
		ProgressionManager.current_level = level
		var battle = add_child_autofree(BATTLE.instantiate())
		var state: GameState = battle.game_state
		for run_seed in [12345, 17, 42, 1009, 98765]:
			state.initialize_with_config(
				state.map_data, state.wave_data, state.balance_config, run_seed
			)
			for wave in range(1, 11):
				_build_reference_defense(state)
				var result := TickProcessor.new(state).run_wave(wave)
				assert_true(result.success, "%s seed %d wave %d" % [level.id, run_seed, wave])
			state.initialize_with_config(
				state.map_data, state.wave_data, state.balance_config, run_seed
			)
			var empty := TickProcessor.new(state).run_all_waves()
			assert_false(empty.won, level.id + " should require a defense")


func _build_reference_defense(state: GameState) -> void:
	var plan := [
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
	for entry in plan:
		state.place_tower(Vector2i(entry[1], entry[2]), entry[0])
	for tower in state.towers:
		for option in tower.data.upgrades:
			if state.can_upgrade_tower(tower, option.id):
				state.upgrade_tower(tower, option.id)


func test_cleared_level_draws_its_best_score_as_stars() -> void:
	ProgressionManager.completed_levels["ch1_lv1"] = {"normal": 2}

	var hub = add_child_autofree(HUB.instantiate())

	var rating: StarRating = (
		hub.get_node("ch1_lv1").find_children("*", "StarRating", true, false)[0]
	)
	assert_eq(rating.filled, 2)
	for label in hub.get_node("ch1_lv1").find_children("*", "Label", true, false):
		assert_false(label.text.contains("★"), "Stars are drawn, not typed")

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
				# Counts climb slowly in the first rounds, so a round may repeat the
				# previous count; its health still rises.
				assert_gte(wave.get_total_enemy_count(), previous.get_total_enemy_count(), level.id)
				assert_gt(_wave_health(state, wave), _wave_health(state, previous), level.id)
				assert_lt(wave.spawn_interval_ms, previous.spawn_interval_ms, level.id)
				assert_gt(wave.hp_multiplier, previous.hp_multiplier, level.id)
			for spawn in wave.spawns:
				assert_not_null(battle.art.get(spawn.enemy_id))
				assert_gt(spawn.count, 0)
			previous = wave
	ProgressionManager.current_level = null
	var quick = add_child_autofree(BATTLE.instantiate())
	assert_true(quick.game_state.wave_data.is_endless())
	assert_eq(quick.game_state.map_data.spawn_points.size(), 3)
	assert_true("swarm_queen" in quick.game_state.wave_data.get_wave(10).get_enemy_types())


func test_final_boss_only_appears_in_round_ten_and_reinforcements_scale() -> void:
	ProgressionManager.current_level = ProgressionManager.campaign_levels().back()
	var battle = add_child_autofree(BATTLE.instantiate())
	var state: GameState = battle.game_state
	for number in range(1, 10):
		assert_false("iron_colossus" in state.wave_data.get_wave(number).get_enemy_types())
	assert_true(state.start_wave(10))
	state.process_spawns(100)
	var finale := state.wave_data.get_wave(10)
	assert_eq(state.enemies[0].id, "iron_colossus")
	assert_eq(
		state.enemies[0].hp,
		roundi(state.get_enemy_data("iron_colossus").hp * finale.boss_hp_multiplier)
	)
	var reinforcement := state.spawn_enemy_at_position("grunt", Vector2(1, 2))
	assert_eq(reinforcement.hp, roundi(state.get_enemy_data("grunt").hp * finale.hp_multiplier))


func test_campaign_can_be_defended_and_requires_building() -> void:
	# The Planner's build order, with the talents it earns on the way, wins every level on
	# two seeds and both sides. With no tower to roll for, an empty board plays the same
	# on every seed and loses.
	for side: String in TalentTable.SIDES:
		for run_seed in [12345, 42]:
			for planner in CampaignHarness.play_campaign_with_talents(side, run_seed):
				assert_true(planner.won, "%s level %d seed %d" % [side, planner.level, run_seed])
	for number in range(1, 11):
		var empty := CampaignHarness.play_id("idle", number)
		assert_false(empty.won, "level %d should require a defense" % number)


## Enemy health a wave spawns, bosses included.
func _wave_health(state: GameState, wave: SingleWaveData) -> int:
	var total := 0
	for spawn in wave.spawns:
		var data := state.get_enemy_data(spawn.enemy_id)
		total += spawn.count * roundi(data.hp * wave.health_multiplier_for(data))
	return total


func test_cleared_level_draws_its_best_score_as_stars() -> void:
	ProgressionManager.completed_levels["ch1_lv1"] = {"normal": 2}

	var hub = add_child_autofree(HUB.instantiate())

	var rating: StarRating = (
		hub.get_node("ch1_lv1").find_children("*", "StarRating", true, false)[0]
	)
	assert_eq(rating.filled, 2)
	for label in hub.get_node("ch1_lv1").find_children("*", "Label", true, false):
		assert_false(label.text.contains("★"), "Stars are drawn, not typed")


func test_roster_shows_the_health_each_enemy_spawns_with_bosses_included() -> void:
	var levels := ProgressionManager.campaign_levels()
	ProgressionManager.current_level = levels.back()
	var battle = add_child_autofree(BATTLE.instantiate())
	var state: GameState = battle.game_state
	state.current_wave = 10
	var wave := state.wave_data.get_wave(10)

	var checked_boss := false
	for spawn in wave.spawns:
		var enemy := state.spawn_enemy_at_position(spawn.enemy_id, Vector2(5, 0))
		assert_eq(
			OmenEffects.enemy_hp(
				battle.game_state, battle.game_state.get_enemy_data(spawn.enemy_id), wave
			),
			enemy.max_hp,
			spawn.enemy_id
		)
		checked_boss = checked_boss or enemy.data.is_boss

	assert_true(checked_boss, "The finale has a boss to check")

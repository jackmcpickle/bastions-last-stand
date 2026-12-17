extends GutTest

## ProgressionManager.settle_battle and unlocking the next level, on a throwaway save.

const SAVE := "user://test_progression_settle.save"

var _sandbox := ProgressionSandbox.new(SAVE)


func before_each() -> void:
	_sandbox.enter()


func after_each() -> void:
	_sandbox.leave()


func _level(index: int) -> LevelData:
	return ProgressionManager.campaign_levels()[index]


func _result(won: bool, shrine_hp := 100) -> GameResult:
	var result := GameResult.new()
	result.won = won
	result.final_shrine_hp = shrine_hp
	result.max_shrine_hp = 100
	return result


func test_settle_battle_win_completes_the_level_and_opens_the_next() -> void:
	var result := _result(true)

	var settlement := ProgressionManager.settle_battle(_level(0), "normal", result)

	assert_eq(ProgressionManager.get_level_stars(_level(0).id, "normal"), 3)
	assert_eq(settlement.following, _level(1))
	assert_eq(settlement.points_gained, 3)
	assert_eq(ProgressionManager.last_battle_result, result)


func test_settle_battle_win_that_beats_no_band_gains_no_points() -> void:
	ProgressionManager.settle_battle(_level(0), "normal", _result(true))

	var again := ProgressionManager.settle_battle(_level(0), "normal", _result(true, 40))

	assert_eq(again.points_gained, 0)
	assert_eq(again.following, _level(1))


func test_settle_battle_loss_completes_nothing_and_still_saves() -> void:
	var result := _result(false, 0)

	var settlement := ProgressionManager.settle_battle(_level(0), "normal", result)

	assert_eq(settlement.points_gained, 0)
	assert_null(settlement.following)
	assert_eq(ProgressionManager.completed_levels, {})
	assert_eq(ProgressionManager.last_battle_result, result)
	assert_true(FileAccess.file_exists(SAVE), "the loss is saved")


func test_unlock_next_level_opens_only_the_level_straight_after() -> void:
	ProgressionManager.unlocked_levels.assign(["ch1_lv1", "ch1_lv2"])

	ProgressionManager.unlock_next_level("ch1_lv1")

	assert_eq(ProgressionManager.unlocked_levels, ["ch1_lv1", "ch1_lv2"] as Array[String])

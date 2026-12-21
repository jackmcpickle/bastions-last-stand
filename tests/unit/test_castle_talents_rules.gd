extends GutTest

## When the castle may open the talents, and what it tells the player. The battle is never
## added to the tree, so only the rules in CastleTalents run.

const SAVE := "user://test_castle_talents_rules.save"

var _sandbox := ProgressionSandbox.new(SAVE)
var _battle: BattleScreen
var _castle: CastleTalents


func before_each() -> void:
	_sandbox.enter()
	ProgressionManager.talents = TalentProgress.from_dict({"current_faction": "light"})
	ProgressionManager.completed_levels = {"ch1_lv1": {"normal": 3}}
	_battle = autofree(BattleScreen.new())
	autofree(_battle.audio)
	autofree(_battle.wheel)
	autofree(_battle.menu)
	_battle.level = ProgressionManager.campaign_levels()[0]
	_castle = CastleTalents.new(_battle)


func after_each() -> void:
	_sandbox.leave()


func test_can_open_before_the_first_wave_and_after_the_end_only() -> void:
	assert_true(_castle.can_open())
	_battle.game_state.current_wave = 1
	assert_false(_castle.can_open())
	_battle.ended = true
	assert_true(_castle.can_open())


func test_can_open_in_quick_play_is_always_false() -> void:
	_battle.level = null

	assert_false(_castle.can_open())
	_battle.ended = true
	assert_false(_castle.can_open())


func test_waiting_needs_unspent_points_and_an_unstarted_battle() -> void:
	assert_true(_castle.waiting())
	ProgressionManager.completed_levels = {}
	assert_false(_castle.waiting(), "No points to spend")
	ProgressionManager.completed_levels = {"ch1_lv1": {"normal": 3}}
	_battle.ended = true
	assert_false(_castle.waiting(), "The end panel shows the prompt instead")


func test_prompt_names_unspent_points() -> void:
	assert_eq(_castle.prompt(), "Tap the castle to spend 3 points on talents")
	ProgressionManager.completed_levels = {"ch1_lv1": {"normal": 1}}
	assert_eq(_castle.prompt(), "Tap the castle to spend 1 point on talents")
	ProgressionManager.completed_levels = {}
	assert_eq(_castle.prompt(), "Tap the castle to change talents")

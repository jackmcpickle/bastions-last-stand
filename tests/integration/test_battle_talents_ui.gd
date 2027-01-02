extends GutTest

## The battle screen hands the player's talents to campaign battles and previews their effect.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const TILE := Vector2i(2, 2)
## Ground beside the last level's castle
const LAST_TILE := Vector2i(12, 7)
const DARK_LOADOUT := {"infernal_blood_price": 5, "infernal_pact": 5, "nightmare_dread": 4}
## The last campaign level offers every defense.
const LAST_LEVEL := 10

var _original_level: LevelData
var _original_talents: TalentProgress


func before_each() -> void:
	_original_level = ProgressionManager.current_level
	_original_talents = ProgressionManager.talents
	ProgressionManager.talents = TalentProgress.from_dict(
		{"current_faction": "dark", "talent_ranks": DARK_LOADOUT}
	)


func after_each() -> void:
	ProgressionManager.current_level = _original_level
	ProgressionManager.talents = _original_talents


func _open(level_number: int) -> Control:
	var levels := ProgressionManager.campaign_levels()
	ProgressionManager.current_level = levels[level_number - 1] if level_number > 0 else null
	var battle: Control = SCREEN.instantiate()
	add_child_autofree(battle)
	battle.game_state.gold = 5000
	return battle


func test_ready_campaign_level_passes_the_players_side_and_ranks() -> void:
	var battle := _open(1)

	assert_eq(battle.game_state.talents.side, "dark")
	assert_eq(battle.game_state.talents.ranks, DARK_LOADOUT)
	assert_eq(battle.game_state.shrine.max_hp, battle.game_state.balance_config.shrine_hp * 3 / 4)


func test_ready_quick_play_ignores_the_players_talents() -> void:
	var battle := _open(0)
	var state: GameState = battle.game_state

	var archer := state.place_tower(state.shrine.position + Vector2i.UP, "archer")
	var multiplier := state.balance_config.tower_damage_multiplier

	assert_eq(state.talents.side, ProgressionManager.side(), "whose talents it will teach")
	assert_eq(state.talents.ranks, {})
	assert_eq(state.shrine.max_hp, state.balance_config.shrine_hp)
	assert_eq(archer.damage, int(state.get_tower_data("archer").damage * multiplier))
	assert_eq(archer.affinity_pct, 0)


func test_preview_build_list_tower_matches_the_placed_tower() -> void:
	var battle := _open(LAST_LEVEL)

	for key: String in ["archer", "cannon", "frost", "flame", "lightning", "support"]:
		var preview: SimTower = battle._preview(key)
		var placed: SimTower = battle.game_state.place_tower(LAST_TILE, key)

		assert_eq(preview.damage, placed.damage, key)
		assert_eq(preview.max_hp, placed.max_hp, key)
		assert_eq(preview.special, placed.special, key)
		assert_eq(preview.affinity_pct, placed.affinity_pct, key)
		assert_string_contains(battle.buttons[key].tooltip_text, DefenseSelection.stats(placed))
		battle.game_state.destroy_tower(placed)
	var plain := SimTower.new()
	var multiplier: float = battle.game_state.balance_config.tower_damage_multiplier
	plain.initialize(battle.game_state.get_tower_data("archer"), LAST_TILE, multiplier)
	assert_gt(battle._preview("archer").damage, plain.damage, "Blood Price shows in the preview")


func test_show_actions_upgrade_tooltip_and_price_match_the_upgraded_tower() -> void:
	var battle := _open(1)
	var state: GameState = battle.game_state
	var archer := state.place_tower(LAST_TILE, "archer")

	battle.build(LAST_TILE)
	var tooltip: String = battle.actions[0].tooltip_text
	var caption: String = battle.actions[0].text
	var gold_before := state.gold
	battle._action(0)

	assert_eq(archer.tier, 2)
	assert_string_contains(tooltip, DefenseSelection.stats(archer))
	assert_string_contains(caption, "%d g" % (gold_before - state.gold))
	assert_eq(gold_before - state.gold, archer.data.upgrade_cost_t2 * 3 / 4)

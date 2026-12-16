extends GutTest

## The Light and Dark multipliers of every shipped enemy, and the guarantee that neither
## side of the campaign faces a softer horde than the other.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
## id -> [light_taken, dark_taken], x1000
const EXPECTED := {
	"grunt": [1000, 1000],
	"runner": [1000, 1000],
	"tank": [1000, 1000],
	"flyer": [1000, 1000],
	"swarm": [1000, 1000],
	"stealth": [1300, 700],
	"breaker": [1000, 1000],
	"siege_golem": [1000, 1000],
	"battering_ram": [1200, 800],
	"healer": [700, 1300],
	"shielded": [800, 1200],
	"splitter": [1000, 1000],
	"regen": [1100, 900],
	"mini": [1000, 1000],
	"boss_golem": [900, 1100],
	"swarm_queen": [1000, 1000],
	"frost_wyrm": [1000, 1000],
	"phase_phantom": [1100, 900],
	"necromancer": [1100, 900],
	"iron_colossus": [1100, 900],
}
const STEP := 100
const LOWEST := 500
const HIGHEST := 1500
const BOSS_LEAN := 100  # Bosses lean one step at most
const LEVEL_TOLERANCE := 0.15
const CAMPAIGN_TOLERANCE := 0.05


func test_shipped_enemies_have_expected_affinities() -> void:
	for enemy in ContentRegistry.enemies():
		assert_true(EXPECTED.has(enemy.id), "%s is missing from the affinity table" % enemy.id)
		if EXPECTED.has(enemy.id):
			assert_eq(
				[enemy.light_taken, enemy.dark_taken],
				EXPECTED[enemy.id],
				"%s affinities" % enemy.id
			)
	assert_eq(
		EXPECTED.size(), ContentRegistry.ENEMIES.size(), "the table lists only shipped enemies"
	)


func test_shipped_enemy_affinities_use_ten_percent_steps_within_limits() -> void:
	for enemy in ContentRegistry.enemies():
		for taken: int in [enemy.light_taken, enemy.dark_taken]:
			assert_eq(taken % STEP, 0, "%s uses a 10%% step" % enemy.id)
			assert_between(taken, LOWEST, HIGHEST, "%s is within 0.5x to 1.5x" % enemy.id)


func test_shipped_bosses_lean_one_step_at_most() -> void:
	for enemy in ContentRegistry.enemies():
		if enemy.is_boss:
			assert_almost_eq(enemy.light_taken, 1000, BOSS_LEAN, "%s Light" % enemy.id)
			assert_almost_eq(enemy.dark_taken, 1000, BOSS_LEAN, "%s Dark" % enemy.id)


func test_most_shipped_enemies_are_neutral() -> void:
	var neutral := 0
	for enemy in ContentRegistry.enemies():
		neutral += int(enemy.light_taken == 1000 and enemy.dark_taken == 1000)

	assert_gt(neutral * 2, ContentRegistry.ENEMIES.size())


func test_campaign_level_health_favours_neither_side_by_more_than_fifteen_percent() -> void:
	for level in ProgressionManager.campaign_levels():
		var weighted := _weighted_health(level)

		assert_almost_eq(
			weighted.light / weighted.dark,
			1.0,
			LEVEL_TOLERANCE,
			"%s Light to Dark weighted health" % level.id
		)


func test_whole_campaign_health_favours_neither_side_by_more_than_five_percent() -> void:
	var light := 0.0
	var dark := 0.0
	for level in ProgressionManager.campaign_levels():
		var weighted := _weighted_health(level)
		light += weighted.light
		dark += weighted.dark
		gut.p(
			(
				"%s  light %.4f  dark %.4f  light/dark %.4f"
				% [
					level.id,
					weighted.light / weighted.plain,
					weighted.dark / weighted.plain,
					weighted.light / weighted.dark
				]
			)
		)
	gut.p("campaign  light/dark %.4f" % (light / dark))

	assert_gt(dark, 0.0)
	assert_almost_eq(light / dark, 1.0, CAMPAIGN_TOLERANCE)


## Health spawned by the level's ten waves: plain, and weighted by each affinity taken.
func _weighted_health(level: LevelData) -> Dictionary:
	var config := CAMPAIGN.for_level(level)
	var data := {}
	for enemy in ContentRegistry.enemies():
		data[enemy.id] = enemy
	var total := {"plain": 0.0, "light": 0.0, "dark": 0.0}
	for wave in CAMPAIGN.waves_for_level(level).waves:
		for group in wave.spawns:
			var enemy: EnemyData = data[group.enemy_id]
			var health := (
				group.count * config.scaled_enemy_hp(enemy, wave.wave_number, wave.hp_multiplier)
			)
			total.plain += health
			total.light += health * enemy.light_taken / 1000.0
			total.dark += health * enemy.dark_taken / 1000.0
	return total

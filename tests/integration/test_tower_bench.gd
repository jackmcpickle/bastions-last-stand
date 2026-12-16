extends GutTest

## The tower bench measures every shipped defense the same way each run, and
## the upgrades it was used to fix stay out of its outlier list.

const FIXED_UPGRADES: Array[String] = [
	"lightning_arc_pylon",
	"lightning_disruptor",
	"lightning_overload",
	"frost_ice_shard",
	"frost_shatter",
	"flame_inferno",
]


func test_measure_all_covers_seven_defenses_and_their_42_upgrades() -> void:
	var rows := TowerBench.measure_all()

	var ids := {}
	var upgrades := 0
	for row in rows:
		ids[row.id] = true
		upgrades += 1 if row.tier > 1 else 0
	assert_eq(rows.size(), 49)
	assert_eq(ids.size(), 49, "Every row is a different defense or upgrade")
	assert_eq(upgrades, 42)


func test_measure_all_leaves_no_fixed_upgrade_in_the_outlier_list() -> void:
	var outliers := TowerBench.find_outliers(TowerBench.measure_all())

	for upgrade_id in FIXED_UPGRADES:
		for outlier in outliers:
			assert_false(outlier.begins_with(upgrade_id + ":"), outlier)


func test_measure_tower_adds_up_the_gold_spent_on_the_path() -> void:
	var row := TowerBench.measure_tower("frost", ["frost_blizzard", "frost_permafrost"])

	assert_eq(row.cost, 100 + 180 + 350)
	assert_eq(row.parent, "frost_blizzard")
	assert_eq(row.tier, 3)


func test_measure_tower_repeats_exactly_with_random_effects() -> void:
	# Permafrost rolls a freeze for every enemy it hits.
	var first := TowerBench.measure_tower("frost", ["frost_blizzard", "frost_permafrost"])
	var second := TowerBench.measure_tower("frost", ["frost_blizzard", "frost_permafrost"])

	assert_eq(first, second)
	assert_gt(first.pack.denied_s, 0.0)


func test_measure_tower_credits_support_only_with_what_it_adds() -> void:
	var row := TowerBench.measure_tower("support", [])

	assert_gt(row.armored.damage, 0, "Its neighbours hit harder")
	assert_lt(row.armored.damage, 200, "Their own damage is not counted")


func test_measure_wall_counts_three_walls_and_the_time_they_hold() -> void:
	var row := TowerBench.measure_wall([])

	assert_eq(row.cost, 30)
	assert_eq(row.armored.damage, 0)
	assert_gt(row.armored.denied_s, 0.0)


func test_find_outliers_flags_an_upgrade_that_adds_nothing() -> void:
	var rows: Array[Dictionary] = [
		_row("base", "", 1, 100, 10),
		_row("same", "base", 2, 100, 10),
		_row("better", "base", 2, 100, 14)
	]

	assert_has(TowerBench.find_outliers(rows), "same: no gain over base")


func test_find_outliers_flags_a_sibling_that_never_wins() -> void:
	var rows: Array[Dictionary] = [
		_row("base", "", 1, 100, 10),
		_row("weak", "base", 2, 120, 10),
		_row("strong", "base", 2, 140, 10)
	]

	assert_eq(TowerBench.find_outliers(rows), ["weak: never beats strong"])


func test_find_outliers_flags_a_sibling_far_behind_on_every_lineup() -> void:
	var rows: Array[Dictionary] = [
		_row("base", "", 1, 100, 10),
		_row("weak", "base", 2, 120, 10),
		_row("strong", "base", 2, 180, 10)
	]

	assert_has(TowerBench.find_outliers(rows), "weak: 1.5x below strong everywhere")


func test_find_outliers_accepts_siblings_that_trade_damage_for_control() -> void:
	var rows: Array[Dictionary] = [
		_row("base", "", 1, 100, 10),
		_row("hitter", "base", 2, 140, 10),
		_row("holder", "base", 2, 120, 30)
	]

	assert_eq(TowerBench.find_outliers(rows), [])


func _row(id: String, parent: String, tier: int, damage: int, denied_s: float) -> Dictionary:
	var row := {"defense": "test", "id": id, "parent": parent, "tier": tier, "cost": 100}
	for lineup_id in TowerBench.LINEUP_IDS:
		row[lineup_id] = {"damage": damage, "denied_s": denied_s}
	return row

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
	"archer_machine_bow",
	"frost_frostbite",
	"flame_hellfire",
	"flame_napalm",
]

## Every defense and upgrade, measured once for the suite and only read by the tests.
var _rows: Array[Dictionary] = []


func before_all() -> void:
	_rows = TowerBench.measure_all()
	# A test that changed a shared row could hide a failure in another, so it logs an error.
	for row in _rows:
		row.make_read_only()
	_rows.make_read_only()


func test_measure_all_covers_seven_defenses_and_their_42_upgrades() -> void:
	var ids := {}
	var upgrades := 0
	for row in _rows:
		ids[row.id] = true
		upgrades += 1 if row.tier > 1 else 0
	assert_eq(_rows.size(), 49)
	assert_eq(ids.size(), 49, "Every row is a different defense or upgrade")
	assert_eq(upgrades, 42)


func test_measure_all_leaves_no_fixed_upgrade_in_the_outlier_list() -> void:
	var outliers := TowerBench.find_outliers(_rows)

	for upgrade_id in FIXED_UPGRADES:
		for outlier in outliers:
			assert_false(outlier.begins_with(upgrade_id + ":"), outlier)


func test_frostbite_out_damages_permafrost_which_holds_enemies_longer() -> void:
	var frostbite := TowerBench.measure_tower("frost", ["frost_blizzard", "frost_frostbite"])
	var permafrost := TowerBench.measure_tower("frost", ["frost_blizzard", "frost_permafrost"])

	for lineup_id in TowerBench.LINEUP_IDS:
		assert_gt(frostbite[lineup_id].damage, permafrost[lineup_id].damage, lineup_id)
		assert_gt(permafrost[lineup_id].denied_s, frostbite[lineup_id].denied_s, lineup_id)


func test_cluster_beats_mortar_against_crowds_but_not_a_lone_tank() -> void:
	var cluster := TowerBench.measure_tower("cannon", ["cannon_mortar", "cannon_cluster"])
	var mortar := TowerBench.measure_tower("cannon", ["cannon_mortar"])

	assert_gt(cluster.pack.damage, mortar.pack.damage)
	assert_gt(cluster.swarm.damage, mortar.swarm.damage)
	assert_gt(mortar.armored.damage, cluster.armored.damage)


func test_hellfire_stays_inside_the_tier_three_band_against_crowds() -> void:
	# Stacked pools made it the strongest tier-3 tower per gold on the pack.
	var hellfire := TowerBench.measure_tower("flame", ["flame_inferno", "flame_hellfire"])
	var siege := TowerBench.measure_tower("cannon", ["cannon_mortar", "cannon_siege"])
	var napalm := TowerBench.measure_tower("flame", ["flame_inferno", "flame_napalm"])

	assert_lt(
		TowerBench.per_100_gold(hellfire, "pack", "damage"),
		TowerBench.per_100_gold(siege, "pack", "damage")
	)
	assert_gt(hellfire.pack.damage, napalm.pack.damage, "Still the crowd branch")
	assert_gt(napalm.armored.damage, hellfire.armored.damage, "Napalm wins on one target")


func test_reactive_and_shock_stuns_hold_a_lone_attacker_longer() -> void:
	var plain := TowerBench.measure_wall([])
	var reactive := TowerBench.measure_wall(["wall_reactive"])
	var shock := TowerBench.measure_wall(["wall_reactive", "wall_shock"])

	# Same health as the plain wall, so any extra time is the stun.
	assert_gt(reactive.armored.denied_s, plain.armored.denied_s)
	assert_gt(shock.armored.denied_s, reactive.armored.denied_s)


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

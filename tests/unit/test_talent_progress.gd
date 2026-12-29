extends GutTest

## Talent points come from the best shrine-health band per level, and ranks obey the
## spend rules.

const LIGHT_TALENT := "purity_lightwells_grace"
const OTHER_LIGHT_TALENT := "righteousness_smite"
const DARK_TALENT := "nightmare_dread"
const PRICE := TalentProgress.RESPEC_GOLD_COST

var _talents: TalentProgress


func before_each() -> void:
	_talents = TalentProgress.new()
	_talents.choose_side("light")


func _buy_up_to(talent_id: String, top_rank: int) -> void:
	for rank in range(1, top_rank + 1):
		_talents.buy(talent_id, rank, 100, 10)


func test_band_follows_shrine_health_at_the_end() -> void:
	# [name, hp, max hp, expected band]
	var rows: Array = [
		["a loss", 0, 100, 0],
		["below zero", -5, 100, 0],
		["one health left", 1, 100, 1],
		["49 percent", 49, 100, 1],
		["50 percent", 50, 100, 2],
		["75 percent is no longer flawless", 75, 100, 2],
		["99 percent", 99, 100, 2],
		["100 percent", 100, 100, 3],
		["just under half of an odd maximum", 37, 75, 1],
		["just over half of an odd maximum", 38, 75, 2],
		["one short of an upgraded shrine", 149, 150, 2],
		["a full upgraded shrine", 150, 150, 3],
		["no maximum", 10, 0, 0],
		["the smallest shrine at full health", 1, 1, 3],
		["one point under half of 101", 50, 101, 1],
	]
	for row: Array in rows:
		assert_eq(TalentProgress.band(row[1], row[2]), row[3], row[0])


func test_earned_sums_the_best_band_of_each_level() -> void:
	# [name, completed levels, expected points]
	var rows: Array = [
		["nothing cleared", {}, 0],
		["one win", {"ch1_lv1": {"normal": 1}}, 1],
		["best difficulty counts once", {"ch1_lv1": {"easy": 3, "normal": 2, "hard": 1}}, 3],
		[
			"several levels",
			{"ch1_lv1": {"normal": 3}, "ch1_lv2": {"easy": 1, "hard": 2}, "ch1_lv3": {"easy": 1}},
			6
		],
		["stars loaded from JSON are floats", {"ch1_lv1": {"normal": 2.0}}, 2],
		["a band above the scale counts as three", {"ch1_lv1": {"normal": 9}}, 3],
		["a negative band counts as zero", {"ch1_lv1": {"normal": -4}}, 0],
		["a level entry that is not a table", {"ch1_lv1": 3, "ch1_lv2": {"normal": 1}}, 1],
		["a band that is not a number", {"ch1_lv1": {"normal": "3"}}, 0],
	]
	for row: Array in rows:
		assert_eq(TalentProgress.earned(row[1]), row[2], row[0])


func test_record_replay_at_lower_or_equal_band_earns_nothing() -> void:
	var completed := {}
	TalentProgress.record(completed, "ch1_lv1", "normal", 2)

	assert_false(TalentProgress.record(completed, "ch1_lv1", "normal", 2), "equal")
	assert_false(TalentProgress.record(completed, "ch1_lv1", "normal", 1), "lower")
	assert_false(TalentProgress.record(completed, "ch1_lv1", "easy", 2), "other difficulty")

	assert_eq(TalentProgress.earned(completed), 2)
	assert_eq(completed.ch1_lv1.normal, 2, "The best band is kept")


func test_record_replay_at_higher_band_earns_the_difference() -> void:
	var completed := {}
	TalentProgress.record(completed, "ch1_lv1", "normal", 1)

	assert_true(TalentProgress.record(completed, "ch1_lv1", "hard", 3))

	assert_eq(TalentProgress.earned(completed), 3)


func test_record_first_win_returns_true_and_earns_its_band() -> void:
	var completed := {}

	assert_true(TalentProgress.record(completed, "ch1_lv1", "normal", 1))

	assert_eq(TalentProgress.earned(completed), 1)


func test_record_a_loss_stores_nothing_and_returns_false() -> void:
	var completed := {}

	assert_false(TalentProgress.record(completed, "ch1_lv1", "normal", 0))

	assert_eq(completed, {})


func test_choose_side_accepts_a_known_side_once() -> void:
	var fresh := TalentProgress.new()

	assert_false(fresh.choose_side("grey"), "unknown side")
	assert_false(fresh.choose_side(""), "empty side")
	assert_true(fresh.choose_side("dark"))
	assert_false(fresh.choose_side("light"), "second choice")
	assert_false(fresh.choose_side("dark"), "same choice again")

	assert_eq(fresh.side, "dark")


func test_buy_with_enough_points_raises_the_rank_and_spends() -> void:
	assert_true(_talents.buy(LIGHT_TALENT, 1, 3, 10))
	assert_true(_talents.buy(LIGHT_TALENT, 2, 3, 10))

	assert_eq(_talents.rank_of(LIGHT_TALENT), 2)
	assert_eq(_talents.spent(), 3)
	assert_eq(_talents.available(3), 0)


func test_buy_without_enough_points_fails() -> void:
	_talents.buy(LIGHT_TALENT, 1, 2, 10)

	assert_false(_talents.buy(LIGHT_TALENT, 2, 2, 10), "rank 2 costs 2, 1 point is left")
	assert_false(_talents.buy(OTHER_LIGHT_TALENT, 1, 1, 10), "nothing is left")
	assert_false(TalentProgress.new().buy(LIGHT_TALENT, 1, 0, 10), "no points at all")

	assert_eq(_talents.ranks(), {LIGHT_TALENT: 1})


func test_buy_out_of_rank_order_fails() -> void:
	assert_false(_talents.buy(LIGHT_TALENT, 2, 100, 10), "skips rank 1")
	_talents.buy(LIGHT_TALENT, 1, 100, 10)
	assert_false(_talents.buy(LIGHT_TALENT, 3, 100, 10), "skips rank 2")
	assert_false(_talents.buy(LIGHT_TALENT, 1, 100, 10), "already owned")
	assert_false(_talents.buy(LIGHT_TALENT, 0, 100, 10), "rank zero")

	assert_eq(_talents.rank_of(LIGHT_TALENT), 1)


func test_buy_above_the_top_rank_fails() -> void:
	_buy_up_to(LIGHT_TALENT, 5)

	assert_false(_talents.buy(LIGHT_TALENT, 6, 100, 10))

	assert_eq(_talents.rank_of(LIGHT_TALENT), 5)
	assert_eq(_talents.spent(), 15)


func test_buy_from_the_other_side_or_an_unknown_talent_fails() -> void:
	assert_false(_talents.buy(DARK_TALENT, 1, 100, 10), "other side")
	assert_false(_talents.buy("purity_rainbows", 1, 100, 10), "unknown talent")

	assert_eq(_talents.ranks(), {})


func test_buy_before_a_side_is_chosen_fails() -> void:
	var fresh := TalentProgress.new()

	assert_false(fresh.buy(LIGHT_TALENT, 1, 100, 10))
	assert_false(fresh.buy(DARK_TALENT, 1, 100, 10))

	assert_eq(fresh.spent(), 0)


func test_can_buy_matches_buy_without_changing_ranks() -> void:
	assert_true(_talents.can_buy(LIGHT_TALENT, 1, 1, 10))
	assert_false(_talents.can_buy(LIGHT_TALENT, 2, 100, 10))

	assert_eq(_talents.ranks(), {})


func test_ranks_returns_a_copy() -> void:
	_talents.buy(LIGHT_TALENT, 1, 100, 10)

	_talents.ranks()[LIGHT_TALENT] = 5

	assert_eq(_talents.rank_of(LIGHT_TALENT), 1)


func test_respec_with_enough_gold_refunds_every_rank_and_keeps_the_side() -> void:
	_buy_up_to(LIGHT_TALENT, 3)
	_talents.buy(OTHER_LIGHT_TALENT, 1, 100, 10)

	assert_true(_talents.respec(PRICE))

	assert_eq(_talents.ranks(), {})
	assert_eq(_talents.available(7), 7)
	assert_eq(_talents.side, "light")


func test_respec_without_enough_gold_fails_and_keeps_the_ranks() -> void:
	_buy_up_to(LIGHT_TALENT, 2)

	assert_false(_talents.respec(PRICE - 1))

	assert_eq(_talents.ranks(), {LIGHT_TALENT: 2})


func test_respec_with_nothing_spent_fails() -> void:
	assert_false(_talents.respec(PRICE * 10))


func test_to_dict_and_from_dict_round_trip() -> void:
	_buy_up_to(LIGHT_TALENT, 2)
	_talents.buy(OTHER_LIGHT_TALENT, 1, 100, 10)

	var saved := _talents.to_dict()
	var loaded := TalentProgress.from_dict(JSON.parse_string(JSON.stringify(saved)))

	assert_eq(saved, {"current_faction": "light", "talent_ranks": _talents.ranks()})
	assert_eq(loaded.side, "light")
	assert_eq(loaded.ranks(), {LIGHT_TALENT: 2, OTHER_LIGHT_TALENT: 1})
	assert_typeof(loaded.rank_of(LIGHT_TALENT), TYPE_INT)


func test_from_dict_drops_what_the_rules_do_not_allow() -> void:
	var loaded := (
		TalentProgress
		. from_dict(
			{
				"current_faction": "dark",
				"talent_ranks": {"infernal_brand": 8.0, "purity_radiance": 2, "junk": 1},
			}
		)
	)

	assert_eq(loaded.side, "dark")
	assert_eq(loaded.ranks(), {"infernal_brand": 5})
	assert_eq(TalentProgress.from_dict({}).side, "")

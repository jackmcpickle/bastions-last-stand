extends GutTest

## The unlock schedule: which defenses and tiers each campaign level offers.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const EVERYTHING: Array[String] = [
	"archer", "cannon", "flame", "frost", "lightning", "support", "wall"
]
## Level number, defenses offered, tier 3 offered.
const SCHEDULE := [
	[1, ["archer", "wall"], false],
	[2, ["archer", "frost", "wall"], false],
	[3, ["archer", "cannon", "frost", "wall"], false],
	[4, ["archer", "cannon", "frost", "lightning", "wall"], false],
	[5, ["archer", "cannon", "frost", "lightning", "support", "wall"], false],
	[6, ["archer", "cannon", "flame", "frost", "lightning", "support", "wall"], true],
	[7, ["archer", "cannon", "flame", "frost", "lightning", "support", "wall"], true],
	[8, ["archer", "cannon", "flame", "frost", "lightning", "support", "wall"], true],
	[9, ["archer", "cannon", "flame", "frost", "lightning", "support", "wall"], true],
	[10, ["archer", "cannon", "flame", "frost", "lightning", "support", "wall"], true],
]


func _sorted(ids: Array) -> Array:
	var copy := ids.duplicate()
	copy.sort()
	return copy


func test_kit_for_gate_on_returns_the_scheduled_kit(row: Array = use_parameters(SCHEDULE)) -> void:
	var kit := CAMPAIGN.kit_for(row[0], true)

	assert_eq(_sorted(kit.defenses), row[1], "level %d defenses" % row[0])
	assert_eq(kit.tier_three, row[2], "level %d tier 3" % row[0])
	assert_true(kit.limited, "level %d enforces its list" % row[0])


func test_kit_for_gate_on_refuses_defenses_outside_the_list() -> void:
	var kit := CAMPAIGN.kit_for(1, true)

	assert_true(kit.allows("archer"))
	assert_true(kit.allows("wall"))
	assert_false(kit.allows("frost"))
	assert_false(kit.allows("unknown_tower"))
	assert_true(kit.allows_tier(2))
	assert_false(kit.allows_tier(3))


func test_kit_for_gate_off_allows_everything(row: Array = use_parameters(SCHEDULE)) -> void:
	var kit := CAMPAIGN.kit_for(row[0], false)

	assert_eq(_sorted(kit.defenses), EVERYTHING, "level %d" % row[0])
	assert_true(kit.tier_three, "level %d" % row[0])
	assert_false(kit.limited, "level %d" % row[0])


func test_kit_for_quick_play_allows_everything_with_the_gate_on() -> void:
	var kit := CAMPAIGN.kit_for(CAMPAIGN.level_number(null), true)

	assert_eq(_sorted(kit.defenses), EVERYTHING)
	assert_true(kit.tier_three)
	assert_false(kit.limited)


func test_kit_for_default_gate_is_on() -> void:
	assert_true(CAMPAIGN.GATE_ON)

	var kit := CAMPAIGN.kit_for(1)

	assert_eq(_sorted(kit.defenses), ["archer", "wall"])
	assert_false(kit.tier_three)
	assert_true(kit.limited)


func test_level_number_counts_campaign_levels_from_one() -> void:
	var levels := ProgressionManager.campaign_levels()

	assert_eq(levels.size(), SCHEDULE.size())
	for index in levels.size():
		assert_eq(CAMPAIGN.level_number(levels[index]), index + 1, levels[index].id)


func test_unlocks_cover_exactly_the_shipped_defenses() -> void:
	# A defense missing from the schedule would be locked on every level with the gate on
	var shipped: Array = ContentRegistry.TOWERS + ["wall"]
	assert_eq(_sorted(CAMPAIGN.UNLOCKS.keys()), _sorted(shipped))

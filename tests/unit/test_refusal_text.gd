extends GutTest

## RefusalText: the words the player sees for each purchase refusal.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const ROWS := [
	[Purchases.Reason.NONE, 0, ""],
	[Purchases.Reason.GOLD, 25, "Need 25 more gold"],
	[Purchases.Reason.OCCUPIED, 0, "Tile occupied"],
	[Purchases.Reason.BLOCKED, 0, "Can't build here"],
	[Purchases.Reason.FULL_HP, 0, "Already at full HP"],
]


func test_of_names_each_reason(row: Array = use_parameters(ROWS)) -> void:
	var refusal := Purchases.Refusal.new(row[0], row[1])

	assert_eq(RefusalText.of(refusal), row[2])


func test_of_a_locked_tier_names_the_level_that_opens_it() -> void:
	var refusal := Purchases.Refusal.new(Purchases.Reason.TIER_LOCKED)

	assert_eq(RefusalText.of(refusal), "Tier 3 opens on level %d" % CAMPAIGN.TIER_THREE_LEVEL)

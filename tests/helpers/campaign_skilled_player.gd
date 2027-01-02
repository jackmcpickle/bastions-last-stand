class_name CampaignSkilledPlayer
extends CampaignStrategies.Planner

## A skilled player drawn at random for Monte Carlo balance runs
## (campaign_montecarlo_cli.gd and the test_campaign_skill*.gd suites).
##
## It follows the level's Planner order with up to MAX_SWAPS neighbouring steps swapped
## among the first SWAP_WINDOW, and spends a round late with LATE_CHANCE. The draw comes
## from its own seed, so a run is still repeatable.

const MAX_SWAPS := 8
const SWAP_WINDOW := 18
const LATE_CHANCE := 0.3
## Runs per level in the test_campaign_skill_level_*.gd suites.
const RUNS := 20
## Wins out of RUNS a level must reach with a skilled player's talents.
const TALENTED_WINS := 12
## Wins out of RUNS a level may reach without talents.
const UNTALENTED_WINS := 2

var swaps := 0


func _init(level_number: int, player_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = player_seed
	var order := _order_for(level_number)
	swaps = rng.randi_range(0, MAX_SWAPS)
	for i in swaps:
		var at := rng.randi_range(0, mini(order.size(), SWAP_WINDOW) - 2)
		var step: Array = order[at]
		order[at] = order[at + 1]
		order[at + 1] = step
	super(order, rng.randf() < LATE_CHANCE)
	label = "skilled"


func _order_for(level_number: int) -> Array:
	return CampaignPlans.for_level(level_number)


## Wins out of RUNS on level `number`, each run with its own player, alternating sides.
static func wins(number: int, talented: bool, omens := CampaignHarness.NO_OMENS) -> int:
	var won := 0
	for i in RUNS:
		var player := CampaignSkilledPlayer.new(number, 7919 * i + number)
		var side: String = TalentTable.SIDES[i % 2]
		var talents := CampaignHarness.skilled_talents(side, number) if talented else null
		won += int(CampaignHarness.play(number, player, 1000 * number + i, talents, omens).won)
	return won

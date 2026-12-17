class_name CampaignSkilledPlayer
extends CampaignStrategies.Planner

## A skilled player drawn at random for Monte Carlo balance runs
## (campaign_montecarlo_cli.gd and test_campaign_skill.gd).
##
## It follows the level's Planner order with up to MAX_SWAPS neighbouring steps swapped
## among the first SWAP_WINDOW, and spends a round late with LATE_CHANCE. The draw comes
## from its own seed, so a run is still repeatable.

const MAX_SWAPS := 8
const SWAP_WINDOW := 18
const LATE_CHANCE := 0.3

var swaps := 0


func _init(level_number: int, player_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = player_seed
	var order: Array = CampaignPlans.for_level(level_number).duplicate()
	swaps = rng.randi_range(0, MAX_SWAPS)
	for i in swaps:
		var at := rng.randi_range(0, mini(order.size(), SWAP_WINDOW) - 2)
		var step: Array = order[at]
		order[at] = order[at + 1]
		order[at + 1] = step
	super(order, rng.randf() < LATE_CHANCE)
	label = "skilled"

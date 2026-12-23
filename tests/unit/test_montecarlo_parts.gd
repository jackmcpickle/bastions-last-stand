extends GutTest

## scripts/montecarlo.py splits the Monte Carlo battles over processes. Every battle must
## be played exactly once and come out the same in any order.

const CLI := preload("res://tests/helpers/campaign_montecarlo_cli.gd")


func test_the_shares_play_every_job_exactly_once() -> void:
	for parts: int in [1, 2, 3, 4, 7]:
		for index in 100:
			var owners := range(1, parts + 1).filter(
				func(part: int) -> bool: return CLI._in_part(index, part, parts)
			)
			assert_eq(owners.size(), 1, "job %d of %d parts" % [index, parts])


func test_every_share_gets_light_and_dark_players() -> void:
	for part in range(1, 5):
		var sides := {}
		for index in 40:
			if CLI._in_part(index, part, 4):
				sides[index % 2] = true
		assert_eq(sides.size(), 2, "part %d" % part)


func test_a_battle_is_the_same_in_any_order_and_after_saving() -> void:
	var jobs: Array[Dictionary] = [
		CLI._job(1, "none", 0, CampaignHarness.NO_OMENS),
		CLI._job(3, "skilled", 1, CampaignHarness.RANDOM_OMENS),
		{"chain": 1, "first": 1, "last": 2, "runs": 2, "omens": CampaignHarness.NO_OMENS},
	]
	var forward := jobs.map(CLI._play)
	jobs.reverse()
	var backward := jobs.map(CLI._play)
	backward.reverse()

	assert_eq_deep(forward, backward)
	assert_eq_deep(bytes_to_var(var_to_bytes(forward)), forward)

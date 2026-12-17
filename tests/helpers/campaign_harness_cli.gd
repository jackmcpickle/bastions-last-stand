extends SceneTree

## Prints every strategy on every campaign level. Run from the repository root:
##   godot --headless -s tests/helpers/campaign_harness_cli.gd
## Add `-- quick` to play seed 12345 only. A cell reads "W 64% 120g": won with 64% of
## the shrine left and 120 gold unspent on average when a round started, or "L7" for a
## loss in round 7.


func _initialize() -> void:
	var harness: GDScript = load("res://tests/helpers/campaign_harness.gd")
	var seeds: Array[int] = harness.SEEDS
	if "quick" in OS.get_cmdline_user_args():
		seeds = [harness.SEED]
	for run_seed in seeds:
		print("\nSeed %d" % run_seed)
		print(harness.header())
		var planners: Array = []
		for strategy_id: String in harness.STRATEGIES + ["planner_lag"]:
			var runs: Array = []
			for number in range(1, harness.LEVELS + 1):
				runs.append(harness.play_id(strategy_id, number, run_seed))
			print(harness.format_row(strategy_id, runs))
			if strategy_id == "planner":
				planners = runs
		for side: String in TalentTable.SIDES:
			var runs: Array = harness.play_campaign_with_talents(side, run_seed)
			print(harness.format_row("planner+" + side, runs))
			var points: Array[String] = []
			for run: Dictionary in runs:
				points.append("%-14s" % ("%d pts" % run.points))
			print("%-14s %s" % ["  points", " ".join(points)])
		_print_planner_detail(harness, planners)
	quit()


func _print_planner_detail(harness: GDScript, runs: Array) -> void:
	print("Planner detail: kill share of enemy health by round 5 and 10, gold per round")
	for run: Dictionary in runs:
		print(
			(
				(
					"  L%-2d killed r1-5 %3d%%  r1-10 %3d%%  leaks %3d  earned %5d  spent %5d"
					+ "\n      unspent at round start %s\n      shrine lost per round %s"
				)
				% [
					run.level,
					harness.kill_share(run, 5),
					harness.kill_share(run, 10),
					run.leaks,
					run.gold_earned,
					run.gold_spent,
					str(run.unspent),
					str(run.shrine_lost),
				]
			)
		)

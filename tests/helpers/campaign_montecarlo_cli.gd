extends SceneTree

## Plays many skilled players (CampaignSkilledPlayer) on campaign levels and prints the win
## rate and the spread of shrine left. Run from the repository root:
##   godot --headless -s tests/helpers/campaign_montecarlo_cli.gd -- levels=1-10 runs=100
## Options: levels=A-B, runs=N, talents=none|skilled|both, csv=path. "skilled" gives each
## run the talents a skilled player has earned by then (CampaignHarness.skilled_talents),
## alternating Light and Dark. Run i on level L uses combat seed 1000 * L + i and player
## seed 7919 * i + L, so the same options print the same numbers.


func _initialize() -> void:
	var args := _args()
	var bounds: PackedStringArray = args.get("levels", "1-10").split("-")
	var runs := int(args.get("runs", "100"))
	var modes: Array[String] = ["none", "skilled"]
	if args.get("talents", "both") != "both":
		modes = [args.talents]
	var csv: FileAccess = null
	if args.has("csv"):
		csv = FileAccess.open(args.csv, FileAccess.WRITE)
		csv.store_line("level,talents,run,swaps,lagged,won,lost_round,shrine_pct,leaks")
	print("level talents  runs  win%  shrine p10/p50/p90  lost-round median  leaks avg")
	for number in range(int(bounds[0]), int(bounds[-1]) + 1):
		for mode in modes:
			var results: Array[Dictionary] = []
			for i in runs:
				var player := CampaignSkilledPlayer.new(number, 7919 * i + number)
				var talents: BattleTalents = null
				if mode == "skilled":
					talents = CampaignHarness.skilled_talents(TalentTable.SIDES[i % 2], number)
				var run := CampaignHarness.play(number, player, 1000 * number + i, talents)
				results.append(run)
				if csv:
					var row := [number, mode, i, player.swaps, int(player.lagged), int(run.won)]
					row.append_array([run.lost_round, run.shrine_pct, run.leaks])
					csv.store_line(",".join(row.map(func(v: Variant) -> String: return str(v))))
			print(_summary(number, mode, results))
	quit()


func _args() -> Dictionary:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.split("=", true, 1)
		if pair.size() == 2:
			args[pair[0]] = pair[1]
	return args


func _summary(number: int, mode: String, results: Array[Dictionary]) -> String:
	var wins := 0
	var leaks := 0
	var shrine: Array[int] = []
	var lost: Array[int] = []
	for run in results:
		wins += int(run.won)
		leaks += run.leaks
		shrine.append(run.shrine_pct)
		if not run.won:
			lost.append(run.lost_round)
	shrine.sort()
	lost.sort()
	var n := results.size()
	return (
		"L%-4d %-8s %4d  %3d%%  %3d%% /%3d%% /%3d%%  %-17s  %5.1f"
		% [
			number,
			mode,
			n,
			100 * wins / n,
			shrine[n / 10],
			shrine[n / 2],
			shrine[n * 9 / 10],
			"-" if lost.is_empty() else "r%d" % lost[lost.size() / 2],
			float(leaks) / n,
		]
	)

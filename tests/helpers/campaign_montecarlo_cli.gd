extends SceneTree

## Plays many skilled players (CampaignSkilledPlayer) on campaign levels and prints the win
## rate and the spread of shrine left. Run from the repository root:
##   godot --headless -s tests/helpers/campaign_montecarlo_cli.gd -- levels=1-10 runs=100
## Options: levels=A-B, runs=N, talents=none|skilled|both|chained, csv=path. "skilled"
## gives each run the talents a skilled player has earned by then
## (CampaignHarness.skilled_talents), alternating Light and Dark. Run i on level L uses
## combat seed 1000 * L + i and player seed 7919 * i + L, so the same options print the
## same numbers. "chained" plays each of the `runs` players through the levels in order
## instead: a win adds its TalentProgress.band to the player's points, and a loss is
## retried with a fresh draw up to MAX_ATTEMPTS times before the player gives up.
## Percentiles are nearest-rank.

## Tries a chained player gets at one level before giving up.
const MAX_ATTEMPTS := 5


func _initialize() -> void:
	var args := _args()
	var bounds: PackedStringArray = args.get("levels", "1-10").split("-")
	var runs := int(args.get("runs", "100"))
	var modes: Array[String] = ["none", "skilled"]
	if args.get("talents", "both") != "both":
		modes = [args.talents]
	if args.get("talents", "") == "chained":
		_chained(int(bounds[0]), int(bounds[-1]), runs)
		quit()
		return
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


## Plays `runs` players through levels first..last, carrying the points each win earns.
func _chained(first: int, last: int, runs: int) -> void:
	var points: Array[int] = []
	var playing: Array[int] = []
	for i in runs:
		points.append(0)
		playing.append(i)
	print("level  players  first-try win%  tries avg  points p10/p50/p90  gave up")
	for number in range(first, last + 1):
		var arriving := points.duplicate()
		var first_wins := 0
		var tries := 0
		var still: Array[int] = []
		var arrived: Array[int] = []
		for i in playing:
			arrived.append(arriving[i])
			var talents := CampaignHarness.realistic_talents(TalentTable.SIDES[i % 2], arriving[i])
			for attempt in MAX_ATTEMPTS:
				var seed_offset := 7919 * (i + runs * attempt)
				var player := CampaignSkilledPlayer.new(number, seed_offset + number)
				var run := CampaignHarness.play(
					number, player, seed_offset + 1000 * number, talents
				)
				tries += 1
				if run.won:
					first_wins += int(attempt == 0)
					points[i] += TalentProgress.band(run.shrine, run.shrine_max)
					still.append(i)
					break
		arrived.sort()
		var n := arrived.size()
		if n == 0:
			return
		print(
			(
				"L%-5d %7d  %13d%%  %9.2f  %4d /%4d /%4d  %7d"
				% [
					number,
					n,
					100 * first_wins / n,
					float(tries) / n,
					arrived[_rank(n, 10)],
					arrived[_rank(n, 50)],
					arrived[_rank(n, 90)],
					n - still.size(),
				]
			)
		)
		playing = still


## Index of the nearest-rank `percent` percentile in `n` sorted values.
static func _rank(n: int, percent: int) -> int:
	return maxi(ceili(n * percent / 100.0) - 1, 0)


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
			shrine[_rank(n, 10)],
			shrine[_rank(n, 50)],
			shrine[_rank(n, 90)],
			"-" if lost.is_empty() else "r%d" % lost[lost.size() / 2],
			float(leaks) / n,
		]
	)

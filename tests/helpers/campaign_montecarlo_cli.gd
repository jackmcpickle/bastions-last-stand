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
## omens=none|random|each|<omen id> says which omens players take (CampaignHarness.play).
## "random", the default, answers each offer with a random card. "each" compares every omen
## with earned talents: the same players without omens, then with that omen alone from
## round 4, and the win rate in random play of the runs that took it. Levels before
## CampaignBalance.OMEN_FIRST_LEVEL offer none, so "each" prints only their plain rate.
## Percentiles are nearest-rank.

## Tries a chained player gets at one level before giving up.
const MAX_ATTEMPTS := 5

var _omens := CampaignHarness.RANDOM_OMENS


func _initialize() -> void:
	var args := _args()
	var bounds: PackedStringArray = args.get("levels", "1-10").split("-")
	var runs := int(args.get("runs", "100"))
	var modes: Array[String] = ["none", "skilled"]
	_omens = args.get("omens", _omens)
	if _omens == "none":
		_omens = CampaignHarness.NO_OMENS
	if _omens == "each":
		_each_omen(int(bounds[0]), int(bounds[-1]), runs)
		quit()
		return
	if args.get("talents", "both") != "both":
		modes = [args.talents]
	if args.get("talents", "") == "chained":
		_chained(int(bounds[0]), int(bounds[-1]), runs)
		quit()
		return
	var csv: FileAccess = null
	if args.has("csv"):
		csv = FileAccess.open(args.csv, FileAccess.WRITE)
		csv.store_line("level,talents,run,swaps,lagged,won,lost_round,shrine_pct,leaks,omens")
	print("level talents  runs  win%  shrine p10/p50/p90  lost-round median  leaks avg")
	for number in range(int(bounds[0]), int(bounds[-1]) + 1):
		for mode in modes:
			var results: Array[Dictionary] = []
			for i in runs:
				var player := CampaignSkilledPlayer.new(number, 7919 * i + number)
				var talents := _talents(mode, number, i)
				var run := CampaignHarness.play(number, player, 1000 * number + i, talents, _omens)
				results.append(run)
				if csv:
					var row := [number, mode, i, player.swaps, int(player.lagged), int(run.won)]
					row.append_array([run.lost_round, run.shrine_pct, run.leaks])
					row.append("+".join(run.omens))
					csv.store_line(",".join(row.map(func(v: Variant) -> String: return str(v))))
			print(_summary(number, mode, results))
	quit()


## Win rates with earned talents: each omen forced on every player, beside no omens at all.
## The random column covers only the players that happened to take the omen.
func _each_omen(first: int, last: int, runs: int) -> void:
	print("level omen           alone win%  change  shrine avg  in random play")
	for number in range(first, last + 1):
		var plain := _runs(number, runs, CampaignHarness.NO_OMENS)
		var mixed := _runs(number, runs, CampaignHarness.RANDOM_OMENS)
		print("L%-4d %-14s %9d%%  %6s  %9d%%" % [number, "none", _wins(plain), "", _shrine(plain)])
		print("L%-4d %-14s %9d%%" % [number, "random", _wins(mixed)])
		if number < CampaignHarness.CAMPAIGN.OMEN_FIRST_LEVEL:
			continue
		var start := CampaignHarness.new_state(number, 0)
		start.current_wave = CampaignHarness.CAMPAIGN.OMEN_ROUNDS[0]
		for id: String in OmenTable.OMENS:
			if not OmenEffects.matters(start, id):
				continue
			var forced := _runs(number, runs, id)
			var took := mixed.filter(func(run: Dictionary) -> bool: return id in run.omens)
			print(
				(
					"L%-4d %-14s %9d%%  %+5d%%  %9d%%  %d%% of %d"
					% [
						number,
						id,
						_wins(forced),
						_wins(forced) - _wins(plain),
						_shrine(forced),
						_wins(took),
						took.size(),
					]
				)
			)


func _runs(number: int, runs: int, omens: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for i in runs:
		var player := CampaignSkilledPlayer.new(number, 7919 * i + number)
		var talents := _talents("skilled", number, i)
		results.append(CampaignHarness.play(number, player, 1000 * number + i, talents, omens))
	return results


static func _talents(mode: String, number: int, i: int) -> BattleTalents:
	if mode != "skilled":
		return null
	return CampaignHarness.skilled_talents(TalentTable.SIDES[i % 2], number)


static func _wins(results: Array) -> int:
	var wins := 0
	for run: Dictionary in results:
		wins += int(run.won)
	return 100 * wins / maxi(results.size(), 1)


static func _shrine(results: Array) -> int:
	var total := 0
	for run: Dictionary in results:
		total += run.shrine_pct
	return total / maxi(results.size(), 1)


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
					number, player, seed_offset + 1000 * number, talents, _omens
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

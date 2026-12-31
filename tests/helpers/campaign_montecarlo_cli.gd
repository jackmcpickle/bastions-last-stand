extends SceneTree

## Plays many skilled players (CampaignSkilledPlayer) on campaign levels and prints the win
## rate and the spread of shrine left. Run from the repository root:
##   mise exec -- balance_ai/.venv/bin/python scripts/montecarlo.py levels=1-10 runs=100
## That plays the battles over several Godot processes and prints the same tables as one:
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
## player=skilled|walls picks who plays: "walls" is the same players with a wall spiral
## around the shrine (CampaignWallBuilder).
## Percentiles are nearest-rank.
##
## scripts/montecarlo.py uses two more options: part=K/N with out=path plays only share K of
## the battles and saves them, and results=path,path prints the tables from saved shares.

## Tries a chained player gets at one level before giving up.
const MAX_ATTEMPTS := 5

static var _walls := false

var _omens := CampaignHarness.RANDOM_OMENS
var _results := {}  # job key -> what _play(job) returned


func _initialize() -> void:
	var args := _args()
	var bounds: PackedStringArray = args.get("levels", "1-10").split("-")
	var first := int(bounds[0])
	var last := int(bounds[-1])
	var runs := int(args.get("runs", "100"))
	var modes: Array[String] = ["none", "skilled"]
	_walls = args.get("player", "skilled") == "walls"
	_omens = args.get("omens", _omens)
	if _omens == "none":
		_omens = CampaignHarness.NO_OMENS
	if args.get("talents", "both") != "both":
		modes = [args.talents]
	var chained: bool = args.get("talents", "") == "chained"

	var jobs: Array[Dictionary] = []
	if _omens == "each":
		jobs = _omen_jobs(first, last, runs)
	elif chained:
		jobs = _chained_jobs(first, last, runs)
	else:
		jobs = _level_jobs(first, last, runs, modes)

	if args.has("part"):
		quit(_save_part(jobs, args.part, args.out))
		return
	if args.has("results"):
		if not _load_parts(jobs, args.results.split(",")):
			quit(1)
			return
	else:
		for job in jobs:
			_results[_key(job)] = _play(job)

	if _omens == "each":
		_each_omen(first, last, runs)
	elif chained:
		_chained(first, last, runs)
	else:
		_levels(first, last, runs, modes, args.get("csv", ""))
	quit()


func _level_jobs(first: int, last: int, runs: int, modes: Array[String]) -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	for number in range(first, last + 1):
		for mode in modes:
			for i in runs:
				jobs.append(_job(number, mode, i, _omens))
	return jobs


func _omen_jobs(first: int, last: int, runs: int) -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	for number in range(first, last + 1):
		var policies := [CampaignHarness.NO_OMENS, CampaignHarness.RANDOM_OMENS]
		policies.append_array(_omens_on(number))
		for omens: String in policies:
			for i in runs:
				jobs.append(_job(number, "skilled", i, omens))
	return jobs


func _chained_jobs(first: int, last: int, runs: int) -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	for i in runs:
		jobs.append({"chain": i, "first": first, "last": last, "runs": runs, "omens": _omens})
	return jobs


static func _job(number: int, mode: String, i: int, omens: String) -> Dictionary:
	return {"level": number, "talents": mode, "run": i, "omens": omens}


static func _key(job: Dictionary) -> String:
	return JSON.stringify(job)


## Plays one job. Jobs share nothing, so they can run in any order and any process.
static func _play(job: Dictionary) -> Variant:
	if job.has("chain"):
		return _play_chain(job)
	var number: int = job.level
	var i: int = job.run
	var player := _player(number, 7919 * i + number)
	var talents := _talents(job.talents, number, i)
	var run := CampaignHarness.play(number, player, 1000 * number + i, talents, job.omens)
	run.swaps = player.swaps
	run.lagged = player.lagged
	return run


static func _player(number: int, player_seed: int) -> CampaignSkilledPlayer:
	if _walls:
		return CampaignWallBuilder.new(number, player_seed)
	return CampaignSkilledPlayer.new(number, player_seed)


## Whether share `part` of `parts` (from 1) plays the job at `index`. Each round of `parts`
## jobs starts one share later, so no share gets only Light or only Dark players.
static func _in_part(index: int, part: int, parts: int) -> bool:
	return (index + index / parts) % parts == part - 1


## Plays the "K/N" share of `jobs` and saves it to `path`. Returns the exit code.
static func _save_part(jobs: Array[Dictionary], share: String, path: String) -> int:
	var bounds := share.split("/")
	var played := {}
	for index in jobs.size():
		if _in_part(index, int(bounds[0]), int(bounds[-1])):
			played[_key(jobs[index])] = _play(jobs[index])
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		push_error("Cannot write %s" % path)
		return 1
	file.store_var(played)
	file.close()
	return 0


## Reads every share into _results. False when a battle is missing, so a table is never
## printed from part of the runs.
func _load_parts(jobs: Array[Dictionary], paths: PackedStringArray) -> bool:
	for path in paths:
		var file := FileAccess.open(path, FileAccess.READ)
		if not file:
			push_error("Cannot read %s" % path)
			return false
		_results.merge(file.get_var())
	for job in jobs:
		# Godot carries on after a script error, which leaves null for that battle.
		if _results.get(_key(job)) == null:
			push_error("No result for %s" % _key(job))
			return false
	return true


func _levels(first: int, last: int, runs: int, modes: Array[String], csv_path: String) -> void:
	var csv: FileAccess = null
	if csv_path != "":
		csv = FileAccess.open(csv_path, FileAccess.WRITE)
		csv.store_line("level,talents,run,swaps,lagged,won,lost_round,shrine_pct,leaks,omens")
	print("level talents  runs  win%  shrine p10/p50/p90  lost-round median  leaks avg")
	for number in range(first, last + 1):
		for mode in modes:
			var results := _runs(number, runs, _omens, mode)
			for i in runs if csv else 0:
				var run := results[i]
				var row := [number, mode, i, run.swaps, int(run.lagged), int(run.won)]
				row.append_array([run.lost_round, run.shrine_pct, run.leaks])
				row.append("+".join(run.omens))
				csv.store_line(",".join(row.map(func(v: Variant) -> String: return str(v))))
			print(_summary(number, mode, results))


## Win rates with earned talents: each omen forced on every player, beside no omens at all.
## The random column covers only the players that happened to take the omen.
func _each_omen(first: int, last: int, runs: int) -> void:
	print("level omen           alone win%  change  shrine avg  in random play")
	for number in range(first, last + 1):
		var plain := _runs(number, runs, CampaignHarness.NO_OMENS)
		var mixed := _runs(number, runs, CampaignHarness.RANDOM_OMENS)
		print("L%-4d %-14s %9d%%  %6s  %9d%%" % [number, "none", _wins(plain), "", _shrine(plain)])
		print("L%-4d %-14s %9d%%" % [number, "random", _wins(mixed)])
		for id in _omens_on(number):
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


## The omens worth forcing on level `number`; none before omens are offered.
static func _omens_on(number: int) -> Array[String]:
	var ids: Array[String] = []
	if not CampaignHarness.CAMPAIGN.offers_omens(number):
		return ids
	var start := CampaignHarness.new_state(number, 0)
	start.current_wave = CampaignHarness.CAMPAIGN.OMEN_ROUNDS[0]
	for id: String in OmenTable.OMENS:
		if OmenEffects.matters(start, id):
			ids.append(id)
	return ids


func _runs(number: int, runs: int, omens: String, mode := "skilled") -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for i in runs:
		results.append(_results[_key(_job(number, mode, i, omens))])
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


## Plays one player through the levels, carrying the points each win earns. Returns
## arriving points, tries and won for each level reached.
static func _play_chain(job: Dictionary) -> Array:
	var i: int = job.chain
	var points := 0
	var levels := []
	for number in range(job.first, job.last + 1):
		var level := {"points": points, "tries": 0, "won": false}
		levels.append(level)
		var talents := CampaignHarness.realistic_talents(TalentTable.SIDES[i % 2], points, number)
		for attempt in MAX_ATTEMPTS:
			var seed_offset: int = 7919 * (i + job.runs * attempt)
			var player := _player(number, seed_offset + number)
			var run := CampaignHarness.play(
				number, player, seed_offset + 1000 * number, talents, job.omens
			)
			level.tries += 1
			if run.won:
				level.won = true
				points += TalentProgress.band(run.shrine, run.shrine_max)
				break
		if not level.won:
			break
	return levels


func _chained(first: int, last: int, runs: int) -> void:
	var chains := _chained_jobs(first, last, runs).map(
		func(job: Dictionary) -> Array: return _results[_key(job)]
	)
	print("level  players  first-try win%  tries avg  points p10/p50/p90  gave up")
	for number in range(first, last + 1):
		var first_wins := 0
		var tries := 0
		var gave_up := 0
		var arrived: Array[int] = []
		for levels: Array in chains:
			if levels.size() <= number - first:
				continue
			var level: Dictionary = levels[number - first]
			arrived.append(level.points)
			tries += level.tries
			first_wins += int(level.won and level.tries == 1)
			gave_up += int(not level.won)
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
					gave_up,
				]
			)
		)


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

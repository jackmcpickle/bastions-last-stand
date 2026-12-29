class_name TalentProgress
extends RefCounted

## One campaign's side and talent ranks, with the rules for spending points.
##
## Points are never stored. A level is worth its best band on any difficulty: 1 for a win,
## 2 for a shrine at half health or more, 3 for a shrine at full health. `earned` adds
## those up and `available` subtracts what the ranks cost, so replaying a level only pays
## the difference when it beats the level's best band.

const MAX_BAND := 3
## Gold taken from the saved total to refund every rank.
const RESPEC_GOLD_COST := 200

var side := ""

var _ranks := {}


## Reads `current_faction` and `talent_ranks`. Ranks become ints from 1 to the top rank;
## unknown talents, talents of the other side and ranks below 1 are dropped.
static func from_dict(data: Dictionary) -> TalentProgress:
	var progress := TalentProgress.new()
	var saved_side: Variant = data.get("current_faction")
	if saved_side is String:
		progress.choose_side(saved_side)
	var saved_ranks: Variant = data.get("talent_ranks")
	if not saved_ranks is Dictionary:
		return progress
	for talent_id: Variant in saved_ranks:
		var rank: Variant = saved_ranks[talent_id]
		if not (talent_id is String and (rank is int or rank is float)):
			continue
		if progress.side == "" or Talents.side_of(talent_id) != progress.side:
			continue
		if int(rank) >= 1:
			progress._ranks[talent_id] = mini(int(rank), TalentTable.COSTS.size())
	return progress


## The star and talent point band for a finished level: 0 for a loss, then 1 to 3.
static func band(shrine_hp: int, max_hp: int) -> int:
	if shrine_hp <= 0 or max_hp <= 0:
		return 0
	if shrine_hp >= max_hp:
		return 3
	if shrine_hp * 100 >= max_hp * 50:
		return 2
	return 1


## Talent points earned by `completed_levels` ({level_id: {difficulty: band}}).
static func earned(completed_levels: Dictionary) -> int:
	var total := 0
	for results: Variant in completed_levels.values():
		if not results is Dictionary:
			continue
		var best := 0
		for stars: Variant in results.values():
			if stars is int or stars is float:
				best = maxi(best, clampi(int(stars), 0, MAX_BAND))
		total += best
	return total


## Levels in `completed_levels` with a win on any difficulty.
static func cleared(completed_levels: Dictionary) -> int:
	var count := 0
	for results: Variant in completed_levels.values():
		if results is Dictionary and results.values().any(_is_win):
			count += 1
	return count


## The campaign level that can be played next, counted from 1. Its kit decides which
## talents are open.
static func reached(completed_levels: Dictionary) -> int:
	return cleared(completed_levels) + 1


## Stores a finished level's band when it beats the one saved for that difficulty.
## Returns true when the level's best band, and so the points earned, went up.
static func record(
	completed_levels: Dictionary, level_id: String, difficulty: String, new_band: int
) -> bool:
	if new_band <= 0:
		return false
	var before := earned(completed_levels)
	if not completed_levels.get(level_id) is Dictionary:
		completed_levels[level_id] = {}
	var results: Dictionary = completed_levels[level_id]
	if new_band > results.get(difficulty, 0):
		results[difficulty] = new_band
	return earned(completed_levels) > before


## Sets the campaign's side. Fails for an unknown side or once a side is set.
func choose_side(new_side: String) -> bool:
	if side != "" or new_side not in TalentTable.SIDES:
		return false
	side = new_side
	return true


func rank_of(talent_id: String) -> int:
	return _ranks.get(talent_id, 0)


## A copy of talent id -> rank, holding only ranks of 1 and above.
func ranks() -> Dictionary:
	return _ranks.duplicate()


func spent() -> int:
	return Talents.spent(_ranks)


func available(earned_points: int) -> int:
	return earned_points - spent()


## What keeps a talent's first rank shut for a player who has reached campaign `level`.
func lock(talent_id: String, level: int) -> TalentTree.Lock:
	return TalentTree.lock(talent_id, _ranks, level)


## True when `rank` is the next rank of a talent on the player's side, the points left cover
## its cost and TalentTree has opened it for a player who has reached campaign `level`.
func can_buy(talent_id: String, rank: int, earned_points: int, level: int) -> bool:
	if side == "" or Talents.side_of(talent_id) != side:
		return false
	if rank != rank_of(talent_id) + 1 or rank > TalentTable.COSTS.size():
		return false
	if lock(talent_id, level) != TalentTree.Lock.NONE:
		return false
	return available(earned_points) >= Talents.rank_cost(rank)


func buy(talent_id: String, rank: int, earned_points: int, level: int) -> bool:
	if not can_buy(talent_id, rank, earned_points, level):
		return false
	_ranks[talent_id] = rank
	return true


## Refunds every rank when `gold` covers RESPEC_GOLD_COST and there is something to
## refund. The caller takes the gold. The side stays.
func respec(gold: int) -> bool:
	if _ranks.is_empty() or gold < RESPEC_GOLD_COST:
		return false
	_ranks.clear()
	return true


func to_dict() -> Dictionary:
	return {"current_faction": side, "talent_ranks": ranks()}


static func _is_win(stars: Variant) -> bool:
	return (stars is int or stars is float) and stars > 0

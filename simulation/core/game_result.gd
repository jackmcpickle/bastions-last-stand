class_name GameResult
extends RefCounted

## The outcome of one battle: totals from the game state, the waves played and the final
## loadout. capture() is the one place a result is filled in, whether the battle ran
## headless (TickProcessor.run_all_waves) or on the battle screen.

var won: bool = false
var final_wave: int = 0
var final_shrine_hp: int = 0
var max_shrine_hp: int = 100
var final_gold: int = 0
var start_time: int = 0
var end_time: int = 0
var total_gold_earned: int = 0
var total_gold_spent: int = 0
var enemies_killed: int = 0
var enemies_leaked: int = 0
var total_damage_dealt: int = 0  # x1000
var wave_results: Array[TickProcessor.WaveResult] = []
## One entry per standing tower, keyed "id@x,y": {id, damage, kills, shots, tier, branch, pos}
var tower_stats: Dictionary = {}
## Final loadout for upgrade balance reporting: [{kind, id, tier, branch, pos}]
var upgrade_loadout: Array = []


## A result for `state` as it stands now. `final_wave` is the last wave played.
static func capture(state: GameState, did_win: bool, last_wave: int) -> GameResult:
	var result := GameResult.new()
	result.won = did_win
	result.final_wave = last_wave
	result.final_shrine_hp = state.shrine.hp
	result.max_shrine_hp = state.shrine.max_hp
	result.final_gold = state.gold
	result.total_gold_earned = state.total_gold_earned
	result.total_gold_spent = state.total_gold_spent
	result.enemies_killed = state.enemies_killed
	result.enemies_leaked = state.enemies_leaked
	result.total_damage_dealt = state.total_damage_dealt
	for tower in state.towers:
		var pos := {"x": tower.position.x, "y": tower.position.y}
		result.tower_stats["%s@%d,%d" % [tower.id, tower.position.x, tower.position.y]] = {
			"id": tower.id,
			"damage": tower.total_damage_dealt,
			"kills": tower.kills,
			"shots": tower.shots_fired,
			"tier": tower.tier,
			"branch": tower.branch,
			"pos": pos,
		}
		result.upgrade_loadout.append(
			{
				"kind": "tower",
				"id": tower.id,
				"tier": tower.tier,
				"branch": tower.branch,
				"pos": pos
			}
		)
	for wall in state.walls:
		(
			result
			. upgrade_loadout
			. append(
				{
					"kind": "wall",
					"id": "wall",
					"tier": wall.tier,
					"branch": wall.branch,
					"pos": {"x": wall.position.x, "y": wall.position.y},
				}
			)
		)
	return result


func get_duration_ms() -> int:
	return end_time - start_time


func to_dict() -> Dictionary:
	return {
		"won": won,
		"final_wave": final_wave,
		"final_shrine_hp": final_shrine_hp,
		"final_gold": final_gold,
		"duration_ms": get_duration_ms(),
		"total_gold_earned": total_gold_earned,
		"total_gold_spent": total_gold_spent,
		"enemies_killed": enemies_killed,
		"enemies_leaked": enemies_leaked,
		"total_damage_dealt": total_damage_dealt,
		"tower_stats": tower_stats,
		"upgrade_loadout": upgrade_loadout,
	}

class_name TowerBench
extends RefCounted

## Repeatable measurement of every shipped defense and upgrade.
##
## Each row is one defense at one point of its upgrade tree, built from the
## shipped resources and run through the real tick processor against three
## fixed line-ups. Nothing is random between runs: the seed is fixed and the
## line-ups are plain spawn lists.
##
## Print the table and the outlier list with:
##   godot --headless -s tests/helpers/tower_bench_cli.gd

const SEED := 12345
const TOWER_IDS: Array[String] = ["archer", "cannon", "frost", "lightning", "flame", "support"]
const LINEUP_IDS: Array[String] = ["armored", "pack", "swarm"]
## One tank that cannot be killed (30% armor), 60 grunts 0.3 tiles apart and
## 60 runners 0.4 tiles apart. Stats come from the shipped enemies. The crowds
## have four times the health so that no single tower clears them.
const LINEUPS := {
	"armored": {"enemy": "tank", "count": 1, "interval_ms": 1000, "hp_multiplier": 100.0},
	"pack": {"enemy": "grunt", "count": 60, "interval_ms": 300, "hp_multiplier": 4.0},
	"swarm": {"enemy": "runner", "count": 60, "interval_ms": 200, "hp_multiplier": 4.0},
}
## Enemies walk the row y = 10 from x = 0 to the shrine at x = 18.
const TOWER_POS := Vector2i(9, 9)
## Support towers deal no damage, so they are measured by what they add to
## these fixed neighbours.
const SUPPORT_PARTNERS := [
	["archer", Vector2i(8, 9)], ["archer", Vector2i(10, 9)], ["cannon", Vector2i(9, 8)]
]
## Walls are measured by sealing a three-tile corridor with three of them.
const WALL_COLUMN := 10
const WALL_COUNT := 3
const MAX_TICKS := 2400
const TICKS_PER_SECOND := 10.0
## An upgrade this far from its sibling or its tier on every line-up is an outlier.
const OUTLIER_RATIO := 1.5
## Below this gain over the tower it replaces, an upgrade counts as no gain.
const NO_GAIN_RATIO := 1.05
const _HEADER := "  dmg /100g  kl   held hit"


static func measure_all() -> Array[Dictionary]:
	## One row per base defense and upgrade: 7 bases and 42 upgrades
	var rows: Array[Dictionary] = []
	for tower_id in TOWER_IDS:
		var data := tower_data(tower_id)
		rows.append(measure_tower(tower_id, []))
		for t2 in _upgrades_under(data.upgrades, ""):
			rows.append(measure_tower(tower_id, [t2.id]))
			for t3 in _upgrades_under(data.upgrades, t2.branch):
				rows.append(measure_tower(tower_id, [t2.id, t3.id]))
	var wall := wall_data()
	rows.append(measure_wall([]))
	for t2 in _upgrades_under(wall.upgrades, ""):
		rows.append(measure_wall([t2.id]))
		for t3 in _upgrades_under(wall.upgrades, t2.branch):
			rows.append(measure_wall([t2.id, t3.id]))
	return rows


static func measure_tower(tower_id: String, upgrade_ids: Array) -> Dictionary:
	var row := _new_row(tower_id, upgrade_ids)
	for lineup_id in LINEUP_IDS:
		var state := _new_state(lineup_id, 20)
		var baseline := {}
		if tower_id == "support":
			_place_partners(state)
			baseline = _run(state)
			state = _new_state(lineup_id, 20)
			_place_partners(state)
		var tower := state.place_tower(TOWER_POS, tower_id)
		for upgrade_id: String in upgrade_ids:
			state.upgrade_tower(tower, upgrade_id)
		row.cost = tower.total_cost
		var result := _run(state)
		if not baseline.is_empty():
			result.damage -= baseline.damage
			result.kills -= baseline.kills
		row[lineup_id] = result
	return row


static func measure_wall(upgrade_ids: Array) -> Dictionary:
	var row := _new_row("wall", upgrade_ids)
	for lineup_id in LINEUP_IDS:
		var state := _new_state(lineup_id, WALL_COUNT)
		row.cost = 0
		for y in WALL_COUNT:
			var wall := state.place_wall(Vector2i(WALL_COLUMN, y))
			for upgrade_id: String in upgrade_ids:
				state.upgrade_wall(wall, upgrade_id)
			row.cost += wall.total_cost
		row[lineup_id] = _run(state)
	return row


static func tower_data(tower_id: String) -> TowerData:
	return load("res://resources/towers/%s_tower.tres" % tower_id)


static func wall_data() -> WallData:
	return load("res://resources/walls/basic_wall.tres")


static func per_100_gold(row: Dictionary, lineup_id: String, metric: String) -> float:
	return float(row[lineup_id][metric]) * 100.0 / float(row.cost)


static func find_row(rows: Array[Dictionary], row_id: String) -> Dictionary:
	for row in rows:
		if row.id == row_id:
			return row
	return {}


static func format_table(rows: Array[Dictionary]) -> String:
	## Compact text table. dmg = HP removed, /100g = HP removed per 100 gold,
	## held = enemy-seconds of movement denied, hit = enemies slowed or stunned.
	var lines: Array[String] = [
		"%-22s %5s | %-27s | %-27s | %-27s" % ["id", "cost", "armored", "pack", "swarm"],
		"%-22s %5s | %s | %s | %s" % ["", "", _HEADER, _HEADER, _HEADER],
	]
	for row in rows:
		var cells: Array[String] = []
		for lineup_id in LINEUP_IDS:
			var result: Dictionary = row[lineup_id]
			(
				cells
				. append(
					(
						"%5d %5.0f %3d %6.1f %3d"
						% [
							result.damage,
							per_100_gold(row, lineup_id, "damage"),
							result.kills,
							result.denied_s,
							result.affected,
						]
					)
				)
			)
		lines.append("%-22s %5d | %s | %s | %s" % [row.id, row.cost, cells[0], cells[1], cells[2]])
	return "\n".join(lines)


static func find_outliers(rows: Array[Dictionary]) -> Array[String]:
	## Upgrades that add nothing, lose to a same-cost sibling everywhere, or sit
	## OUTLIER_RATIO away from that sibling or their tier on every line-up
	var found: Array[String] = []
	for row in rows:
		if row.tier == 1:
			continue
		var parent := find_row(rows, row.parent)
		if _best_ratio(row, parent, "damage") <= NO_GAIN_RATIO:
			if _best_ratio(row, parent, "denied_s") <= NO_GAIN_RATIO:
				found.append("%s: no gain over %s" % [row.id, parent.id])
		for sibling in rows:
			if sibling.parent != row.parent or sibling.id == row.id:
				continue
			# Walls are judged by how long they hold, everything else by damage.
			var metric := "denied_s" if row.defense == "wall" else "damage"
			var gap := _worst_ratio(sibling, row, metric)
			if gap >= OUTLIER_RATIO:
				found.append("%s: %.1fx below %s everywhere" % [row.id, gap, sibling.id])
			elif gap >= 1.0 and _worst_ratio(sibling, row, "denied_s") >= 1.0:
				found.append("%s: never beats %s" % [row.id, sibling.id])
		if row.defense in ["support", "wall"]:
			continue
		var tier_gap := _tier_gap(rows, row)
		if tier_gap != 0.0:
			found.append("%s: %.1fx %s its tier" % [row.id, absf(tier_gap), _side(tier_gap)])
	return found


static func _side(gap: float) -> String:
	return "above" if gap > 0.0 else "below"


static func _best_ratio(row: Dictionary, other: Dictionary, metric: String) -> float:
	## Largest row / other across the line-ups; 1.0 where both are zero
	var best := 0.0
	for lineup_id in LINEUP_IDS:
		best = maxf(best, _ratio(row[lineup_id][metric], other[lineup_id][metric]))
	return best


static func _worst_ratio(row: Dictionary, other: Dictionary, metric: String) -> float:
	var worst := INF
	for lineup_id in LINEUP_IDS:
		worst = minf(worst, _ratio(row[lineup_id][metric], other[lineup_id][metric]))
	return worst


static func _ratio(value: float, other: float) -> float:
	if is_equal_approx(value, other):
		return 1.0
	return INF if other <= 0.0 else value / other


static func _tier_gap(rows: Array[Dictionary], row: Dictionary) -> float:
	## Signed distance from the tier's median damage per gold when it is at
	## least OUTLIER_RATIO on every line-up, else 0
	var above := INF
	var below := INF
	for lineup_id in LINEUP_IDS:
		var peers: Array[float] = []
		for peer in rows:
			if peer.tier == row.tier and peer.defense not in ["support", "wall"]:
				peers.append(per_100_gold(peer, lineup_id, "damage"))
		peers.sort()
		var median := peers[peers.size() / 2]
		var own := per_100_gold(row, lineup_id, "damage")
		above = minf(above, _ratio(own, median))
		below = minf(below, _ratio(median, own))
	if above >= OUTLIER_RATIO:
		return above
	return -below if below >= OUTLIER_RATIO else 0.0


static func _new_row(defense_id: String, upgrade_ids: Array) -> Dictionary:
	return {
		"defense": defense_id,
		"id": defense_id if upgrade_ids.is_empty() else str(upgrade_ids[-1]),
		"tier": upgrade_ids.size() + 1,
		"parent": "" if upgrade_ids.is_empty() else str(([defense_id] + upgrade_ids)[-2]),
		"cost": 0,
	}


static func _upgrades_under(upgrades: Array, parent_branch: String) -> Array:
	var tier := 2 if parent_branch == "" else 3
	return upgrades.filter(
		func(upgrade: Resource) -> bool:
			return upgrade.tier == tier and upgrade.parent_branch == parent_branch
	)


static func _new_state(lineup_id: String, map_height: int) -> GameState:
	var lineup: Dictionary = LINEUPS[lineup_id]
	var map := MapData.new()
	map.id = "tower_bench"
	map.width = 20
	map.height = map_height
	var row := map_height / 2
	map.spawn_points = [Vector2i(0, row)]
	map.shrine_zone_start = Vector2i(18, row - 1)
	map.shrine_zone_end = Vector2i(19, row + 1)

	var spawn := WaveSpawnData.new()
	spawn.enemy_id = lineup.enemy
	spawn.count = lineup.count
	spawn.spawn_point_index = 0
	var wave := SingleWaveData.new()
	wave.wave_number = 1
	wave.spawn_interval_ms = lineup.interval_ms
	wave.hp_multiplier = lineup.hp_multiplier
	wave.spawns = [spawn]
	var waves := WaveData.new()
	waves.waves = [wave]

	var config := BalanceConfig.new()
	config.starting_gold = 1000000
	config.shrine_hp = 1000000000
	var state := GameState.new()
	state.initialize_with_config(map, waves, config, SEED)
	state.register_enemy_data(load("res://resources/enemies/%s.tres" % lineup.enemy))
	for tower_id in TOWER_IDS:
		state.register_tower_data(tower_data(tower_id))
	state.register_wall_data(wall_data())
	return state


static func _place_partners(state: GameState) -> void:
	for partner: Array in SUPPORT_PARTNERS:
		state.place_tower(partner[1], partner[0])


static func _run(state: GameState) -> Dictionary:
	var spawned: Array[SimEnemy] = []
	state.enemy_spawned.connect(func(enemy: SimEnemy) -> void: spawned.append(enemy))
	var processor := TickProcessor.new(state)
	var affected := {}
	var denied_ticks := 0.0
	state.start_wave(1)
	for _tick in MAX_TICKS:
		var tick_result := processor.process_tick()
		for enemy in state.enemies:
			var denied := _denied_share(enemy)
			if denied > 0.0:
				denied_ticks += denied
				affected[enemy] = true
		if tick_result != TickProcessor.TickResult.ONGOING:
			break

	var damage := 0
	for enemy in spawned:
		damage += mini(enemy.total_damage_taken / 1000, enemy.max_hp + enemy.max_shield_hp)
	return {
		"damage": damage,
		"kills": state.enemies_killed,
		"leaked": state.enemies_leaked,
		"denied_s": denied_ticks / TICKS_PER_SECOND,
		"affected": affected.size(),
	}


static func _denied_share(enemy: SimEnemy) -> float:
	## Share of this tick's movement the enemy lost to a defense
	if enemy.is_stunned or enemy.is_breaching:
		return 1.0
	return enemy.slow_amount / 1000.0

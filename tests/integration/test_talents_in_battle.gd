extends GutTest

## Team talents reach a battle through GameState.talents, using the shipped towers and walls.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const TOWER_TILE := Vector2i(2, 2)
const ENEMY_POS := Vector2(2, 3)
const ARCHER_HIT := 15000

## Stat with a combat handler in TalentEffects and a tower of _short_battle that uses it.
## test_talent_handlers.gd checks the rule of each one.
const HANDLED: Array = [
	["high_health_damage_pct", "archer"],
	["kill_haste_pct", "archer"],
	["ramp_haste_pct", "flame"],
	["secondary_hit_damage_pct", "cannon"],
	["kill_charge_pct", "cannon"],
	["status_spread_pct", "frost"],
	["death_burst_pct", "flame"],
]

## Wired stat, the defense that receives it, and the upgrades bought before measuring.
const WIRED: Array = [
	["affinity_pct", "archer", []],
	["damage_pct", "archer", []],
	["hp_pct", "archer", []],
	["hp_pct", "wall", []],
	["bounty_pct", "team", []],
	["shrine_hp_pct", "team", []],
	["upgrade_cost_pct", "team", ["archer_marksman"]],
	["special_pct:slow_duration_ms", "frost", []],
	["special_pct:tar_slow", "wall", ["wall_reactive", "wall_tar"]],
	["special_pct:aura_damage_buff", "support", []],
	["special_pct:stun_on_hit_ms", "wall", ["wall_reactive"]],
	["special_pct:burn_dps", "flame", []],
	["special_add:self_repair", "wall", []],
	["special_add:armor_pen", "archer", []],
	["special_add:crit_chance", "archer", []],
	["special_add:slow_damage_amp", "frost", []],
	["special_add:mark_damage_amp", "support", ["support_tech_relay"]],
	["special_add:stun_chance", "lightning", []],
	["special_add:burn_dps", "cannon", []],
]

## What _short_battle returns with no talents. First pinned on main before talents were
## wired in (commit 0f67585); re-pinned each time the campaign retuned level 5.
const MAIN_SHORT_BATTLE := {
	"shrine": 100, "gold": 2384, "kills": 46, "leaks": 20, "damage": 14241750
}


func _state(talents: BattleTalents = null) -> GameState:
	var state := GameState.new()
	if talents:
		state.talents = talents
	ContentRegistry.register(state)
	state.initialize_with_config(
		TestMap.create(), TestHelpers.create_basic_wave_data(), BalanceConfig.new(), 12345
	)
	state.gold = 100000
	return state


func _enemy(state: GameState, data: EnemyData) -> SimEnemy:
	state.register_enemy_data(data)
	return state.spawn_enemy_at_position(data.id, ENEMY_POS)


func _buy(state: GameState, structure: RefCounted, upgrade_ids: Array) -> void:
	for id: String in upgrade_ids:
		if structure is SimWall:
			assert_true(state.upgrade_wall(structure, id), id)
		else:
			assert_true(state.upgrade_tower(structure, id), id)


## Damage in x1000 that one archer shot deals to an enemy with this Light multiplier.
func _one_shot(talents: BattleTalents, light_taken: int) -> int:
	var state := _state(talents)
	state.place_tower(TOWER_TILE, "archer")
	var enemy := _enemy(state, TestHelpers.create_affinity_enemy_data(light_taken, 1000))
	Combat.process_tower_attacks(state, 100)
	return enemy.total_damage_taken


## Every number a talent may change for one defense, its upgrades, the shrine and a kill.
func _measure(target: String, upgrade_ids: Array, talents: BattleTalents) -> Dictionary:
	var state := _state(talents)
	var structure: RefCounted
	if target == "wall":
		structure = state.place_wall(TOWER_TILE)
	else:
		structure = state.place_tower(TOWER_TILE, "archer" if target == "team" else target)
	var gold_before := state.gold
	_buy(state, structure, upgrade_ids)
	var result := {
		"upgrades_cost": gold_before - state.gold,
		"shrine": state.shrine.max_hp,
		"max_hp": structure.max_hp,
		"special": structure.special.duplicate(true),
	}
	if structure is SimTower:
		result["damage"] = structure.damage
		result["affinity_pct"] = structure.affinity_pct
	var enemy := _enemy(state, TestHelpers.create_basic_enemy_data())
	gold_before = state.gold
	state.remove_enemy(enemy, true)
	result["bounty"] = state.gold - gold_before
	return result


func _short_battle(talents: BattleTalents) -> Dictionary:
	var level := ProgressionManager.campaign_levels()[4]
	var state := GameState.new()
	if talents:
		state.talents = talents
	ContentRegistry.register(state)
	state.initialize_with_config(
		TestMap.create(), CAMPAIGN.waves_for_level(level), CAMPAIGN.for_level(level), 777
	)
	state.gold = 3000
	var plan := [
		["archer", 2, 2],
		["cannon", 4, 1],
		["lightning", 3, 5],
		["frost", 6, 4],
		["flame", 8, 2],
		["support", 5, 2]
	]
	for entry in plan:
		state.place_tower(Vector2i(entry[1], entry[2]), entry[0])
	state.upgrade_tower(state.towers[2], "lightning_arc_pylon")
	state.upgrade_wall(state.place_wall(Vector2i(1, 1)), "wall_reinforced")
	var processor := TickProcessor.new(state)
	for wave in 3:
		processor.run_wave(wave + 1)
	return {
		"shrine": state.shrine.hp,
		"gold": state.gold,
		"kills": state.enemies_killed,
		"leaks": state.enemies_leaked,
		"damage": state.total_damage_dealt,
	}


func test_place_tower_light_loadout_adds_share_scaled_by_enemy_weakness() -> void:
	# Radiance gives the archer half weight: rank 4 is a 20% Light share of each hit.
	var light := BattleTalents.of("light", {"purity_radiance": 4})

	# light_taken, expected extra damage
	for row: Array in [[1000, 3000], [1500, 4500], [500, 1500]]:
		assert_eq(_one_shot(null, row[0]), ARCHER_HIT, "no talents, taken %d" % row[0])
		assert_eq(_one_shot(light, row[0]), ARCHER_HIT + row[1], "Radiance, taken %d" % row[0])


func test_place_tower_affinity_kind_follows_the_side() -> void:
	var light := _state(BattleTalents.of("light", {"righteousness_smite": 1}))
	var dark := _state(BattleTalents.of("dark", {"nightmare_dread": 1}))

	assert_eq(light.place_tower(TOWER_TILE, "archer").affinity_kind, "light")
	assert_eq(dark.place_tower(TOWER_TILE, "archer").affinity_kind, "dark")
	assert_eq(_state().place_tower(TOWER_TILE, "archer").affinity_kind, "")


func test_place_tower_other_side_ranks_do_nothing() -> void:
	var dark_ranks := {
		"nightmare_dread": 5, "infernal_blood_price": 5, "nightmare_hex": 5, "infernal_pact": 5
	}
	var wrong_side := BattleTalents.of("light", dark_ranks)
	var no_side := BattleTalents.of("", dark_ranks)

	for target: String in ["archer", "cannon", "wall", "team"]:
		var plain := _measure(target, [], null)
		assert_eq(_measure(target, [], wrong_side), plain, target + " with the other side")
		assert_eq(_measure(target, [], no_side), plain, target + " with no side")


func test_place_wall_hallowed_stone_raises_health_and_keeps_it_on_upgrade() -> void:
	var state := _state(BattleTalents.of("light", {"purity_hallowed_stone": 5}))

	var wall := state.place_wall(TOWER_TILE)

	assert_eq(wall.max_hp, 150)
	assert_eq(wall.hp, 150)
	_buy(state, wall, ["wall_reinforced"])
	assert_eq(wall.max_hp, 375)
	assert_eq(wall.hp, 375)


func test_place_wall_blood_price_lowers_health() -> void:
	var state := _state(BattleTalents.of("dark", {"infernal_blood_price": 3}))

	var wall := state.place_wall(TOWER_TILE)

	assert_eq(wall.max_hp, 70)
	assert_eq(wall.hp, 70)


func test_initialize_shrine_health_follows_lightwells_grace_and_pact() -> void:
	var light := _state(BattleTalents.of("light", {"purity_lightwells_grace": 5}))
	var dark := _state(BattleTalents.of("dark", {"infernal_pact": 5}))

	assert_eq(_state().shrine.max_hp, 100)
	assert_eq(light.shrine.max_hp, 150)
	assert_eq(light.shrine.hp, 150)
	assert_eq(dark.shrine.max_hp, 75)
	assert_eq(dark.shrine.hp, 75)


func test_remove_enemy_tithe_raises_bounty_and_carries_the_fraction() -> void:
	var state := _state(BattleTalents.of("light", {"righteousness_tithe": 1}))
	var grunt := TestHelpers.create_basic_enemy_data()
	grunt.gold_value = 5
	var paid: Array[int] = []

	for _kill in 4:
		var gold_before := state.gold
		state.remove_enemy(_enemy(state, grunt), true)
		paid.append(state.gold - gold_before)

	assert_eq(paid, [5, 6, 5, 6], "5.5 gold a kill, paid as whole gold without losing any")
	assert_eq(state.total_gold_earned, 22)


func test_upgrade_tower_pact_lowers_tower_and_wall_upgrade_cost() -> void:
	var state := _state(BattleTalents.of("dark", {"infernal_pact": 5}))
	var tower := state.place_tower(TOWER_TILE, "archer")
	var wall := state.place_wall(Vector2i(3, 2))
	state.gold = 111

	assert_false(state.can_upgrade_tower(tower, "archer_marksman"), "150 less 25% is 112")
	state.gold = 112 + 30
	_buy(state, tower, ["archer_marksman"])
	_buy(state, wall, ["wall_reinforced"])

	assert_eq(state.gold, 0)
	assert_eq(tower.total_cost, 80 + 112)
	assert_eq(wall.total_cost, 10 + 30)


func test_place_tower_blood_price_raises_damage_and_keeps_it_on_upgrade() -> void:
	var state := _state(BattleTalents.of("dark", {"infernal_blood_price": 5}))
	var archer := state.place_tower(TOWER_TILE, "archer")
	var flame := state.place_tower(Vector2i(3, 2), "flame")

	assert_eq(archer.damage, 18750, "15 damage plus 25%")
	assert_eq(flame.special.burn_dps, 12500, "burns are the flame tower's damage too")
	_buy(state, archer, ["archer_marksman"])
	assert_eq(archer.damage, 31250, "25 damage plus 25%")


func test_upgrade_tower_clarity_slow_duration_survives_upgrades() -> void:
	var state := _state(BattleTalents.of("light", {"purity_clarity": 5}))
	var frost := state.place_tower(TOWER_TILE, "frost")

	assert_eq(frost.special.slow_duration_ms, 3750, "2.5 s plus 50%")
	_buy(state, frost, ["frost_ice_shard"])
	assert_eq(frost.special.slow_duration_ms, 3000, "2 s plus 50%")
	_buy(state, frost, ["frost_cryo_cannon"])
	assert_eq(frost.special.slow_duration_ms, 3750, "scaled once, not once per upgrade")
	assert_eq(frost.special.slow, 350, "other keys are untouched")


func test_upgrade_tower_hex_armor_pen_survives_upgrades() -> void:
	var state := _state(BattleTalents.of("dark", {"nightmare_hex": 3}))
	var cannon := state.place_tower(TOWER_TILE, "cannon")

	assert_eq(cannon.special.armor_pen, 300)
	_buy(state, cannon, ["cannon_mortar", "cannon_cluster"])
	assert_eq(cannon.special.armor_pen, 300, "added once, not once per upgrade")
	assert_eq(cannon.special.cluster, 4)
	assert_eq(cannon.special.cluster_spread, 2000)


func test_process_tower_attacks_hex_flame_hits_armor_harder() -> void:
	var lost: Array[int] = []
	for talents: BattleTalents in [null, BattleTalents.of("dark", {"nightmare_hex": 5})]:
		var state := _state(talents)
		var flame := state.place_tower(TOWER_TILE, "flame")
		_buy(state, flame, ["flame_focused"])
		var enemy := _enemy(state, TestHelpers.create_armored_enemy_data(500))
		Combat.process_tower_attacks(state, 100)
		lost.append(enemy.max_hp - enemy.hp)

	assert_eq(lost, [12, 18], "25 damage into 50% armor, then into half of it")


func test_upgrade_tower_combined_armor_pen_and_crit_chance_cap_at_1000() -> void:
	var pen := _state(StubTalents.new("flame", {"special_add:armor_pen": 800}))
	var crit := _state(StubTalents.new("archer", {"special_add:crit_chance": 800}))
	var flame := pen.place_tower(TOWER_TILE, "flame")
	var archer := crit.place_tower(TOWER_TILE, "archer")

	_buy(pen, flame, ["flame_focused", "flame_plasma"])
	_buy(crit, archer, ["archer_marksman"])

	assert_eq(flame.special.armor_pen, 1000, "500 shipped plus 800 from talents")
	assert_eq(archer.special.crit_chance, 1000, "500 shipped plus 800 from talents")


func test_process_tower_attacks_armor_pen_against_full_armor_does_not_divide_by_zero() -> void:
	var state := _state(BattleTalents.of("dark", {"nightmare_hex": 5}))
	state.place_tower(TOWER_TILE, "cannon")
	var enemy := _enemy(state, TestHelpers.create_armored_enemy_data(1000))

	Combat.process_tower_attacks(state, 100)

	assert_eq(enemy.hp, enemy.max_hp, "full armor still blocks the hit")


func test_upgrade_tower_beam_leaves_out_stun_and_crit_talents() -> void:
	var dark := _state(BattleTalents.of("dark", {"nightmare_paralysis": 5}))
	var light := _state(
		BattleTalents.of("light", {"righteousness_conviction": 5, "purity_cleansing": 5})
	)
	var stunner := dark.place_tower(TOWER_TILE, "lightning")
	var critter := light.place_tower(TOWER_TILE, "lightning")
	assert_eq(stunner.special.stun_chance, 250, "chain lightning rolls the stun per enemy hit")
	assert_eq(critter.special.crit_chance, 500)

	_buy(dark, stunner, ["lightning_arc_pylon"])
	_buy(light, critter, ["lightning_arc_pylon"])

	assert_false(stunner.special.has("stun_chance"), "a beam would roll it every tick")
	assert_false(critter.special.has("crit_chance"), "beams skip the crit roll")
	assert_eq(critter.special.armor_pen, 500, "armor penetration does work on a beam")
	var tough := TestHelpers.create_basic_enemy_data()
	tough.hp = 100000
	var enemy := _enemy(dark, tough)
	for _tick in 100:
		Combat.process_tower_attacks(dark, 100)
		assert_false(enemy.is_stunned)
	_buy(dark, stunner, ["lightning_capacitor"])
	assert_eq(stunner.special.stun_chance, 250, "the capacitor discharges in single hits")


func test_process_tower_attacks_beam_carries_affinity_fractions_to_the_exact_share() -> void:
	# Smite rank 1 gives lightning a 10% Light share: 0.3 health a tick against 50% resistance.
	var state := _state(BattleTalents.of("light", {"righteousness_smite": 1}))
	var pylon := state.place_tower(TOWER_TILE, "lightning")
	_buy(state, pylon, ["lightning_arc_pylon"])
	var resistant := TestHelpers.create_affinity_enemy_data(500, 1000)
	resistant.hp = 100000
	var enemy := _enemy(state, resistant)

	for _tick in 7:
		Combat.process_tower_attacks(state, 100)

	assert_eq(enemy.max_hp - enemy.hp, 7 * 6 + 2, "6 a tick, plus 2 whole health of 2.1 Light")
	assert_eq(pylon.affinity_carry, 100, "the last 0.1 waits for the next ticks")
	assert_eq(pylon.total_damage_dealt, 7 * 6000 + 2000)
	for _tick in 3:
		Combat.process_tower_attacks(state, 100)
	assert_eq(enemy.max_hp - enemy.hp, 10 * 6 + 3, "ten ticks give exactly 3 Light")
	assert_eq(pylon.affinity_carry, 0)


func test_process_support_auras_support_passes_its_affinity_to_towers_in_range() -> void:
	# Radiance rank 2: 20% on the support tower, 10% on the archer itself.
	var state := _state(BattleTalents.of("light", {"purity_radiance": 2}))
	var archer := state.place_tower(TOWER_TILE, "archer")
	var support := state.place_tower(Vector2i(3, 2), "support")
	var far_archer := state.place_tower(Vector2i(9, 9), "archer")
	var enemy := _enemy(state, TestHelpers.create_basic_enemy_data())

	Combat.process_support_auras(state, 100)
	Combat.process_tower_attacks(state, 100)

	assert_eq(support.affinity_pct, 200)
	assert_eq(archer.aura_affinity_pct, 200)
	assert_eq(far_archer.aura_affinity_pct, 0)
	assert_eq(support.aura_affinity_pct, 0, "a support tower does not buff itself")
	# 15 damage plus the 15% aura is 17.25; 30% of that is Light.
	assert_eq(enemy.total_damage_taken, 17250 + 5175)
	state.destroy_tower(support)
	Combat.process_support_auras(state, 100)
	assert_eq(archer.aura_affinity_pct, 0, "the share ends with the aura")


func test_upgrade_tower_night_terrors_mark_amp_only_appears_on_marking_support() -> void:
	var state := _state(BattleTalents.of("dark", {"nightmare_night_terrors": 4}))
	var banner := state.place_tower(TOWER_TILE, "support")
	var relay := state.place_tower(Vector2i(3, 2), "support")

	_buy(state, banner, ["support_war_banner"])
	_buy(state, relay, ["support_tech_relay"])

	assert_false(banner.special.has("mark_damage_amp"), "War Banner marks nobody")
	assert_eq(relay.special.mark_damage_amp, 150 + 200)


func test_initialize_with_config_keeps_talents_for_a_replay() -> void:
	var talents := BattleTalents.of("light", {"purity_lightwells_grace": 5})
	var state := _state(talents)

	state.initialize_with_config(state.map_data, state.wave_data, state.balance_config, 17)

	assert_same(state.talents, talents)
	assert_eq(state.shrine.max_hp, 150)


func test_run_wave_empty_talents_give_the_same_numbers_as_main() -> void:
	var other_side := {"infernal_blood_price": 5, "infernal_brand": 5}

	assert_eq(_short_battle(null), MAIN_SHORT_BATTLE, "a fresh GameState")
	assert_eq(_short_battle(BattleTalents.new()), MAIN_SHORT_BATTLE, "empty talents")
	assert_eq(_short_battle(BattleTalents.of("light", {})), MAIN_SHORT_BATTLE, "side, no ranks")
	assert_eq(_short_battle(BattleTalents.of("light", other_side)), MAIN_SHORT_BATTLE, "wrong side")


func test_stats_every_table_stat_is_wired_or_has_a_combat_handler() -> void:
	var wired: Array = WIRED.map(func(row: Array) -> String: return row[0])
	var handled: Array = HANDLED.map(func(row: Array) -> String: return row[0])

	for stat in TalentTable.STATS:
		assert_true((stat in wired) != (stat in handled), stat + " is read in exactly one place")


func test_measure_every_wired_stat_changes_its_defense() -> void:
	for row: Array in WIRED:
		var talents := StubTalents.new(row[1], {row[0]: 200})

		var plain := _measure(row[1], row[2], null)
		var talented := _measure(row[1], row[2], talents)

		assert_ne(talented, plain, "%s on %s has no handler" % [row[0], row[1]])


func test_run_wave_every_handled_stat_changes_a_battle_and_zero_changes_nothing() -> void:
	for row: Array in HANDLED:
		var with_stat := _short_battle(StubTalents.new(row[1], {row[0]: 300}))
		var at_zero := _short_battle(StubTalents.new(row[1], {row[0]: 0}))

		assert_ne(with_stat, MAIN_SHORT_BATTLE, "%s on %s has no handler" % [row[0], row[1]])
		assert_eq(at_zero, MAIN_SHORT_BATTLE, "%s at 0 on %s" % [row[0], row[1]])
		# A handled stat acts in the fight and leaves the placed defense as it was.
		var talents := StubTalents.new(row[1], {row[0]: 300})
		assert_eq(_measure(row[1], [], talents), _measure(row[1], [], null), row[0])

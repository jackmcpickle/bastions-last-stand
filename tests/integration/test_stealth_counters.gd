extends GutTest

## What reaches a hidden stealth enemy. No tower aims at one, but a blast aimed at another
## enemy catches it and every Support tower reveals it inside its aura. Shipped towers on
## the 10x10 test map, with enemies that stand still unless a wave moves them.

const TOWER_TILE := Vector2i(2, 2)
const NEAR := Vector2(2, 3)
const TICK_MS := 100
const SUPPORT_TIERS: Array = [
	[],
	["support_war_banner"],
	["support_tech_relay"],
	["support_war_banner", "support_command_post"],
	["support_war_banner", "support_rally_point"],
	["support_tech_relay", "support_scanner"],
	["support_tech_relay", "support_emp_field"],
]


func _state(talents: BattleTalents = null, waves: WaveData = null) -> GameState:
	var state := GameState.new()
	if talents:
		state.talents = talents
	ContentRegistry.register(state)
	if not waves:
		waves = TestHelpers.create_basic_wave_data()
	state.initialize_with_config(TestMap.create(), waves, BalanceConfig.new(), 12345)
	state.gold = 100000
	return state


func _spawn(state: GameState, hp: int, pos: Vector2, hidden := false) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data("dummy_%d_%s" % [hp, hidden])
	data.hp = hp
	if hidden:
		data.special = {"stealth": true}
	state.register_enemy_data(data)
	return state.spawn_enemy_at_position(data.id, pos)


func _tower(state: GameState, id: String, upgrade_ids: Array = []) -> SimTower:
	var tower := state.place_tower(TOWER_TILE, id)
	for upgrade_id: String in upgrade_ids:
		assert_true(state.upgrade_tower(tower, upgrade_id), upgrade_id)
	return tower


func _tick(state: GameState) -> void:
	Combat.process_support_auras(state, TICK_MS)
	Combat.process_tower_attacks(state, TICK_MS)
	Combat.process_enemy_deaths(state)


func _run_until_shots(state: GameState, tower: SimTower, shots: int) -> void:
	for _tick_number in 200:
		if tower.shots_fired >= shots:
			return
		_tick(state)


func _hidden(enemy: SimEnemy) -> bool:
	return not enemy.is_targetable()


# --- Aiming is unchanged ---


func test_process_tower_attacks_only_hidden_enemy_in_range_no_tower_fires() -> void:
	for build: Array in [
		["archer", []],
		["cannon", []],
		["frost", ["frost_blizzard"]],
		["lightning", []],
		["lightning", ["lightning_arc_pylon", "lightning_capacitor"]],
		["flame", ["flame_inferno", "flame_hellfire"]],
	]:
		var state := _state()
		var tower := _tower(state, build[0], build[1])
		var hidden := _spawn(state, 50, NEAR, true)

		for _tick_number in 80:
			_tick(state)

		assert_eq(tower.shots_fired, 0, "%s %s" % build)
		assert_true(_hidden(hidden), "%s %s" % build)
		assert_eq(hidden.hp, 50, "%s %s" % build)


# --- Blasts aimed at a visible enemy ---


func test_process_tower_attacks_cannon_blast_reveals_and_damages_hidden_inside_only() -> void:
	var state := _state()
	var cannon := _tower(state, "cannon")
	var target := _spawn(state, 1000, NEAR)
	var inside := _spawn(state, 1000, Vector2(3, 3), true)
	var outside := _spawn(state, 1000, Vector2(5, 2), true)  # In range, 3.2 from the target

	_run_until_shots(state, cannon, 1)

	assert_eq(target.total_damage_taken, 25000)
	assert_eq(inside.total_damage_taken, 25000, "a splash victim like any other")
	assert_false(_hidden(inside))
	assert_true(_hidden(outside))
	assert_eq(outside.total_damage_taken, 0)


func test_process_tower_attacks_cannon_hidden_enemy_takes_a_secondary_hit() -> void:
	# Verdict raises splash and chain hits but not the aimed one.
	var state := _state(BattleTalents.of("light", {"righteousness_verdict": 4}))
	var cannon := _tower(state, "cannon")
	var hidden := _spawn(state, 1000, Vector2(3, 3), true)  # First in the list
	var target := _spawn(state, 1000, NEAR)

	_run_until_shots(state, cannon, 1)

	assert_eq(target.total_damage_taken, 25000)
	assert_eq(hidden.total_damage_taken, 30000)


func test_process_tower_attacks_frost_area_hit_reveals_slows_and_damages_hidden() -> void:
	for branch: Array in [["frost_blizzard"], ["frost_blizzard", "frost_frostbite"]]:
		var state := _state()
		var frost := _tower(state, "frost", branch)
		_spawn(state, 1000, NEAR)
		var hidden := _spawn(state, 1000, Vector2(3, 3), true)

		_run_until_shots(state, frost, 1)

		assert_false(_hidden(hidden), str(branch))
		assert_eq(hidden.slow_amount, 400, str(branch))
		# Blizzard deals no damage and Frostbite deals 10, as to the target
		assert_eq(hidden.total_damage_taken, frost.damage, str(branch))


func test_process_tower_attacks_capacitor_discharge_reveals_and_damages_hidden() -> void:
	var state := _state(BattleTalents.of("light", {"righteousness_verdict": 4}))
	var tower := _tower(state, "lightning", ["lightning_arc_pylon", "lightning_capacitor"])
	var hidden := _spawn(state, 1000000, Vector2(3, 3), true)  # First in the list
	var visible := _spawn(state, 1000000, NEAR)

	_run_until_shots(state, tower, 1)

	assert_false(_hidden(hidden))
	assert_eq(visible.total_damage_taken, 200000, "the first visible hit is the primary")
	assert_eq(hidden.total_damage_taken, 240000, "a hidden enemy is a secondary hit")


func test_process_tower_attacks_cluster_bomblets_reveal_hidden() -> void:
	var state := _state()
	var cannon := _tower(state, "cannon", ["cannon_mortar", "cannon_cluster"])
	_spawn(state, 100000, NEAR)
	# 2 tiles from the impact, so only a bomblet reaches it
	var hidden := _spawn(state, 100000, Vector2(4, 3), true)

	_run_until_shots(state, cannon, 1)

	assert_false(_hidden(hidden))
	assert_eq(hidden.total_damage_taken, cannon.damage)


func test_tick_processor_barrage_shell_reveals_and_damages_hidden() -> void:
	var state := _state()
	var hidden := _spawn(state, 1000, NEAR, true)
	state.add_delayed_damage(TICK_MS, NEAR + Vector2(0.5, 0), 25000, 2.0)

	TickProcessor.new(state)._process_delayed_damage(TICK_MS)

	assert_false(_hidden(hidden))
	assert_eq(hidden.total_damage_taken, 25000)


func test_ground_fire_pool_reveals_and_damages_hidden() -> void:
	var state := _state()
	var hidden := _spawn(state, 1000, NEAR, true)
	var pool := SimGroundEffect.new(NEAR, 1.5, 10000, 3000)

	pool.process(500, state.enemies)

	assert_false(_hidden(hidden))
	assert_eq(hidden.total_damage_taken, 5000)


func test_process_tower_attacks_chain_lightning_does_not_jump_to_hidden() -> void:
	var state := _state()
	var tower := _tower(state, "lightning")
	var target := _spawn(state, 1000, NEAR)
	var hidden := _spawn(state, 1000, Vector2(3, 3), true)

	_run_until_shots(state, tower, 1)

	assert_gt(target.total_damage_taken, 0)
	assert_true(_hidden(hidden))
	assert_eq(hidden.total_damage_taken, 0)


# --- Support reveal ---


func test_process_support_auras_base_support_reveals_inside_aura_only() -> void:
	var state := _state()
	_tower(state, "support")
	var inside := _spawn(state, 50, NEAR, true)
	var outside := _spawn(state, 50, Vector2(9, 9), true)

	Combat.process_support_auras(state, TICK_MS)

	assert_false(_hidden(inside))
	assert_true(_hidden(outside))


func test_process_support_auras_every_shipped_support_tier_reveals() -> void:
	for path: Array in SUPPORT_TIERS:
		var state := _state()
		var support := _tower(state, "support", path)
		var inside := _spawn(state, 50, NEAR, true)
		var outside := _spawn(state, 50, Vector2(9, 9), true)

		Combat.process_support_auras(state, TICK_MS)

		assert_eq(support.tier, path.size() + 1, str(path))
		assert_false(_hidden(inside), str(path))
		assert_true(_hidden(outside), str(path))


func test_process_tower_attacks_archer_kills_enemy_once_support_reveals_it() -> void:
	var state := _state()
	state.place_tower(Vector2i(3, 3), "support")
	var archer := _tower(state, "archer")
	var stealth := state.spawn_enemy_at_position("stealth", NEAR)

	for _tick_number in 100:
		_tick(state)

	assert_gt(archer.shots_fired, 0)
	assert_true(stealth.is_dead())
	assert_eq(archer.kills, 1)


# --- Small battles ---


## One wave that alternates grunts and stealth enemies from one spawn point.
func _mixed_wave() -> WaveData:
	var wave := SingleWaveData.new()
	wave.wave_number = 1
	wave.spawn_interval_ms = 700
	var spawns: Array[WaveSpawnData] = []
	for i in 12:
		var spawn := WaveSpawnData.new()
		spawn.enemy_id = "stealth" if i % 2 else "grunt"
		spawn.count = 1
		spawn.spawn_point_index = 0
		spawns.append(spawn)
	wave.spawns = spawns
	var data := WaveData.new()
	data.waves = [wave]
	return data


func _stealth_kills(plan: Array) -> int:
	var state := _state(null, _mixed_wave())
	for entry: Array in plan:
		state.place_tower(entry[1], entry[0])
	var killed := [0]
	state.enemy_killed.connect(
		func(enemy: SimEnemy, _gold: int) -> void:
			if enemy.id == "stealth":
				killed[0] += 1
	)
	TickProcessor.new(state).run_wave(1)
	return killed[0]


func test_run_wave_cannon_and_archer_kill_stealth_enemies() -> void:
	var kills := _stealth_kills([["cannon", Vector2i(1, 2)], ["archer", Vector2i(3, 1)]])

	assert_gt(kills, 0)


func test_run_wave_support_lets_an_archer_kill_stealth_enemies() -> void:
	var alone := _stealth_kills([["archer", Vector2i(3, 1)]])
	var supported := _stealth_kills([["archer", Vector2i(3, 1)], ["support", Vector2i(1, 1)]])

	assert_eq(alone, 0, "an archer alone never sees one")
	assert_gt(supported, 0)

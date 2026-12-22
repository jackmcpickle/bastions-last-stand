extends GutTest

## Each omen's power and threat, read from OmenTable so tuning a number breaks nothing.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")


## A 20x20 test battle with an omen already in force and every shipped enemy and tower.
func _state(id := "") -> GameState:
	var state := TestHelpers.create_test_game_state()
	ContentRegistry.register(state)
	state.gold = 100000
	if id:
		OmenEffects.grant(state, id)
	return state


func _stat(id: String, half: String, stat: String) -> int:
	return OmenTable.OMENS[id][half][stat]


## An enemy of 1000 health standing still at `at`.
func _dummy(state: GameState, at: Vector2, id := "grunt", hp := 1000) -> SimEnemy:
	var enemy := state.spawn_enemy_at_position(id, at)
	enemy.speed = 0
	enemy.max_hp = hp
	enemy.hp = hp
	return enemy


func _group(id: String, count: int) -> WaveSpawnData:
	var group := WaveSpawnData.new()
	group.enemy_id = id
	group.count = count
	return group


func _wave(groups: Array[WaveSpawnData]) -> SingleWaveData:
	var wave := SingleWaveData.new()
	wave.wave_number = 1
	wave.spawn_interval_ms = 1000
	wave.spawns = groups
	return wave


func test_storm_pact_lightning_hits_two_more_targets() -> void:
	var hits := {}
	for id in ["", "storm_pact"]:
		var state := _state(id)
		var tower := state.place_tower(Vector2i(5, 5), "lightning")
		for i in 12:
			_dummy(state, Vector2(6 + i * 0.1, 6))
		hits[id] = tower.attack(state.enemies[0], state.enemies).size()

	assert_eq(hits["storm_pact"], hits[""] + _stat("storm_pact", "power", "chain_add"))


func test_storm_pact_adds_flyers_only_and_leaves_the_authored_wave_alone() -> void:
	var state := _state("storm_pact")
	var authored := _wave([_group("flyer", 10), _group("grunt", 10)])
	state.wave_data.waves = [authored]
	var more := 10 * _stat("storm_pact", "threat", "flyer_count_pct") / 1000

	state.start_wave(1)

	assert_eq(state.spawn_queue.size(), 20 + more)
	assert_eq(OmenEffects.wave(state, 1).spawns[0].count, 10 + more)
	assert_eq(OmenEffects.wave(state, 1).spawns[1].count, 10)
	assert_eq(authored.spawns[0].count, 10)
	assert_eq(authored.spawn_interval_ms, 1000)


func test_glass_bastion_raises_standing_and_new_towers_alike() -> void:
	for id in ["cannon", "flame", "frost"]:
		var state := _state()
		var early := state.place_tower(Vector2i(5, 5), id)
		var plain := early.damage
		OmenEffects.grant(state, "glass_bastion")
		var late := state.place_tower(Vector2i(8, 5), id)
		var pct := _stat("glass_bastion", "power", "damage_pct")

		assert_eq(early.damage, plain * (1000 + pct) / 1000, id)
		assert_eq(late.damage, early.damage, id)
		assert_eq(late.special, early.special, id)
		var upgrade: TowerUpgradeData = early.data.upgrades[0]
		early.apply_upgrade(upgrade)
		late.apply_upgrade(upgrade)
		assert_eq(late.damage, early.damage, id + " upgraded")
		assert_eq(late.special, early.special, id + " upgraded")


func test_glass_bastion_raises_burns_with_talents() -> void:
	var state := _state()
	state.talents = BattleTalents.of("dark", {"infernal_brand": 3, "infernal_furnace": 3})
	var early := state.place_tower(Vector2i(5, 5), "flame")
	var plain: int = early.special.burn_dps
	OmenEffects.grant(state, "glass_bastion")
	var late := state.place_tower(Vector2i(8, 5), "flame")

	assert_gt(early.special.burn_dps, plain)
	assert_eq(late.special, early.special)
	assert_eq(late.damage, early.damage)


func test_glass_bastion_leaks_grow_by_exactly_what_the_card_says() -> void:
	# The card also raises health, which must not make a leak hurt more on top.
	var pct := _stat("glass_bastion", "threat", "leak_pct")
	for id: String in ["grunt", "tank", "iron_colossus"]:
		var lost := {}
		for omen: String in ["", "glass_bastion"]:
			var state := _state(omen)
			state.shrine.max_hp = 100000
			state.shrine.hp = 100000
			var enemy := state.spawn_enemy_at_position(id, Vector2(5, 5))
			enemy.path_index = enemy.path.size()
			Combat.process_enemy_leaks(state)
			lost[omen] = 100000 - state.shrine.hp
		assert_gt(int(lost[""]), 0, id)
		assert_eq(lost["glass_bastion"], lost[""] * (1000 + pct) / 1000, id)


func test_unpaid_enemies_stay_unpaid_when_they_split_or_are_revived() -> void:
	for paid: bool in [true, false]:
		var state := _state()
		var splitter := _dummy(state, Vector2(5, 5), "splitter")
		var grunt := _dummy(state, Vector2(8, 8))
		if not paid:
			splitter.gold_value = 0
			grunt.gold_value = 0
		splitter.hp = 0
		grunt.hp = 0
		Combat.process_enemy_deaths(state)
		var minis := state.enemies.filter(func(e: SimEnemy) -> bool: return e.id == "mini")
		assert_gt(minis.size(), 0)
		for mini: SimEnemy in minis:
			assert_eq(mini.gold_value > 0, paid, "mini")
		state.enemies.clear()
		state.dead_enemies = state.dead_enemies.filter(
			func(dead: Dictionary) -> bool: return dead.id == "grunt"
		)
		var necromancer := _dummy(state, Vector2(8, 8), "necromancer")
		EnemyAbilities._resurrect_nearby_dead(necromancer, state)
		var revived := state.enemies.filter(func(e: SimEnemy) -> bool: return e.id == "grunt")
		assert_eq(revived.size(), 1)
		assert_eq(revived[0].gold_value > 0, paid, "revived")


func test_blood_moon_raises_health_of_every_spawn() -> void:
	var plain := _state()
	var state := _state("blood_moon")
	for id in ["grunt", "swarm_queen", "mini"]:
		var base := plain.spawn_enemy_at_position(id, Vector2(5, 5)).max_hp
		var enemy := state.spawn_enemy_at_position(id, Vector2(5, 5))
		var pct := _stat("blood_moon", "threat", "enemy_hp_pct")

		assert_eq(enemy.max_hp, base * (1000 + pct) / 1000, id)
		assert_eq(enemy.hp, enemy.max_hp, id)


func test_blood_moon_explosion_hurts_neighbours_only() -> void:
	var state := _state("blood_moon")
	var dead := _dummy(state, Vector2(5, 5))
	var near := _dummy(state, Vector2(6, 5))
	var far := _dummy(state, Vector2(8, 5))
	dead.hp = 0

	Combat.process_enemy_deaths(state)

	assert_eq(near.hp, 1000 - _stat("blood_moon", "power", "death_burst_pct"))
	assert_eq(far.hp, 1000)
	assert_eq(state.enemies.size(), 2)


func test_blood_moon_chain_reaction_ends_with_splitters_and_counts_each_once() -> void:
	var state := _state("blood_moon")
	for i in 30:
		_dummy(state, Vector2(5 + i * 0.1, 5), "splitter", 1000).hp = 1
	state.enemies[0].hp = 0
	watch_signals(state)

	Combat.process_enemy_deaths(state)

	assert_signal_emit_count(state, "enemy_killed", 30)
	assert_eq(state.enemies_killed, 30)
	# The minis appear after the blasts, unhurt
	assert_eq(state.enemies.size(), 30 * state.get_enemy_data("splitter").special.split_count)
	for mini_enemy in state.enemies:
		assert_eq(mini_enemy.hp, mini_enemy.max_hp)


func test_blood_moon_victim_at_the_shrine_does_not_also_leak() -> void:
	var state := _state("blood_moon")
	_dummy(state, Vector2(5, 5)).hp = 0
	var victim := _dummy(state, Vector2(5, 5))
	victim.hp = 1
	victim.path_index = victim.path.size()

	Combat.process_enemy_deaths(state)
	Combat.process_enemy_leaks(state)

	assert_eq(state.enemies_killed, 2)
	assert_eq(state.enemies_leaked, 0)


func test_war_drums_towers_fire_faster_even_at_the_tick_size() -> void:
	var shots := {}
	for id in ["", "war_drums"]:
		var state := _state(id)
		var tower := state.place_tower(Vector2i(5, 5), "flame")
		_dummy(state, Vector2(6, 5), "grunt", 100000000)
		for tick in 1000:
			Combat.process_tower_attacks(state, 100)
		shots[id] = tower.shots_fired

	var pct := _stat("war_drums", "power", "haste_pct")
	assert_almost_eq(shots["war_drums"], shots[""] * (1000 + pct) / 1000, 2)


func test_war_drums_beams_and_capacitors_gain_too() -> void:
	for branch in ["lightning_arc_pylon", "lightning_capacitor"]:
		var dealt := {}
		for id in ["", "war_drums"]:
			var state := _state(id)
			var tower := state.place_tower(Vector2i(5, 5), "lightning")
			for upgrade in tower.data.upgrades:
				if upgrade.id in ["lightning_arc_pylon", branch]:
					tower.apply_upgrade(upgrade)
			_dummy(state, Vector2(6, 5), "grunt", 100000000)
			for tick in 1000:
				Combat.process_tower_attacks(state, 100)
			dealt[id] = state.total_damage_dealt
		assert_gt(float(dealt["war_drums"]), float(dealt[""]), branch)


func test_war_drums_speeds_a_capacitor_up_by_what_the_card_says() -> void:
	var state := _state("war_drums")
	var tower := state.place_tower(Vector2i(5, 5), "lightning")
	for upgrade in tower.data.upgrades:
		if upgrade.id in ["lightning_arc_pylon", "lightning_capacitor"]:
			tower.apply_upgrade(upgrade)
	_dummy(state, Vector2(6, 5), "grunt", 100000000)
	var before := tower.shots_fired
	var ticks := 6000

	for tick in ticks:
		Combat.process_tower_attacks(state, 100)

	var charged := BattleTalents.scaled(ticks * 100, _stat("war_drums", "power", "haste_pct"))
	assert_eq(tower.shots_fired - before, charged / int(tower.special.charge_ms))


func test_war_drums_adds_ground_enemies_at_the_same_total_time() -> void:
	var state := _state("war_drums")
	state.wave_data.waves = [
		_wave([_group("grunt", 20), _group("flyer", 10), _group("swarm_queen", 1)])
	]
	var more := 20 * _stat("war_drums", "threat", "ground_count_pct") / 1000

	var raised := OmenEffects.wave(state, 1)

	assert_eq(raised.spawns.map(func(g: WaveSpawnData) -> int: return g.count), [20 + more, 10, 1])
	assert_almost_eq(raised.spawn_interval_ms * raised.get_total_enemy_count(), 31000, 31 + more)


func test_reapers_toll_kills_at_the_threshold_only() -> void:
	var state := _state("reapers_toll")
	var mark := _stat("reapers_toll", "power", "execute_pct")
	var above := _dummy(state, Vector2(5, 5))
	var at := _dummy(state, Vector2(6, 5))
	for enemy: SimEnemy in [above, at]:
		enemy.shield_hp = 0

	above.take_damage((1000 - mark - 1) * 1000)
	at.take_damage((1000 - mark) * 1000)

	assert_eq(above.hp, mark + 1)
	assert_true(at.is_dead())


func test_reapers_toll_gives_every_enemy_a_shield() -> void:
	var state := _state("reapers_toll")
	var pct := _stat("reapers_toll", "threat", "shield_pct")
	for id in ["grunt", "tank", "shielded"]:
		var enemy := state.spawn_enemy_at_position(id, Vector2(5, 5))
		var own: int = enemy.data.special.get("shield_hp", 0)

		assert_eq(enemy.shield_hp, own + enemy.max_hp * pct / 1000, id)
		assert_eq(enemy.max_shield_hp, enemy.shield_hp, id)


func test_black_frost_amplifies_hits_and_burns_only_while_slowed() -> void:
	var state := _state("black_frost")
	var pct := _stat("black_frost", "power", "slowed_damage_pct")
	var warm := _dummy(state, Vector2(5, 5))
	var cold := _dummy(state, Vector2(8, 5))
	cold.apply_slow(400, 60000)

	for enemy: SimEnemy in [warm, cold]:
		enemy.take_damage(100000)
	assert_eq(warm.hp, 900)
	assert_eq(cold.hp, 900 - pct / 10)

	for enemy: SimEnemy in [warm, cold]:
		enemy.hp = 1000
		enemy.apply_burn(10000, 10000)
		for tick in 100:
			enemy.process_status_effects(100)
	assert_eq(warm.hp, 900)
	assert_eq(cold.hp, 900 - pct / 10)


func test_black_frost_raises_every_nth_once_for_no_gold() -> void:
	var state := _state("black_frost")
	var every := _stat("black_frost", "threat", "rise_every")
	for i in every:
		_dummy(state, Vector2(5, 5)).hp = 0

	Combat.process_enemy_deaths(state)

	assert_eq(state.enemies.size(), 1)
	var risen := state.enemies[0]
	assert_eq(risen.hp, risen.max_hp / 2)
	assert_eq(state.dead_enemies.size(), every - 1, "a risen enemy leaves no body")
	var gold := state.gold
	risen.hp = 0
	Combat.process_enemy_deaths(state)
	assert_eq(state.enemies.size(), 0)
	assert_eq(state.gold, gold)
	assert_eq(state.omens.fallen, every, "its second death does not count")


func test_black_frost_never_raises_bosses_or_minis() -> void:
	var state := _state("black_frost")
	for i in 20:
		_dummy(state, Vector2(5, 5), "mini").hp = 0
		_dummy(state, Vector2(5, 5), "swarm_queen").hp = 0

	Combat.process_enemy_deaths(state)

	assert_eq(state.enemies.size(), 0)


func test_every_omen_plays_a_level_to_the_end_repeatably() -> void:
	for id: String in OmenTable.OMENS:
		var talents := CampaignHarness.skilled_talents("dark", 7)

		var first := CampaignHarness.play_id("planner", 7, 12345, talents, id)
		var second := CampaignHarness.play_id("planner", 7, 12345, talents, id)

		assert_eq(first.omens, [id] as Array[String], id)
		assert_eq(second, first, id)


func test_text_names_every_power_and_threat() -> void:
	for id: String in OmenTable.OMENS:
		for words in [OmenText.title(id), OmenText.power(id), OmenText.threat(id)]:
			assert_ne(words, "", id)
			assert_false("{" in words, words)
		assert_not_null(OmenArt.texture(id), id)


func test_text_fits_the_card_in_both_layouts_and_the_badge_note() -> void:
	var font := ThemeDB.fallback_font
	var card := OmenPicker.CARD.size.x - OmenCard.TEXT_LEFT - OmenCard.LABEL_WIDTH - 16
	for id: String in OmenTable.OMENS:
		for px in [18, 21]:
			var power := OmenText.power(id)
			assert_lte(font.get_string_size(power, 0, -1, px).x, card, "one line: " + power)
			var threat := font.get_multiline_string_size(OmenText.threat(id), 0, card, px)
			assert_lte(threat.y, OmenCard.LINES * font.get_height(px) + 1, id)
		var note := OmenBadges.NOTE.x - 32
		var tall := 0.0
		for words in ["Power: " + OmenText.power(id), "Threat: " + OmenText.threat(id)]:
			tall += font.get_multiline_string_size(words, 0, note, 16).y
		assert_lte(tall, 5 * font.get_height(16) + 1, id)

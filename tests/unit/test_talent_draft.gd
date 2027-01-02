extends GutTest

## The talents Endless play teaches: one every five waves, learned in full, until the player
## knows every talent of their side.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")


func _endless(side := "light", offer_seed := 7) -> GameState:
	var state := CampaignHarness.new_state(0, offer_seed, BattleTalents.of(side, {}))
	state.gold = 100000
	return state


func _learn(state: GameState, id: String) -> void:
	state.talents.ranks[id] = TalentDraft.FULL_RANK
	for structure: RefCounted in state.towers + state.walls:
		structure.learn(state.talents)


## Everything about a tower or wall that talents, omens and upgrades can change
func _stats(structure: RefCounted) -> Dictionary:
	var stats := {"special": structure.special, "max_hp": structure.max_hp, "tier": structure.tier}
	if structure is SimTower:
		(
			stats
			. merge(
				{
					"damage": structure.damage,
					"speed": structure.attack_speed_ms,
					"range": structure.range_tiles,
					"aoe": structure.aoe_radius,
					"affinity": [structure.affinity_kind, structure.affinity_pct],
					"mods": structure._mods,
				}
			)
		)
	return stats


func test_a_talent_is_offered_every_five_waves_until_every_one_is_known() -> void:
	for side: String in TalentTable.SIDES:
		var state := _endless(side)
		var offered: Array[int] = []
		for cleared in range(1, 81):
			state.current_wave = cleared
			var cards := state.draft.offer(state)
			assert_eq(state.draft.due(state), not cards.is_empty(), "wave %d" % cleared)
			if cards.is_empty():
				continue
			offered.append(cleared)
			assert_between(cards.size(), 1, TalentDraft.CARDS)
			assert_true(state.draft.take(state, cards[-1]))
			assert_eq(state.draft.offer(state).size(), 0, "answered")

		var all := TalentTree.PATHS.keys().filter(
			func(id: String) -> bool: return Talents.side_of(id) == side
		)
		assert_eq(offered, range(5, 61, 5), side)
		assert_eq(state.draft.taken.size(), all.size())
		for id: String in all:
			assert_eq(state.talents.ranks[id], TalentTable.COSTS.size(), id)


func test_every_card_follows_a_talent_already_known_on_the_players_side() -> void:
	for offer_seed in 20:
		var state := _endless(TalentTable.SIDES[offer_seed % 2], offer_seed)
		for cleared in range(5, 61, 5):
			state.current_wave = cleared
			var cards := state.draft.offer(state)
			for id in cards:
				var before := TalentTree.previous(id)
				assert_eq(Talents.side_of(id), state.talents.side)
				assert_eq(cards.count(id), 1)
				assert_does_not_have(state.draft.taken, id)
				assert_true(before == "" or before in state.draft.taken, id)
			state.draft.take(state, cards[offer_seed % cards.size()])


func test_cards_repeat_for_a_seed_and_differ_between_seeds() -> void:
	var seen := {}
	for offer_seed in 20:
		var cards: Array = []
		for attempt in 2:
			var state := _endless("dark", offer_seed)
			for id: String in ["nightmare_dread", "infernal_brand"]:
				_learn(state, id)
			state.current_wave = 15
			cards.append(state.draft.offer(state))
			assert_eq(state.draft.offer(state), cards[-1], "asking again changes nothing")
			assert_eq(state.rng.get_call_count(), 0, "the fight's random stream is untouched")
		assert_eq(cards[0], cards[1])
		seen[cards[0]] = true
	assert_gt(seen.size(), 3)


func test_the_next_wave_waits_for_the_choice_however_it_would_start() -> void:
	var state := _endless()
	state.current_wave = 5
	state.break_ms = 100
	RoundBreak.tick(state, 1000)
	assert_eq(state.current_wave, 5, "the break holds")
	assert_false(state.start_wave(6))
	assert_false(state.draft.take(state, "purity_benediction"), "not on offer")

	assert_true(state.draft.take(state, "righteousness_smite"))
	assert_true(state.start_wave(6))


func test_no_wave_is_called_early_past_a_choice_of_talents() -> void:
	for wave: int in [5, 65]:
		var state := _endless()
		for id: String in TalentTree.PATHS:
			if wave == 65 and Talents.side_of(id) == "light":
				_learn(state, id)
		state.current_wave = wave - 1
		assert_true(state.start_wave(wave))
		state.process_spawns(10000000)
		assert_eq(EarlyCall.can_call(state), wave == 65, "none is left to learn by wave 65")


func test_talents_and_omens_never_come_up_together() -> void:
	var state := CampaignHarness.new_state(
		0, 3, BattleTalents.of("light", {}), CampaignHarness.RANDOM_OMENS
	)
	for cleared in range(1, 61):
		state.current_wave = cleared
		assert_false(state.omens.due(state) and state.draft.due(state), "wave %d" % cleared)


func test_the_campaign_teaches_nothing_during_a_battle() -> void:
	for number in range(1, 11):
		var draft := CAMPAIGN.draft_for(CampaignHarness.level(number), 7)
		assert_eq(draft.every, 0, "level %d" % number)


## For every defense, upgrade path and talent: learning last gives what building last would.
func test_what_stands_gets_what_a_later_one_would_have() -> void:
	var tile := Vector2i(3, 9)
	for id: String in TalentTree.PATHS:
		var side := Talents.side_of(id)
		for key: String in BattleScreen.KIT:
			for path in 2:
				var stands: Array = []
				for learn_first: bool in [true, false]:
					var state := _endless(side)
					if learn_first:
						_learn(state, id)
					var built := Purchases.build(state, tile, key)
					for tier in 2:
						var option: Resource = built.get_available_upgrades()[path]
						if built is SimTower:
							state.upgrade_tower(built, option.id)
						else:
							state.upgrade_wall(built, option.id)
					if not learn_first:
						_learn(state, id)
					assert_eq(built.hp, built.max_hp, "%s stays whole" % key)
					stands.append(_stats(built))
				assert_eq(stands[1], stands[0], "%s on %s, path %d" % [id, key, path])


func test_learning_again_never_adds_the_same_talent_twice() -> void:
	var state := _endless("dark")
	var tower := state.place_tower(Vector2i(3, 9), "flame")
	_learn(state, "infernal_brand")
	_learn(state, "infernal_conflagration")
	var once := _stats(tower)

	tower.learn(state.talents)

	assert_eq(_stats(tower), once)


func test_an_omen_taken_before_or_after_a_talent_counts_once() -> void:
	var stands: Array = []
	for omen_first: bool in [true, false]:
		var state := _endless("dark")
		var tower := state.place_tower(Vector2i(3, 9), "flame")
		if omen_first:
			OmenEffects.grant(state, "glass_bastion")
		_learn(state, "infernal_blood_price")
		if not omen_first:
			OmenEffects.grant(state, "glass_bastion")
		stands.append(_stats(tower))
	assert_eq(stands[0].special, stands[1].special)
	assert_almost_eq(stands[0].damage, stands[1].damage, 2, "up to rounding")


func test_hurt_defenses_and_the_castle_keep_their_share_of_health() -> void:
	var state := _endless()
	var wall := state.place_wall(Vector2i(3, 9))
	wall.hp = wall.max_hp / 2
	state.shrine.hp = state.shrine.max_hp / 2
	var castle := state.shrine.max_hp
	state.current_wave = 5
	assert_true(state.draft.take(state, "purity_lightwells_grace"))
	assert_eq([state.shrine.max_hp, state.shrine.hp], [castle * 3 / 2, ceili(castle * 3 / 4.0)])

	_learn(state, "purity_hallowed_stone")
	assert_eq([wall.max_hp, wall.hp], [150, 75])


func test_a_talent_that_costs_health_never_fells_what_stands() -> void:
	var state := _endless("dark")
	var wall := state.place_wall(Vector2i(3, 9))
	wall.hp = 1
	state.shrine.hp = 1

	_learn(state, "infernal_blood_price")
	state.shrine.resize(10)

	assert_eq([wall.hp, state.shrine.hp], [1, 1])


func test_a_new_attempt_forgets_what_was_learned() -> void:
	var state := _endless()
	var castle := state.shrine.max_hp
	state.current_wave = 5
	state.draft.take(state, "purity_lightwells_grace")

	state.initialize_with_config(state.map_data, state.wave_data, state.balance_config, 1)

	assert_eq(state.talents.ranks, {})
	assert_eq(state.shrine.max_hp, castle)
	state.current_wave = 5
	assert_eq(state.draft.offer(state).size(), 2)

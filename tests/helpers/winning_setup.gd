class_name WinningSetup
extends RefCounted

## Replays the builds saved in tests/fixtures/winning_setups, which won each campaign level
## with 3 stars in the real game.

const FOLDER := "res://tests/fixtures/winning_setups"


## The saved setup of campaign level `number`.
static func read(number: int) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("%s/level_%02d.json" % [FOLDER, number]))


## Plays a setup wave by wave with the battle's own combat seed. Returns won, shrine,
## shrine_max, leaks, kills, gold_after_building, and refused: each purchase the game did not
## allow, as [round, what, x, y].
static func replay(setup: Dictionary) -> Dictionary:
	var ranks := {}
	for id: String in setup.talents:
		ranks[id] = int(setup.talents[id])
	var state := CampaignHarness.new_state(
		int(setup.level), CampaignHarness.SEED, BattleTalents.of(setup.side, ranks)
	)
	var processor := TickProcessor.new(state)
	var offers := CampaignHarness.CAMPAIGN.OMEN_ROUNDS
	var refused := []
	var gold: Array[int] = []
	var won := true
	for index: int in setup.rounds.size():
		var offer := offers.find(index)
		if offer >= 0 and offer < setup.omens.size():
			OmenEffects.grant(state, setup.omens[offer])
		for step: Array in setup.rounds[index]:
			if not _buy(state, step[0], Vector2i(step[1], step[2])):
				refused.append([index + 1] + step)
		gold.append(state.gold)
		won = processor.run_wave(index + 1).success
		if not won:
			break
	return {
		"won": won,
		"shrine": state.shrine.hp,
		"shrine_max": state.shrine.max_hp,
		"leaks": state.enemies_leaked,
		"kills": state.enemies_killed,
		"gold_after_building": gold,
		"refused": refused,
	}


static func _buy(state: GameState, what: String, at: Vector2i) -> bool:
	if what == "wall":
		return state.place_wall(at) != null
	if state.tower_registry.has(what):
		return state.place_tower(at, what) != null
	var standing := state.structure_at(at)
	if standing == null:
		return false
	if what == "repair":
		return Economy.repair(standing, state)
	return state.upgrade_tower(standing, what)

class_name TalentDraft
extends RefCounted

## Talents learned during a battle without a last wave. Every few rounds the player chooses
## one of a few talents of their side and learns it in full, until none is left. A new object
## offers nothing, as in the campaign, whose talents are bought between battles.
##
## The order is the talent tree's: a talent comes up once the one before it is known. Like
## omens, cards come from a random stream of their own, so the same seed always offers the
## same cards for the same choices.

const CARDS := 3
const FULL_RANK := 5

## Rounds between two choices, or 0 for none
var every := 0
var taken: Array[String] = []
var _seed := 0
## The last round whose offer was answered
var _answered := 0


static func each(rounds: int, offer_seed: int) -> TalentDraft:
	var draft := TalentDraft.new()
	draft.every = rounds
	draft._seed = offer_seed
	return draft


## Forgets everything learned, for a fresh attempt with the same offers.
func reset(talents: BattleTalents) -> void:
	for id in taken:
		talents.ranks.erase(id)
	taken.clear()
	_answered = 0


## Whether clearing the current round brings a choice that has not been answered.
func due(state: GameState) -> bool:
	var cleared := state.current_wave
	if every <= 0 or cleared <= _answered or cleared % every != 0:
		return false
	return not _open(state.talents).is_empty()


## The cards to choose from now, or none while no choice is due. Asking again gives the
## same cards until one is taken.
func offer(state: GameState) -> Array[String]:
	var cards: Array[String] = []
	if state.wave_in_progress or state.is_game_over() or not due(state):
		return cards
	cards = _open(state.talents)
	RandomManager.new(_seed).create_child(state.current_wave).shuffle(cards)
	return cards.slice(0, CARDS)


## Learns one of the cards on offer. What already stands, the castle included, gets it as
## well. Returns false, and changes nothing, for any other id.
func take(state: GameState, id: String) -> bool:
	if id not in offer(state):
		return false
	taken.append(id)
	_answered = state.current_wave
	state.talents.ranks[id] = FULL_RANK
	for structure: RefCounted in state.towers + state.walls:
		structure.learn(state.talents)
	var full := state.balance_config.shrine_hp
	state.shrine.resize(state.talents.team_scaled(full, "shrine_hp_pct"))
	return true


## The talents of the side that can be learned next.
static func _open(talents: BattleTalents) -> Array[String]:
	var open: Array[String] = []
	for id: String in TalentTree.PATHS:
		if Talents.side_of(id) != talents.side or talents.ranks.get(id, 0) >= FULL_RANK:
			continue
		var before := TalentTree.previous(id)
		if before == "" or talents.ranks.get(before, 0) > 0:
			open.append(id)
	return open

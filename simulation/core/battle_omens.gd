class_name BattleOmens
extends RefCounted

## The omens of one battle: when they are offered, which cards come up and which were
## taken. A new object offers nothing and changes nothing, as on the first levels.
##
## Cards come from a random stream of their own. Drawing them never moves a combat roll,
## and the same seed always offers the same cards for the same choices.

const CARDS := 3

## Omens offered once each of these rounds is cleared
var rounds: Array[int] = []
## With a cycle the same rounds of every `cycle` count, for battles without a last wave
var cycle := 0
var taken: Array[String] = []
## Enemies slain that count toward rise_every
var fallen := 0
var _seed := 0
## The last round whose offer was answered
var _answered := 0


static func after_rounds(p_rounds: Array[int], offer_seed: int, p_cycle := 0) -> BattleOmens:
	var omens := BattleOmens.new()
	omens.cycle = p_cycle
	omens.rounds = p_rounds.duplicate()
	omens._seed = offer_seed
	return omens


## Forgets everything taken, for a fresh attempt with the same offers.
func reset() -> void:
	taken.clear()
	fallen = 0
	_answered = 0


## The cards to choose from now, or none while no choice is due. Asking again gives the
## same cards until one is taken.
func offer(state: GameState) -> Array[String]:
	var cards: Array[String] = []
	if state.wave_in_progress or state.is_game_over() or not _is_due(state.current_wave):
		return cards
	if state.current_wave >= state.wave_data.get_total_waves():
		return cards
	cards = _left(state)
	RandomManager.new(_seed).create_child(state.current_wave).shuffle(cards)
	return cards.slice(0, CARDS)


## Whether clearing the current round brings a choice that has not been answered.
func due(state: GameState) -> bool:
	return _is_due(state.current_wave) and not _left(state).is_empty()


func _is_due(cleared: int) -> bool:
	return cleared > _answered and (cleared % cycle if cycle > 0 else cleared) in rounds


## The omens that could still come up.
func _left(state: GameState) -> Array[String]:
	var left: Array[String] = []
	for id: String in OmenTable.OMENS:
		if id not in taken and OmenEffects.matters(state, id):
			left.append(id)
	return left


## Records `id` as the answer to the offer after round `cleared`. Players go through
## OmenEffects.take, which also changes the towers already standing.
func add(id: String, cleared: int) -> void:
	taken.append(id)
	_answered = cleared


## Sum of one power or threat stat over the omens taken, or 0.
func value(stat: String) -> int:
	var total := 0
	for id in taken:
		var omen: Dictionary = OmenTable.OMENS[id]
		total += omen.power.get(stat, 0) + omen.threat.get(stat, 0)
	return total


## Stat -> value over every power taken, for a tower that is being placed.
func power() -> Dictionary:
	var sums := {}
	for id in taken:
		var own: Dictionary = OmenTable.OMENS[id].power
		for stat: String in own:
			sums[stat] = sums.get(stat, 0) + own[stat]
	return sums

class_name LessonProgress
extends RefCounted

## Leads the player through the cards of a lesson. It only reads the battle to see whether a
## card's goal is met, apart from the gold it gives, so the screen can ask it after every
## change.
##
## The cards of a round come before its wave, which cannot start until they are done. A player
## who has spent everything gets enough for the card's goal, so nobody gets stuck.

## What a round without a card of its own says while it is fought
const WATCH := {
	"title": "Hold the line",
	"say": "Watch who gets furthest. You can keep building, upgrading and selling while you fight."
}
const READY := {
	"title": "Ready",
	"say": "Press Start wave when you are. You can build, upgrade and sell now and during the wave."
}
## Takes the place of a detour card's words while the player has closed every road
const SEALED := {
	"title": "Leave one way open",
	"say":
	(
		"Every way is closed, so enemies would break through your defenses. Tap a wall or tower in"
		+ " the pass above the bridge and press Sell. Keep the bridge itself closed."
	)
}

## The round whose cards these are, counted from 1
var round_number := 0
## Gold given since the current card came up, for the card to mention
var gift := 0
var _state: GameState
var _rounds: Array
var _card := 0
var _inspected := false
## Upgrades on the board when the current card came up
var _upgrades_before := 0


func _init(state: GameState, number: int) -> void:
	_state = state
	_rounds = Lessons.lesson(number).rounds
	update()


## The card to show now
func card() -> Dictionary:
	if _state.wave_in_progress:
		var fight: Dictionary = _round().get("fight", WATCH)
		return WATCH if _inspected and fight.get("goal") == "inspect" else fight
	if _card >= _cards().size():
		return READY
	var entry: Dictionary = _cards()[_card]
	if entry.get("goal") == "detour" and _shortest_road() < 0:
		return SEALED.merged({"goal": "detour", "what": entry.what})
	return entry


## True while the next wave has to wait for a card
func holds_wave() -> bool:
	return not _state.wave_in_progress and _card < _cards().size()


## True for a card that only the player can finish, with next()
func waits_for_next() -> bool:
	return holds_wave() and not card().has("goal")


## The tiles to mark for the current card: free ones to build on, or the defenses to tap
func places() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if not holds_wave():
		return found
	var entry := card()
	for tile: Vector2i in entry.get("tiles", []):
		if not _state.structure_at(tile):
			found.append(tile)
	for structure in targets():
		found.append(structure.position)
	return found


## The standing defenses the current card asks the player to tap: every one that will do and
## that the gold is enough for
func targets() -> Array[RefCounted]:
	if holds_wave():
		match card().get("goal", ""):
			"mend":
				return _damaged()
			"upgrade":
				return _upgradable(card().what).filter(
					func(it: RefCounted) -> bool:
						return not Purchases.upgrade_refusal(_state, it).refused()
				)
	return []


## The defense the current card asks the player to build, or ""
func wanted() -> String:
	if not holds_wave():
		return ""
	match card().get("goal", ""):
		"build":
			return card().what
		"detour":
			return "wall" if card().has("tiles") else ""
		"upgrade":  # The player sold the last one
			if card().what != "any" and _standing(card().what).is_empty():
				return card().what
	return ""


## The player has read this card.
func next() -> void:
	if waits_for_next():
		_open(_card + 1)
		update()


## The player tapped an enemy.
func note_inspected() -> void:
	_inspected = true


## Moves past every card whose goal is met. Call it after anything changes.
func update() -> void:
	if _state.is_game_over() or _is_won():
		return
	var now := _state.current_wave + int(not _state.wave_in_progress)
	if now != round_number:
		round_number = now
		_open(0)
		_give(_round().gold)
	# A sale takes upgrades off the board, and the next one bought still counts
	_upgrades_before = mini(_upgrades_before, _upgrades())
	while holds_wave() and _is_met(card()):
		_open(_card + 1)
	if holds_wave() and card().has("goal"):
		_give(_price(card()) - _state.gold)


func _is_won() -> bool:
	return _state.current_wave >= _rounds.size() and not _state.wave_in_progress


func _round() -> Dictionary:
	return _rounds[round_number - 1]


func _cards() -> Array:
	return _round().cards


func _open(index: int) -> void:
	_card = index
	gift = 0
	_upgrades_before = _upgrades()


func _give(gold: int) -> void:
	if gold <= 0:
		return
	_state.gold += gold
	_state.total_gold_earned += gold
	gift += gold


func _is_met(entry: Dictionary) -> bool:
	match entry.get("goal", ""):
		"build":
			return not _standing(entry.what).is_empty()
		"detour":
			return _shortest_road() >= entry.what
		"upgrade":
			if entry.what == "any":
				return _upgrades() > _upgrades_before
			return _standing(entry.what).any(func(it: RefCounted) -> bool: return it.tier > 1)
		"mend":
			return _damaged().is_empty()
	return false


## The least gold that meets a card's goal
func _price(entry: Dictionary) -> int:
	match entry.goal:
		"build":
			return Purchases.price(_state, entry.what)
		"detour":
			return Purchases.price(_state, "wall")
		"upgrade":
			return _upgrade_price(entry.what)
		"mend":
			return _damaged().map(Economy.repair_price).max()
	return 0


## The cheapest upgrade of a `what` on the board. With none left standing it is the price of
## a new one.
func _upgrade_price(what: String) -> int:
	var prices: Array[int] = []
	for structure in _upgradable(what):
		prices.append(Economy.upgrade_price(structure.data, structure.tier + 1, _state.talents))
	if prices.is_empty():
		return Purchases.price(_state, "archer" if what == "any" else what)
	return prices.min()


func _upgradable(what: String) -> Array[RefCounted]:
	return _standing(what).filter(
		func(it: RefCounted) -> bool:
			return (
				not it.get_available_upgrades().is_empty() and _state.kit.allows_tier(it.tier + 1)
			)
	)


func _structures() -> Array[RefCounted]:
	var all: Array[RefCounted] = []
	all.append_array(_state.towers)
	all.append_array(_state.walls)
	return all


func _standing(what: String) -> Array[RefCounted]:
	return _structures().filter(
		func(it: RefCounted) -> bool: return what == "any" or it.data.id == what
	)


func _damaged() -> Array[RefCounted]:
	return _structures().filter(func(it: RefCounted) -> bool: return it.hp < it.max_hp)


func _upgrades() -> int:
	var total := 0
	for structure in _structures():
		total += structure.tier - 1
	return total


## Steps of the shortest open road from any gate, or -1 when one is sealed
func _shortest_road() -> int:
	var steps: Array[int] = []
	for gate in _state.map_data.spawn_points:
		steps.append(_state.pathfinding.get_path(gate).size() - 1)
	return steps.min()

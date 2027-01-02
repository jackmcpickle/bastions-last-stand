class_name LessonPlayer
extends RefCounted

## Plays a lesson in the simulation by doing what its cards say and nothing more, as a player
## on their first visit would.

var state := GameState.new()
var progress: LessonProgress
## Which marked tile to build on: 0 for the first, -1 for the last
var pick := 0
## Which of a defense's two upgrades to take
var path := 0
## The shrine's health after each round
var shrine: Array[int] = []
## The round whose building and upgrading this player leaves out, to see what it was worth
var skipped := 0
## Rounds whose cards this player could not finish
var stuck: Array[int] = []


func _init(number: int, p_pick := 0, p_path := 0) -> void:
	pick = p_pick
	path = p_path
	state.kit = Lessons.kit_for(number)
	ContentRegistry.register(state)
	state.initialize_with_config(
		Lessons.map_for(number), Lessons.waves_for(number), Lessons.config_for(number), 12345
	)
	Lessons.prepare(state, number)
	progress = LessonProgress.new(state, number)


## Plays every round, or stops at a loss. True when the shrine stands at the end.
func play() -> bool:
	for number in range(1, state.wave_data.get_total_waves() + 1):
		if number != skipped:
			follow_cards()
		if progress.holds_wave() and number != skipped:
			stuck.append(number)
			return false
		var result := TickProcessor.new(state).run_wave(number)
		shrine.append(state.shrine.hp)
		progress.update()
		if not result.success:
			return false
	return true


func follow_cards() -> void:
	for turn in 20:
		if not progress.holds_wave():
			return
		if progress.waits_for_next():
			progress.next()
		else:
			obey(progress.card())
			progress.update()


func obey(card: Dictionary) -> void:
	match card.goal:
		"build":
			Purchases.build(state, card.tiles[pick], card.what)
		"detour":
			Purchases.build(state, card.tiles[pick], "wall")
		"upgrade":
			upgrade(card.what)
		"mend":
			for structure: RefCounted in state.towers + state.walls:
				Economy.repair(structure, state)


func upgrade(what: String) -> void:
	for structure: RefCounted in state.towers + state.walls:
		if what != "any" and structure.data.id != what:
			continue
		var options: Array = structure.get_available_upgrades()
		if options.is_empty():
			continue
		var id: String = options[path].id
		if (
			state.upgrade_tower(structure, id)
			if structure is SimTower
			else state.upgrade_wall(structure, id)
		):
			return

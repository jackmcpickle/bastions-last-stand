extends GutTest

## Which card a lesson shows, what finishes it and the gold that keeps a player from getting
## stuck.

var _player: LessonPlayer
var _progress: LessonProgress
var _state: GameState


func _start(number: int) -> void:
	_player = LessonPlayer.new(number)
	_progress = _player.progress
	_state = _player.state


## Reads and obeys cards until one with this goal is up.
func _reach(goal: String) -> void:
	for turn in 20:
		if _progress.card().get("goal") == goal:
			return
		if _progress.waits_for_next():
			_progress.next()
		else:
			_player.obey(_progress.card())
			_progress.update()
	fail_test("No card asks to " + goal)


func test_a_card_to_read_waits_for_next() -> void:
	_start(1)
	var first := _progress.card()
	_progress.update()
	assert_eq(_progress.card(), first)
	assert_true(_progress.waits_for_next())
	_progress.next()
	assert_ne(_progress.card(), first)


func test_next_does_not_pass_a_card_with_a_goal() -> void:
	_start(1)
	_reach("build")
	assert_false(_progress.waits_for_next())
	_progress.next()
	assert_eq(_progress.card().goal, "build")
	assert_eq(_progress.wanted(), "archer")


func test_any_tile_will_do_and_then_the_wave_may_start() -> void:
	_start(1)
	_reach("build")
	assert_true(_progress.holds_wave())
	_state.place_tower(Vector2i(9, 6), "archer")
	_progress.update()
	assert_false(_progress.holds_wave())
	assert_eq(_progress.card(), LessonProgress.READY)
	assert_eq(_progress.places(), [] as Array[Vector2i])


func test_a_player_who_spent_everything_gets_enough_for_the_card() -> void:
	_start(1)
	_reach("build")
	_state.gold = 15
	_progress.update()
	assert_eq(_state.gold, 80)
	assert_eq(_progress.gift, 65)
	_progress.update()
	assert_eq(_state.gold, 80, "once")


func test_marks_skip_tiles_that_are_taken() -> void:
	_start(1)
	_reach("build")
	assert_eq(_progress.places().size(), 2)
	_state.gold = 1000
	_state.place_tower(_progress.places()[0], "cannon")
	assert_eq(_progress.places().size(), 1)


func test_inspecting_an_enemy_changes_the_card_of_the_fight() -> void:
	_start(1)
	_player.follow_cards()
	_state.start_wave(1)
	_progress.update()
	assert_eq(_progress.card().goal, "inspect")
	assert_false(_progress.holds_wave())
	_progress.note_inspected()
	assert_eq(_progress.card(), LessonProgress.WATCH)


func test_the_next_round_brings_its_cards_and_gold() -> void:
	_start(1)
	_player.follow_cards()
	TickProcessor.new(_state).run_wave(1)
	var before := _state.gold
	_progress.update()
	assert_eq(_progress.round_number, 2)
	assert_eq(_progress.card().meet, "swarm")
	assert_eq(_state.gold, before + 60)
	assert_eq(_progress.gift, 60)


func test_only_a_longer_open_road_counts_as_a_detour() -> void:
	_start(2)
	_reach("detour")
	_state.gold = 1000
	_state.place_wall(Vector2i(0, 0))
	_progress.update()
	assert_eq(_progress.card().goal, "detour")
	_state.place_wall(Vector2i(6, 4))
	_progress.update()
	assert_ne(_progress.card().get("goal", ""), "detour")


func test_sealing_every_road_is_no_detour() -> void:
	_start(2)
	_reach("detour")
	_state.gold = 1000
	for tile: Vector2i in [Vector2i(6, 4), Vector2i(6, 0), Vector2i(6, 1)]:
		_state.place_wall(tile)
	_progress.update()
	assert_eq(_progress.card().goal, "detour")
	assert_eq(_progress.card().title, LessonProgress.SEALED.title, "It says what is wrong")
	assert_eq(_progress.wanted(), "")
	_state.sell(_state.structure_at(Vector2i(6, 0)))
	_progress.update()
	assert_ne(_progress.card().get("goal", ""), "detour", "Opening the pass is enough")


func test_an_upgrade_after_selling_an_upgraded_defense_still_counts() -> void:
	_start(3)
	for number in [1, 2]:
		_player.follow_cards()
		TickProcessor.new(_state).run_wave(number)
		_progress.update()
	_state.gold = 5000
	var wall := _state.place_wall(Vector2i(13, 3))
	_state.upgrade_wall(wall, wall.get_available_upgrades()[0].id)
	_reach("upgrade")
	_state.sell(wall)
	_progress.update()
	assert_eq(_progress.card().goal, "upgrade", "A sale is no upgrade")
	_player.upgrade("any")
	_progress.update()
	assert_ne(_progress.card().get("goal", ""), "upgrade")


func test_mending_marks_what_is_damaged_and_ends_when_all_is_whole() -> void:
	_start(2)
	_player.follow_cards()
	TickProcessor.new(_state).run_wave(1)
	_progress.update()
	_player.follow_cards()
	TickProcessor.new(_state).run_wave(2)
	_state.towers[0].hp = 40
	for wall in _state.walls:
		wall.restore_health()
	_state.gold = 0
	_progress.update()
	assert_eq(_progress.card().goal, "mend")
	assert_eq(_progress.places(), [_state.towers[0].position] as Array[Vector2i])
	assert_true(Economy.repair(_state.towers[0], _state), "The card brought the gold")
	_progress.update()
	assert_ne(_progress.card().get("goal", ""), "mend")


func test_a_player_who_sold_the_tower_to_upgrade_is_asked_to_build_it_again() -> void:
	_start(1)
	for number in [1, 2]:
		_player.follow_cards()
		TickProcessor.new(_state).run_wave(number)
		_progress.update()
	_reach("upgrade")
	assert_eq(_progress.targets().size(), 1)
	_state.sell(_progress.targets()[0])
	_progress.update()
	assert_eq(_progress.wanted(), "archer")


func test_only_defenses_the_player_can_upgrade_now_are_marked() -> void:
	_start(2)
	for number in [1, 2]:
		_player.follow_cards()
		TickProcessor.new(_state).run_wave(number)
		_progress.update()
	for turn in 20:
		if _progress.card().get("what", "") is String and _progress.card().get("what") == "any":
			break
		if _progress.waits_for_next():
			_progress.next()
		else:
			_player.obey(_progress.card())
			_progress.update()
	_state.gold = 160
	_progress.update()
	assert_gt(_progress.targets().size(), 0)
	for target in _progress.targets():
		assert_eq(target.tier, 1, "Tier 3 is closed in this lesson")
		assert_false(target is SimTower and target.data.id == "cannon", "200 gold is too much")


func test_a_lost_lesson_brings_no_more_gold() -> void:
	_start(1)
	_state.damage_shrine(1000)
	var before := _state.gold
	_progress.update()
	assert_eq(_state.gold, before)

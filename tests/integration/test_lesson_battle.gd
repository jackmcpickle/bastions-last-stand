extends GutTest

## Lessons on the battle screen: the panel beside the board, the wave it holds back and the
## way from one lesson to the next.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const LESSONS := preload("res://ui/screens/lessons.tscn")
const HUB := preload("res://ui/screens/main_hub.tscn")
## How the plain descriptions call each defense, in lower case
const PLAIN_NAMES := {
	"archer": ["bolt"],
	"cannon": ["cannon"],
	"frost": ["frost"],
	"flame": ["fire tower"],
	"lightning": ["lightning"],
	"support": ["support tower"],
}

var _sandbox := ProgressionSandbox.new("user://test_lesson_battle.save")
var _visited: Array[String] = []


func before_each() -> void:
	_sandbox.enter()
	ProgressionManager.choose_side("light")
	ProgressionManager.current_level = null
	_visited.clear()


func after_each() -> void:
	_sandbox.leave()


func _open(number: int) -> BattleScreen:
	ProgressionManager.current_lesson = number
	var battle: BattleScreen = SCREEN.instantiate()
	add_child_autofree(battle)
	battle.set_process(false)
	battle.input_grace.duration_ms = 0
	battle.castle.navigate = func(target: String) -> void: _visited.append(target)
	return battle


func _menu(scene: PackedScene) -> Control:
	var screen: Control = scene.instantiate()
	screen.navigate = func(target: String) -> void: _visited.append(target)
	add_child_autofree(screen)
	return screen


## Follows every card through the screen's own buttons.
func _play(battle: BattleScreen) -> void:
	for number in 3:
		for turn in 20:
			if not battle.coach.holds_wave():
				break
			_obey(battle)
		battle.press_launch()
		for tick in 9000:
			if not battle.game_state.wave_in_progress:
				break
			battle._tick()


func _obey(battle: BattleScreen) -> void:
	var progress := battle.coach.progress
	if progress.waits_for_next():
		battle.coach.next_button.pressed.emit()
		return
	var card := progress.card()
	if progress.wanted():
		battle.buy_at(progress.places()[0], progress.wanted())
	elif card.goal == "mend":
		battle.build(progress.places()[0])
		battle.repair_button.pressed.emit()
	else:
		var places := progress.places()
		battle.build(places[0] if places else battle.game_state.towers[0].position)
		battle.actions[0].pressed.emit()


func test_space_reads_cards_but_never_starts_a_held_wave() -> void:
	var battle := _open(1)
	assert_true(battle.launch.disabled)
	for press in 6:
		battle.press_launch()
	assert_eq(battle.coach.progress.card().goal, "build")
	assert_false(battle.game_state.wave_in_progress)
	battle.buy_at(battle.coach.progress.places()[0], "archer")
	assert_false(battle.launch.disabled)
	assert_eq(battle.launch.text, "Start wave 1")
	battle.press_launch()
	assert_true(battle.game_state.wave_in_progress)


func test_every_lesson_can_be_played_through_and_leads_to_the_next() -> void:
	for number in range(1, Lessons.count() + 1):
		var battle := _open(number)
		_play(battle)
		assert_true(battle.coach.won(), "lesson %d" % number)
		assert_eq(ProgressionManager.lessons_done.size(), number)
		assert_eq(_sandbox.saved().lessons_done.size(), number)
		battle.press_launch()
	var battle_scene := BattleScreen.SCENE
	assert_eq(_visited, [battle_scene, battle_scene, SceneManager.HUB_SCENE] as Array[String])
	assert_eq(ProgressionManager.current_lesson, 0)
	assert_eq(ProgressionManager.completed_levels, {})
	assert_eq(ProgressionManager.total_gold, 0)


func test_a_lost_lesson_is_not_done_and_retries_itself() -> void:
	var battle := _open(2)
	battle.game_state.damage_shrine(1000)
	battle._tick()
	assert_true(battle.ended)
	assert_eq(battle.launch.text, "Retry")
	assert_false(battle.retry_button.visible)
	assert_eq(ProgressionManager.lessons_done, [] as Array[String])
	battle.press_launch()
	assert_eq(ProgressionManager.current_lesson, 2)


func test_leaving_returns_to_the_lessons_and_then_endless_play_is_itself() -> void:
	var battle := _open(1)
	battle._levels()
	assert_eq(_visited, [LessonCoach.LESSONS_SCENE] as Array[String])
	var endless: BattleScreen = SCREEN.instantiate()
	add_child_autofree(endless)
	assert_null(endless.coach)
	assert_true(endless.game_state.wave_data.is_endless())


func test_leaving_asks_only_once_something_was_done() -> void:
	for number in range(1, Lessons.count() + 1):
		assert_true(_open(number).untouched(), "lesson %d" % number)
	var battle := _open(2)
	battle.game_state.sell(battle.game_state.towers[0])
	assert_false(battle.untouched(), "A sale")
	battle = _open(2)
	battle.game_state.place_wall(Vector2i(6, 4))
	assert_false(battle.untouched(), "A purchase")


func test_a_campaign_level_never_gets_a_coach() -> void:
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[0]
	ProgressionManager.current_lesson = 2
	var battle: BattleScreen = SCREEN.instantiate()
	add_child_autofree(battle)
	assert_null(battle.coach)


func test_the_whole_board_and_the_panel_fit_beside_each_other() -> void:
	for number in range(1, Lessons.count() + 1):
		var battle := _open(number)
		for tall: bool in [false, true]:
			battle._layout(tall)
			var label := "lesson %d tall %s" % [number, tall]
			var panel := battle.coach.get_rect()
			var map := battle.game_state.map_data
			for corner: Vector2i in [Vector2i.ZERO, Vector2i(map.width - 1, map.height - 1)]:
				var half := Vector2.ONE * battle.camera.tile_size() / 2
				var box := Rect2(battle.camera.center(corner) - half, half * 2)
				assert_true(battle.camera.view.encloses(box), label)
				assert_false(panel.intersects(box), label)
			for button: Button in [battle.launch, battle.pause_button, battle.add_button]:
				if button.visible:
					assert_false(panel.intersects(button.get_rect()), label + button.text)
			assert_false(tall and panel.intersects(TallHud.GUIDE), label)
			assert_eq(battle.hud.closer.visible, not tall, "Zoom buttons would cover the words")


## A round's own cards may name what they are about to ask for.
func test_no_words_name_a_tower_the_player_has_not_reached() -> void:
	for number in range(1, Lessons.count() + 1):
		var battle := _open(number)
		var lesson := Lessons.lesson(number)
		var known := {}
		for entry: Array in lesson.built:
			known[entry[0]] = true
		for entry: Dictionary in lesson.rounds:
			for card: Dictionary in entry.cards:
				if card.get("goal") == "build":
					known[card.what] = true
			for card: Dictionary in entry.cards:
				_assert_names_only(known, battle.coach.words_of(card))
				if card.has("say"):
					for key: String in PLAIN_NAMES:
						assert_true(known.has(key) or not "{%s}" % key in card.say, card.title)
			for id: String in entry.enemies:
				battle.inspected = battle.game_state.spawn_enemy_at_position(id, Vector2(1, 2))
				_assert_names_only(known, battle.panel.inspected_words())


func _assert_names_only(known: Dictionary, words: String) -> void:
	for key: String in PLAIN_NAMES:
		for plain: String in PLAIN_NAMES[key]:
			assert_true(known.has(key) or not plain in words.to_lower(), "%s: %s" % [key, words])


func test_the_campaign_keeps_the_full_words_about_an_enemy() -> void:
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[0]
	var battle: BattleScreen = SCREEN.instantiate()
	add_child_autofree(battle)
	battle.inspected = battle.game_state.spawn_enemy_at_position("grunt", Vector2(1, 2))
	assert_eq(battle.panel.inspected_words(), FieldGuide.text(battle.inspected.data))


## Stops on every card with a goal, in both orientations.
func _each_goal(check: Callable) -> void:
	for number in range(1, Lessons.count() + 1):
		var battle := _open(number)
		for round_number in 3:
			for turn in 20:
				if not battle.coach.holds_wave():
					break
				if not battle.coach.progress.waits_for_next():
					for tall: bool in [false, true]:
						battle._layout(tall)
						var goal: String = battle.coach.progress.card().goal
						check.call(battle, "lesson %d %s tall %s" % [number, goal, tall])
				_obey(battle)
			battle.press_launch()
			for tick in 9000:
				if not battle.game_state.wave_in_progress:
					break
				battle._tick()


func test_the_marks_stay_whatever_else_is_selected() -> void:
	_each_goal(
		func(battle: BattleScreen, label: String) -> void:
			var places := battle.coach.progress.places()
			var map := battle.game_state.map_data
			assert_eq(battle.coach.marks.spots().size(), places.size(), label)
			for x in map.width:
				for y in map.height:
					var tile := Vector2i(x, y)
					if tile in places or not map.can_build_wall(tile):
						continue
					var other := SimWall.new()
					other.initialize(battle.game_state.wall_data, tile)
					battle.selected = other
					assert_gt(battle.coach.marks.spots().size(), 0, "%s %s" % [label, tile])
			battle.selected = null
	)


func test_the_marks_stay_while_a_wheel_is_open_on_the_wrong_tile() -> void:
	var battle := _open(1)
	while battle.coach.progress.waits_for_next():
		battle.coach.read_on()
	battle.board._on_wheel_held(battle.camera.center(Vector2i(9, 6)))
	assert_true(battle.wheel.opened)
	assert_eq(battle.coach.marks.spots().size(), 2)
	battle.wheel.cancel()
	battle.board._on_wheel_held(battle.camera.center(battle.coach.progress.places()[0]))
	assert_eq(battle.coach.marks.spots().size(), 1, "The wheel takes the place of its mark")
	assert_eq(battle.coach.task(), "Tap the Seraph Ballista")


func test_a_wheel_where_a_wall_bends_nothing_points_back_to_the_bridge() -> void:
	var battle := _open(2)
	while battle.coach.progress.waits_for_next():
		battle.coach.read_on()
	var wall: Button = battle.wheel.items.wall
	battle.board._on_wheel_held(battle.camera.center(Vector2i(2, 5)))
	assert_false(wall in battle.coach.asked_buttons())
	assert_string_ends_with(battle.coach.task(), "on a gold tile")
	battle.wheel.cancel()
	battle.board._on_wheel_held(battle.camera.center(Vector2i(6, 4)))
	assert_true(wall in battle.coach.asked_buttons())
	assert_eq(battle.coach.task(), "Tap the Brass Bulwark")


func test_a_sealed_road_is_still_warned_about_once_the_cards_are_done() -> void:
	var battle := _open(2)
	while battle.coach.holds_wave():
		_obey(battle)
	assert_eq(battle._guide(), "Press Start wave when you are ready")
	battle.game_state.gold = 1000
	for tile: Vector2i in [Vector2i(6, 0), Vector2i(6, 1)]:
		battle.buy_at(tile, "wall")
	assert_string_starts_with(battle._guide(), "Sealed")
	battle._layout(true)
	battle._toggle_add()
	assert_eq(battle._guide(), "Tap a defense, then tap a tile")


func test_the_step_stays_in_words_and_fits_its_line() -> void:
	var font := ThemeDB.fallback_font
	for side: String in TalentTable.SIDES:
		ProgressionManager.choose_side(side)
		_each_goal(
			func(battle: BattleScreen, label: String) -> void:
				var tasks: Array[String] = []
				for structure: RefCounted in battle.game_state.towers:
					battle.selected = structure
					tasks.append(battle._guide())
				battle.selected = null
				tasks.append(battle._guide())
				for task in tasks:
					assert_eq(task in ["", "Inspecting enemy"], false, label)
					assert_lte(font.get_string_size(task, 0, -1, 15).x, 346.0, task)
					assert_lte(font.get_string_size(task, 0, -1, 25).x, 690.0, task)
		)


func test_the_button_that_comes_next_has_a_gold_edge() -> void:
	_each_goal(
		func(battle: BattleScreen, label: String) -> void:
			var progress := battle.coach.progress
			for structure: RefCounted in progress.targets():
				battle.build(structure.position)
				var mending: bool = progress.card().goal == "mend"
				var panel := battle.selection_actions
				var next: Button = panel.repair if mending else panel.upgrades[0]
				assert_false(next.disabled, label)
				assert_eq(next.get_theme_stylebox("normal").border_color, LessonCoach.GOLD, label)
				battle.choose("")
				assert_eq(
					next.get_theme_stylebox("normal").border_color, LessonCoach.BUTTON_EDGE, label
				)
			if progress.wanted():
				var option: Button = battle.wheel.items[progress.wanted()]
				assert_eq(option.get_theme_stylebox("normal").border_color, LessonCoach.GOLD)
	)


func test_the_first_enemy_is_marked_until_the_player_taps_one() -> void:
	var battle := _open(1)
	while battle.coach.holds_wave():
		_obey(battle)
	assert_eq(battle.coach.asked_buttons(), [battle.launch] as Array[Button])
	battle.press_launch()
	battle._tick()
	assert_eq(battle.coach.marks.spots().size(), 1)
	battle.inspected = battle.game_state.enemies[0]
	battle._refresh()
	assert_eq(battle.coach.marks.spots().size(), 0)


func test_upright_the_note_returns_when_an_inspected_enemy_falls() -> void:
	var battle := _open(1)
	battle._layout(true)
	while battle.coach.holds_wave():
		_obey(battle)
	battle.press_launch()
	battle._tick()
	battle.inspected = battle.game_state.enemies[0]
	battle._refresh()
	assert_false(battle.coach.visible)
	battle.game_state.remove_enemy(battle.inspected, true)
	battle._tick()
	assert_true(battle.coach.visible)


func test_the_result_has_the_whole_view() -> void:
	for tall: bool in [false, true]:
		var battle := _open(1)
		battle._layout(tall)
		battle.game_state.damage_shrine(1000)
		battle._tick()
		assert_true(battle.ended)
		var whole := BoardCamera.TALL_VIEW if tall else BoardCamera.VIEW
		assert_eq(battle.camera.view, whole, "tall %s" % tall)


func test_upright_the_panel_makes_way_for_the_build_list_and_the_details() -> void:
	var battle := _open(2)
	battle._layout(true)
	battle._toggle_add()
	var panel := battle.coach.get_rect()
	assert_true(battle.coach.visible)
	assert_false(battle.camera.view.intersects(panel))
	for button: Button in battle.buttons.values():
		assert_false(panel.intersects(button.get_rect()), button.text)
	battle._toggle_add()
	assert_eq(battle.coach.get_rect(), LessonCoach.TALL)
	battle.build(battle.game_state.towers[0].position)
	assert_false(battle.coach.visible, "The details are in its place")
	battle.choose("")
	assert_true(battle.coach.visible)


func test_every_card_fits_the_panel_on_both_sides() -> void:
	var font := ThemeDB.fallback_font
	for side: String in TalentTable.SIDES:
		ProgressionManager.choose_side(side)
		for number in range(1, Lessons.count() + 1):
			var battle := _open(number)
			for entry: Dictionary in Lessons.lesson(number).rounds:
				for card: Dictionary in (
					entry.cards
					+ [
						entry.get("fight", LessonProgress.WATCH),
						LessonProgress.READY,
						LessonProgress.SEALED
					]
				):
					for tall: bool in [false, true]:
						battle._layout(tall)
						var words := battle.coach.words_of(card)
						assert_false("{" in words, words)
						var box := battle.coach.text_box(card)
						var tall_as := font.get_multiline_string_size(
							words, HORIZONTAL_ALIGNMENT_LEFT, box.size.x, battle.coach.text_px()
						)
						assert_lte(tall_as.y, box.size.y, "%s tall %s: %s" % [side, tall, words])


func test_the_hub_points_a_new_player_to_the_lessons() -> void:
	var hub := _menu(HUB)
	var learn: Button = hub.get_node("Learn")
	assert_string_contains(learn.text, "New here?")
	learn.pressed.emit()
	assert_eq(_visited, [LessonCoach.LESSONS_SCENE] as Array[String])
	ProgressionManager.lessons_done.assign(["towers"])
	assert_string_contains(_menu(HUB).get_node("Learn").text, "1 / 3")


func test_the_lesson_list_recommends_the_first_one_not_done() -> void:
	ProgressionManager.lessons_done.assign(["towers"])
	var screen := _menu(LESSONS)
	assert_eq(screen.cards.size(), 3)
	assert_true(screen.cards[0].done)
	assert_true(screen.cards[1].recommended)
	screen.cards[2].pressed.emit()
	assert_eq(ProgressionManager.current_lesson, 3)
	assert_eq(_visited, [BattleScreen.SCENE] as Array[String])


func test_lessons_done_survive_a_reload_a_code_and_a_switch_but_not_a_reset() -> void:
	ProgressionManager.lessons_done.assign(["towers", "walls"])
	ProgressionManager.choose_side("dark")
	ProgressionManager.lessons_done.clear()
	ProgressionManager.load_progression()
	assert_eq(ProgressionManager.lessons_done, ["towers", "walls"] as Array[String])
	var code := ProgressionManager.export_save_code()
	ProgressionManager.reset_progress()
	assert_eq(ProgressionManager.lessons_done, [] as Array[String])
	assert_true(ProgressionManager.import_save_code(code).ok())
	assert_eq(ProgressionManager.lessons_done, ["towers", "walls"] as Array[String])


func test_signing_in_does_not_drop_lessons_without_asking() -> void:
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	var online := ProgressionManager.export_save_code()
	_sandbox.reset()
	ProgressionManager.choose_side("light")
	ProgressionManager.lessons_done.assign(["towers"])
	var cloud := FakeCloud.new()
	cloud.enter()
	cloud.store(online)
	await cloud.sign_in()
	assert_eq(CloudSave.state, CloudSave.State.CHOICE)
	assert_eq(ProgressionManager.lessons_done, ["towers"] as Array[String])
	cloud.leave()


func test_old_saves_have_no_lessons_and_damaged_ones_are_refused() -> void:
	var old := ProgressionManager.save_data()
	old.erase("lessons_done")
	assert_eq(SaveMigration.migrate(old).lessons_done, [])
	assert_true(SaveTransfer.import_code(SaveTransfer.export_code(old)).ok())
	old.lessons_done = [4]
	var refused := SaveTransfer.import_code(SaveTransfer.export_code(old))
	assert_eq(refused.detail, "damaged lesson progress")

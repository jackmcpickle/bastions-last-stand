extends GutTest

## The lessons as data and as battles: what they cover, that their words hold true and that
## doing what the cards say wins.

const BOSSES_LEFT_TO_THE_CAMPAIGN: Array[String] = [
	"swarm_queen", "frost_wyrm", "phase_phantom", "necromancer", "iron_colossus"
]


func _numbers() -> Array:
	return range(1, Lessons.count() + 1)


func _cards(number: int) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	for entry: Dictionary in Lessons.lesson(number).rounds:
		cards.append_array(entry.cards)
	return cards


func test_there_are_three_lessons_of_three_rounds_on_two_maps() -> void:
	assert_eq(Lessons.count(), 3)
	var maps := {}
	for number: int in _numbers():
		assert_eq(Lessons.waves_for(number).get_total_waves(), 3)
		maps[Lessons.lesson(number).map] = true
	assert_eq(maps.size(), 2)
	assert_eq(LessonMaps.LAYOUTS.size(), 2)


func test_the_cards_ask_for_every_defense_and_introduce_every_enemy() -> void:
	var asked := {}
	var met := {}
	for number: int in _numbers():
		for card in _cards(number):
			if card.get("goal") == "build":
				asked[card.what] = true
			elif card.get("goal") == "detour":
				asked["wall"] = true
			elif card.has("meet"):
				assert_false(met.has(card.meet), "%s is introduced once" % card.meet)
				met[card.meet] = true
	for id in ContentRegistry.TOWERS + (["wall"] as Array[String]):
		assert_true(asked.has(id), id)
	for id in ContentRegistry.ENEMIES:
		if id not in BOSSES_LEFT_TO_THE_CAMPAIGN and id != "mini":
			assert_true(met.has(id), id)


func test_every_enemy_is_introduced_before_it_first_comes() -> void:
	var met := {}
	for number: int in _numbers():
		for entry: Dictionary in Lessons.lesson(number).rounds:
			for card: Dictionary in entry.cards:
				met[card.get("meet", "")] = true
			for id: String in entry.enemies:
				assert_true(met.has(id), "%s in lesson %d" % [id, number])


func test_every_marked_tile_is_free_and_every_goal_is_on_offer() -> void:
	for number: int in _numbers():
		var player := LessonPlayer.new(number)
		for card in _cards(number):
			for tile: Vector2i in card.get("tiles", []):
				assert_true(player.state.map_data.can_build_tower(tile), card.title)
				assert_ne(tile, player.state.shrine.position, card.title)
			if card.get("goal") == "build":
				assert_true(player.state.kit.allows(card.what), card.title)
				assert_gt(card.tiles.size(), 0, card.title)


## What a player needs to know before the campaign, somewhere on the cards.
func test_the_cards_teach_selling_the_red_trail_and_endless_play() -> void:
	var said := ""
	for lesson in LessonTable.LESSONS:
		for entry: Dictionary in lesson.rounds:
			for card: Dictionary in entry.cards + [entry.get("fight", {})]:
				said += "%s\n%s\n" % [card.get("title", ""), card.get("say", "")]
	for words: String in ["press Sell, even while you fight", "red trail", "Red beads"]:
		assert_string_contains(said, words)
	for words: String in ["Endless play", "talent every five waves", "Guide in the Codex"]:
		assert_string_contains(said, words)
	assert_eq(BattleScreen.CAMPAIGN.TALENT_EVERY, 5, "as the card says")


## "Strengthen the wall" tells the player which walls a Breaker fells with one blow.
func test_the_wall_card_is_right_about_a_breakers_blow() -> void:
	var state := LessonPlayer.new(2).state
	var blow: int = state.get_enemy_data("breaker").special.structure_damage
	var wall: SimWall = Purchases.build(state, Vector2i(6, 4), "wall")
	var paths := wall.get_available_upgrades()
	assert_lte(wall.max_hp, blow, "a plain one falls")
	assert_gt(paths[0].hp, blow, "the first path is much tougher")
	assert_true(paths[0].special.has("self_repair"))
	assert_lte(paths[1].hp, blow, "one blow still fells the second")
	assert_true(paths[1].special.has("stun_on_hit_ms"))
	var cards: Array = LessonTable.LESSONS[1].rounds[1].cards
	assert_string_contains(cards.back().say, "but one blow still fells it")


func test_what_already_stands_costs_nothing_and_is_all_there() -> void:
	for number: int in _numbers():
		var player := LessonPlayer.new(number)
		var state := player.state
		assert_eq(state.towers.size() + state.walls.size(), Lessons.lesson(number).built.size())
		assert_eq(state.gold, Lessons.lesson(number).rounds[0].gold)
		assert_eq(state.total_gold_spent, 0)


func test_doing_what_the_cards_say_wins_every_lesson() -> void:
	for number: int in _numbers():
		for pick: int in [0, -1]:
			for path: int in [0, 1]:
				var player := LessonPlayer.new(number, pick, path)
				var label := "lesson %d tile %d path %d" % [number, pick, path]
				assert_true(player.play(), label)
				assert_eq(player.stuck, [] as Array[int], label)
				assert_gte(player.state.shrine.hp * 4, player.state.shrine.max_hp * 3, label)


func test_building_nothing_loses_every_lesson() -> void:
	for number: int in _numbers():
		var state := LessonPlayer.new(number).state
		assert_false(TickProcessor.new(state).run_all_waves().won, "lesson %d" % number)


## The card says so, so it has to be true in the round it prepares for.
func test_a_plain_bridge_wall_falls_to_the_wreckers_and_the_tough_one_holds() -> void:
	for skipped: int in [0, 2]:
		var player := LessonPlayer.new(2)
		player.skipped = skipped
		var fallen := [0]
		player.state.wall_destroyed.connect(func(_wall: SimWall) -> void: fallen[0] += 1)
		player.play()
		assert_eq(fallen[0], 1 if skipped == 2 else 0)


func test_leaving_out_a_tower_lets_its_enemies_through() -> void:
	for skip: Array in [[1, 1], [1, 2], [1, 3], [2, 1], [2, 3], [3, 1], [3, 2], [3, 3]]:
		var player := LessonPlayer.new(skip[0])
		player.skipped = skip[1]
		player.play()
		var hurt := player.state.shrine.hp < player.state.shrine.max_hp
		assert_true(hurt, "lesson %d without the cards of round %d" % skip)


func test_every_gate_has_a_road_and_the_painted_ground_matches() -> void:
	for id: String in LessonMaps.LAYOUTS:
		var map := LessonMaps.create(id)
		for row: String in LessonMaps.LAYOUTS[id]:
			assert_eq(row.length(), map.width, row)
		var image: Image = load("res://assets/pixel/terrain_lesson_%s.png" % id).get_image()
		assert_eq(image.get_size(), Vector2i(map.width, map.height) * 34, id)
		for x in map.width:
			for y in map.height:
				var solid := image.get_pixel(x * 34 + 17, y * 34 + 17).a > 0.5
				if solid != map.is_ground(Vector2i(x, y)):
					fail_test("%s is painted wrong at (%d, %d)" % [id, x, y])


func test_rounds_wait_for_the_player_and_cannot_be_called_early() -> void:
	var state := LessonPlayer.new(1).state
	state.start_wave(1)
	state.process_spawns(1000000)
	assert_false(EarlyCall.can_call(state))
	state.enemies.clear()
	TickProcessor.new(state).process_tick()
	assert_false(state.wave_in_progress)
	assert_false(RoundBreak.running(state))

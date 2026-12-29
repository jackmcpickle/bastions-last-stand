extends GutTest

## The order talents open in: one talent after another, as the campaign unlocks defenses.

const SPLITS := [1, 2, 3]


func test_every_talent_has_a_place_and_every_path_stays_in_its_school() -> void:
	assert_eq(TalentTree.PATHS.size(), TalentTable.TALENTS.size())
	for id: String in TalentTable.TALENTS:
		assert_true(TalentTree.PATHS.has(id), id)
		var before := TalentTree.previous(id)
		if before != "":
			assert_eq(TalentTable.TALENTS[before].school, TalentTable.TALENTS[id].school, id)


func test_each_school_starts_with_one_talent_and_branches_twice() -> void:
	for school: String in TalentTable.SCHOOLS:
		var stops: Array = TalentTree.following("").filter(
			func(id: String) -> bool: return TalentTable.TALENTS[id].school == school
		)
		var counts := []
		while not stops.is_empty():
			counts.append(stops.size())
			var next := []
			for id: String in stops:
				next.append_array(TalentTree.following(id))
			stops = next
		assert_eq(counts, SPLITS, school)


func test_a_talent_waits_only_for_a_defense_it_helps() -> void:
	for id: String in TalentTree.PATHS:
		var defense := TalentTree.defense(id)
		if defense == "":
			assert_eq(TalentTree.level_for(id), 1, id)
			continue
		var helped: bool = TalentTable.TALENTS[id].effects.any(
			func(effect: Dictionary) -> bool: return effect.towers.has(defense)
		)
		assert_true(helped, id)
		assert_eq(TalentTree.level_for(id), TalentTree.CAMPAIGN.UNLOCKS[defense], id)


func test_lock_needs_the_previous_talent_then_the_defense() -> void:
	var id := "nightmare_hex"
	var level := TalentTree.level_for(id)

	assert_eq(TalentTree.lock(id, {}, 10), TalentTree.Lock.PREVIOUS)
	assert_eq(TalentTree.lock(id, {"nightmare_dread": 1}, level - 1), TalentTree.Lock.DEFENSE)
	assert_eq(TalentTree.lock(id, {"nightmare_dread": 1}, level), TalentTree.Lock.NONE)


func test_lock_leaves_a_talent_that_has_ranks_open() -> void:
	assert_eq(TalentTree.lock("nightmare_hex", {"nightmare_hex": 1}, 1), TalentTree.Lock.NONE)


func test_buy_follows_the_path() -> void:
	var talents := TalentProgress.new()
	talents.choose_side("dark")

	assert_false(talents.buy("nightmare_hex", 1, 100, 10), "dread first")
	assert_true(talents.buy("nightmare_dread", 1, 100, 1))
	assert_false(talents.buy("nightmare_hex", 1, 100, 2), "cannons open on level 3")
	assert_true(talents.buy("nightmare_hex", 1, 100, 3))
	assert_true(talents.buy("nightmare_hex", 2, 100, 1), "later ranks stay open")


func test_every_talent_can_be_bought_by_the_last_level() -> void:
	for side in TalentTable.SIDES:
		var talents := TalentProgress.new()
		talents.choose_side(side)
		var queue := TalentTree.following("")
		var bought := 0
		while not queue.is_empty():
			var id: String = queue.pop_front()
			if Talents.side_of(id) != side:
				continue
			assert_true(talents.buy(id, 1, 100, 10), id)
			bought += 1
			queue.append_array(TalentTree.following(id))
		assert_eq(bought, 12, side)

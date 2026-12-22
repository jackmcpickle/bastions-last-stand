extends GutTest

## Light and Dark talents stay different, apart from the one intended mirror pair.


func test_sides_do_not_share_a_stat_on_the_same_target() -> void:
	# Affinity is left out: its damage type differs by side. A stat that one side raises
	# and the other lowers is not shared.
	for pair: Array in _side_pairs():
		for light: Dictionary in TalentTable.TALENTS[pair[0]].effects:
			for dark: Dictionary in TalentTable.TALENTS[pair[1]].effects:
				if light.stat != dark.stat or light.stat == "affinity_pct":
					continue
				if signi(light.per_rank) != signi(dark.per_rank):
					continue
				for target: String in light.towers:
					var problem := "%s and %s both give %s" % [pair[0], pair[1], light.stat]
					assert_does_not_have(dark.towers, target, problem)


func test_only_radiance_and_dread_mirror_each_other() -> void:
	var mirrored := _side_pairs().filter(
		func(pair: Array) -> bool:
			return TalentTable.TALENTS[pair[0]].effects == TalentTable.TALENTS[pair[1]].effects
	)

	assert_eq(mirrored, [["purity_radiance", "nightmare_dread"]])


# Every [light talent id, dark talent id] pair
func _side_pairs() -> Array:
	var pairs := []
	for light_id: String in TalentTable.TALENTS:
		for dark_id: String in TalentTable.TALENTS:
			if Talents.side_of(light_id) == "light" and Talents.side_of(dark_id) == "dark":
				pairs.append([light_id, dark_id])
	return pairs

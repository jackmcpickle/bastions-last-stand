extends GutTest

## Light and Dark talents stay different, apart from the one intended mirror pair.


func test_sides_do_not_share_a_stat_on_the_same_target() -> void:
	# Affinity is left out: its damage type differs by side. A stat that one side raises
	# and the other lowers is not shared.
	for light_id: String in _talents_of("light"):
		for dark_id: String in _talents_of("dark"):
			for light: Dictionary in TalentTable.TALENTS[light_id].effects:
				for dark: Dictionary in TalentTable.TALENTS[dark_id].effects:
					if light.stat != dark.stat or light.stat == "affinity_pct":
						continue
					if signi(light.per_rank) != signi(dark.per_rank):
						continue
					for target: String in light.towers:
						assert_does_not_have(
							dark.towers,
							target,
							"%s and %s both give %s" % [light_id, dark_id, light.stat]
						)


func test_only_radiance_and_dread_mirror_each_other() -> void:
	var mirrored := []
	for light_id: String in _talents_of("light"):
		for dark_id: String in _talents_of("dark"):
			if TalentTable.TALENTS[light_id].effects == TalentTable.TALENTS[dark_id].effects:
				mirrored.append([light_id, dark_id])

	assert_eq(mirrored, [["purity_radiance", "nightmare_dread"]])


func _talents_of(side: String) -> Array:
	return TalentTable.TALENTS.keys().filter(
		func(talent_id: String) -> bool: return Talents.side_of(talent_id) == side
	)

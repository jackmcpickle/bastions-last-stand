extends GutTest

## Both sides name and draw every defense. The ids that saves depend on do not change.

const SIDES: Array[String] = ["light", "dark"]
## Ids in tree order. Saves, save codes, the codex and talents all store them.
const IDS := {
	"archer": ["marksman", "rapid_fire", "sniper", "hunter", "machine_bow", "splinter_shot"],
	"cannon": ["mortar", "artillery", "siege", "cluster", "railgun", "howitzer"],
	"frost": ["blizzard", "ice_shard", "permafrost", "frostbite", "cryo_cannon", "shatter"],
	"flame": ["inferno", "focused", "hellfire", "napalm", "plasma", "dragon"],
	"lightning": ["tesla", "arc_pylon", "storm_spire", "overload", "disruptor", "capacitor"],
	"support": ["war_banner", "tech_relay", "command_post", "rally_point", "scanner", "emp_field"],
	"wall": ["reinforced", "reactive", "fortress", "thorned", "shock", "tar"],
}


func _defenses() -> Array[Resource]:
	var result: Array[Resource] = []
	result.assign(ContentRegistry.towers())
	result.append(ContentRegistry.wall())
	return result


func test_ids_are_unchanged() -> void:
	assert_eq(_defenses().size(), IDS.size())
	for data in _defenses():
		var expected: Array = IDS[data.id].map(
			func(part: String) -> String: return data.id + "_" + part
		)
		var found: Array = data.upgrades.map(func(upgrade: Resource) -> String: return upgrade.id)
		expected.sort()
		found.sort()
		assert_eq(found, expected, data.id)


func test_every_defense_has_its_own_name_lore_and_art_on_each_side() -> void:
	var names := {}
	for data in _defenses():
		for side in SIDES:
			var title := DefenseSkin.title(data.id, side)
			assert_true(DefenseSkin.SKINS[side].has(data.id), data.id)
			assert_ne(DefenseSkin.short_title(data.id, side), "")
			assert_ne(DefenseSkin.lore(data.id, side), "")
			assert_false(names.has(title), "%s is used once" % title)
			names[title] = true
		var light := DefenseSkin.texture(data.id, "light").get_image()
		var dark := DefenseSkin.texture(data.id, "dark").get_image()
		assert_eq(light.get_size(), Vector2i(32, 32))
		assert_eq(dark.get_size(), Vector2i(32, 32))
		assert_ne(light.get_data(), dark.get_data(), data.id)


func test_every_upgrade_has_its_own_name_on_each_side() -> void:
	var taken := {}
	for data in ContentRegistry.enemies():
		taken[data.display_name.to_lower()] = data.id
	for talent_id: String in TalentTable.TALENTS:
		taken[TalentTable.TALENTS[talent_id].name.to_lower()] = talent_id
	for data in _defenses():
		for side in SIDES:
			taken[DefenseSkin.title(data.id, side).to_lower()] = data.id
	var count := 0
	for data in _defenses():
		for upgrade: Resource in data.upgrades:
			count += 1
			assert_true(DefenseSkin.UPGRADES.has(upgrade.id), upgrade.id)
			for side in SIDES:
				var title := DefenseSkin.title(upgrade.id, side)
				assert_ne(title, "", upgrade.id)
				var key := title.to_lower()
				assert_false(taken.has(key), "%s is also %s" % [title, taken.get(key, "")])
				taken[key] = upgrade.id
			assert_eq(DefenseSkin.title(upgrade.id, ""), DefenseSkin.title(upgrade.id, "light"))
	assert_eq(count, 42)
	assert_eq(DefenseSkin.UPGRADES.size(), count, "No name is left over")


func test_dark_defenses_stand_on_runelight_that_no_enemy_has() -> void:
	var rune := Color("a35cff")
	for data in _defenses():
		assert_gt(_count(DefenseSkin.texture(data.id, "dark"), rune), 30, data.id)
		assert_eq(_count(DefenseSkin.texture(data.id, "light"), rune), 0, data.id)
	for data in ContentRegistry.enemies():
		assert_eq(_count(load("res://assets/pixel/%s.png" % data.id), rune), 0, data.id)
	assert_gt(_count(CastleArt.texture("dark"), rune), 30)


## Pixels that differ between two stills. An outline that moves counts too.
func _changed(one: Image, other: Image) -> int:
	var found := 0
	for x in DefenseSkin.CELL:
		for y in DefenseSkin.CELL:
			found += int(one.get_pixel(x, y) != other.get_pixel(x, y))
	return found


func test_every_upgrade_looks_different_from_its_base_and_from_every_other_upgrade() -> void:
	for side in SIDES:
		for data in _defenses():
			var looks := {"": DefenseSkin.texture(data.id, side).get_image()}
			for upgrade: Resource in data.upgrades:
				var still := DefenseSkin.upgraded(data.id, upgrade.branch, side)
				var look := still.get_image()
				assert_eq(look.get_size(), Vector2i(32, 32), upgrade.id)
				for other: String in looks:
					var label := "%s %s and %s" % [side, upgrade.id, other]
					assert_gt(_changed(look, looks[other]), 12, label)
				looks[upgrade.branch] = look
			assert_eq(looks.size(), 7, data.id)


func test_every_upgrade_has_four_drawn_frames_that_move() -> void:
	for side in SIDES:
		var sheet := DefenseSkin.upgrade_sheet(side).get_image()
		assert_eq(sheet.get_size(), Vector2i(32 * 4 * 6, 32 * 7))
		for row in BoardPainter.TOWER_ROWS.size():
			for branch in DefenseSkin.UPGRADE_BRANCHES:
				var seen := {}
				for i in DefenseSkin.FRAMES:
					var frame := sheet.get_region(DefenseSkin.region(row, branch, i))
					assert_false(frame.is_invisible(), "%s %d %s" % [side, row, branch])
					seen[frame.get_data()] = true
				assert_gt(seen.size(), 1, "%s %d %s moves" % [side, row, branch])


func test_upgraded_dark_defenses_keep_their_runelight() -> void:
	for data in _defenses():
		for branch in DefenseSkin.UPGRADE_BRANCHES:
			var still := DefenseSkin.upgraded(data.id, branch, "dark")
			assert_gt(_count(still, Color("a35cff")), 30, "%s %s" % [data.id, branch])


func test_no_upgrade_or_an_unknown_one_shows_the_defense_as_built() -> void:
	for branch in ["", "C"]:
		assert_eq(DefenseSkin.upgraded("wall", branch, "dark"), DefenseSkin.texture("wall", "dark"))


func _count(texture: Texture2D, color: Color) -> int:
	var image := texture.get_image()
	var found := 0
	for x in image.get_width():
		for y in image.get_height():
			found += int(image.get_pixel(x, y).is_equal_approx(color))
	return found


func test_the_sides_differ_in_outline_as_well_as_colour() -> void:
	for data in _defenses():
		var light := DefenseSkin.texture(data.id, "light").get_image()
		var dark := DefenseSkin.texture(data.id, "dark").get_image()
		var changed := 0
		for x in 32:
			for y in 32:
				changed += int((light.get_pixel(x, y).a > 0.5) != (dark.get_pixel(x, y).a > 0.5))
		assert_gt(changed, 45, data.id)


func test_no_side_or_an_unknown_one_uses_light() -> void:
	for side in ["", "neutral", "Light"]:
		assert_eq(DefenseSkin.resolve(side), "light")
		assert_eq(DefenseSkin.title("frost", side), "Frost Censer")
		assert_eq(DefenseSkin.texture("frost", side), DefenseSkin.texture("frost", "light"))
		assert_eq(DefenseSkin.sheet(side), DefenseSkin.sheet("light"))


func test_an_unknown_defense_falls_back_to_its_id() -> void:
	assert_eq(DefenseSkin.title("test_tower", "dark"), "Test Tower")
	assert_eq(DefenseSkin.short_title("test_tower", "dark"), "Test Tower")
	assert_eq(DefenseSkin.lore("test_tower", "dark"), "")

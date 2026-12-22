extends GutTest

## Every defense, upgrade and enemy explains itself in plain words that fit their panels.

const CODEX_WIDTH := 504
const PANEL_WIDTH := 340


func _defenses() -> Array[Resource]:
	var result: Array[Resource] = []
	result.assign(ContentRegistry.towers())
	result.append(ContentRegistry.wall())
	return result


func _lines(text: String, width: int, px: int) -> int:
	var font := ThemeDB.fallback_font
	var size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, px)
	return roundi(size.y / font.get_height(px))


func _assert_plain(data: Resource, label: String) -> void:
	var text := FieldGuide.text(data)
	assert_gt(text.length(), 25, label)
	assert_ne(data.display_name, "", label)
	for mark in ["{", "}", "_", "<null>", "—"]:
		assert_false(text.contains(mark), "%s: %s" % [label, text])
	assert_true(text.ends_with("."), text)


func test_every_defense_explains_itself_and_fits_the_codex() -> void:
	for data in _defenses():
		_assert_plain(data, data.id)
		assert_lte(_lines(FieldGuide.text(data), CODEX_WIDTH, 17), 3, data.id)
		assert_true(FieldGuide.text(data).begins_with(data.display_name + "."), "Says what it is")
		assert_true(BattleScreen.KIT.has(data.id))


func test_every_upgrade_explains_itself_in_two_panel_lines() -> void:
	for data in _defenses():
		for upgrade: Resource in data.upgrades:
			_assert_plain(upgrade, upgrade.id)
			assert_lte(_lines(FieldGuide.text(upgrade), PANEL_WIDTH, 14), 2, upgrade.id)


func test_explanations_never_use_a_name_that_only_one_side_knows() -> void:
	var names: Array[String] = []
	for data in _defenses():
		for side in ["light", "dark"]:
			names.append(DefenseSkin.title(data.id, side))
			for upgrade: Resource in data.upgrades:
				names.append(DefenseSkin.title(upgrade.id, side))
	for data: Resource in _defenses() + ContentRegistry.enemies():
		var shared: Array[Resource] = [data]
		if not data is EnemyData:
			shared.append_array(data.upgrades)
		for entry in shared:
			for title in names:
				assert_false(FieldGuide.text(entry).contains(title), "%s: %s" % [entry.id, title])


func test_every_enemy_explains_itself_with_a_line_of_lore() -> void:
	for data in ContentRegistry.enemies():
		_assert_plain(data, data.id)
		assert_ne(data.flavor, "", data.id)
		assert_lte(_lines(FieldGuide.text(data), CODEX_WIDTH, 17), 3, data.id)
		assert_lte(_lines(data.flavor, 380, 14), 2, data.id)
		assert_eq(FieldGuide.text(data).begins_with("Boss."), data.is_boss, data.id)


func test_numbers_come_from_the_resource() -> void:
	var data := TowerUpgradeData.new()
	data.range_tiles = 7
	data.special = {"slow": 125, "stun_ms": 1000, "wait_ms": 2500, "pierce": 3}
	data.description = "{slow:pct} {stun_ms:time} {wait_ms:time} {pierce} {range_tiles} {nope}"

	assert_eq(FieldGuide.text(data), "12.5% 1 second 2.5 seconds 3 7 {nope}")

	data.special.slow = 400
	assert_string_contains(FieldGuide.text(data), "40%")

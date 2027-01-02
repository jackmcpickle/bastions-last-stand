extends GutTest

## The active side's names and art reach every place a player sees a defense.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const CODEX := preload("res://ui/screens/codex.tscn")
const HUB := preload("res://ui/screens/main_hub.tscn")
const MIDDLE := Vector2i(6, 6)

var _sandbox := ProgressionSandbox.new("user://test_side_skins.save")


func before_each() -> void:
	_sandbox.enter()


func after_each() -> void:
	_sandbox.leave()


func _battle() -> BattleScreen:
	ProgressionManager.current_level = null
	var battle: BattleScreen = add_child_autofree(SCREEN.instantiate())
	battle.set_process(false)
	return battle


func test_battle_uses_the_saved_side_and_light_without_one() -> void:
	for side in ["", "light", "dark"]:
		if side:
			ProgressionManager.choose_side(side)
		var battle := _battle()
		for key: String in battle.KIT:
			var title := DefenseSkin.title(key, side)
			assert_string_starts_with(battle.buttons[key].text, title)
			assert_string_contains(battle.buttons[key].text, battle.KIT[key])
			assert_eq(battle.buttons[key].icon, DefenseSkin.texture(key, side))
			assert_string_starts_with(battle.wheel.titles[battle.wheel.items[key]], title)
			assert_eq(battle.wheel.items[key].icon, DefenseSkin.texture(key, side))
		assert_eq(battle.painter._towers, DefenseSkin.sheet(side))


func test_build_tiles_fit_their_two_lines() -> void:
	for side in ["light", "dark"]:
		ProgressionManager.choose_side(side)
		var battle := _battle()
		battle._layout(true)
		for key: String in battle.KIT:
			var tile: Button = battle.buttons[key]
			var room := TallHud.LIST_BUTTON
			assert_eq(tile.size, room, "%s does not stretch" % key)
			assert_lte(tile.get_minimum_size().x, room.x, key)
		battle._layout(false)


func test_upgrade_buttons_show_what_the_defense_will_look_like() -> void:
	ProgressionManager.choose_side("dark")
	var battle := _battle()
	battle.game_state.gold = 5000
	battle.game_state.place_wall(Vector2i(3, 2))
	battle.selected = battle.game_state.walls[0]
	for branch in ["A", "B"]:
		battle._show_actions()
		var icon: AtlasTexture = battle.actions[["A", "B"].find(branch)].icon
		assert_eq(icon.atlas, DefenseSkin.upgrade_sheet("dark"))
		assert_eq(icon.region, DefenseSkin.region(6, branch, 0))
	assert_eq(battle.painter._upgrades, DefenseSkin.upgrade_sheet("dark"))


func test_codex_draws_the_open_upgrade() -> void:
	ProgressionManager.choose_side("dark")
	var codex: Control = add_child_autofree(CODEX.instantiate())
	var entry: Resource = codex._entries["defenses"][0]
	assert_eq(codex.shown_art(), DefenseSkin.texture(entry.id, "dark"))
	codex._on_upgrade_pressed(entry.upgrades[0])
	var shown: AtlasTexture = codex.shown_art()
	assert_eq(shown.atlas, DefenseSkin.upgrade_sheet("dark"))
	assert_eq(shown.region, DefenseSkin.region(0, entry.upgrades[0].branch, 0))
	assert_eq(codex._picture, shown, "Held, or it is freed before it is drawn")


func test_selection_names_the_side_and_then_the_upgrade() -> void:
	ProgressionManager.choose_side("dark")
	var battle := _battle()
	battle.game_state.gold = 5000
	var tower := battle.game_state.place_tower(MIDDLE, "frost")
	battle.build(MIDDLE)

	assert_eq(battle.selection.title("dark"), "Soul Condenser  •  Tier 1")
	assert_eq(battle.selection.role(), battle.KIT.frost)
	battle.game_state.upgrade_tower(tower, "frost_blizzard")
	assert_eq(battle.selection.role("dark"), "Howling Cold  •  Slows a group")
	assert_eq(battle.selection.role("light"), "Blizzard Veil  •  Slows a group")
	battle._refresh()
	for i in 2:
		var title := DefenseSkin.title(tower.get_available_upgrades()[i].id, "dark")
		assert_string_starts_with(battle.selection_actions.upgrades[i].text, title)
		assert_eq(battle.wheel.labels[battle.actions[i]], title)
		assert_string_starts_with(battle.wheel.titles[battle.actions[i]], title)
	assert_eq(battle.selection.form().id, "frost_blizzard")


func test_wheel_tooltips_fit_on_the_tall_screen() -> void:
	for side in ["light", "dark"]:
		ProgressionManager.choose_side(side)
		var battle := _battle()
		battle._layout(true)
		for tile in [Vector2i(5, 5), Vector2i(1, 8), Vector2i(8, 1)]:
			var center := BoardGeometry.center(tile)
			battle.wheel.open(center, BoardGeometry.board, battle.wheel.items.values(), true)
			for option: Button in battle.wheel.options:
				battle.wheel.highlighted = option
				var tip: Rect2 = battle.wheel.tooltip_rect()
				assert_true(battle.wheel.view_bounds.encloses(tip), option.text)
				var title := ThemeDB.fallback_font.get_string_size(
					battle.wheel._tip_lines()[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22
				)
				assert_lte(title.x, tip.size.x - 20, battle.wheel._tip_lines()[0])
			battle.wheel.close()
		battle._layout(false)


func test_wheel_layers_reach_the_tall_screen_so_their_text_is_drawn() -> void:
	var battle := _battle()
	battle._layout(true)
	for layer: Control in [battle.wheel, battle.wheel._ring, battle.wheel._top]:
		assert_true(layer.get_global_rect().intersects(Rect2(0, 0, 760, 1360)))
		assert_gt(layer.size.x, 760.0)
	battle._layout(false)


func test_upgrade_names_fit_the_wheel_and_the_panel_on_both_sides() -> void:
	var font := ThemeDB.fallback_font
	for data: Resource in ContentRegistry.towers() + [ContentRegistry.wall()]:
		for side in ["light", "dark"]:
			var width := {}
			for upgrade: Resource in data.upgrades:
				var title := DefenseSkin.title(upgrade.id, side)
				width[upgrade.branch] = (
					font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10
				)
				var role := "%s  •  %s" % [title, upgrade.display_name]
				var size := font.get_string_size(role, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
				assert_lte(size.x, 340.0, role)
			for pair: Array in [["A", "B"], ["A1", "A2"], ["B1", "B2"]]:
				# The two upgrades sit 45 degrees either side of the top of the ring
				var gap: float = (width[pair[0]] + width[pair[1]]) / 2
				assert_lt(gap, 101.0, "%s %s %s" % [data.id, side, pair])


func test_codex_shows_the_active_side() -> void:
	ProgressionManager.choose_side("dark")
	ProgressionManager.codex.record("towers", "archer")
	var codex = add_child_autofree(CODEX.instantiate())

	assert_eq(codex.detail_lines()[0], "Hex Crossbow")
	assert_eq(codex.flavor(), DefenseSkin.lore("archer", "dark"))
	assert_eq(codex._index_buttons[0].icon, DefenseSkin.texture("archer", "dark"))
	codex.turn_page(1)
	assert_eq(codex.flavor(), "", "An unrecorded entry keeps its lore to itself")


func test_switching_sides_renames_the_shared_codex_entries() -> void:
	ProgressionManager.codex.record("towers", "archer")
	ProgressionManager.codex.record("upgrades", "archer_sniper")
	for row: Array in [["light", "Last Rites"], ["dark", "Executioner"], ["light", "Last Rites"]]:
		ProgressionManager.choose_side(row[0])
		var codex = add_child_autofree(CODEX.instantiate())
		assert_eq(codex.tree_buttons["archer_sniper"].text, row[1])
		codex.tree_buttons["archer_sniper"].pressed.emit()
		assert_eq(codex.detail_lines()[0], row[1])
		assert_eq(codex.tree_buttons["archer_marksman"].text, "? ? ?")


func test_codex_tree_names_fit_their_nodes_in_portrait() -> void:
	for side in ["light", "dark"]:
		ProgressionManager.choose_side(side)
		_assert_codex_tree_fits()


func _assert_codex_tree_fits() -> void:
	for data: Resource in ContentRegistry.towers() + [ContentRegistry.wall()]:
		ProgressionManager.codex.record("towers", data.id)
		for upgrade: Resource in data.upgrades:
			ProgressionManager.codex.record("upgrades", upgrade.id)
	var codex = add_child_autofree(CODEX.instantiate())
	codex._layout(true)
	for page in 7:
		for id: String in codex.tree_buttons:
			var node: Button = codex.tree_buttons[id]
			var room: float = 140.0 if id == "" else 220.0
			for upgrade: Resource in codex._entries.defenses[page].upgrades:
				if upgrade.id == id:
					room = codex.TALL_TREE[upgrade.branch].size.x
			assert_lte(node.get_minimum_size().x, room, node.text)
		codex.turn_page(1)


func test_talent_text_fits_its_portrait_rows_on_both_sides() -> void:
	var font := ThemeDB.fallback_font
	for talent_id: String in TalentTable.TALENTS:
		for rank in range(1, 6):
			var text := TalentText.describe(talent_id, rank)
			var size := font.get_multiline_string_size(
				text, HORIZONTAL_ALIGNMENT_LEFT, TalentRow.TALL_TEXT.x, int(TalentRow.TALL_TEXT.y)
			)
			assert_lte(roundi(size.y / font.get_height(int(TalentRow.TALL_TEXT.y))), 2, text)


func test_hub_keeps_a_badge_for_every_chapter() -> void:
	ProgressionManager.choose_side("dark")
	var hub = add_child_autofree(HUB.instantiate())

	assert_eq(hub._badges.size(), ProgressionManager.all_chapters.size())
	assert_eq(hub._badges[0], DefenseSkin.texture("archer", "dark"))


func test_inspecting_any_enemy_fits_its_panel() -> void:
	var battle := _battle()
	var font := ThemeDB.fallback_font
	for data in ContentRegistry.enemies():
		var enemy := battle.game_state.spawn_enemy_at_position(data.id, Vector2(1, 1))
		var lines := EnemyInspection.describe(enemy, battle.game_state.balance_config)
		var guide := FieldGuide.text(data)
		battle._layout(true)
		battle.inspected = enemy
		var box := battle.tall_hud.details_box()
		assert_true(TallHud.PANEL.encloses(box), "%s portrait" % data.id)
		assert_lt(box.size.y, TallHud.PANEL.size.y / 2, "%s leaves half the board" % data.id)
		battle._layout(false)
		var wide := font.get_multiline_string_size(guide, HORIZONTAL_ALIGNMENT_LEFT, 340, 15).y
		# One extra row for active effects
		var step := (582 - 360 - wide) / (lines.size() - 2)
		assert_gte(step, 16.0, "%s landscape" % data.id)

extends GutTest

## Battles fill in the codex, and the codex only reveals what the player has met.

const BATTLE := preload("res://ui/screens/battle_screen.tscn")
const CODEX := preload("res://ui/screens/codex.tscn")
const HUB := preload("res://ui/screens/main_hub.tscn")


func before_each() -> void:
	ProgressionManager.codex = CodexProgress.new()


func after_each() -> void:
	ProgressionManager.codex = CodexProgress.new()


func _known(category: String, id: String) -> bool:
	return ProgressionManager.codex.knows(category, id)


func test_building_records_towers_and_walls() -> void:
	var battle = add_child_autofree(BATTLE.instantiate())

	battle.game_state.place_tower(Vector2i(2, 2), "archer")
	battle.game_state.place_wall(Vector2i(3, 2))

	assert_true(_known("towers", "archer"))
	assert_true(_known("towers", "wall"))
	assert_false(_known("towers", "cannon"))


func test_buying_an_upgrade_records_it() -> void:
	var battle = add_child_autofree(BATTLE.instantiate())
	var state: GameState = battle.game_state
	state.gold = 500
	var tower := state.place_tower(Vector2i(2, 2), "archer")
	battle.build(tower.position)

	battle.actions[0].pressed.emit()

	assert_true(_known("upgrades", tower.data.upgrades[0].id))


func test_spawned_enemies_are_recorded() -> void:
	var battle = add_child_autofree(BATTLE.instantiate())

	battle.game_state.spawn_enemy_at_position("runner", Vector2(4, 3))

	assert_true(_known("enemies", "runner"))
	assert_false(_known("enemies", "grunt"))


func test_codex_survives_save_and_load() -> void:
	ProgressionManager.codex.record("enemies", "grunt")
	ProgressionManager.save_progression()
	ProgressionManager.codex = CodexProgress.new()

	ProgressionManager.load_progression()

	assert_true(_known("enemies", "grunt"))
	assert_ne(ProgressionManager.save_path, ProgressionManager.SAVE_PATH, "Tests use a test save")


func test_hub_opens_the_codex() -> void:
	var hub = add_child_autofree(HUB.instantiate())

	var button: Button = hub.get_node("Codex")

	assert_eq(button.text, "Codex")


func test_unbuilt_tower_shows_its_name_but_no_stats() -> void:
	var codex = add_child_autofree(CODEX.instantiate())

	var lines: Array[String] = codex.detail_lines()

	assert_eq(lines[0], "Seraph Ballista")
	assert_false(_any_line_contains(lines, "Damage"))
	assert_true(_any_line_contains(lines, "Build one"))


func test_built_tower_shows_stats_and_description() -> void:
	ProgressionManager.codex.record("towers", "archer")
	var codex = add_child_autofree(CODEX.instantiate())

	var lines: Array[String] = codex.detail_lines()

	assert_true(_any_line_contains(lines, "Damage"))
	assert_true(_any_line_contains(lines, "Fires quickly at one enemy"))


func test_upgrade_tree_hides_upgrades_until_bought() -> void:
	ProgressionManager.codex.record("towers", "archer")
	ProgressionManager.codex.record("upgrades", "archer_marksman")
	var codex = add_child_autofree(CODEX.instantiate())

	assert_eq(codex.tree_buttons["archer_marksman"].text, "Seraph's Eye")
	assert_eq(codex.tree_buttons["archer_sniper"].text, "? ? ?")
	assert_true(codex.tree_buttons["archer_sniper"].disabled)


func test_choosing_a_known_upgrade_shows_its_details() -> void:
	ProgressionManager.codex.record("towers", "archer")
	ProgressionManager.codex.record("upgrades", "archer_marksman")
	var codex = add_child_autofree(CODEX.instantiate())

	codex.tree_buttons["archer_marksman"].pressed.emit()

	assert_eq(codex.detail_lines()[0], "Seraph's Eye")
	assert_true(_any_line_contains(codex.detail_lines(), "double damage"))


func test_unmet_enemy_shows_only_its_name() -> void:
	var codex = add_child_autofree(CODEX.instantiate())

	codex.open_tab("bestiary")

	var lines: Array[String] = codex.detail_lines()
	assert_eq(lines[0], "Grunt")
	assert_true(_any_line_contains(lines, "Not yet encountered"))
	assert_false(_any_line_contains(lines, "Health"))


func test_met_enemy_shows_its_stats() -> void:
	ProgressionManager.codex.record("enemies", "grunt")
	var codex = add_child_autofree(CODEX.instantiate())

	codex.open_tab("bestiary")

	assert_true(_any_line_contains(codex.detail_lines(), "Health  60"))


func test_met_leaning_enemy_shows_its_affinities_before_its_traits() -> void:
	ProgressionManager.codex.record("enemies", "stealth")
	var codex = add_child_autofree(CODEX.instantiate())
	codex.open_tab("bestiary")
	codex.turn_page(codex.ENEMIES.find("stealth"))

	var lines: Array[String] = codex.detail_lines()

	assert_eq(lines[0], "Shadow")
	assert_has(lines, "Weak to Light (+30%)")
	assert_has(lines, "Resists Dark (-30%)")
	assert_eq(lines[-1], "Hidden until revealed")


func test_met_neutral_enemy_shows_no_affinity_line() -> void:
	ProgressionManager.codex.record("enemies", "grunt")
	var codex = add_child_autofree(CODEX.instantiate())

	codex.open_tab("bestiary")

	assert_false(_any_line_contains(codex.detail_lines(), "Light"))
	assert_false(_any_line_contains(codex.detail_lines(), "Dark"))


func test_turning_pages_wraps_around_the_tab() -> void:
	var codex = add_child_autofree(CODEX.instantiate())
	codex.open_tab("bestiary")

	codex.turn_page(-1)

	assert_eq(codex.detail_lines()[0], "Iron Colossus")
	codex.turn_page(1)
	assert_eq(codex.detail_lines()[0], "Grunt")


func test_counter_reports_discoveries_per_tab() -> void:
	ProgressionManager.codex.record("enemies", "grunt")
	ProgressionManager.codex.record("enemies", "runner")
	var codex = add_child_autofree(CODEX.instantiate())

	codex.open_tab("bestiary")

	assert_eq(codex.progress_text(), "Recorded 2 of 20")


func _any_line_contains(lines: Array[String], text: String) -> bool:
	for line in lines:
		if line.contains(text):
			return true
	return false


func _open_upgrade(tower_id: String, upgrade_id: String):
	ProgressionManager.codex.record("towers", tower_id)
	ProgressionManager.codex.record("upgrades", upgrade_id)
	var codex = add_child_autofree(CODEX.instantiate())
	for i in codex.DEFENSES.size():
		if codex.DEFENSES[i].contains(tower_id):
			codex._on_entry_pressed(i)
	codex.tree_buttons[upgrade_id].pressed.emit()
	return codex


func test_zero_damage_upgrade_shows_attack_stats_not_an_aura() -> void:
	var codex = _open_upgrade("frost", "frost_blizzard")

	var lines: Array[String] = codex.detail_lines()

	assert_eq(lines[0], "Blizzard Veil")
	assert_false(_any_line_contains(lines, "Aura"), "Frost is not a support tower")
	assert_true(_any_line_contains(lines, "Attacks every"))


func test_detail_lines_frost_upgrades_show_simulated_damage() -> void:
	var frost: TowerData = load("res://resources/towers/frost_tower.tres")
	var paths := {"": ""}
	for upgrade: TowerUpgradeData in frost.upgrades:
		if upgrade.tier == 2:
			paths[upgrade.branch] = upgrade.id

	for upgrade: TowerUpgradeData in frost.upgrades:
		var state := TestHelpers.create_test_game_state()
		state.register_tower_data(frost)
		state.gold = 10000
		var tower := state.place_tower(Vector2i(5, 5), "frost")
		if upgrade.tier == 3:
			state.upgrade_tower(tower, paths[upgrade.parent_branch])
		assert_true(state.upgrade_tower(tower, upgrade.id), "Bought " + upgrade.id)
		ProgressionManager.codex.record("upgrades", paths[upgrade.parent_branch])

		var lines: Array[String] = _open_upgrade("frost", upgrade.id).detail_lines()

		assert_has(lines, "Damage  %.1f" % (tower.damage / 1000.0), upgrade.id)


func test_upgrade_pages_show_splash_radius() -> void:
	var codex = _open_upgrade("cannon", "cannon_mortar")

	assert_true(_any_line_contains(codex.detail_lines(), "Splash  2.5 tiles"))


func test_keyboard_turns_pages_and_switches_ribbons() -> void:
	var codex = add_child_autofree(CODEX.instantiate())
	var key := InputEventKey.new()
	key.pressed = true

	key.keycode = KEY_TAB
	codex._unhandled_input(key)
	assert_eq(codex.tab, "bestiary")
	key.keycode = KEY_RIGHT
	codex._unhandled_input(key)
	assert_eq(codex.index, 1)
	for button in codex.find_children("*", "Button", true, false):
		assert_eq(button.focus_mode, Control.FOCUS_NONE, "%s keeps keys free" % button.text)

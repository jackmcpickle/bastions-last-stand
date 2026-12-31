extends GutTest

const FX := preload("res://visuals/effects/battle_effects.gd")


func test_death_sheet_covers_the_roster_without_leak_effects() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	assert_eq(FX.SHEET.get_width(), FX.CELL * 24)
	assert_eq(FX.SHEET.get_height(), FX.CELL * state.enemy_registry.size())
	for id in state.enemy_registry:
		var enemy := state.spawn_enemy_at_position(id, Vector2(3, 3))
		state.remove_enemy(enemy, true)
		var row: int = battle.effects.deaths.back().row
		assert_gte(row, 0)
		assert_eq(FX.ROWS[row], id)
	var leaked := state.spawn_enemy_at_position("grunt", Vector2(4, 4))
	state.remove_enemy(leaked, false)
	assert_eq(battle.effects.deaths.size(), 20)
	battle.ended = true
	for i in 6:
		battle._process(0.2)
	assert_true(battle.effects.deaths.is_empty())


func test_one_shell_per_blast_and_death_waits_for_contact() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	var tower := state.place_tower(Vector2i(2, 2), "cannon")
	tower.damage = 1000000
	for x in [2.0, 2.2, 2.4]:
		state.spawn_enemy_at_position("grunt", Vector2(x, 1))
	Combat.process_tower_attacks(state, 100)
	Combat.process_enemy_deaths(state)
	assert_eq(battle.effects.shots.size(), 1)
	assert_eq(battle.effects.deaths.size(), 3)
	var shot: Dictionary = battle.effects.shots.front()
	assert_gt(shot.flight, 0.0)
	for death in battle.effects.deaths:
		assert_eq(death.born, shot.flight)
	battle.paused = true
	battle._process(0.2)
	assert_eq(battle.effects.time, 0.0)
	battle.paused = false
	battle.effects.advance(1.0)
	assert_true(battle.effects.shots.is_empty())
	assert_true(battle.effects.deaths.is_empty())


func test_chain_uses_real_target_order_and_support_does_not_fire() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	state.gold = 500
	state.place_tower(Vector2i(2, 2), "lightning")
	state.place_tower(Vector2i(0, 2), "support")
	for x in [2, 3, 4]:
		state.spawn_enemy_at_position("grunt", Vector2(x, 1))
	Combat.process_tower_attacks(state, 100)
	assert_eq(battle.effects.shots.size(), 1)
	var shot: Dictionary = battle.effects.shots.front()
	assert_eq(shot.key, "lightning")
	assert_eq(shot.path.size(), 4)
	assert_eq(shot.flight, 0.0)


func test_a_beam_tower_keeps_one_beam_that_follows_its_target() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	var tower := state.place_tower(Vector2i(2, 2), "lightning")
	tower.special["beam"] = true
	var enemy := state.spawn_enemy_at_position("grunt", Vector2(2, 1))
	for x in [2.0, 2.5, 3.0]:
		enemy.grid_pos.x = x
		state.volley_fired.emit(tower, enemy, [enemy])
		battle.effects.advance(0.1)

	assert_eq(battle.effects.shots.size(), 1)
	assert_eq(battle.effects.shots[0].end, battle.effects._point(Vector2(3, 1)))
	battle.effects.advance(0.4)
	assert_true(battle.effects.shots.is_empty(), "fades once it stops firing")


func test_burning_ground_draws_the_newest_patch_of_each_tile() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var patches := []
	for x in [2.0, 2.0, 4.0]:
		var patch := SimGroundEffect.new()
		patch.position = Vector2(x, 1)
		patch.source_tower_id = "flame"
		patches.append(patch)
		battle.game_state.add_ground_effect(patch)

	assert_eq(battle.painter.burning_ground(), [patches[1], patches[2]])
	assert_eq(battle.game_state.ground_effects.size(), 3, "every patch still burns")


func test_call_button_shows_the_bonus_and_sends_the_next_wave() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	battle.press_launch()
	assert_false(battle.call_button.button.visible)
	state.process_spawns(1000000)
	state.wave_gold_earned = 120
	battle.call_button.refresh()

	assert_true(battle.call_button.button.visible)
	assert_eq(battle.call_button.button.text, "Call wave 2   +12 g")
	var under: Vector2 = battle.call_button.button.get_rect().get_center()
	assert_eq(battle.hud.tile_at(under), BoardGeometry.NO_TILE, "no hotkey builds unseen")
	battle.call_button.press()

	assert_eq(state.current_wave, 2)
	assert_false(battle.call_button.button.visible)


func test_tiles_under_the_wave_warnings_stay_open_for_building() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var wave: SingleWaveData = battle.game_state.wave_data.get_wave(1)
	var flyers := WaveSpawnData.new()
	flyers.enemy_id = "flyer"
	flyers.count = 1
	wave.spawns.append(flyers)
	var box: Rect2 = battle.hud.warning_box()

	assert_true(box.has_area())
	assert_false(battle.hud.covers(box.end - Vector2(4, 4)))

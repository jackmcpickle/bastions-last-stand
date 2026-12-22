extends GutTest

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const FX := preload("res://visuals/effects/battle_effects.gd")


func test_death_sheet_covers_the_roster_without_leak_effects() -> void:
	var battle = add_child_autofree(SCREEN.instantiate())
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
	var battle = add_child_autofree(SCREEN.instantiate())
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
	var battle = add_child_autofree(SCREEN.instantiate())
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

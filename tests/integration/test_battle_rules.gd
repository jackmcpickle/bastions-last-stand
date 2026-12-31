extends GutTest

## Random battles on every level and quick play (0) that must never break a rule of
## BattleRules. A failure names the level and seed, so BattleRules.play(level, seed) plays it
## again. tests/helpers/battle_rules_cli.gd plays many more.

const SEEDS: Array[int] = [1, 2]

var _battle: BattleRules


func test_random_battles_never_break_a_rule() -> void:
	var seen := {}
	for level in range(0, CampaignHarness.LEVELS + 1):
		for battle_seed in SEEDS:
			var battle := BattleRules.play(level, battle_seed)
			assert_eq(battle.broken, "")
			for what: String in battle.seen:
				seen[what] = seen.get(what, 0) + battle.seen[what]
	# Battles in which nothing happens would pass as well.
	var expected := ["kill", "leak", "round", "lost", "omen", "sale", "repair", "tier 3"]
	expected.append_array(["break", "early start"])
	for what: String in expected:
		assert_gt(seen.get(what, 0), 0, "no battle had a %s" % what)


func test_the_same_seed_plays_the_same_battle() -> void:
	for level: int in [3, 8]:
		var first := BattleRules.play(level, 5)
		var second := BattleRules.play(level, 5)

		assert_eq(first.trace(), second.trace(), "level %d" % level)
		assert_ne(first.trace(), BattleRules.play(level, 6).trace(), "another seed differs")


# The checks below break one thing by hand: a checker that misses it is worth nothing.


func test_notices_a_refusal_that_changes_something() -> void:
	_start()
	var before := _battle._snapshot()
	assert_eq(_battle._snapshot(), before)
	_spawn()

	assert_ne(_battle._snapshot(), before)


func test_a_finished_battle_is_freed() -> void:
	var battle: WeakRef = weakref(BattleRules.play(1, 1))

	assert_null(battle.get_ref())


func test_notices_gold_from_nowhere() -> void:
	_start()
	_battle.state.gold += 1

	_assert_notices("gold is")


func test_notices_a_dead_enemy_left_standing() -> void:
	_start()
	_spawn().hp = 0

	_assert_notices("has 0 of")


func test_notices_an_enemy_that_vanished() -> void:
	_start()
	_spawn()
	_battle.state.enemies.clear()

	_assert_notices("enemies came")


func test_notices_an_enemy_paid_for_twice() -> void:
	_start()
	var enemy := _spawn()
	enemy.hp = 0
	_battle.state.remove_enemy(enemy, true)
	_battle.state.remove_enemy(enemy, true)

	_assert_notices("after it was gone")


func test_notices_a_structure_missing_from_the_path_map() -> void:
	_start()
	var wall := _battle.state.place_wall(Vector2i(0, 0))
	_battle._paid[wall] = wall.total_cost
	_battle.check()
	assert_eq(_battle.broken, "", "a proper wall is fine")
	_battle.state.pathfinding.set_blocked(wall.position, false)

	_assert_notices("path map")


func test_notices_a_healed_shrine() -> void:
	_start()
	_battle.state.damage_shrine(5)
	_battle.check()
	_battle.state.shrine.hp += 1

	_assert_notices("the shrine healed")


func _start() -> void:
	_battle = BattleRules.new(1, 1)
	_battle.check()
	assert_eq(_battle.broken, "", "a new battle is fine")


func _spawn() -> SimEnemy:
	return _battle.state.spawn_enemy_at_position("grunt", Vector2.ZERO)


func _assert_notices(rule: String) -> void:
	_battle.check()
	assert_string_contains(_battle.broken, rule)

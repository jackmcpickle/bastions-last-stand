extends GutTest

## SimShrine: the objective the player protects. Health never drops below zero and
## every hit is tracked.

var _shrine: SimShrine


func before_each() -> void:
	_shrine = SimShrine.new()
	_shrine.max_hp = 20
	_shrine.hp = 20


func after_each() -> void:
	_shrine = null


func test_new_shrine_has_taken_no_damage_or_hits() -> void:
	var shrine := SimShrine.new()

	var tracked := [shrine.total_damage_taken, shrine.hits_taken]

	assert_eq(tracked, [0, 0])


func test_take_damage_lowers_health_by_the_amount() -> void:
	_shrine.take_damage(5)

	assert_eq(_shrine.hp, 15)


func test_take_damage_tracks_total_damage_and_hit_count() -> void:
	_shrine.take_damage(5)

	_shrine.take_damage(3)

	assert_eq(_shrine.total_damage_taken, 8)
	assert_eq(_shrine.hits_taken, 2)


func test_take_damage_beyond_health_stops_at_zero() -> void:
	_shrine.take_damage(21)

	assert_eq(_shrine.hp, 0)
	assert_eq(_shrine.total_damage_taken, 21, "overkill still counts as damage taken")


func test_take_damage_exactly_to_zero_leaves_zero() -> void:
	_shrine.take_damage(20)

	assert_eq(_shrine.hp, 0)


func test_is_destroyed_is_false_while_health_remains() -> void:
	_shrine.take_damage(19)

	var destroyed := _shrine.is_destroyed()

	assert_false(destroyed)


func test_is_destroyed_is_true_at_zero_health() -> void:
	_shrine.take_damage(20)

	var destroyed := _shrine.is_destroyed()

	assert_true(destroyed)


func test_is_destroyed_is_true_below_zero_health() -> void:
	_shrine.hp = -1

	var destroyed := _shrine.is_destroyed()

	assert_true(destroyed)


func test_get_hp_percent_is_the_fraction_of_health_left() -> void:
	_shrine.take_damage(5)

	var percent := _shrine.get_hp_percent()

	assert_almost_eq(percent, 0.75, 0.0001)


func test_get_hp_percent_of_a_shrine_without_max_health_is_zero() -> void:
	_shrine.max_hp = 0

	var percent := _shrine.get_hp_percent()

	assert_eq(percent, 0.0)


func test_get_hp_percent_of_a_shrine_with_negative_max_health_is_zero() -> void:
	_shrine.max_hp = -4
	_shrine.hp = 2

	var percent := _shrine.get_hp_percent()

	assert_eq(percent, 0.0)


func test_get_hp_percent_with_one_max_health_is_whole() -> void:
	_shrine.max_hp = 1
	_shrine.hp = 1

	var percent := _shrine.get_hp_percent()

	assert_eq(percent, 1.0)

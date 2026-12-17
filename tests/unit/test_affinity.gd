extends GutTest

## Affinity bonus maths and the enemy data contract for Light and Dark damage

const ENEMY_DIR := "res://resources/enemies"
const MAX_TAKEN := 3000


func test_bonus_table_returns_expected_fixed_point_damage() -> void:
	# [label, damage x1000, source_pct x1000, taken x1000, expected x1000]
	var cases: Array[Array] = [
		["no affinity on tower", 20000, 0, 1000, 0],
		["immune enemy", 20000, 100, 0, 0],
		["resistant enemy", 20000, 100, 500, 1000],
		["neutral enemy", 20000, 100, 1000, 2000],
		["weak enemy", 20000, 100, 1500, 3000],
		["full conversion", 20000, 1000, 1000, 20000],
		["truncates the percentage step", 1999, 100, 1000, 199],
		["truncates each step in turn", 15, 100, 1500, 1],
		["zero damage", 0, 100, 1000, 0],
		["negative percentage", 20000, -100, 1000, 0],
		["negative taken", 20000, 100, -500, 0],
		["smallest damage still counts", 1, 1000, 1000, 1],
		["smallest percentage still counts", 1000, 1, 1000, 1],
		["smallest taken still counts", 1000, 1000, 1, 1],
	]

	for row in cases:
		var actual := Affinity.bonus(row[1], row[2], row[3])

		assert_eq(actual, row[4], row[0])


func test_enemy_data_defaults_are_neutral() -> void:
	var data := EnemyData.new()

	assert_eq(data.light_taken, 1000)
	assert_eq(data.dark_taken, 1000)


func test_sim_tower_defaults_carry_no_affinity() -> void:
	var tower := TestHelpers.create_tower_at_position(Vector2i(5, 5))

	assert_eq(tower.affinity_pct, 0)
	assert_eq(tower.affinity_kind, "")


func test_shipped_enemies_load_with_affinity_taken_in_range() -> void:
	var files := _enemy_resource_files()

	assert_gt(files.size(), 0, "Expected shipped enemy resources")
	for file in files:
		var data := load("%s/%s" % [ENEMY_DIR, file]) as EnemyData
		assert_not_null(data, "%s must load as EnemyData" % file)
		if data == null:
			continue
		assert_between(data.light_taken, 0, MAX_TAKEN, "%s light_taken" % file)
		assert_between(data.dark_taken, 0, MAX_TAKEN, "%s dark_taken" % file)


func _enemy_resource_files() -> Array[String]:
	var files: Array[String] = []
	for file in DirAccess.get_files_at(ENEMY_DIR):
		if file.ends_with(".tres"):
			files.append(file)
	return files

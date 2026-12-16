extends GutTest

## Plain words for an enemy's Light and Dark multipliers, shared by the battle panel
## and the codex.


func test_lines_table_words_each_multiplier() -> void:
	# [light_taken, dark_taken, expected lines]
	var cases: Array[Array] = [
		[1000, 1000, []],
		[1300, 1000, ["Weak to Light (+30%)"]],
		[1000, 800, ["Resists Dark (-20%)"]],
		[1300, 700, ["Weak to Light (+30%)", "Resists Dark (-30%)"]],
		[700, 1300, ["Resists Light (-30%)", "Weak to Dark (+30%)"]],
		[1500, 500, ["Weak to Light (+50%)", "Resists Dark (-50%)"]],
		[900, 1100, ["Resists Light (-10%)", "Weak to Dark (+10%)"]],
		[0, 1000, ["Immune to Light"]],
		[1000, 0, ["Immune to Dark"]],
	]

	for row in cases:
		var lines := AffinityText.lines(row[0], row[1])

		assert_eq(Array(lines), row[2], "%d / %d" % [row[0], row[1]])


func test_lines_for_enemy_data_reads_both_multipliers() -> void:
	var data := TestHelpers.create_affinity_enemy_data(1200, 800)

	var lines := AffinityText.for_enemy(data)

	assert_eq(Array(lines), ["Weak to Light (+20%)", "Resists Dark (-20%)"])


func test_lines_use_only_plain_ascii() -> void:
	for taken in range(0, 1600, 100):
		for line in AffinityText.lines(taken, 1500 - taken):
			for character in line:
				assert_lt(character.unicode_at(0), 128, line)

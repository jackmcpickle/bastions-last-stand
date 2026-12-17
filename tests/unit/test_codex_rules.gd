extends GutTest

## How the codex counts unknown categories and writes itself for the save file.


func _codex_with(entries: Array) -> CodexProgress:
	var codex := CodexProgress.new()
	for entry: Array in entries:
		codex.record(entry[0], entry[1])
	return codex


func test_count_of_an_unknown_category_is_zero() -> void:
	var codex := _codex_with([["towers", "archer"]])

	var count := codex.count("spells")

	assert_eq(count, 0)


func test_to_dict_lists_each_category_in_sorted_order() -> void:
	var codex := _codex_with([["enemies", "runner"], ["enemies", "grunt"], ["towers", "frost"]])
	codex.record("towers", "archer")

	var data := codex.to_dict()

	assert_eq(data, {"towers": ["archer", "frost"], "upgrades": [], "enemies": ["grunt", "runner"]})


func test_to_dict_is_the_same_whatever_order_things_were_found() -> void:
	var forwards := _codex_with([["enemies", "grunt"], ["enemies", "runner"]])
	var backwards := _codex_with([["enemies", "runner"], ["enemies", "grunt"]])

	var forward_ids: Array = forwards.to_dict().enemies
	var backward_ids: Array = backwards.to_dict().enemies

	assert_eq(forward_ids, backward_ids)

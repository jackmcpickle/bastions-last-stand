extends GutTest

## The talent map: two paths leading away from the castle that open as the player takes
## talents and the campaign unlocks defenses.

const TALENTS := preload("res://ui/screens/talents.tscn")
const SCHOOLS := {"light": ["purity", "righteousness"], "dark": ["nightmare", "infernal"]}

var _sandbox := ProgressionSandbox.new("user://test_talent_map.save")


func before_each() -> void:
	_sandbox.enter()


func after_each() -> void:
	_sandbox.leave()


## Picks a side and clears `flawless` levels, each worth three points.
func _start(side: String, flawless := 0) -> void:
	ProgressionManager.choose_side(side)
	var levels := ProgressionManager.campaign_levels()
	ProgressionManager.completed_levels = {}
	for i in flawless:
		ProgressionManager.completed_levels[levels[i].id] = {"normal": 3}


func _open() -> Control:
	return add_child_autofree(TALENTS.instantiate())


func _node(screen: Control, talent_id: String) -> TalentNode:
	return screen.get_node("Map/" + talent_id)


## Taps a talent on the map and returns the strip that then describes it.
func _row(screen: Control, talent_id: String) -> TalentRow:
	_node(screen, talent_id).pressed.emit()
	return screen.get_node("Details")


func test_map_shows_only_the_sides_twelve_talents_leading_away_from_the_castle() -> void:
	for side: String in SCHOOLS:
		_start(side)
		var map: TalentMap = _open().get_node("Map")
		assert_eq(map.nodes.size(), 12, side)
		assert_eq(map.schools, SCHOOLS[side] as Array[String])
		for tall: bool in [false, true]:
			map.layout(tall)
			var middle := map._middle()
			for id: String in map.nodes:
				var school: String = TalentTable.TALENTS[id].school
				assert_has(SCHOOLS[side], school)
				var axis := Vector2.DOWN if tall else Vector2.RIGHT
				var out := (map.spot(id) - middle).dot(axis)
				assert_eq(out < 0, school == SCHOOLS[side][0], id)
				var before := TalentTree.previous(id)
				if before != "":
					var nearer := (map.spot(before) - middle).dot(axis)
					assert_gt(absf(out), absf(nearer), id)


func test_it_opens_on_the_nearest_talent_to_buy() -> void:
	_start("light", 1)
	assert_eq(_open().get_node("Details").talent_id, "purity_lightwells_grace")
	ProgressionManager.buy_talent("purity_lightwells_grace", 1)
	ProgressionManager.buy_talent("purity_lightwells_grace", 2)
	assert_eq(_open().get_node("Details").talent_id, "purity_lightwells_grace", "No points left")


func test_buying_a_talent_opens_the_ones_behind_it() -> void:
	_start("light", 1)
	var screen := _open()
	var strip := _row(screen, "purity_radiance")

	assert_true(strip.get_node("Buy").disabled)
	assert_eq(strip.get_node("Reason").text, "Take Lightwell's Grace first")
	assert_eq(_node(screen, "purity_radiance").get_node("Name").text, "", "Quiet until reached")

	_row(screen, "purity_lightwells_grace").get_node("Buy").pressed.emit()

	assert_eq(_node(screen, "purity_radiance").get_node("Name").text, "Radiance")
	assert_false(_row(screen, "purity_radiance").get_node("Buy").disabled)
	assert_eq(strip.get_node("Reason").text, "")


func test_a_talent_waits_for_its_defense() -> void:
	_start("dark", 1)
	ProgressionManager.buy_talent("nightmare_dread", 1)
	var screen := _open()
	var strip := _row(screen, "nightmare_hex")

	assert_true(strip.get_node("Buy").disabled)
	assert_eq(strip.get_node("Reason").text, "Reach level 3 to unlock Mortar")
	assert_eq(_node(screen, "nightmare_hex").get_node("Name").text, "Level 3")

	_start("dark", 2)
	screen.refresh()

	assert_false(strip.get_node("Buy").disabled)
	assert_eq(_node(screen, "nightmare_hex").get_node("Name").text, "Hex")


func test_ranks_from_before_the_paths_can_still_be_raised() -> void:
	_start("light", 3)
	ProgressionManager.talents = TalentProgress.from_dict(
		{"current_faction": "light", "talent_ranks": {"righteousness_conviction": 1}}
	)
	var strip := _row(_open(), "righteousness_conviction")

	assert_false(strip.get_node("Buy").disabled)
	strip.get_node("Buy").pressed.emit()

	assert_eq(ProgressionManager.talent_rank("righteousness_conviction"), 2)


func test_stops_and_names_do_not_overlap_and_stay_on_the_map() -> void:
	for side: String in SCHOOLS:
		_start(side, 10)
		var screen := _open()
		var map: TalentMap = screen.get_node("Map")
		for tall: bool in [false, true]:
			screen._layout(tall)
			var bounds := Rect2(Vector2.ZERO, map.size)
			var boxes: Array[Rect2] = [Rect2(map._middle() - Vector2.ONE * 52, Vector2.ONE * 104)]
			for school in map.schools:
				boxes.append(map.get_node(school).get_rect())
				boxes.append(map.get_node(school + "_spent").get_rect())
			for id: String in map.nodes:
				var node: TalentNode = map.nodes[id]
				var caption: Label = node.get_node("Name")
				var words := ThemeDB.fallback_font.get_string_size(
					TalentTable.TALENTS[id].name, 0, -1, 16
				)
				var under := Rect2(
					node.position + Vector2(40 - words.x / 2, caption.position.y), words
				)
				boxes.append(node.get_rect())
				boxes.append(under)
			for i in boxes.size():
				assert_true(bounds.encloses(boxes[i]), "%s %s box %d" % [side, tall, i])
				for j in i:
					assert_false(boxes[i].intersects(boxes[j]), "%s %s %d %d" % [side, tall, i, j])


func test_rotation_puts_the_map_back() -> void:
	_start("light")
	var screen := _open()
	var strip: TalentRow = screen.get_node("Details")
	var node := _node(screen, "purity_clarity")
	var wide := [node.position, strip.get_rect()]
	screen._layout(true)
	var canvas := Rect2(Vector2.ZERO, Vector2(PortraitLayout.TALL))
	assert_true(canvas.encloses(node.get_global_rect()))
	assert_true(canvas.encloses(strip.get_global_rect()))
	assert_false(strip.get_global_rect().intersects(screen.get_node("Map").get_global_rect()))
	screen._layout(false)
	assert_eq([node.position, strip.get_rect()], wide)


func test_enter_on_a_talent_goes_to_buy_and_up_returns() -> void:
	_start("light", 3)
	var screen := _open()
	var buy: Button = screen.get_node("Details/Buy")
	var enter := InputEventAction.new()
	enter.action = "ui_accept"
	enter.pressed = true
	for id: String in ["righteousness_smite", "purity_lightwells_grace"]:
		var node := _node(screen, id)
		node.grab_focus()
		node._gui_input(enter)

		assert_true(buy.has_focus(), id)
		assert_eq(screen.get_node("Details").talent_id, id)
		assert_eq(buy.get_node(buy.focus_neighbor_top), node)

	var shut := _node(screen, "purity_benediction")
	shut.grab_focus()
	shut._gui_input(enter)
	assert_true(shut.has_focus(), "Nothing to buy yet")

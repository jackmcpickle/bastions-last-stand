extends GutTest

## Each side defends its own castle. Quick play shows the saved side's castle,
## and a battle without any side shows the Light one, like its towers.

const SAVE := "user://test_side_castles.save"
const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const KEEP := preload("res://assets/pixel/keep.png")

var _original_path: String
var _original_level: LevelData


func before_each() -> void:
	_original_path = ProgressionManager.save_path
	_original_level = ProgressionManager.current_level
	ProgressionManager.save_path = SAVE
	_remove_save()
	_reset()


func after_each() -> void:
	_remove_save()
	ProgressionManager.save_path = _original_path
	ProgressionManager.current_level = _original_level
	_reset()


func _reset() -> void:
	ProgressionManager.unlocked_levels.assign(["ch1_lv1"])
	ProgressionManager.completed_levels = {}
	ProgressionManager.unlocked_chapters.assign(["chapter_1"])
	ProgressionManager.total_gold = 0
	ProgressionManager.talents = TalentProgress.new()
	ProgressionManager.inactive_campaigns = {}
	ProgressionManager.story_seen.clear()
	ProgressionManager.codex = CodexProgress.new()


func _remove_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


## Writes a save for the side, then reads it back as a fresh launch would.
func _load_save_with(side: String) -> void:
	ProgressionManager.choose_side(side)
	_reset()
	ProgressionManager.load_progression()


func _open(campaign: bool) -> Control:
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[0] if campaign else null
	var battle: Control = SCREEN.instantiate()
	add_child_autofree(battle)
	return battle


func test_save_path_is_not_the_player_save() -> void:
	assert_ne(ProgressionManager.save_path, ProgressionManager.SAVE_PATH)


func test_texture_returns_a_different_castle_for_each_side() -> void:
	var light := CastleArt.texture("light")
	var dark := CastleArt.texture("dark")
	var plain := CastleArt.texture("")

	assert_not_null(light)
	assert_not_null(dark)
	assert_eq(plain, KEEP, "No side keeps the original castle")
	assert_ne(light, dark)
	assert_ne(light, plain)
	assert_ne(dark, plain)
	assert_ne(light.get_image().get_data(), dark.get_image().get_data())
	assert_ne(light.get_image().get_data(), plain.get_image().get_data())
	assert_ne(dark.get_image().get_data(), plain.get_image().get_data())


func test_texture_unknown_side_falls_back_to_the_original_castle() -> void:
	assert_eq(CastleArt.texture("neutral"), KEEP)
	assert_eq(CastleArt.texture("Light"), KEEP)


func test_texture_every_castle_has_the_same_size_and_single_frame() -> void:
	for side: String in ["light", "dark"]:
		var castle := CastleArt.texture(side)

		assert_eq(castle.get_size(), KEEP.get_size(), side)
		assert_eq(castle.get_size(), Vector2(40, 40), side)
		assert_eq(castle.get_image().get_format(), KEEP.get_image().get_format(), side)


func test_texture_every_castle_stands_on_the_bottom_edge_and_fills_its_width() -> void:
	for side: String in ["light", "dark", ""]:
		var used := CastleArt.texture(side).get_image().get_used_rect()

		assert_eq(used.end.y, 40, "%s castle rests on the tile's bottom edge" % side)
		assert_eq(used.position.x, 0, side)
		assert_eq(used.size.x, 40, side)


func test_battle_campaign_with_a_light_save_shows_the_light_castle() -> void:
	_load_save_with("light")

	var battle := _open(true)

	assert_eq(battle.game_state.talents.side, "light")
	assert_eq(battle.art["keep"], CastleArt.texture("light"))


func test_battle_campaign_with_a_dark_save_shows_the_dark_castle() -> void:
	_load_save_with("dark")

	var battle := _open(true)

	assert_eq(battle.game_state.talents.side, "dark")
	assert_eq(battle.art["keep"], CastleArt.texture("dark"))


func test_quick_play_shows_the_saved_sides_castle_without_its_rules() -> void:
	var plain_hp: int = _open(false).game_state.shrine.max_hp
	for side: String in ["light", "dark"]:
		_remove_save()
		_reset()
		_load_save_with(side)

		var battle: BattleScreen = _open(false)

		assert_eq(battle.art["keep"], CastleArt.texture(side))
		assert_eq(BoardPainter.CASTLE_ROWS[battle.painter.castle_row()], side)
		assert_eq(battle.painter._towers, DefenseSkin.sheet(side), "Castle and towers match")
		assert_eq(battle.game_state.talents.ranks, {}, "Quick play starts without talents")
		assert_eq(battle.game_state.shrine.max_hp, plain_hp)


func test_battle_without_a_side_shows_the_light_castle() -> void:
	for campaign: bool in [false, true]:
		var battle: BattleScreen = _open(campaign)

		assert_eq(battle.art["keep"], CastleArt.texture("light"))
		assert_eq(BoardPainter.CASTLE_ROWS[battle.painter.castle_row()], "light")
		assert_eq(battle.game_state.talents.ranks, {})


func test_tapping_the_quick_play_castle_still_only_explains() -> void:
	_load_save_with("dark")
	var battle: BattleScreen = _open(false)
	var visited: Array[String] = []
	battle.castle.navigate = func(scene: String) -> void: visited.append(scene)

	battle.castle.tap()

	assert_eq(battle.wheel.notice, "Endless play teaches a talent every 5 waves")
	assert_true(visited.is_empty())
	battle.game_state.damage_shrine(1)
	assert_eq(battle.painter._struck, battle.painter.clock, "A hit still shakes it")


func test_battle_castle_health_is_the_same_for_every_side() -> void:
	var plain: int = _open(true).game_state.shrine.max_hp
	for side: String in ["light", "dark"]:
		_remove_save()
		_reset()
		_load_save_with(side)

		assert_eq(_open(true).game_state.shrine.max_hp, plain, side)


func test_hub_shows_the_saved_sides_castle() -> void:
	_load_save_with("light")

	var hub: Control = load("res://ui/screens/main_hub.tscn").instantiate()
	add_child_autofree(hub)

	assert_eq(hub.castle, CastleArt.texture("light"))


func test_title_opens_with_the_saved_castle() -> void:
	_load_save_with("dark")
	var title: Control = load("res://ui/screens/splash_screen.tscn").instantiate()
	add_child_autofree(title)
	assert_eq(title.castle(), CastleArt.texture("dark"))
	SceneManager.preview_side = "light"
	MusicPlayer.play_calm("light")


func test_each_campaign_stage_loads_its_own_ground_with_the_same_playable_grid() -> void:
	var levels := ProgressionManager.campaign_levels()
	var seen := {}
	for i in levels.size():
		ProgressionManager.current_level = levels[i]
		var battle = add_child_autofree(SCREEN.instantiate())
		var texture: Texture2D = battle.terrain
		assert_eq(texture.resource_path, "res://assets/pixel/terrain_%02d.png" % (i + 1))
		assert_false(seen.has(texture))
		seen[texture] = true
		assert_eq(texture.get_size() * 2, BoardGeometry.board.size)
		for y in 10:
			for x in 10:
				var cell := Vector2i(x, y)
				assert_eq(BoardGeometry.tile_at(BoardGeometry.center(cell)), cell)
	assert_eq(seen.size(), 10)


func test_quick_play_keeps_side_specific_terrain() -> void:
	_load_save_with("dark")
	assert_eq(_open(false).terrain, ValleyArt.SLATE)

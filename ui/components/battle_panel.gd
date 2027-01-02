class_name BattlePanel
extends RefCounted

## Draws the battle's result and the details of a selected defense or an inspected enemy.
## It only reads the battle, so none of this changes a result.

const GOLD := BattleScreen.GOLD
const MINT := BattleScreen.MINT
const INK := BattleScreen.INK
const WARM := BattleScreen.WARM
## The box the result's words are placed in, before it moves to its spot in the view
const SCROLL := Rect2(180, 452, 520, 184)
## How far below the middle of the view the result lies
const DROP := 184.0
## Size of the result's title, and the room it has before the stars of a campaign win
const TITLE_FONT := 36
const TITLE_WIDTH := 300.0
## How much larger the result is on a phone held upright
const TALL_SCALE := 1.35

var _battle: BattleScreen
## When the result first showed, on the painter's clock, or -1
var _result_at := -1.0


func _init(battle: BattleScreen) -> void:
	_battle = battle


## The result opens like a scroll. On a campaign win its stars land one by one.
func draw_result() -> void:
	if _result_at < 0:
		_result_at = _battle.painter.clock
	var age := INF if SceneManager.reduced_motion else _battle.painter.clock - _result_at
	var open := 1.0 - pow(1.0 - clampf(age / 0.35, 0, 1), 3)
	var area := _battle.camera.view
	_battle.draw_rect(area, Color("0b1025", 0.59 * open))
	if _battle.level:  # Lit above the shade, since a tap on it opens the talents
		_battle.draw_set_transform_matrix(_battle.camera.transform())
		_battle.painter.draw_castle()
		_battle.draw_set_transform_matrix(Transform2D.IDENTITY)
	var won := not _battle.game_state.is_game_over()
	var height := roundf(184 * open)
	var edge := GOLD if won else Color("ff806c")
	var zoom := _result_scale()
	_battle.draw_set_transform(
		scroll_box().position - SCROLL.position * zoom, 0, Vector2.ONE * zoom
	)
	_draw_scroll(age, open, won, height, edge)
	_battle.draw_set_transform(Vector2.ZERO)


func _result_scale() -> float:
	return TALL_SCALE if _battle.portrait else 1.0


## Where the result lies: low in the middle of the board, but clear of the castle, which
## stays in reach.
func scroll_box() -> Rect2:
	var area := _battle.camera.view
	var box := Rect2(Vector2.ZERO, SCROLL.size * _result_scale())
	box.position = area.get_center() + Vector2(0, DROP) - box.size / 2
	var castle := Rect2(_battle.camera.center(_battle.game_state.shrine.position), Vector2.ZERO)
	castle = castle.grow(BoardGeometry.TILE * 0.75 * _battle.camera.zoom)
	if box.intersects(castle):
		box.position.y = castle.position.y - box.size.y
		if box.position.y < area.position.y:
			box.position.y = castle.end.y
	return box


func _draw_scroll(age: float, open: float, won: bool, height: float, edge: Color) -> void:
	var box := SCROLL.grow_individual(0, (height - 184) / 2, 0, (height - 184) / 2)
	RuneBox.paint(_battle, box, Color(INK, 0.97), edge)
	if open < 1.0:
		return
	var banner := "Shrine defended" if won else "Shrine lost"
	if _battle.game_state.wave_data.is_endless():
		banner = _battle.endless.text()
		_battle._text(218, 604, _battle.endless.best_text(), 19, GOLD)
	var prompt := "Press Space to retry"
	if _battle.portrait or TouchMode.on:
		prompt = "Tap Retry to play again"
	if _battle.following:
		prompt = "Next   •   " + _battle.following.display_name
	elif _battle.coach:
		banner = _battle.coach.banner()
		prompt = _battle.coach.prompt()
	elif _battle.level and won:
		banner = "Campaign cleared"
		prompt = "Return to Levels or replay this battle"
	var starred := _battle.level != null and won
	_battle._text(218, 516, banner, title_font(banner) if starred else TITLE_FONT, edge)
	_battle._text(218, 558, prompt, 21)
	if _battle.level:
		_battle._text(218, 604, _battle.castle.prompt(), 19, MINT)
	if not starred:
		return
	_battle._text(218, 582, rewards(), 16, GOLD)
	var stars := ProgressionManager.calculate_stars(
		_battle.game_state.shrine.hp, _battle.game_state.shrine.max_hp
	)
	for i in 3:
		var land := clampf((age - 0.45 - i * 0.22) / 0.2, 0, 1)
		var at := Vector2(552 + i * 50, 502)
		UiGlyphs.draw_star(_battle, at + Vector2(0, 3), 24, INK, true)
		UiGlyphs.draw_star(_battle, at, 20, Color("5a6088"), false)
		if i < stars and land > 0:
			UiGlyphs.draw_star(_battle, at, 22 + 30 * (1 - land), Color(GOLD, land), true)


## The font size that keeps a campaign win's title clear of the stars.
static func title_font(title: String) -> int:
	var font := ThemeDB.fallback_font
	var px := TITLE_FONT
	while font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > TITLE_WIDTH:
		px -= 1
	return px


## What a campaign win paid: its gold, and any talent points it added.
func rewards() -> String:
	var difficulty: String = ProgressionManager.current_difficulty
	var line := "+%d campaign gold" % _battle.level.difficulty_modifiers[difficulty].gold
	return line + "   •   " + _battle.talent_line if _battle.talent_line else line


## Wrapped text whose first line's top is at `y`. Returns where it ends.
func paragraph(x: int, y: int, body: String, px: int, width := 340, color := WARM) -> int:
	var font := ThemeDB.fallback_font
	var top := Vector2(x, y + font.get_ascent(px))
	_battle.draw_multiline_string(font, top, body, HORIZONTAL_ALIGNMENT_LEFT, width, px, -1, color)
	return y + int(font.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, width, px).y)


## The selection or the inspected enemy, in the wide screen's box
func draw_details() -> void:
	if not _battle.selection:
		draw_inspected()
		return
	var side := _battle._music_side()
	_battle._text(880, 292, _battle.selection.title(side), 19)
	_battle._text(880, 312, _battle.selection.role(side), 15, GOLD)
	_battle._text(880, 332, _battle.selection.status(), 15, MINT)
	draw_upgrades()


## How to beat the inspected enemy
func inspected_words() -> String:
	var data: EnemyData = _battle.inspected.data
	return _battle.coach.enemy_words(data) if _battle.coach else FieldGuide.text(data)


func draw_inspected() -> void:
	var state := _battle.game_state
	var lines := EnemyInspection.describe(_battle.inspected, state.balance_config)
	_battle._text(880, 294, lines[0], 19)
	_battle._text(880, 319, lines[1], 16, MINT)
	_battle._meter(
		Rect2(880, 326, 244, 8),
		float(_battle.inspected.hp) / _battle.inspected.max_hp,
		Color("ff806c")
	)
	var y := 18 + paragraph(880, 342, inspected_words(), 15)
	var step := mini(24, (582 - y) / maxi(1, lines.size() - 3))
	for i in range(2, lines.size()):
		_battle._text(880, y + (i - 2) * step, lines[i], 15, GOLD if i >= 4 else WARM)


func draw_upgrades() -> void:
	## Each path's effect, under the path's button, which names it.
	var options: Array = _battle._options()
	if options.is_empty():
		paragraph(880, 400, FieldGuide.text(_battle.selection.form()), 17)
	var font: int = _battle.selection_actions.DESCRIPTION_FONT
	for i in options.size():
		var top: Vector2 = _battle.selection_actions.description_rect(i).position
		_battle.draw_multiline_string(
			ThemeDB.fallback_font,
			Vector2(880, top.y + int(ThemeDB.fallback_font.get_ascent(font))),
			_battle.actions[i].tooltip_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			340,
			font,
			_battle.selection_actions.DESCRIPTION_LINES,
			WARM
		)

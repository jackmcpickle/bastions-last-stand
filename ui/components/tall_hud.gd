class_name TallHud
extends RefCounted

## The battle's controls on a phone held upright, in the same parts as the wide screen: a
## heading with the next wave's enemies under it, the board over the rest of the screen, and
## the details of a selected defense or inspected enemy over the half of the board it is not
## in. What to do next stands in a line of its own under the board, above the buttons.

## The heading, and the enemies at its foot
const HEADING := Rect2(60, -120, 760, 192)
const COG := Rect2(740, -114, 72, 72)
const ROSTER := Rect2(72, 10, 736, 56)
const SPRITE := 44.0
const SMALL_SPRITE := 28.0
const ROSTER_FONT := 22
const RUSH_WIDTH := 74.0
## The most room one kind of enemy takes in the roster
const PITCH := 124.0
## The least that holds a full-size sprite and a count of two figures
const TIGHT := 84.0
## Where everything over the board lies. The line of guidance has the room under it, which
## it gives up to the button that calls the next wave.
const PANEL := Rect2(72, 84, 736, 954)
const GUIDE := Rect2(72, 1054, 736, 70)
const CALL := Rect2(304, 1052, 504, 74)
const ADD := Rect2(72, 1146, 220, 82)
const LAUNCH := Rect2(304, 1146, 504, 82)
## The foot of the screen, and how far up it reaches while the build list is open
const FOOT := 1046.0
const LIST_TOP := 752.0
const LIST_BUTTON := Vector2(362, 66)
const LIST_STEP := Vector2(374, 74)
## The details: the title's lines, then a row per upgrade path, then repair and sell
const UPGRADES_TOP := 104.0
const UPGRADE_STEP := 114.0
const UPGRADE := Vector2(296, 72)
const DESCRIPTION := Rect2(326, 0, 396, 4)  # Left edge, width and lines of a path's effect
const DESCRIPTION_FONT := 18
const DEAL := Vector2(346, 68)
const INSPECT_FONT := 20
const INSPECT_LINE := 28
const INSPECT_WIDTH := 696
const WARNING_LINE := 42
const BACK := Color("11162bf7")

var _battle: BattleScreen


func _init(battle: BattleScreen) -> void:
	_battle = battle


## The part of the screen the board shows through. The build list takes some of it, so a
## board that has nowhere to scroll keeps every tile in reach.
func view() -> Rect2:
	var area := BoardCamera.TALL_VIEW
	if _battle.adding:
		area.end.y = LIST_TOP - 6
	return _battle.coach.room(area) if _battle.coach else area


func layout() -> void:
	var boxes := {
		_battle.add_button: ADD,
		_battle.launch: LAUNCH,
		_battle.levels_button: ADD,
		_battle.retry_button: CALL,
		_battle.call_button.button: CALL,
		_battle.pause_button: COG,
		_battle.hud.closer: Rect2(742, 896, 66, 66),
		_battle.hud.further: Rect2(742, 970, 66, 66)
	}
	for button: Button in boxes:
		button.add_theme_font_size_override("font_size", 26)
		button.position = boxes[button].position
		button.size = boxes[button].size
	var row := 0
	for button: Button in _battle.buttons.values():
		button.add_theme_font_size_override("font_size", 20)
		button.position = Vector2(72 + LIST_STEP.x * (row % 2), LIST_TOP + LIST_STEP.y * (row >> 1))
		button.size = LIST_BUTTON
		row += 1


## True when the heading, the foot, the details or the call button lie over this point
func covers(point: Vector2) -> bool:
	return not _battle.camera.view.has_point(point) or details_box().has_point(point)


## Where the details lie, or an empty box without any: low on the screen, or high when the
## selection is down there.
func details_box() -> Rect2:
	if _battle.ended or not (_battle.selected or _battle.inspected):
		return Rect2()
	var at := Vector2(_battle.selected.position) if _battle.selected else _battle.inspected.grid_pos
	var box := Rect2(PANEL.position, Vector2(PANEL.size.x, _details_height()))
	var low := PANEL.end.y - box.size.y
	if _battle.camera.center(at).y + _battle.camera.tile_size() / 2 < low:
		box.position.y = low
	return box


func _details_height() -> float:
	if _battle.selected:
		return UPGRADES_TOP + UPGRADE_STEP * maxi(1, _battle._options().size()) + DEAL.y + 16
	return 84.0 + _guide_height() + INSPECT_LINE * (_inspected_lines().size() - 2) + 20.0


## Where the button of upgrade path `i` lies
func upgrade_rect(i: int) -> Rect2:
	var box := details_box()
	return Rect2(box.position + Vector2(16, UPGRADES_TOP + i * UPGRADE_STEP), UPGRADE)


## Where Repair, then Sell, lie under the upgrades
func deal_rect(i: int) -> Rect2:
	var box := details_box()
	return Rect2(Vector2(box.position.x + 16 + 358 * i, box.end.y - DEAL.y - 14), DEAL)


func draw(wave: int, guide: String) -> void:
	var s := _battle.game_state
	_battle.draw_rect(HEADING, BACK)
	_battle._text(72, -72, _battle.hud.title(), 28)
	_battle._text(560, -72, "%d gold" % s.gold, 27, _battle.GOLD)
	_battle._text(72, -29, _battle.hud.wave_text(wave), 24, _battle.MINT)
	_battle._text(330, -29, "Shrine  %d / %d" % [s.shrine.hp, s.shrine.max_hp], 24)
	_battle._meter(Rect2(72, -16, 736, 12), float(s.shrine.hp) / s.shrine.max_hp, _battle.MINT)
	var foot := _battle.camera.view.end.y if _battle.adding else FOOT
	_battle.draw_rect(Rect2(60, foot, 760, 1240 - foot), BACK)
	if _battle.ended:
		var report := "%d kills   •   %d leaks" % [s.enemies_killed, s.enemies_leaked]
		_battle._text(72, 47, report, 24)
		return
	_draw_roster(OmenEffects.wave(s, wave))
	_draw_details()
	if not s.wave_in_progress:
		_draw_warnings()
	if guide and not _battle.call_button.button.visible:
		WideHud.notice(_battle, guide, GUIDE.get_center(), 25)


## Who comes in a wave, and how many of each. It stays up during the wave.
func _draw_roster(wave: SingleWaveData) -> void:
	if wave.is_rush:
		_battle._text(int(ROSTER.position.x), 47, "RUSH", 22, _battle.GOLD)
	var spots := roster_spots(wave)
	for i in spots.size():
		var side := int(spots[i].size.y)
		var spawn := wave.spawns[i]
		var middle := spots[i].get_center().y
		_battle._sprite(spawn.enemy_id, Vector2(spots[i].position.x + side / 2.0, middle), side)
		var at := Vector2i(int(spots[i].position.x) + side + 2, int(middle) + 8)
		_battle._text(at.x, at.y, "x%d" % spawn.count, ROSTER_FONT, _battle.WARM)


## Where each kind stands: in one row, or in two smaller ones when there are many
func roster_spots(wave: SingleWaveData) -> Array[Rect2]:
	var left := ROSTER.position.x + (RUSH_WIDTH if wave.is_rush else 0.0)
	var count := wave.spawns.size()
	var fits := (ROSTER.end.x - left) / count >= TIGHT
	var columns := count if fits else ceili(count / 2.0)
	var side := SPRITE if fits else SMALL_SPRITE
	var pitch := minf(PITCH, floorf((ROSTER.end.x - left) / columns))
	var row_height := ROSTER.size.y if fits else ROSTER.size.y / 2
	var spots: Array[Rect2] = []
	for i in count:
		var middle := ROSTER.position.y + row_height * (floori(i / float(columns)) + 0.5)
		spots.append(Rect2(left + pitch * (i % columns), middle - side / 2.0, pitch, side))
	return spots


## Where the warnings about the next wave lie, or an empty box without any. They make way
## for an enemy gate and, as on a wide screen, leave the tiles under them open for building.
func warning_box() -> Rect2:
	var s := _battle.game_state
	var idle := not (_battle.ended or s.wave_in_progress or _battle.selected or _battle.inspected)
	if not idle or s.current_wave >= s.wave_data.get_total_waves():
		return Rect2()
	var lines := _battle.hud.warnings().size()
	if lines == 0:
		return Rect2()
	var box := Rect2(PANEL.position, Vector2(PANEL.size.x, lines * WARNING_LINE + 10))
	if _battle.omen_picker.visible:
		return box
	var gates: Array[Rect2] = _battle.hud.gate_boxes()
	gates.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y < b.position.y)
	var moved := box
	for gate in gates:
		if moved.intersects(gate):
			moved.position.y = gate.end.y + WideHud.GATE_GAP
	return moved


func _draw_warnings() -> void:
	var box := warning_box()
	if not box.has_area():
		return
	RuneBox.button(Color("11162bf0"), _battle.GOLD, 0)._draw(_battle.get_canvas_item(), box)
	var y := box.position.y + 5
	for threat in _battle.hud.warnings():
		var color := WaveWarning.CORAL if threat.fresh else _battle.GOLD
		var line := int(y) + 29
		_battle._sprite(threat.enemy, Vector2(box.position.x + 30, y + WARNING_LINE / 2.0), 36)
		_battle._text(int(box.position.x) + 58, line, WaveWarning.title(threat), 22, color)
		_battle._text(int(box.position.x) + 340, line, WaveWarning.advice(threat), 22, _battle.WARM)
		y += WARNING_LINE


func _draw_details() -> void:
	var box := details_box()
	if not box.has_area():
		return
	RuneBox.paint(_battle, box, Color("16192ff7"), _battle.GOLD)
	var x := int(box.position.x) + 20
	var y := int(box.position.y)
	if _battle.inspected and not _battle.selected:
		_draw_inspected(x, y)
		return
	var side := _battle._music_side()
	_battle._text(x, y + 38, _battle.selection.title(side), 25)
	_battle._text(x, y + 64, _battle.selection.role(side), 19, _battle.GOLD)
	_battle._text(x, y + 90, _battle.selection.status(), 19, _battle.MINT)
	var options: Array = _battle._options()
	for i in maxi(1, options.size()):
		var words: String = FieldGuide.text(_battle.selection.form())
		if i < options.size():
			words = _battle.actions[i].tooltip_text
		_battle.draw_multiline_string(
			ThemeDB.fallback_font,
			Vector2(box.position.x + DESCRIPTION.position.x, upgrade_rect(i).position.y + 16),
			words,
			HORIZONTAL_ALIGNMENT_LEFT,
			DESCRIPTION.size.x,
			DESCRIPTION_FONT,
			int(DESCRIPTION.size.y),
			_battle.WARM
		)


func _inspected_lines() -> Array:
	return EnemyInspection.describe(_battle.inspected, _battle.game_state.balance_config)


func _guide_height() -> float:
	var words := FieldGuide.text(_battle.inspected.data)
	return ThemeDB.fallback_font.get_multiline_string_size(words, 0, INSPECT_WIDTH, INSPECT_FONT).y


func _draw_inspected(x: int, y: int) -> void:
	var enemy := _battle.inspected
	var lines := _inspected_lines()
	_battle._text(x, y + 38, lines[0], 25)
	_battle._text(x + 420, y + 38, lines[1], 22, _battle.MINT)
	var left := float(enemy.hp) / enemy.max_hp
	_battle._meter(Rect2(x, y + 50, INSPECT_WIDTH, 12), left, Color("ff806c"))
	var words := FieldGuide.text(enemy.data)
	var end := _battle.panel.paragraph(x, y + 74, words, INSPECT_FONT, INSPECT_WIDTH)
	for i in range(2, lines.size()):
		var color := _battle.GOLD if i >= 4 else _battle.WARM
		_battle._text(x, end + (i - 1) * INSPECT_LINE, lines[i], INSPECT_FONT, color)


## The part of the view the notices leave clear, for the arrows to gates out of sight
func clear_view() -> Rect2:
	var area := _battle.camera.view
	var taken := maxf(0, warning_box().end.y - area.position.y)
	return area.grow_side(SIDE_TOP, -taken)

class_name WideHud
extends RefCounted

## The battle's controls: a bar along the top, the next wave's enemies under it, and the
## details of a selected defense or inspected enemy over the half of the board it is not in,
## where `shift()` moves them. TallHud does the same for a phone held upright.

const BAR := Rect2(16, 6, 1248, 70)
const DETAILS := Rect2(852, 206, 396, 392)
## Moves the details to the left half of the board
const LEFT := Vector2(-820, 0)
const MIDDLE := 640.0
## Where the roster starts, and the room each kind of enemy takes in it
const ROSTER := Rect2(16, 78, 78, 36)
const WARNING_WIDTH := 430.0
## The room the roster and the warnings keep from an enemy gate they moved aside for, and the
## furthest right they go, which leaves the omens in force in sight
const GATE_GAP := 6.0
const ROSTER_END := 1150.0
## How far inside the view the markers of gates out of sight stand
const MARGIN := 34.0
const CORAL := Color("ff897c")
## The launch button on a touchscreen, which takes the zoom buttons' room
const TOUCH_LAUNCH := Rect2(748, 18, 364, 46)
const PINCH := "Pinch to zoom in and out of the map"

var closer: Button
var further: Button
var _battle: BattleScreen


func _init(battle: BattleScreen) -> void:
	_battle = battle


func place() -> void:
	closer = _zoom_button("+", "Closer (+)", BoardCamera.STEP)
	further = _zoom_button("-", "Further (-)", 1 / BoardCamera.STEP)
	layout(false)


## Fits the view and the controls to a wide or a tall screen.
func layout(tall: bool) -> void:
	frame()
	_battle.wheel.view_bounds = TallHud.PANEL if tall else _battle.wheel.VIEW
	_battle.pause_button.text = "" if tall else "Settings"
	_battle.pause_button.icon = UiGlyphs.icon("cog", 40) if tall else null
	_battle.pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in ["normal", "hover", "pressed", "disabled"]:  # The cog stands in the middle
		_battle.pause_button.get_theme_stylebox(state).content_margin_left = 4 if tall else 10
	if tall:
		_battle.tall_hud.layout()
		refresh()
		return
	var boxes := {
		_battle.launch: TOUCH_LAUNCH if TouchMode.on else Rect2(748, 18, 230, 46),
		_battle.call_button.button: Rect2(748, 80, 230, 42),
		further: Rect2(992, 18, 56, 46),
		closer: Rect2(1056, 18, 56, 46),
		_battle.pause_button: Rect2(1126, 18, 128, 46),
		_battle.levels_button: Rect2(1126, 18, 128, 46)
	}
	for button: Button in boxes:
		var zooms := button in [closer, further]
		button.add_theme_font_size_override("font_size", 26 if zooms else 18)
		button.position = boxes[button].position
		button.size = boxes[button].size
	refresh()


## Gives the board the part of the screen that is free of controls.
func frame() -> void:
	var camera := _battle.camera
	camera.frame(_battle.tall_hud.view() if _battle.portrait else _wide_view())
	if _battle.coach:
		_battle.coach.place()
		camera.fit()  # Every tile a card talks about stays in sight
	var weather: Control = _battle.get_node("Weather")  # Never over the controls
	weather.position = camera.view.position
	weather.size = camera.view.size


## The board's part of a wide screen, less the room of a lesson's note
func _wide_view() -> Rect2:
	return _battle.coach.room(BoardCamera.VIEW) if _battle.coach else BoardCamera.VIEW


## Two fingers do the work of the zoom buttons on a touchscreen. Elsewhere a button goes grey
## once the camera can go no further that way.
func refresh() -> void:
	if not closer:
		return
	var open := _battle.adding or _battle.selected != null or _battle.inspected != null
	open = open or _battle.coach != null  # Upright they would lie over the lesson's note
	var shown := not _battle.ended and not TouchMode.on and not (_battle.portrait and open)
	closer.visible = shown
	further.visible = shown
	closer.disabled = _battle.camera.zoom >= BoardCamera.CLOSEST
	further.disabled = not _battle.camera.is_close()


func _zoom_button(caption: String, tip: String, factor: float) -> Button:
	var button := _battle._button(Vector2.ZERO, 56, caption, _zoom.bind(factor))
	button.tooltip_text = tip
	_battle.move_child(button, _battle.launch.get_index())  # Under the settings menu
	button.get_theme_stylebox("normal").content_margin_left = 4
	return button


func _zoom(factor: float) -> void:
	if not _battle.paused and _battle.camera.zoom_by(factor):
		_battle.show_view()


## How far the details stand from their usual place
func shift() -> Vector2:
	var at := Vector2.ZERO
	if _battle.selected:
		at = Vector2(_battle.selected.position)
	elif _battle.inspected:
		at = _battle.inspected.grid_pos
	return LEFT if _battle.camera.center(at).x > MIDDLE else Vector2.ZERO


## True when the bar, the roster or the details lie over this point, so the board must not
## take the press.
func covers(point: Vector2) -> bool:
	if _battle.portrait:
		return _battle.tall_hud.covers(point)
	return (
		BAR.has_point(point)
		or roster_box().has_point(point)
		or _battle.call_button.covers(point)
		or (_battle.coach != null and _battle.coach.covers(point))
		or (
			not _battle.ended
			and (_battle.selected != null or _battle.inspected != null)
			and Rect2(DETAILS.position + shift(), DETAILS.size).has_point(point)
		)
	)


## The tile under a point, or NO_TILE behind the controls, so hotkeys never build unseen.
func tile_at(point: Vector2) -> Vector2i:
	return BoardGeometry.NO_TILE if covers(point) else _battle.camera.tile_at(point)


func title() -> String:
	if _battle.coach:
		return _battle.coach.title()
	return _battle.level.display_name if _battle.level else "Endless play"


## Endless play has no last wave to count toward.
func wave_text(wave: int) -> String:
	var waves := _battle.game_state.wave_data
	if waves.is_endless():
		return "Wave  %d" % wave
	return "Wave  %d / %d" % [wave, waves.get_total_waves()]


func draw(wave: int, label: String, guide: String) -> void:
	var s := _battle.game_state
	RuneBox.paint(_battle, BAR, Color("16192ff7"), _battle.GOLD)
	_battle._text(36, 36, title(), 20)
	_battle._text(36, 62, label if s.wave_in_progress or _battle.ended else guide, 15, _battle.MINT)
	_battle._text(390, 36, wave_text(wave), 19)
	_battle._text(390, 62, "%d gold" % s.gold, 19, _battle.GOLD)
	_battle._text(540, 36, "Shrine  %d / %d" % [s.shrine.hp, s.shrine.max_hp], 18)
	_battle._meter(Rect2(540, 48, 188, 10), float(s.shrine.hp) / s.shrine.max_hp, _battle.MINT)
	if _battle.ended:  # In the room the zoom buttons leave
		_battle._text(996, 36, "%d kills" % s.enemies_killed, 17)
		_battle._text(996, 62, "%d leaks" % s.enemies_leaked, 17)
		return
	if not (_battle.selected or _battle.inspected):
		if not s.wave_in_progress:
			_draw_roster(OmenEffects.wave(s, wave))
			_draw_warnings()
		return
	RuneBox.paint(
		_battle, Rect2(DETAILS.position + shift(), DETAILS.size), Color("16192ff7"), _battle.GOLD
	)
	_battle.draw_set_transform(shift())
	_battle.panel.draw_details()
	_battle.draw_set_transform(Vector2.ZERO)


## Where the next wave's roster lies, or an empty box while it is hidden
func roster_box() -> Rect2:
	var s := _battle.game_state
	var hidden := _battle.portrait or _battle.ended or s.wave_in_progress
	hidden = hidden or s.current_wave >= s.wave_data.get_total_waves()
	if hidden or _battle.selected or _battle.inspected:
		return Rect2()
	return _roster_rect(OmenEffects.wave(s, s.current_wave + 1))


## Where the warnings about the next wave lie, or an empty box without any. It is not in
## covers(): the tiles under it stay open for building, as small maps cannot scroll them out.
func warning_box() -> Rect2:
	var roster := roster_box()
	var lines := warnings().size() if roster.has_area() else 0
	if lines == 0:
		return Rect2()
	return _beside_gates(
		Rect2(roster.position.x, roster.end.y + 2, WARNING_WIDTH, lines * WaveWarning.LINE + 8)
	)


## `box` moved right, past every enemy gate it would hide. It stays put when there is no room,
## as on some maps while the omen cards take the right half of the screen.
func _beside_gates(box: Rect2) -> Rect2:
	var limit := OmenPicker.WIDE_CORNER.x if _battle.omen_picker.visible else roster_end()
	var gates := gate_boxes()
	gates.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	var moved := box
	for gate in gates:
		if moved.intersects(gate):
			moved.position.x = gate.end.x + GATE_GAP
	return moved if moved.end.x <= limit else box


## The omens in force line up from the right, so each one leaves the roster less room.
func roster_end() -> float:
	var omens := _battle.game_state.omens.taken.size()
	return minf(ROSTER_END, OmenBadges.UNDER_BAR.x - omens * OmenBadges.STEP - GATE_GAP)


## Where the enemy gates are on screen
func gate_boxes() -> Array[Rect2]:
	var gates: Array[Rect2] = []
	for gate in _battle.game_state.map_data.spawn_points:
		var tile := Rect2(_battle.camera.center(gate), Vector2.ZERO)
		gates.append(tile.grow(_battle.camera.tile_size() / 2))
	return gates


func warnings() -> Array[Dictionary]:
	var s := _battle.game_state
	return WaveWarning.threats(s, OmenEffects.wave(s, s.current_wave + 1))


func _draw_warnings() -> void:
	var box := warning_box()
	if not box.has_area():
		return
	_battle.draw_rect(box, Color("11162bd9"))
	var y := int(box.position.y) + 20
	for threat in warnings():
		var color := WaveWarning.CORAL if threat.fresh else _battle.GOLD
		_battle._text(int(box.position.x) + 10, y, WaveWarning.title(threat), 15, color)
		_battle._text(int(box.position.x) + 194, y, WaveWarning.advice(threat), 14, _battle.WARM)
		y += WaveWarning.LINE


## The room each kind takes. A long roster closes up while the omen cards lie beside it.
func _pitch(wave: SingleWaveData) -> float:
	if not _battle.omen_picker.visible:
		return ROSTER.size.x
	var room := OmenPicker.WIDE_CORNER.x - ROSTER.position.x - 16
	return minf(ROSTER.size.x, floorf((room - _lead(wave)) / wave.spawns.size()))


## What comes before the first kind
func _lead(wave: SingleWaveData) -> float:
	return 68.0 if wave.is_rush else 12.0


func _roster_rect(wave: SingleWaveData) -> Rect2:
	var width := _lead(wave) + _pitch(wave) * wave.spawns.size()
	return _beside_gates(Rect2(ROSTER.position, Vector2(width, ROSTER.size.y)))


## Who comes in the next wave, and how many of each
func _draw_roster(wave: SingleWaveData) -> void:
	var box := _roster_rect(wave)
	_battle.draw_rect(box, Color("11162bd9"))
	var x := int(box.position.x) + 8
	if wave.is_rush:
		_battle._text(x, 102, "RUSH", 16, _battle.GOLD)
		x += 56
	for spawn in wave.spawns:
		_battle._sprite(spawn.enemy_id, Vector2(x + 16, 96), 32)
		_battle._text(x + 36, 102, "x%d" % spawn.count, 15, _battle.WARM)
		x += int(_pitch(wave))


## Where the arrow for each enemy gate out of sight stands, and the gate it points to
func gate_arrows() -> Array[PackedVector2Array]:
	var clear := _battle.tall_hud.clear_view() if _battle.portrait else _battle.camera.view
	var inner := clear.grow(-MARGIN)
	var arrows: Array[PackedVector2Array] = []
	for gate in _battle.game_state.map_data.spawn_points:
		var there := _battle.camera.center(gate)
		if not _battle.camera.view.has_point(there):
			arrows.append([there.clamp(inner.position, inner.end), there])
	return arrows


## An arrow at the edge of the view toward every enemy gate that is out of sight.
func draw_gates() -> void:
	if _battle.ended:
		return
	for arrow in gate_arrows():
		var at := arrow[0]
		var heading := (arrow[1] - at).normalized()
		UiGlyphs.draw_arrow(_battle, at + Vector2(0, 2), 34, _battle.INK, heading)
		UiGlyphs.draw_arrow(_battle, at, 28, CORAL, heading)


## True in the first round on a touchscreen, until the player has zoomed
func teaches_pinch() -> bool:
	var s := _battle.game_state
	var first := s.current_wave == 0 or (s.current_wave == 1 and s.wave_in_progress)
	var busy := _battle.ended or _battle.adding or _battle.selected or _battle.inspected
	busy = busy or _battle.coach != null  # A lesson's map fits the screen
	return TouchMode.on and first and not busy and not CameraGestures.pinched


func draw_pinch_hint() -> void:
	if not teaches_pinch():
		return
	var view := _battle.camera.view
	if _battle.portrait:
		notice(_battle, PINCH, Vector2(view.get_center().x, TallHud.GUIDE.position.y - 34), 25)
	else:
		notice(_battle, PINCH, Vector2(view.get_center().x, view.end.y - 32), 19)


## One line in a dark box around `middle`, which reads over any ground
static func notice(canvas: CanvasItem, words: String, middle: Vector2, px: int) -> void:
	var font := ThemeDB.fallback_font
	var extent := font.get_string_size(words, 0, -1, px) + Vector2(px * 1.8, px * 0.7)
	var box := Rect2((middle - extent / 2).round(), extent.round())
	RuneBox.button(Color("11162bf0"), Color("82ecd3"), 0)._draw(canvas.get_canvas_item(), box)
	var at := box.position + Vector2(px * 0.9, px * 0.35 + font.get_ascent(px))
	canvas.draw_string(font, at, words, 0, -1, px, Color("fff1d8"))

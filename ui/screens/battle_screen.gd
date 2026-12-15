extends Control

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const ORIGIN := Vector2(360, 80)
const TILE := 56
const GOLD := Color("ffd585")
const MINT := Color("82ecd3")
const INK := Color("14182f")
const VALLEY := preload("res://assets/pixel/valley.png")
const KIT := {
	"archer": "Steady single-target fire",
	"cannon": "Splash damage",
	"frost": "Slow the front line",
	"flame": "Burn clustered enemies",
	"lightning": "Chain damage",
	"support": "Boost nearby towers",
	"wall": "Redirect enemies • 1 tile"
}

var game_state := GameState.new()
var level: LevelData
var following: LevelData
var leave_dialog: ConfirmationDialog
var processor: TickProcessor
var audio := AudioStreamPlayer.new()
var choice := ""
var selection: DefenseSelection.PanelData
var selected: RefCounted:
	get:
		return selection.target() if selection else null
	set(value):
		selection = DefenseSelection.create(value)
		if value:
			inspected = null
var repeating := false
var ended := false
var paused := false
var speed := 1
var elapsed := 0.0
var effects := preload("res://visuals/effects/battle_effects.gd").new()
var art := {}
var buttons := {}
var actions := []
var repair_button: Button
var pause_button: Button
var menu := preload("res://ui/screens/pause_menu.gd").new()
var launch: Button
var pace: Button
var hint := ""
var dragging := false
var hover := Vector2i(-1, -1)
var inspected: SimEnemy


func _ready() -> void:
	add_child(audio)
	pause_button = _button(Vector2(984, 16), 244, "Pause & settings   ·   Esc", _toggle_pause)
	level = ProgressionManager.current_level
	var config := CAMPAIGN.for_level(level)
	_register_data_to_state(game_state)
	var waves := CAMPAIGN.waves_for_level(level)
	game_state.initialize_with_config(TestMap.create(), waves, config, 12345)
	processor = TickProcessor.new(game_state)
	effects.bind(game_state, ORIGIN)
	game_state.tower_placed.connect(_on_game_state_tower_placed)
	game_state.wall_placed.connect(_on_game_state_wall_placed)
	game_state.enemy_spawned.connect(_on_game_state_enemy_spawned)
	for key in KIT.keys() + ["keep"] + game_state.enemy_registry.keys():
		art[key] = load("res://assets/pixel/%s.png" % key)
	var row := 0
	for key in KIT:
		var cost := config.wall_cost if key == "wall" else game_state.get_tower_data(key).base_cost
		var b := _button(
			Vector2(52, 173 + row * 60),
			244,
			"  %s     %d g" % [key.capitalize(), cost],
			_choose.bind(key)
		)
		b.icon = art[key]
		b.add_theme_constant_override("icon_max_width", 32)
		b.expand_icon = true
		b.tooltip_text = KIT[key]
		if key != "wall":
			var preview := SimTower.new()
			preview.initialize(
				game_state.get_tower_data(key), Vector2i.ZERO, config.tower_damage_multiplier
			)
			b.tooltip_text += DefenseSelection.stats(preview)
		b.set_drag_forwarding(_drag_defense.bind(key), Callable(), Callable())
		buttons[key] = b
		row += 1
	for i in 3:
		actions.append(_button(Vector2(984, 336 + i * 55), 244, "", _action.bind(i)))
	repair_button = _button(Vector2(984, 501), 244, "", _repair_wall)
	repair_button.tooltip_text = "Restore all HP for the wall price plus its upgrades."
	launch = _button(Vector2(360, 655), 560, "", _launch)
	launch.add_theme_font_size_override("font_size", 21)
	pace = _button(Vector2(984, 574), 244, "Speed   1×", _speed)
	_button(Vector2(52, 656), 244, "‹   Levels", _levels)
	leave_dialog = ConfirmationDialog.new()
	leave_dialog.title = "Leave battle?"
	leave_dialog.dialog_text = "This attempt will end. Cleared levels stay unlocked."
	leave_dialog.ok_button_text = "Leave battle"
	leave_dialog.cancel_button_text = "Keep playing"
	leave_dialog.confirmed.connect(_return_to_levels)
	menu.hide()
	menu.resume_requested.connect(_toggle_pause)
	menu.levels_requested.connect(_levels)
	menu.speed_requested.connect(_set_speed)
	add_child(menu)
	_set_speed(SceneManager.game_speed)
	add_child(leave_dialog)
	_choose(choice)


func _button(pos: Vector2, width: int, caption: String, callback: Callable) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(width, 46)
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color("fff1d8"))
	for style in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("303655") if style == "normal" else Color("475178")
		if style == "disabled":
			box.bg_color = INK
		box.border_width_bottom = 3
		box.border_color = Color("090e22")
		box.content_margin_left = 10
		b.add_theme_stylebox_override(style, box)
	b.pressed.connect(callback)
	add_child(b)
	return b


func _toggle_pause() -> void:
	if ended or leave_dialog.visible:
		return
	paused = not paused
	menu.visible = paused
	if paused:
		audio.stop()
	_refresh()


func _cue(key: String) -> void:
	if SceneManager.sfx_muted or DisplayServer.get_name() == "headless":
		return
	audio.volume_db = linear_to_db(SceneManager.sfx_volume * 0.35)
	audio.stream = load("res://assets/audio/%s.wav" % key)
	audio.play()


func _levels() -> void:
	if (
		ended
		or (
			game_state.current_wave == 0
			and game_state.towers.is_empty()
			and game_state.walls.is_empty()
		)
	):
		_return_to_levels()
	else:
		leave_dialog.popup_centered()


func _return_to_levels() -> void:
	ProgressionManager.current_level = null
	ProgressionManager.save_progression()
	get_tree().change_scene_to_file("res://ui/screens/main_hub.tscn")


func _choose(key: String) -> void:
	if paused or ended or leave_dialog.visible:
		return
	repeating = false
	choice = "" if choice == key else key
	selected = null
	inspected = null
	hint = ""
	_refresh()


func _options() -> Array:
	return selected.get_available_upgrades() if selected else []


func _action(index: int) -> void:
	if paused or not selected or ended or leave_dialog.visible:
		return
	if index == 2:
		if not selection.can_sell(game_state):
			return
		selection.sell(game_state)
		selected = null
	else:
		var options := _options()
		if index >= options.size():
			return
		var id: String = options[index].id
		if not selection.upgrade(game_state, id):
			return
		ProgressionManager.codex.record("upgrades", id)
	_cue("build")
	_refresh()


func _repair_wall() -> void:
	if paused or ended or leave_dialog.visible or not selected is SimWall:
		return
	if Economy.repair_wall(selected, game_state):
		_cue("build")
		_refresh()


func _show_actions() -> void:
	var options := _options()
	for i in options.size():
		var option = options[i]
		var cost: int = (
			selected.data.upgrade_cost_t2 if option.tier == 2 else selected.data.upgrade_cost_t3
		)
		actions[i].text = "%s   %d g" % [option.display_name, cost]
		actions[i].tooltip_text = selection.tooltip(option, game_state)
		actions[i].disabled = cost > game_state.gold
		actions[i].show()
	if selection.can_sell(game_state):
		actions[2].text = "Sell   +%d g" % selection.sell_value(game_state)
		actions[2].show()


func _refresh() -> void:
	var active := game_state.wave_in_progress
	for key in buttons:
		var b: Button = buttons[key]
		b.disabled = ended
		b.add_theme_color_override(
			"font_color", MINT if key == choice and not selected else Color.WHITE
		)
		b.get_theme_stylebox("normal").bg_color = (
			Color("206264") if key == choice and not selected else Color("303655")
		)
	for b in actions:
		b.hide()
	repair_button.visible = selected is SimWall
	if selected is SimWall:
		repair_button.text = "Repair   %d g" % selected.total_cost
		repair_button.disabled = not Economy.can_repair_wall(selected, game_state)
	if selected:
		_show_actions()
	pause_button.visible = not ended
	launch.text = "Start wave %d     ·     Space" % (game_state.current_wave + 1)
	launch.icon = UiGlyphs.icon("play")
	if active:
		launch.text = "Resume" if paused else "Pause     ·     Space"
		launch.icon = UiGlyphs.icon("play" if paused else "pause")
	if ended:
		launch.text = "Next level" if following else "Retry"
		launch.icon = null
		pace.visible = following != null
		pace.text = "Retry"
	launch.get_theme_stylebox("normal").bg_color = (
		Color("995836") if active and not ended else Color("197368")
	)
	queue_redraw()


func _speed() -> void:
	if paused:
		return
	if ended:
		get_tree().reload_current_scene()
		return
	_set_speed(speed % 4 + 1)


func _set_speed(value: int) -> void:
	speed = clampi(value, 1, 4)
	if speed != SceneManager.game_speed:
		SceneManager.game_speed = speed
		if DisplayServer.get_name() != "headless":
			SceneManager.save_settings()
	menu.show_speed(speed)
	pace.text = "Speed   %d×" % speed


func _launch() -> void:
	if leave_dialog.visible:
		return
	if ended:
		if following:
			ProgressionManager.current_level = following
		get_tree().reload_current_scene()
		return
	if paused or game_state.wave_in_progress:
		_toggle_pause()
		return
	choice = ""
	repeating = false
	selected = null
	hint = ""
	elapsed = 0
	game_state.start_wave(game_state.current_wave + 1)
	_cue("start")
	_refresh()


func _process(delta: float) -> void:
	if paused or leave_dialog.visible:
		return
	var active := not ended and game_state.wave_in_progress
	if not active and effects.shots.is_empty() and effects.deaths.is_empty():
		return
	var dt := minf(delta, 0.25)
	effects.advance(dt * sqrt(float(speed)))
	if active:
		elapsed += dt * speed
		while elapsed >= 0.1 and not ended and game_state.wave_in_progress:
			elapsed -= 0.1
			_tick()
	queue_redraw()


func _tick() -> void:
	var gold_before := game_state.gold
	var result := processor.process_tick()
	if inspected and inspected not in game_state.enemies:
		inspected = null
	if selected and game_state.structure_at(selected.position) != selected:
		selected = null
		_refresh()
	elif selected and gold_before != game_state.gold:
		_refresh()
	elif selected is SimWall:
		repair_button.disabled = not Economy.can_repair_wall(selected, game_state)
	if result == TickProcessor.TickResult.ONGOING:
		return
	if (
		game_state.is_game_over()
		or game_state.current_wave == game_state.wave_data.get_total_waves()
	):
		ended = true
		selected = null
		inspected = null
		choice = ""
		repeating = false
		_cue("loss" if game_state.is_game_over() else "win")
		if level:
			var summary := _create_result(not game_state.is_game_over())
			ProgressionManager.last_battle_result = summary
			if summary.won:
				ProgressionManager.complete_level(
					level.id, ProgressionManager.current_difficulty, summary
				)
				following = ProgressionManager.next_level(level)
		ProgressionManager.save_progression()
	_refresh()


func _input(event: InputEvent) -> void:
	# Buttons intercept GUI motion when a drag leaves the board.
	if dragging and event is InputEventMouseMotion:
		hover = _tile_at(make_input_local(event).position)
		queue_redraw()
	if not event is InputEventKey or event.echo:
		return
	if repeating and event.keycode == KEY_SHIFT and not event.pressed:
		repeating = false
		choice = ""
		hint = ""
		_refresh()
	if leave_dialog.visible or not event.pressed:
		return
	if event.keycode == KEY_SPACE:
		_launch()
	elif event.keycode == KEY_ESCAPE:
		if ended:
			_levels()
		elif not paused and (selected or inspected or not choice.is_empty()):
			_choose("")
		else:
			_toggle_pause()
	else:
		return
	get_viewport().set_input_as_handled()


# Touch generates mouse events in project.godot, so both inputs share one drag.
func _get_drag_data(point: Vector2) -> Variant:
	if choice.is_empty() or repeating or not game_state.map_data.is_in_bounds(_tile_at(point)):
		return null
	return _drag_defense(point, choice)


func _tile_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - ORIGIN) / TILE).floor())


func _drag_defense(_point: Vector2, key: String) -> Variant:
	if paused or ended or leave_dialog.visible:
		return null
	if choice != key:
		_choose(key)
	dragging = true
	hover = Vector2i(-1, -1)
	queue_redraw()
	var preview := TextureRect.new()
	preview.texture = art[key]
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = Vector2.ONE * TILE
	preview.position = Vector2(-TILE / 2.0, -TILE * 1.6)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := Control.new()
	holder.add_child(preview)
	set_drag_preview(holder)
	return key


func _can_drop_data(point: Vector2, data: Variant) -> bool:
	if not dragging or paused or ended or leave_dialog.visible or data != choice:
		return false
	hover = _tile_at(point)
	queue_redraw()
	return game_state.map_data.is_in_bounds(hover) and _valid_preview()


func _valid_preview() -> bool:
	if choice == "wall":
		return game_state.can_place_wall(hover)
	return game_state.can_place_tower(hover, choice)


func _drop_data(point: Vector2, data: Variant) -> void:
	if _can_drop_data(point, data):
		_build(hover)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and dragging:
		dragging = false
		hover = Vector2i(-1, -1)
		choice = ""
		_refresh()


func _gui_input(event: InputEvent) -> void:
	if paused or ended or leave_dialog.visible:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		hover = _tile_at(event.position)
		queue_redraw()
	if event is InputEventMouseButton and not event.canceled:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_choose("")
		elif event.button_index == MOUSE_BUTTON_LEFT and game_state.map_data.is_in_bounds(hover):
			# Let a selected defense slide to a different tile before committing.
			var on_press: bool = choice.is_empty() or event.shift_pressed
			if dragging or event.pressed != on_press:
				return
			var enemy := _enemy_at(event.position) if choice.is_empty() else null
			if enemy:
				selected = null
				inspected = enemy
				_refresh()
			else:
				_build(hover, event.shift_pressed)


func _enemy_at(point: Vector2) -> SimEnemy:
	## Closest enemy under the pointer, measured from sprite centres
	var cell := (point - ORIGIN) / TILE - Vector2(0.5, 0.5)
	var closest: SimEnemy
	var best := INF
	for enemy in game_state.enemies:
		var reach := 0.75 if enemy.data.is_boss else 0.55
		var distance := cell.distance_to(enemy.grid_pos)
		if distance <= reach and distance < best:
			closest = enemy
			best = distance
	return closest


func _build(cell: Vector2i, keep_tool := false) -> void:
	if paused or ended or leave_dialog.visible:
		return
	hint = ""
	var structure := game_state.structure_at(cell)
	if structure and keep_tool and not choice.is_empty():
		hint = "Tile occupied"
	elif structure or choice.is_empty():
		choice = ""
		repeating = false
		selected = structure
	else:
		var placed: RefCounted = (
			game_state.place_wall(cell)
			if choice == "wall"
			else game_state.place_tower(cell, choice)
		)
		if placed:
			repeating = keep_tool
			if not keep_tool:
				choice = ""
			_cue("build")
		elif _placement_cost() <= game_state.gold:
			hint = "Choose an empty tile"
	_refresh()


func _placement_cost() -> int:
	if choice == "wall":
		return game_state.balance_config.wall_cost
	return game_state.get_tower_data(choice).base_cost


func _placement_hint() -> String:
	if not choice.is_empty() and not ended:
		var missing := _placement_cost() - game_state.gold
		if missing > 0:
			return "Need %d more gold" % missing
	return hint


func _center(cell: Vector2) -> Vector2:
	return ORIGIN + (cell + Vector2(0.5, 0.5)) * TILE


func _sprite(key: String, point: Vector2, width: int) -> void:
	var side := Vector2.ONE * width
	draw_texture_rect(art[key], Rect2((point - side / 2).round(), side), false)


func _text(x: int, y: int, caption: String, size_px := 18, color := Color("fff1d8")) -> void:
	draw_string(
		ThemeDB.fallback_font, Vector2(x, y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color
	)


func _draw() -> void:
	draw_texture_rect(VALLEY, Rect2(0, 0, 1280, 720), false)
	for x in [32, 964]:
		draw_rect(Rect2(x, 80, 284, 560), Color("16192ff5"))
		draw_rect(Rect2(x, 80, 284, 4), GOLD)
	_text(52, 122, "BASTION’S", 27, GOLD)
	_text(52, 151, "LAST STAND", 23)
	_text(54, 620, KIT.get(choice, "Choose a tower or wall" if not ended else ""), 16, MINT)
	_draw_grid()
	_draw_status()
	if (
		ended
		and (
			SceneManager.reduced_motion or (effects.deaths.is_empty() and effects.shots.is_empty())
		)
	):
		draw_rect(Rect2(360, 80, 560, 560), Color("0b102596"))
		draw_rect(Rect2(400, 280, 480, 160), INK)
		draw_rect(Rect2(400, 280, 480, 4), GOLD)
		var banner := "Shrine lost" if game_state.is_game_over() else "Shrine defended"
		var prompt := "Press Space to retry"
		if following:
			prompt = "Next   •   " + following.display_name
		elif level and ended and not game_state.is_game_over():
			banner = "Campaign cleared"
			prompt = "Return to Levels or replay this battle"
		_text(438, 352, banner, 36, GOLD)
		_text(438, 397, prompt, 21)


func _draw_inspected() -> void:
	var lines := EnemyInspection.describe(inspected, game_state.balance_config)
	_text(984, 294, lines[0], 19)
	_text(984, 319, lines[1], 16, MINT)
	draw_rect(Rect2(984, 327, 244, 6), Color("433451"))
	var share := clampf(float(inspected.hp) / inspected.max_hp, 0, 1)
	draw_rect(Rect2(984, 327, 244 * share, 6), Color("ff806c"))
	for i in range(2, lines.size()):
		_text(984, 333 + (i - 1) * 24, lines[i], 15, GOLD if i >= 4 else Color("fff1d8"))


func _draw_status() -> void:
	var s := game_state
	var active := s.wave_in_progress
	var wave := s.current_wave + int(not active and not ended)
	var label := "BUILD PHASE"
	if active:
		label = "PAUSED" if paused else "IN BATTLE"
	if ended:
		label = "DEFEAT" if s.is_game_over() else "VICTORY"
	_text(984, 123, label, 25, GOLD)
	_text(984, 160, "Wave   %d / %d" % [wave, s.wave_data.get_total_waves()], 21)
	_text(984, 200, "Shrine   %d / %d" % [s.shrine.hp, s.shrine.max_hp], 19, MINT)
	draw_rect(Rect2(984, 212, 244, 7), Color("433451"))
	draw_rect(Rect2(984, 212, 244.0 * maxi(0, s.shrine.hp) / s.shrine.max_hp, 7), MINT)
	_text(984, 256, "%d gold" % s.gold, 22, GOLD)
	if selection:
		_text(984, 294, selection.title(), 19)
		_text(984, 319, selection.status(), 16, MINT)
	elif inspected:
		_draw_inspected()
	else:
		_text(984, 297, "%d kills     %d leaks" % [s.enemies_killed, s.enemies_leaked])
		if not ended:
			var data := s.wave_data.get_wave(wave)
			_text(984, 349, "RUSH" if data.is_rush else "ENEMY ROSTER", 16, GOLD)
			_text(1188, 349, "HP", 14, GOLD)
			var step := mini(42, int(152.0 / data.spawns.size()))
			for i in data.spawns.size():
				var spawn := data.spawns[i]
				_sprite(spawn.enemy_id, Vector2(1000, 367 + i * step), mini(32, step))
				_text(
					1020, 373 + i * step, "%d  %s" % [spawn.count, spawn.enemy_id.capitalize()], 14
				)
				var hp := s.balance_config.scaled_enemy_hp(
					s.get_enemy_data(spawn.enemy_id), data.wave_number, data.hp_multiplier
				)
				_text(1188, 373 + i * step, str(hp), 14, MINT)
		else:
			_text(
				984, 368, "The shrine fell." if s.is_game_over() else "The shrine stands!", 21, MINT
			)
	if selected and actions[0].visible and actions[0].disabled:
		var cost: int = (
			selected.data.upgrade_cost_t2 if selected.tier == 1 else selected.data.upgrade_cost_t3
		)
		_text(984, 566, "Need %d more gold" % (cost - s.gold), 17, GOLD)
	if ended and level and not s.is_game_over():
		var stars := ProgressionManager.calculate_stars(s.shrine.hp, s.shrine.max_hp)
		UiGlyphs.draw_stars(self, Vector2(996, 398), stars, 12, GOLD)
		_text(
			984,
			446,
			(
				"+%d campaign gold"
				% level.difficulty_modifiers[ProgressionManager.current_difficulty].gold
			),
			16
		)
	if not ended:
		var guide := "Drag to build or tap a defense first"
		if selected:
			guide = (
				"Max tier  •  Esc to deselect"
				if selected.tier == 3
				else "Choose an upgrade on the right"
			)
		elif inspected:
			guide = "Esc to stop inspecting"
		elif not choice.is_empty():
			guide = "Release to build" if dragging else "Tap a tile  •  Shift + click to repeat"
		elif s.wave_in_progress and not s.enemies.is_empty():
			guide = "Tap an enemy to inspect it"
		elif not s.wave_in_progress and not _preview_breaches().is_empty():
			guide = "Sealed  •  red marks show the breach"
		elif not s.towers.is_empty() or not s.walls.is_empty():
			guide = "Tap a tower or wall to upgrade"
		_text(604, 50, guide, 16, MINT)
	_text(984, 684, _placement_hint(), 17, GOLD)
	_text(360, 52, level.display_name if level else "Quick play", 24)


func _preview_breaches() -> Array[Vector2i]:
	## Structures the next wave will break through, from each spawn's route
	var breaches: Array[Vector2i] = []
	for gate in game_state.map_data.spawn_points:
		for cell in Siege.route(game_state, gate):
			if game_state.structure_at(cell) and cell not in breaches:
				breaches.append(cell)
	return breaches


func _draw_breach(center: Vector2) -> void:
	var red := Color("ff806c")
	draw_line(center - Vector2(12, 12), center + Vector2(12, 12), red, 4)
	draw_line(center + Vector2(-12, 12), center + Vector2(12, -12), red, 4)


func _draw_tier(structure: RefCounted, center: Vector2) -> void:
	if structure.hp < structure.max_hp:
		var share := clampf(float(structure.hp) / structure.max_hp, 0, 1)
		draw_rect(Rect2(center + Vector2(-22, 20), Vector2(44, 5)), INK)
		draw_rect(Rect2(center + Vector2(-22, 20), Vector2(44 * share, 5)), Color("ff806c"))
	if structure.tier > 1:
		draw_rect(Rect2(center - Vector2(26, 26), Vector2(16, 18)), INK)
		_text(int(center.x) - 22, int(center.y) - 12, str(structure.tier), 14, GOLD)
	if structure == selected:
		draw_rect(Rect2(center - Vector2(27, 27), Vector2(54, 54)), MINT, false, 3)


func _draw_grid() -> void:
	var s := game_state
	draw_rect(Rect2(352, 72, 576, 576), INK)
	for x in 10:
		for y in 10:
			var p := ORIGIN + Vector2(x, y) * TILE
			var shade := Color("36605a") if (x + y) % 2 else Color("3e6960")
			draw_rect(Rect2(p, Vector2(55, 55)), shade)
			for i in 3:
				var tuft := (
					p
					+ Vector2(
						5 + (x * 19 + y * 7 + i * 12) % 41, 6 + (x * 9 + y * 21 + i * 19) % 40
					)
				)
				draw_rect(Rect2(tuft, Vector2(5, 3)), shade.lightened(0.09))
	for gate in s.map_data.spawn_points:
		var center := _center(gate)
		draw_rect(Rect2(center - Vector2(28, 28), Vector2(55, 55)), Color("893d54"))
		UiGlyphs.draw_down_arrow(self, Vector2(center.x, 108), 16, GOLD)
		if not s.wave_in_progress:
			for cell in Siege.route(s, gate):
				if cell != gate and not s.structure_at(cell):
					draw_rect(Rect2(_center(cell) - Vector2(4, 4), Vector2(8, 8)), GOLD)
	_sprite("keep", _center(s.shrine.position), 64)
	for wall in s.walls:
		var point := _center(wall.position)
		_sprite("wall", point, 48)
		_draw_tier(wall, point)
	var animate := not SceneManager.reduced_motion
	for tower in s.towers:
		var center := _center(tower.position)
		draw_rect(Rect2(center - Vector2(27, 27), Vector2(54, 54)), Color("244146"))
		_sprite(tower.data.id, center + effects.offset(tower) if animate else center, 48)
		if animate and tower.is_support_tower() and s.wave_in_progress and not ended:
			effects.draw_aura(self, center)
		_draw_tier(tower, center)
		if tower == selected:
			draw_circle(center, tower.range_tiles * TILE, Color("86ffe326"))
	if not s.wave_in_progress and not ended:
		for cell in _preview_breaches():
			_draw_breach(_center(cell))
	if not choice.is_empty() and not ended and s.map_data.is_in_bounds(hover):
		var valid := _valid_preview()
		var box := Rect2(ORIGIN + Vector2(hover) * TILE, Vector2.ONE * TILE)
		if valid and not dragging:
			draw_texture_rect(art[choice], box.grow(-5), false, Color(1, 1, 1, 0.55))
		draw_rect(
			box.intersection(Rect2(ORIGIN, Vector2(560, 560))),
			MINT if valid else Color("ff897c"),
			false,
			3
		)
	for patch in s.ground_effects:
		if animate and patch.source_tower_id == "flame" and s.wave_in_progress:
			effects.draw_ground_burn(self, _center(patch.position), patch.radius)
	for enemy in s.enemies:
		var point := _center(enemy.grid_pos)
		var width := 64 if enemy.data.is_boss else 48
		if enemy == inspected:
			draw_arc(point, width / 2.0 + 4, 0, TAU, 32, GOLD, 2.5, true)
		_sprite(enemy.data.id, point, width)
		if animate:
			effects.draw_status(self, enemy, point)
		if not SceneManager.health_bars:
			continue
		draw_rect(Rect2(point - Vector2(20, width / 2), Vector2(40, 5)), INK)
		draw_rect(
			Rect2(point - Vector2(20, width / 2), Vector2(40.0 * enemy.hp / enemy.max_hp, 5)),
			Color("ff806c")
		)
	if animate:
		effects.draw(self)


func _create_result(won: bool) -> TickProcessor.GameResult:
	# Create a result object compatible with TickProcessor.GameResult
	var result := TickProcessor.GameResult.new()
	result.won = won
	result.final_wave = game_state.current_wave
	result.final_shrine_hp = game_state.shrine.hp
	result.max_shrine_hp = game_state.shrine.max_hp
	result.final_gold = game_state.gold
	result.total_gold_earned = game_state.total_gold_earned
	result.total_gold_spent = game_state.total_gold_spent
	result.enemies_killed = game_state.enemies_killed
	result.enemies_leaked = game_state.enemies_leaked
	result.total_damage_dealt = game_state.total_damage_dealt

	for tower in game_state.towers:
		result.tower_stats[tower.id] = {
			"damage": tower.total_damage_dealt, "kills": tower.kills, "shots": tower.shots_fired
		}

	return result


func _on_game_state_tower_placed(tower: SimTower) -> void:
	ProgressionManager.codex.record("towers", tower.data.id)


func _on_game_state_wall_placed(wall: SimWall) -> void:
	ProgressionManager.codex.record("towers", wall.data.id if wall.data else "wall")


func _on_game_state_enemy_spawned(enemy: SimEnemy) -> void:
	ProgressionManager.codex.record("enemies", enemy.data.id)


func _register_data_to_state(state: GameState) -> void:
	# Register all towers
	state.register_tower_data(load("res://resources/towers/archer_tower.tres"))
	state.register_tower_data(load("res://resources/towers/cannon_tower.tres"))
	state.register_tower_data(load("res://resources/towers/frost_tower.tres"))
	state.register_tower_data(load("res://resources/towers/lightning_tower.tres"))
	state.register_tower_data(load("res://resources/towers/flame_tower.tres"))
	state.register_tower_data(load("res://resources/towers/support_tower.tres"))
	state.register_wall_data(load("res://resources/walls/basic_wall.tres"))

	# Register all enemies
	state.register_enemy_data(load("res://resources/enemies/grunt.tres"))
	state.register_enemy_data(load("res://resources/enemies/runner.tres"))
	state.register_enemy_data(load("res://resources/enemies/tank.tres"))
	state.register_enemy_data(load("res://resources/enemies/flyer.tres"))
	state.register_enemy_data(load("res://resources/enemies/swarm.tres"))
	state.register_enemy_data(load("res://resources/enemies/stealth.tres"))
	state.register_enemy_data(load("res://resources/enemies/breaker.tres"))
	state.register_enemy_data(load("res://resources/enemies/siege_golem.tres"))
	state.register_enemy_data(load("res://resources/enemies/battering_ram.tres"))
	state.register_enemy_data(load("res://resources/enemies/healer.tres"))
	state.register_enemy_data(load("res://resources/enemies/shielded.tres"))
	state.register_enemy_data(load("res://resources/enemies/splitter.tres"))
	state.register_enemy_data(load("res://resources/enemies/regen.tres"))
	state.register_enemy_data(load("res://resources/enemies/mini.tres"))
	state.register_enemy_data(load("res://resources/enemies/boss_golem.tres"))
	state.register_enemy_data(load("res://resources/enemies/swarm_queen.tres"))
	state.register_enemy_data(load("res://resources/enemies/frost_wyrm.tres"))
	state.register_enemy_data(load("res://resources/enemies/phase_phantom.tres"))
	state.register_enemy_data(load("res://resources/enemies/necromancer.tres"))
	state.register_enemy_data(load("res://resources/enemies/iron_colossus.tres"))

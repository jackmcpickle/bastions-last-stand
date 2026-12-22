class_name BattleScreen
extends Control

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const ORIGIN := BoardGeometry.ORIGIN
const EFFECTS := preload("res://visuals/effects/battle_effects.gd")
const TILE := BoardGeometry.TILE
const BOARD := BoardGeometry.BOARD
const NO_TILE := BoardGeometry.NO_TILE
const GOLD := Color("ffd585")
const MINT := Color("82ecd3")
const INK := Color("14182f")
## Tint of a stealth enemy that no tower can aim at yet
const HIDDEN := Color(1, 1, 1, 0.35)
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
var kit: DefenseKit
var leave_dialog: ConfirmationDialog
var processor: TickProcessor
var audio := AudioStreamPlayer.new()
## The tool in hand, selection, inspected enemy and open wheel tile (BattleFocus)
var focus := BattleFocus.new()
var choice: String:
	get:
		return focus.choice
	set(value):
		focus.choice = value
var selection: DefenseSelection.PanelData:
	get:
		return focus.selection
	set(value):
		focus.selection = value
var selected: RefCounted:
	get:
		return focus.selected
	set(value):
		focus.selected = value
var repeating: bool:
	get:
		return focus.repeating
	set(value):
		focus.repeating = value
var ended := false
var paused := false
var speed := 1
var elapsed := 0.0
var effects := EFFECTS.new()
var wheel := preload("res://ui/components/defense_wheel.gd").new()
var board: BoardInput
var build_tile: Vector2i:
	get:
		return focus.build_tile
	set(value):
		focus.build_tile = value
var add_button: Button
var adding: bool:
	get:
		return focus.adding
	set(value):
		focus.adding = value
var art := {}
var terrain: Texture2D
var buttons := {}
var actions := []
var repair_button: Button
## The selection panel's Upgrade and Repair buttons, for players without hotkeys
var selection_actions: SelectionActions
var pause_button: Button
var menu := preload("res://ui/screens/pause_menu.gd").new()
var launch: Button
var pace: Button
var hint: String:
	get:
		return focus.hint
	set(value):
		focus.hint = value
var levels_button: Button
var portrait := false
var dragging := false
var hover := Vector2i(-1, -1)
var inspected: SimEnemy:
	get:
		return focus.inspected
	set(value):
		focus.inspected = value
## "+N talent points" after a campaign win that beat the level's best band, or "".
var talent_line := ""
## Opens the talents from a tap on the castle
var castle: CastleTalents


func _ready() -> void:
	add_child(audio)
	board = BoardInput.new(self)
	castle = CastleTalents.new(self)
	add_button = _button(Vector2(880, 171), 340, "+   Add", _toggle_add)
	pause_button = _button(Vector2(1108, 648), 112, "Settings", _toggle_pause)
	level = ProgressionManager.current_level
	terrain = ValleyArt.battlefield(CAMPAIGN.level_number(level), ProgressionManager.side())
	var config := CAMPAIGN.for_level(level)
	if not kit:
		kit = CAMPAIGN.kit_for(CAMPAIGN.level_number(level))
	game_state.kit = kit
	if level:  # Quick play always runs without talents
		game_state.talents = BattleTalents.of(
			ProgressionManager.side(), ProgressionManager.talent_ranks()
		)
	ContentRegistry.register(game_state)
	var waves := CAMPAIGN.waves_for_level(level)
	game_state.initialize_with_config(CAMPAIGN.map_for(level), waves, config, 12345)
	processor = TickProcessor.new(game_state)
	effects.bind(game_state, ORIGIN)
	game_state.tower_placed.connect(_on_game_state_tower_placed)
	game_state.wall_placed.connect(_on_game_state_wall_placed)
	game_state.enemy_spawned.connect(_on_game_state_enemy_spawned)
	for key in KIT.keys() + ["keep"] + game_state.enemy_registry.keys():
		art[key] = load("res://assets/pixel/%s.png" % key)
	art["keep"] = CastleArt.texture(game_state.talents.side)
	MusicPlayer.play_calm(_music_side())
	var row := 0
	var offered := KIT.keys().filter(kit.allows)
	for key in offered:
		var cost := Purchases.price(game_state, key)
		var b := _button(
			Vector2(880, 226 + row * 51),
			340,
			"  %s     %d g" % [key.capitalize(), cost],
			choose.bind(key)
		)
		b.icon = art[key]
		b.add_theme_constant_override("icon_max_width", 32)
		b.expand_icon = true
		b.tooltip_text = KIT[key]
		if key != "wall":
			b.tooltip_text += DefenseSelection.stats(_preview(key))
		b.set_drag_forwarding(_drag_defense.bind(key), Callable(), Callable())
		buttons[key] = b
		var item := _button(Vector2.ZERO, 64, "%d g" % cost, _buy.bind(key))
		item.icon = art[key]
		item.tooltip_text = b.tooltip_text
		wheel.add_item(key, item)
		wheel.titles[item] = "%s  •  %d g" % [key.capitalize(), cost]
		b.tooltip_text += "\nKey  %d" % (row + 1)
		row += 1
	for i in 3:
		actions.append(_button(Vector2.ZERO, 64, "", _action.bind(i)))
		wheel.adopt(actions[i], wheel.OPTION if i < 2 else wheel.SMALL)
		wheel.badges[actions[i]] = "QES"[i]
	repair_button = _button(Vector2.ZERO, 64, "", _repair_wall)
	wheel.adopt(repair_button, wheel.SMALL)
	wheel.badges[repair_button] = "R"
	repair_button.tooltip_text = "Restore all HP for the wall price plus its upgrades."
	selection_actions = SelectionActions.new(self)
	launch = _button(Vector2(880, 590), 340, "", press_launch)
	launch.add_theme_font_size_override("font_size", 20)
	pace = _button(Vector2(990, 648), 110, "Speed   1×", _speed)
	levels_button = _button(Vector2(880, 648), 102, "‹ Levels", _levels)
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
	add_child(wheel)
	add_child(menu)
	_set_speed(SceneManager.game_speed)
	add_child(leave_dialog)
	choose(choice)
	PortraitLayout.bind(self, _layout)


func _layout(tall: bool) -> void:
	portrait = tall
	# Move the whole board so local tile positions, gestures and effects agree.
	offset_left = -60 if tall else 0
	offset_top = 120 if tall else 0
	wheel.view_bounds = Rect2(72, 4, 736, 712) if tall else wheel.VIEW
	PortraitLayout.battle_controls(
		tall, [add_button, launch, levels_button, pace, pause_button], buttons.values()
	)
	menu.set_portrait(tall)
	_refresh()


func _draw_mobile() -> void:
	var s := game_state
	var wave := s.current_wave + int(not s.wave_in_progress and not ended)
	draw_rect(Rect2(60, -120, 760, 126), Color("11162bea"))
	_text(100, -72, level.display_name if level else "Quick play", 28)
	_text(560, -72, "%d gold" % s.gold, 27, GOLD)
	_text(100, -29, "Wave  %d / %d" % [wave, s.wave_data.get_total_waves()], 23, MINT)
	_text(410, -29, "Shrine  %d / %d" % [s.shrine.hp, s.shrine.max_hp], 22)
	draw_rect(Rect2(100, -17, 680, 7), Color("433451"))
	draw_rect(Rect2(100, -17, 680.0 * maxi(0, s.shrine.hp) / s.shrine.max_hp, 7), MINT)
	draw_rect(Rect2(60, 711, 760, 529), Color("11162bf5"))
	if adding:
		var message := _placement_hint()
		_text(100, 930, message if message else "Tap a defense, then tap a tile", 21, MINT)
		return
	draw_set_transform(Vector2(-782, 646))
	_draw_details(wave)
	draw_set_transform(Vector2.ZERO)
	if selected:
		return  # The selection's buttons fill the right column
	_text(464, 953, "BATTLE REPORT" if ended else "FIELD GUIDE", 20, GOLD)
	_text(464, 999, "%d kills   •   %d leaks" % [s.enemies_killed, s.enemies_leaked], 21)
	if not ended:
		var guide := "Tap a tile to build.\nHold a defense to upgrade."
		if inspected:
			guide = "Tap a tile to return\nto the wave roster."
		elif not s.wave_in_progress and not _preview_breaches().is_empty():
			guide = "Route sealed. Red marks\nshow the breach."
		elif castle.waiting():
			guide = "Unspent talents. Tap\nthe castle to spend them."
		draw_multiline_string(
			ThemeDB.fallback_font,
			Vector2(464, 1050),
			guide,
			HORIZONTAL_ALIGNMENT_LEFT,
			316,
			21,
			-1,
			MINT
		)


func _preview(key: String) -> SimTower:
	## The tower as it will be once placed, talents included
	var preview := SimTower.new()
	var multiplier := game_state.balance_config.tower_damage_multiplier
	preview.initialize(
		game_state.get_tower_data(key), Vector2i.ZERO, multiplier, game_state.talents
	)
	return preview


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
	MusicPlayer.ducked = paused
	wheel.cancel()
	board.forget()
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
	if ended or untouched():
		_return_to_levels()
	else:
		board.forget()
		leave_dialog.popup_centered()


## Nothing built and no wave started, so leaving loses nothing
func untouched() -> bool:
	return (
		game_state.current_wave == 0
		and game_state.towers.is_empty()
		and game_state.walls.is_empty()
	)


func _return_to_levels() -> void:
	ProgressionManager.current_level = null
	ProgressionManager.save_progression()
	get_tree().change_scene_to_file("res://ui/screens/main_hub.tscn")


func _toggle_add() -> void:
	if paused or ended or leave_dialog.visible:
		return
	var opening := not adding
	choose("")
	adding = opening
	_refresh()


func _buy(key: String) -> void:
	if build_tile != NO_TILE:
		buy_at(build_tile, key)


func buy_at(cell: Vector2i, key: String, keep_tool := false) -> void:
	## Build `key` on `cell` from the wheel or a hotkey; refuse like a disabled option
	if paused or ended or leave_dialog.visible:
		return
	if not _can_place(cell, key):
		wheel.note(BoardGeometry.center(cell), board.build_refusal(cell, key))
		return
	wheel.cancel()
	focus.hold_tool(key)
	build(cell, keep_tool)


func choose(key: String) -> void:
	wheel.cancel()
	if paused or ended or leave_dialog.visible:
		return
	focus.toggle_tool(key)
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
	# Every option is the next tier, so one refusal covers them all
	var refusal := Purchases.upgrade_refusal(game_state, selected)
	var locked := refusal.reason == Purchases.Reason.TIER_LOCKED
	for i in options.size():
		var option = options[i]
		var cost := Economy.upgrade_price(selected.data, option.tier, game_state.talents)
		actions[i].text = "Locked" if locked else "%d g" % cost
		actions[i].icon = art[selected.data.id]
		wheel.titles[actions[i]] = "%s  •  Tier %d" % [option.display_name, option.tier]
		wheel.labels[actions[i]] = option.display_name
		actions[i].tooltip_text = selection.tooltip(option, game_state)
		actions[i].disabled = refusal.refused()
		actions[i].show()
	if selection.can_sell(game_state):
		actions[2].text = "Sell\n+%d" % selection.sell_value(game_state)
		wheel.titles[actions[2]] = "Sell  •  +%d g" % selection.sell_value(game_state)
		actions[2].tooltip_text = "Remove it and take back this gold."
		actions[2].show()


func _refresh() -> void:
	var active := game_state.wave_in_progress
	for key in buttons:
		var b: Button = buttons[key]
		b.visible = adding and not ended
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
		repair_button.text = "Repair\n%d g" % selected.total_cost
		wheel.titles[repair_button] = "Repair  •  %d g" % selected.total_cost
		repair_button.disabled = not Economy.can_repair_wall(selected, game_state)
	add_button.visible = not ended
	add_button.text = "Close build list" if adding else "+   Add"
	if selected:
		_show_actions()
	selection_actions.refresh()
	if wheel.opened and (build_tile == NO_TILE if wheel.building else not selected):
		wheel.close()
	if build_tile != NO_TILE:
		_update_build_wheel()
	pause_button.visible = not ended
	if portrait and adding:
		add_button.text = "Close list"
	launch.text = "Start wave %d     ·     Space" % (game_state.current_wave + 1)
	launch.icon = UiGlyphs.icon("play")
	if active:
		launch.text = "Resume" if paused else "Pause     ·     Space"
		launch.icon = UiGlyphs.icon("play" if paused else "pause")
	if portrait:
		launch.text = launch.text.trim_suffix("     ·     Space")
	if ended:
		launch.text = "Next level" if following else "Retry"
		launch.icon = null
		pace.visible = following != null
		pace.text = "Retry"
	launch.get_theme_stylebox("normal").bg_color = (
		Color("995836") if active and not ended else Color("197368")
	)
	queue_redraw()


func _update_build_wheel() -> void:
	for key in wheel.items:
		wheel.items[key].disabled = not _can_place(build_tile, key)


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


func press_launch() -> void:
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
	wheel.cancel()
	focus.start_wave()
	elapsed = 0
	game_state.start_wave(game_state.current_wave + 1)
	MusicPlayer.play(_music_side(), true)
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


func _exit_tree() -> void:
	MusicPlayer.ducked = false
	MusicPlayer.play_calm(ProgressionManager.side())


## The campaign side, or the saved side in quick play, so a player keeps their own music
func _music_side() -> String:
	return game_state.talents.side if game_state.talents.side else ProgressionManager.side()


func _tick() -> void:
	var result := processor.process_tick()
	if build_tile != NO_TILE:
		_update_build_wheel()
	if inspected and inspected not in game_state.enemies:
		inspected = null
	if selected and game_state.structure_at(selected.position) != selected:
		selected = null
		_refresh()
	elif selected and selection_actions.gold != game_state.gold:
		_refresh()
	elif selected is SimWall:
		repair_button.disabled = not Economy.can_repair_wall(selected, game_state)
		selection_actions.refresh()
	if result == TickProcessor.TickResult.ONGOING:
		return
	MusicPlayer.play_calm(_music_side())
	if (
		game_state.is_game_over()
		or game_state.current_wave == game_state.wave_data.get_total_waves()
	):
		_finish()
	_refresh()


func _finish() -> void:
	ended = true
	focus.finish()
	board.forget()
	_cue("loss" if game_state.is_game_over() else "win")
	if level:
		var settlement := ProgressionManager.settle_battle(
			level,
			ProgressionManager.current_difficulty,
			_create_result(not game_state.is_game_over())
		)
		talent_line = TalentText.points_gained(settlement.points_gained)
		following = settlement.following
	else:
		# Quick play still saves the codex entries the battle recorded
		ProgressionManager.save_progression()


func _input(event: InputEvent) -> void:
	# Buttons intercept GUI motion off the board; drags and hotkeys still need the tile.
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		hover = BoardGeometry.tile_at(make_input_local(event).position)
		if dragging:
			queue_redraw()
	if not event is InputEventKey or event.echo:
		return
	if repeating and event.keycode == KEY_SHIFT and not event.pressed:
		focus.stop_repeating()
		_refresh()
	if leave_dialog.visible or not event.pressed:
		return
	if event.keycode == KEY_SPACE:
		press_launch()
	elif event.keycode == KEY_ESCAPE:
		if ended:
			_levels()
		elif (
			not paused
			and (wheel.holding or wheel.opened or selected or adding or inspected or choice)
		):
			choose("")
		else:
			_toggle_pause()
	elif not board.hotkey(event):
		return
	get_viewport().set_input_as_handled()


# Touch generates mouse events in project.godot, so both inputs share one drag.
func _get_drag_data(point: Vector2) -> Variant:
	if (
		choice.is_empty()
		or repeating
		or not game_state.map_data.is_in_bounds(BoardGeometry.tile_at(point))
	):
		return null
	return _drag_defense(point, choice)


func _drag_defense(_point: Vector2, key: String) -> Variant:
	if paused or ended or leave_dialog.visible:
		return null
	if choice != key:
		choose(key)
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
	hover = BoardGeometry.tile_at(point)
	queue_redraw()
	return game_state.map_data.is_in_bounds(hover) and _valid_preview()


func _valid_preview() -> bool:
	return _can_place(hover, choice)


func _can_place(cell: Vector2i, key: String) -> bool:
	return Purchases.can_build(game_state, cell, key)


func _drop_data(point: Vector2, data: Variant) -> void:
	if _can_drop_data(point, data):
		build(hover)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and dragging:
		dragging = false
		hover = Vector2i(-1, -1)
		focus.drop_tool()
		_refresh()


func _gui_input(event: InputEvent) -> void:
	if not (paused or ended or leave_dialog.visible):
		board.pointer(event)
	elif ended and castle.pressed(event):
		accept_event()
		castle.tap()


func enemy_at(point: Vector2) -> SimEnemy:
	## Closest enemy under the pointer, measured from sprite centres
	var cell := (point - ORIGIN) / TILE - Vector2(0.5, 0.5)
	var tile := BoardGeometry.tile_at(point)
	var closest: SimEnemy
	var best := INF
	for enemy in game_state.enemies:
		var reach := 0.75 if enemy.data.is_boss else 0.55
		var distance := cell.distance_to(enemy.grid_pos)
		if (enemy.get_current_tile() == tile or distance <= reach) and distance < best:
			closest = enemy
			best = distance
	return closest


func build(cell: Vector2i, keep_tool := false) -> void:
	if paused or ended or leave_dialog.visible:
		return
	hint = ""
	var structure := game_state.structure_at(cell)
	if structure and keep_tool and not choice.is_empty():
		hint = RefusalText.of(Purchases.Refusal.new(Purchases.Reason.OCCUPIED))
	elif structure or choice.is_empty():
		focus.select(structure)
	else:
		var placed := Purchases.build(game_state, cell, choice)
		if placed:
			repeating = keep_tool
			if not keep_tool:
				choice = ""
			_cue("build")
		elif _placement_cost() <= game_state.gold:
			hint = "Choose an empty tile"
	_refresh()


func _placement_cost() -> int:
	return Purchases.price(game_state, choice)


func _placement_hint() -> String:
	if not choice.is_empty() and not ended:
		var missing := _placement_cost() - game_state.gold
		if missing > 0:
			return RefusalText.of(Purchases.Refusal.new(Purchases.Reason.GOLD, missing))
	return hint


func _sprite(key: String, point: Vector2, width: int, tint := Color.WHITE) -> void:
	var side := Vector2.ONE * width
	draw_texture_rect(art[key], Rect2((point - side / 2).round(), side), false, tint)


func _text(x: int, y: int, caption: String, size_px := 18, color := Color("fff1d8")) -> void:
	draw_string(
		ThemeDB.fallback_font, Vector2(x, y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color
	)


func _draw() -> void:
	var canvas := Rect2(
		-position, Vector2(PortraitLayout.TALL if portrait else PortraitLayout.WIDE)
	)
	draw_texture_rect(ValleyArt.sky(_music_side()), canvas, false)
	_draw_grid()
	if portrait:
		_draw_mobile()
	else:
		draw_rect(Rect2(852, 14, 396, 692), Color("16192ff7"))
		draw_rect(Rect2(852, 14, 396, 4), GOLD)
		_draw_status()
	if (
		ended
		and (
			SceneManager.reduced_motion or (effects.deaths.is_empty() and effects.shots.is_empty())
		)
	):
		draw_rect(BOARD, Color("0b102596"))
		if level:  # Lit above the shade, since a tap on it opens the talents
			_sprite("keep", BoardGeometry.center(game_state.shrine.position), 64)
		# Below the castle so it stays in reach
		draw_rect(Rect2(200, 452, 480, 184), INK)
		draw_rect(Rect2(200, 452, 480, 4), GOLD)
		var banner := "Shrine lost" if game_state.is_game_over() else "Shrine defended"
		var prompt := "Tap Retry to play again" if portrait else "Press Space to retry"
		if following:
			prompt = "Next   •   " + following.display_name
		elif level and ended and not game_state.is_game_over():
			banner = "Campaign cleared"
			prompt = "Return to Levels or replay this battle"
		_text(238, 516, banner, 36, GOLD)
		_text(238, 558, prompt, 21)
		if level:
			_text(238, 604, castle.prompt(), 19, MINT)


func _draw_inspected() -> void:
	var lines := EnemyInspection.describe(inspected, game_state.balance_config)
	_text(880, 294, lines[0], 19)
	_text(880, 319, lines[1], 16, MINT)
	draw_rect(Rect2(880, 327, 244, 6), Color("433451"))
	var share := clampf(float(inspected.hp) / inspected.max_hp, 0, 1)
	draw_rect(Rect2(880, 327, 244 * share, 6), Color("ff806c"))
	for i in range(2, lines.size()):
		_text(880, 333 + (i - 1) * 24, lines[i], 15, GOLD if i >= 4 else Color("fff1d8"))


func _draw_upgrades() -> void:
	## Each path's effect. In landscape it sits under the path's button, which names it.
	var options := _options()
	for i in options.size():
		var y := 360 + i * 98
		var line := 23
		var font := 16
		if portrait:
			_text(880, y, "QE"[i] + "   " + options[i].display_name, 18, GOLD)
		else:
			font = selection_actions.DESCRIPTION_FONT
			y = int(selection_actions.description_rect(i).position.y)
			line = int(ThemeDB.fallback_font.get_ascent(font))
		draw_multiline_string(
			ThemeDB.fallback_font,
			Vector2(880, y + line),
			actions[i].tooltip_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			340,
			font,
			selection_actions.DESCRIPTION_LINES,
			Color("fff1d8")
		)


func _draw_status() -> void:
	var s := game_state
	var active := s.wave_in_progress
	var wave := s.current_wave + int(not active and not ended)
	var label := "BUILD PHASE"
	if active:
		label = "PAUSED" if paused else "IN BATTLE"
	if ended:
		label = "DEFEAT" if s.is_game_over() else "VICTORY"
	_text(880, 51, level.display_name if level else "Quick play", 23)
	if adding:
		var message := _placement_hint()
		label = message if message else "Drag a defense or tap to select"
	_text(880, 84, label, 16, MINT)
	_text(880, 114, "Wave   %d / %d" % [wave, s.wave_data.get_total_waves()], 20)
	_text(1094, 114, "%d gold" % s.gold, 20, GOLD)
	_text(880, 143, "Shrine   %d / %d" % [s.shrine.hp, s.shrine.max_hp], 17)
	draw_rect(Rect2(880, 153, 340, 6), Color("433451"))
	draw_rect(Rect2(880, 153, 340.0 * maxi(0, s.shrine.hp) / s.shrine.max_hp, 6), MINT)
	if adding:
		return
	_draw_details(wave)
	if not ended and not selected:  # A selection's Sell and Repair buttons fill this row
		var guide := "Tap to build  •  hold a defense to upgrade"
		if inspected:
			guide = "Inspecting enemy"
		elif build_tile != NO_TILE:
			guide = "Tap a defense, or slide to it and release"
			if wheel.items.values().all(func(item: Button) -> bool: return item.disabled):
				guide = "No defenses available on this tile"
		elif not s.wave_in_progress and not _preview_breaches().is_empty():
			guide = "Sealed  •  red marks show the breach"
		elif castle.waiting():
			guide = "Unspent talents  •  tap the castle"
		_text(880, 253, guide, 16, MINT)


func _draw_details(wave: int) -> void:
	var s := game_state
	if selection:
		_text(880, 294, selection.title(), 19)
		_text(880, 319, selection.status(), 16, MINT)
		_draw_upgrades()
	elif inspected:
		_draw_inspected()
	else:
		if not portrait:
			_text(880, 297, "%d kills     %d leaks" % [s.enemies_killed, s.enemies_leaked])
		if not ended:
			var data := s.wave_data.get_wave(wave)
			_text(880, 349, "RUSH" if data.is_rush else "ENEMY ROSTER", 16, GOLD)
			_text(1188, 349, "HP", 14, GOLD)
			var step := mini(42, int(152.0 / data.spawns.size()))
			for i in data.spawns.size():
				var spawn := data.spawns[i]
				_sprite(spawn.enemy_id, Vector2(900, 367 + i * step), mini(32, step))
				_text(
					924, 373 + i * step, "%d  %s" % [spawn.count, spawn.enemy_id.capitalize()], 14
				)
				_text(1188, 373 + i * step, str(roster_hp(data, spawn.enemy_id)), 14, MINT)
		else:
			_text(
				880, 368, "The shrine fell." if s.is_game_over() else "The shrine stands!", 21, MINT
			)
	if ended and level and not s.is_game_over():
		var stars := ProgressionManager.calculate_stars(s.shrine.hp, s.shrine.max_hp)
		UiGlyphs.draw_stars(self, Vector2(892, 398), stars, 12, GOLD)
		_text(
			880,
			446,
			(
				"+%d campaign gold"
				% level.difficulty_modifiers[ProgressionManager.current_difficulty].gold
			),
			16
		)
		_text(880, 472, talent_line, 16, GOLD)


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


## The health an enemy of the roster spawns with, using the same multiplier as the spawn,
## so a boss shows its own health rather than the round's.
func roster_hp(wave: SingleWaveData, enemy_id: String) -> int:
	var enemy := game_state.get_enemy_data(enemy_id)
	return game_state.balance_config.scaled_enemy_hp(
		enemy, wave.wave_number, wave.health_multiplier_for(enemy)
	)


func _draw_grid() -> void:
	var s := game_state
	draw_rect(BOARD.grow(7), INK)
	draw_texture_rect(terrain, BOARD, false)
	for gate in s.map_data.spawn_points:
		var center := BoardGeometry.center(gate)
		draw_rect(Rect2(center - Vector2.ONE * TILE / 2, Vector2.ONE * (TILE - 1)), Color("893d54"))
		UiGlyphs.draw_arrow(self, center, 16, GOLD, BoardGeometry.inward(gate, s.map_data))
		if not s.wave_in_progress:
			for cell in Siege.route(s, gate):
				if cell != gate and not s.structure_at(cell):
					var dot := Rect2(BoardGeometry.center(cell) - Vector2(4, 4), Vector2(8, 8))
					draw_rect(dot.grow(2), INK)
					draw_rect(dot, GOLD)
	_sprite("keep", BoardGeometry.center(s.shrine.position), 64)
	if s.wave_in_progress and not ended and not SceneManager.reduced_motion:
		var tint := Color("f79dd5") if _music_side() == "dark" else GOLD
		effects.draw_shrine(self, BoardGeometry.center(s.shrine.position), tint)
	for wall in s.walls:
		var point := BoardGeometry.center(wall.position)
		_sprite("wall", point, 48)
		_draw_tier(wall, point)
	var animate := not SceneManager.reduced_motion
	for tower in s.towers:
		var center := BoardGeometry.center(tower.position)
		draw_rect(Rect2(center - Vector2(27, 27), Vector2(54, 54)), Color("244146"))
		_sprite(tower.data.id, center + effects.offset(tower) if animate else center, 48)
		if animate and tower.is_support_tower() and s.wave_in_progress and not ended:
			effects.draw_aura(self, center)
		_draw_tier(tower, center)
		if tower == selected:
			draw_circle(center, tower.range_tiles * TILE, Color("86ffe326"))
	if not s.wave_in_progress and not ended:
		for cell in _preview_breaches():
			_draw_breach(BoardGeometry.center(cell))
	if not choice.is_empty() and not ended and s.map_data.is_in_bounds(hover):
		var valid := _valid_preview()
		var box := Rect2(ORIGIN + Vector2(hover) * TILE, Vector2.ONE * TILE)
		if valid and not dragging:
			draw_texture_rect(art[choice], box.grow(-5), false, Color(1, 1, 1, 0.55))
		draw_rect(box.intersection(BOARD), MINT if valid else Color("ff897c"), false, 3)
	for patch in s.ground_effects:
		if animate and patch.source_tower_id == "flame" and s.wave_in_progress:
			effects.draw_ground_burn(self, BoardGeometry.center(patch.position), patch.radius)
	for enemy in s.enemies:
		var point := BoardGeometry.center(enemy.grid_pos)
		var width := 64 if enemy.data.is_boss else 48
		if enemy == inspected:
			draw_arc(point, width / 2.0 + 4, 0, TAU, 32, GOLD, 2.5, true)
		# A hidden stealth enemy is drawn faint until something reveals it
		_sprite(enemy.data.id, point, width, Color.WHITE if enemy.is_targetable() else HIDDEN)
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


func _create_result(won: bool) -> GameResult:
	return GameResult.capture(game_state, won, game_state.current_wave)


func _on_game_state_tower_placed(tower: SimTower) -> void:
	ProgressionManager.codex.record("towers", tower.data.id)


func _on_game_state_wall_placed(wall: SimWall) -> void:
	ProgressionManager.codex.record("towers", wall.data.id if wall.data else "wall")


func _on_game_state_enemy_spawned(enemy: SimEnemy) -> void:
	ProgressionManager.codex.record("enemies", enemy.data.id)

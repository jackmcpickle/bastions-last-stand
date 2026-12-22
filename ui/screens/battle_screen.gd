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
const WARM := Color("fff1d8")
## Frames a second while nothing is fighting: enough for flags, runes and embers
const IDLE_FRAME := 1.0 / 12.0
## What each defense does in a few plain words, in build order
const KIT := {
	"archer": "Quick shots at one enemy",
	"cannon": "Blasts groups, slow reload",
	"frost": "Slows enemies down",
	"flame": "Burns at short range",
	"lightning": "Zaps several enemies",
	"support": "Boosts nearby towers",
	"wall": "Blocks ground enemies"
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
var painter: BoardPainter
var valley: ValleyBackdrop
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
var _idle := 0.0
## When the result panel first showed, on the painter's clock, or -1
var _result_at := -1.0


func _ready() -> void:
	add_child(audio)
	valley = ValleyBackdrop.behind(self, _music_side())
	board = BoardInput.new(self)
	castle = CastleTalents.new(self)
	add_button = _button(Vector2(880, 171), 340, "+   Add", _toggle_add)
	pause_button = _button(Vector2(1108, 648), 112, "Settings", _toggle_pause)
	level = ProgressionManager.current_level
	var stage := CAMPAIGN.level_number(level)
	terrain = ValleyArt.battlefield(stage, ProgressionManager.side())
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
	effects.bind(game_state, ORIGIN, _music_side())
	painter = BoardPainter.new(self)
	var side := ProgressionManager.side()
	add_child(
		BattleGround.new(terrain, stage, game_state.map_data, side), false, INTERNAL_MODE_FRONT
	)
	add_child(BoardWeather.new(stage, side))
	game_state.tower_placed.connect(_on_game_state_tower_placed)
	game_state.wall_placed.connect(_on_game_state_wall_placed)
	game_state.enemy_spawned.connect(_on_game_state_enemy_spawned)
	for key in KIT:
		art[key] = DefenseSkin.texture(key, _music_side())
	for key in game_state.enemy_registry:
		art[key] = load("res://assets/pixel/%s.png" % key)
	art["keep"] = CastleArt.texture(DefenseSkin.resolve(_music_side()))
	MusicPlayer.play_calm(_music_side())
	var row := 0
	var offered := KIT.keys().filter(kit.allows)
	for key in offered:
		var cost := Purchases.price(game_state, key)
		var b := _button(
			Vector2(880, 226 + row * 51),
			340,
			"%s   ·   %d g\n%s" % [skin_name(key), cost, KIT[key]],
			choose.bind(key)
		)
		b.icon = art[key]
		b.add_theme_constant_override("icon_max_width", 32)
		b.expand_icon = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("line_spacing", -4)
		b.tooltip_text = FieldGuide.text(
			game_state.wall_data if key == "wall" else game_state.get_tower_data(key)
		)
		if key != "wall":
			b.tooltip_text += DefenseSelection.stats(_preview(key))
		b.set_drag_forwarding(_drag_defense.bind(key), Callable(), Callable())
		buttons[key] = b
		var item := _button(Vector2.ZERO, 64, "%d g" % cost, _buy.bind(key))
		item.icon = art[key]
		item.tooltip_text = b.tooltip_text
		wheel.add_item(key, item)
		wheel.titles[item] = "%s  •  %d g" % [skin_name(key), cost]
		b.tooltip_text += "\nKey  %d" % (row + 1)
		row += 1
	for i in 3:
		actions.append(_button(Vector2.ZERO, 64, "", _action.bind(i)))
		wheel.adopt(actions[i], wheel.OPTION if i < 2 else wheel.SMALL)
		wheel.badges[actions[i]] = "QES"[i]
	repair_button = _button(Vector2.ZERO, 64, "", _repair)
	wheel.adopt(repair_button, wheel.SMALL)
	wheel.badges[repair_button] = "R"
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
	valley.set_anchors_preset(Control.PRESET_TOP_LEFT)
	valley.position = Vector2(60, -120) if tall else Vector2.ZERO
	valley.size = Vector2(PortraitLayout.TALL if tall else PortraitLayout.WIDE)
	wheel.view_bounds = Rect2(72, 4, 736, 712) if tall else wheel.VIEW
	wheel.tip_scale = 1.5 if tall else 1.0
	PortraitLayout.battle_controls(
		tall, [add_button, launch, levels_button, pace, pause_button], buttons.values()
	)
	menu.set_portrait(tall)
	_refresh()


func _draw_mobile() -> void:
	var s := game_state
	var wave := s.current_wave + int(not s.wave_in_progress and not ended)
	draw_rect(Rect2(60, -120, 760, 122), Color("11162bea"))
	_text(100, -72, level.display_name if level else "Quick play", 28)
	_text(560, -72, "%d gold" % s.gold, 27, GOLD)
	_text(100, -29, "Wave  %d / %d" % [wave, s.wave_data.get_total_waves()], 23, MINT)
	_text(410, -29, "Shrine  %d / %d" % [s.shrine.hp, s.shrine.max_hp], 22)
	_meter(Rect2(100, -18, 680, 10), float(s.shrine.hp) / s.shrine.max_hp, MINT)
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
	if inspected and not ended:
		var end := _paragraph(464, 970, FieldGuide.text(inspected.data), 20, 316)
		_paragraph(464, end + 12, "Tap a tile to return to the wave roster.", 20, 316, MINT)
		return
	_text(464, 999, "%d kills   •   %d leaks" % [s.enemies_killed, s.enemies_leaked], 21)
	if not ended:
		var guide := "Tap a tile to build.\nHold a defense to upgrade."
		if not s.wave_in_progress and not _preview_breaches().is_empty():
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


## What the player's side calls a defense or an upgrade
func skin_name(key: String) -> String:
	return DefenseSkin.title(key, _music_side())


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
		var box := RuneBox.button(Color("303655"), Color("5d6794"))
		if style in ["hover", "pressed"]:
			box = RuneBox.button(Color("475178"), GOLD, 2 if style == "pressed" else 4)
		elif style == "disabled":
			box = RuneBox.button(INK, Color("2b3154"), 0)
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
		painter.pop(selected)
	_cue("build")
	_refresh()


func _repair() -> void:
	if paused or ended or leave_dialog.visible or not selected:
		return
	if Economy.repair(selected, game_state):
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
		wheel.titles[actions[i]] = "%s  •  Tier %d" % [skin_name(option.id), option.tier]
		wheel.labels[actions[i]] = skin_name(option.id)
		actions[i].tooltip_text = selection.tooltip(option, game_state)
		actions[i].disabled = refusal.refused()
		actions[i].show()
	if selection.can_sell(game_state):
		actions[2].text = "Sell\n+%d" % selection.sell_value(game_state)
		wheel.titles[actions[2]] = "Sell  •  +%d g" % selection.sell_value(game_state)
		actions[2].tooltip_text = "Remove it and take back this gold."
		actions[2].show()


## A tower's price follows its health, so this runs every tick while something is selected.
func _show_repair() -> void:
	var cost := Economy.repair_price(selected)
	repair_button.text = "Repair\n%d g" % cost
	wheel.titles[repair_button] = "Repair  •  %d g" % cost
	repair_button.disabled = not Economy.can_repair(selected, game_state)
	repair_button.tooltip_text = (
		"Restore all HP for the wall price plus its upgrades."
		if selected is SimWall
		else "Restore all HP. The price grows with the damage."
	)


func _refresh() -> void:
	painter.forget_routes()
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
	repair_button.visible = selected != null
	if selected:
		_show_repair()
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
	var dt := minf(delta, 0.25)
	painter.advance(dt)
	if not active and effects.shots.is_empty() and effects.deaths.is_empty():
		_idle += dt
		if _idle >= IDLE_FRAME and not SceneManager.reduced_motion:
			_idle = 0.0
			queue_redraw()
		return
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
	painter.remember()
	var result := processor.process_tick()
	painter.observe()
	if build_tile != NO_TILE:
		_update_build_wheel()
	if inspected and inspected not in game_state.enemies:
		inspected = null
	if selected and game_state.structure_at(selected.position) != selected:
		selected = null
		_refresh()
	elif selected and selection_actions.gold != game_state.gold:
		_refresh()
	elif selected:
		_show_repair()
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
	get_node("Weather").hide()  # It would fall in front of the result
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


## A health bar with an inked rim and a lit top edge.
func _meter(box: Rect2, share: float, color: Color) -> void:
	draw_rect(box, Color("090e22"))
	var inner := box.grow(-2)
	draw_rect(inner, Color("433451"))
	inner.size.x = roundf(inner.size.x * clampf(share, 0, 1))
	draw_rect(inner, color)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 2)), color.lightened(0.45))


func _text(x: int, y: int, caption: String, size_px := 18, color := Color("fff1d8")) -> void:
	draw_string(
		ThemeDB.fallback_font, Vector2(x, y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color
	)


func _draw() -> void:
	painter.draw()
	if portrait:
		_draw_mobile()
	else:
		RuneBox.paint(self, Rect2(852, 14, 396, 692), Color("16192ff7"), GOLD)
		_draw_status()
	if (
		ended
		and (
			SceneManager.reduced_motion or (effects.deaths.is_empty() and effects.shots.is_empty())
		)
	):
		_draw_result()


## The result opens like a scroll. On a campaign win its stars land one by one.
func _draw_result() -> void:
	if _result_at < 0:
		_result_at = painter.clock
	var age := INF if SceneManager.reduced_motion else painter.clock - _result_at
	var open := 1.0 - pow(1.0 - clampf(age / 0.35, 0, 1), 3)
	draw_rect(BOARD, Color("0b1025", 0.59 * open))
	if level:  # Lit above the shade, since a tap on it opens the talents
		painter.draw_castle()
	var won := not game_state.is_game_over()
	var height := roundf(184 * open)
	var edge := GOLD if won else Color("ff806c")
	# Below the castle so it stays in reach
	RuneBox.paint(self, Rect2(180, 544 - height / 2, 520, height), Color(INK, 0.97), edge)
	if open < 1.0:
		return
	var banner := "Shrine defended" if won else "Shrine lost"
	var prompt := "Tap Retry to play again" if portrait else "Press Space to retry"
	if following:
		prompt = "Next   •   " + following.display_name
	elif level and won:
		banner = "Campaign cleared"
		prompt = "Return to Levels or replay this battle"
	_text(218, 516, banner, 36, edge)
	_text(218, 558, prompt, 21)
	if level:
		_text(218, 604, castle.prompt(), 19, MINT)
	if not (level and won):
		return
	var stars := ProgressionManager.calculate_stars(game_state.shrine.hp, game_state.shrine.max_hp)
	for i in 3:
		var land := clampf((age - 0.45 - i * 0.22) / 0.2, 0, 1)
		var at := Vector2(552 + i * 50, 502)
		UiGlyphs.draw_star(self, at + Vector2(0, 3), 24, INK, true)
		UiGlyphs.draw_star(self, at, 20, Color("5a6088"), false)
		if i < stars and land > 0:
			UiGlyphs.draw_star(self, at, 22 + 30 * (1 - land), Color(GOLD, land), true)


## Wrapped text whose first line's top is at `y`. Returns where it ends.
func _paragraph(x: int, y: int, body: String, px: int, width := 340, color := WARM) -> int:
	var font := ThemeDB.fallback_font
	var top := Vector2(x, y + font.get_ascent(px))
	draw_multiline_string(font, top, body, HORIZONTAL_ALIGNMENT_LEFT, width, px, -1, color)
	return y + int(font.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, width, px).y)


func _draw_inspected() -> void:
	var lines := EnemyInspection.describe(inspected, game_state.balance_config)
	_text(880, 294, lines[0], 19)
	_text(880, 319, lines[1], 16, MINT)
	_meter(Rect2(880, 326, 244, 8), float(inspected.hp) / inspected.max_hp, Color("ff806c"))
	var y := 357
	if not portrait:  # Portrait has room for larger text in its right column
		y = 18 + _paragraph(880, 342, FieldGuide.text(inspected.data), 15)
	var step := mini(24, (582 - y) / maxi(1, lines.size() - 3))
	for i in range(2, lines.size()):
		_text(880, y + (i - 2) * step, lines[i], 15, GOLD if i >= 4 else WARM)


func _draw_upgrades() -> void:
	## Each path's effect. In landscape it sits under the path's button, which names it.
	var options := _options()
	if options.is_empty():
		_paragraph(880, 352 if portrait else 400, FieldGuide.text(selection.form()), 17)
	for i in options.size():
		var y := 366 + i * 114
		var line := 23
		var font := 16
		if portrait:
			_text(880, y, "QE"[i] + "   " + skin_name(options[i].id), 18, GOLD)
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
			4 if portrait else selection_actions.DESCRIPTION_LINES,
			WARM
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
	_meter(Rect2(880, 152, 340, 10), float(s.shrine.hp) / s.shrine.max_hp, MINT)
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
		_text(880, 292, selection.title(_music_side()), 19)
		_text(880, 312, selection.role(_music_side()), 15, GOLD)
		_text(880, 332, selection.status(), 15, MINT)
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
				var enemy := game_state.get_enemy_data(spawn.enemy_id)
				var icon: Texture2D = art[spawn.enemy_id]
				_sprite(spawn.enemy_id, Vector2(898, 367 + i * step), icon.get_width())
				_text(924, 373 + i * step, "%d  %s" % [spawn.count, enemy.display_name], 14)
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


## The health an enemy of the roster spawns with, using the same multiplier as the spawn,
## so a boss shows its own health rather than the round's.
func roster_hp(wave: SingleWaveData, enemy_id: String) -> int:
	var enemy := game_state.get_enemy_data(enemy_id)
	return game_state.balance_config.scaled_enemy_hp(
		enemy, wave.wave_number, wave.health_multiplier_for(enemy)
	)


func _create_result(won: bool) -> GameResult:
	return GameResult.capture(game_state, won, game_state.current_wave)


func _on_game_state_tower_placed(tower: SimTower) -> void:
	ProgressionManager.codex.record("towers", tower.data.id)


func _on_game_state_wall_placed(wall: SimWall) -> void:
	ProgressionManager.codex.record("towers", wall.data.id if wall.data else "wall")


func _on_game_state_enemy_spawned(enemy: SimEnemy) -> void:
	ProgressionManager.codex.record("enemies", enemy.data.id)

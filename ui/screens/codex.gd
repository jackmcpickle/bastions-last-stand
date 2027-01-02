extends Control

## The codex: an old book of every defense and enemy, and a guide to the rules. Entries fill
## in as the player builds, upgrades and meets them in battle (see CodexProgress). The guide
## is open from the start.

const HUB := "res://ui/screens/main_hub.tscn"
const DEFENSES: Array[String] = [
	"res://resources/towers/archer_tower.tres",
	"res://resources/towers/cannon_tower.tres",
	"res://resources/towers/frost_tower.tres",
	"res://resources/towers/flame_tower.tres",
	"res://resources/towers/lightning_tower.tres",
	"res://resources/towers/support_tower.tres",
	"res://resources/walls/basic_wall.tres",
]
## Space from one ribbon to the next, wide and tall. Tall has Close beside them.
const RIBBON_STEP := Vector2i(150, 108)
const ENEMIES: Array[String] = [
	"grunt",
	"runner",
	"tank",
	"flyer",
	"swarm",
	"stealth",
	"breaker",
	"siege_golem",
	"battering_ram",
	"healer",
	"shielded",
	"splitter",
	"regen",
	"mini",
	"boss_golem",
	"swarm_queen",
	"frost_wyrm",
	"phase_phantom",
	"necromancer",
	"iron_colossus",
]
const TABS := {"defenses": "Defenses", "bestiary": "Bestiary", "guide": "Guide"}
## Most lines of a guide page, above the page number
const GUIDE_LINES := 15
const LEFT_PAGE := Rect2(70, 52, 566, 616)
const RIGHT_PAGE := Rect2(644, 52, 566, 616)
const PAPER := Color("ead9b2")
const INK := Color("3b2a1a")
const RUBRIC := Color("8c2f1e")
const FADED := Color(0.23, 0.16, 0.1, 0.68)
const SILHOUETTE := Color(0.18, 0.12, 0.08, 0.85)
## Upgrade tree layout on the right page: branch -> node centre
const TREE := {
	"": Vector2(746, 512),
	"A": Vector2(906, 458),
	"B": Vector2(906, 566),
	"A1": Vector2(1074, 434),
	"A2": Vector2(1074, 482),
	"B1": Vector2(1074, 542),
	"B2": Vector2(1074, 590),
}
## Portrait stacks the index above the detail page and enlarges the detail page to fit
## the 760 px width, so its text and buttons stay readable and tappable on a phone.
const DETAIL_SCALE := 1.3
const TALL_DETAIL := Vector2(-825, 476)
## The index list's box on the left page: wide shows two columns, tall scrolls one.
const WIDE_LIST := Rect2(96, 168, 520, 440)
const TALL_LIST := Rect2(96, 172, 520, 356)
const TALL_ROW := 72
## Tall upgrade tree, top down in rows so nodes can be taller: base, branches, leaves
const TALL_TREE := {
	"": Rect2(858, 410, 140, 54),
	"A": Rect2(696, 474, 220, 54),
	"B": Rect2(940, 474, 220, 54),
	"A1": Rect2(676, 538, 120, 54),
	"A2": Rect2(804, 538, 120, 54),
	"B1": Rect2(932, 538, 120, 54),
	"B2": Rect2(1060, 538, 120, 54),
}

var tab := "defenses"
var index := 0
var focus: Resource  # The upgrade shown instead of the base entry, if any
var turn := 0.0  # Page-turn animation, 1 -> 0
var tree_buttons := {}
## Kept until the next drawing. A texture nobody holds is freed before it reaches the screen.
var _picture: Texture2D
var _entries := {"defenses": [], "bestiary": [], "guide": GuidePage.all()}
var _index_buttons: Array[Button] = []
var _portrait := false
var _ribbons := {}
var _index_layer := Control.new()
var _detail_layer := Control.new()
var _index_scroll := ScrollContainer.new()
var _index_list := Control.new()
var _tree_layer := Control.new()
var _speckles: Array[Vector3] = []


func _ready() -> void:
	ValleyBackdrop.behind(self, ProgressionManager.side(), 0.5)
	for path in DEFENSES:
		_entries.defenses.append(load(path))
	for id in ENEMIES:
		_entries.bestiary.append(load("res://resources/enemies/%s.tres" % id))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1817
	for i in 420:
		var page := LEFT_PAGE if i % 2 == 0 else RIGHT_PAGE
		_speckles.append(
			Vector3(
				rng.randf_range(page.position.x + 8, page.end.x - 8),
				rng.randf_range(page.position.y + 8, page.end.y - 8),
				rng.randf_range(0.6, 1.8)
			)
		)
	for layer in [_index_layer, _detail_layer]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	var x := 96
	for key in TABS:
		_ribbons[key] = _ribbon(TABS[key], x, _on_ribbon_pressed.bind(key))
		x += RIBBON_STEP.x
	_tree_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_layer.add_child(_tree_layer)
	_index_scroll.name = "IndexScroll"
	_index_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_index_scroll.position = WIDE_LIST.position
	_index_scroll.size = WIDE_LIST.size
	_index_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_index_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_index_scroll.add_child(_index_list)
	_index_layer.add_child(_index_scroll)
	_flat_button("‹", Rect2(664, 616, 44, 40), 26, _on_turn_pressed.bind(-1)).name = "Previous"
	_flat_button("›", Rect2(1146, 616, 44, 40), 26, _on_turn_pressed.bind(1)).name = "Next"
	var close := _flat_button(
		"Close book   ·   Esc", Rect2(96, 616, 220, 40), 16, _on_close_pressed
	)
	close.name = "Close"
	open_tab("defenses")
	PortraitLayout.bind(self, _layout)


## Tall stacks the index above an enlarged detail page and lists one entry per row.
func _layout(tall: bool) -> void:
	_portrait = tall
	_index_layer.position = Vector2(27, 0) if tall else Vector2.ZERO
	_detail_layer.position = TALL_DETAIL if tall else Vector2.ZERO
	_detail_layer.scale = Vector2.ONE * (DETAIL_SCALE if tall else 1.0)
	var list := TALL_LIST if tall else WIDE_LIST
	_index_scroll.position = list.position
	_index_scroll.size = list.size
	var close: Button = _index_layer.get_node("Close")
	close.position = Vector2(420, 12) if tall else Vector2(96, 616)
	close.size = Vector2(196, 64) if tall else Vector2(220, 40)
	close.add_theme_font_size_override("font_size", 20 if tall else 16)
	close.text = "Close book" if tall else "Close book" + TouchMode.keys("   ·   Esc")
	# Tall puts Close on the dark cover beside the ribbons, so it needs light text
	close.add_theme_color_override("font_color", Color("f6e7c8") if tall else INK)
	close.add_theme_color_override("font_hover_color", Color.WHITE if tall else RUBRIC)
	_style_index_button(close, false)
	if tall:
		for state in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("6b4128").lightened(0.12 if state == "hover" else 0.0)
			style.border_width_bottom = 3
			style.border_color = Color("6b4128").darkened(0.35)
			close.add_theme_stylebox_override(state, style)
	for key in ["Previous", "Next"]:
		var turn_button: Button = _detail_layer.get_node(key)
		turn_button.position.y = 612 if tall else 616
		turn_button.size = Vector2(52, 52) if tall else Vector2(44, 40)
	_size_ribbons()
	_build_index()
	_show_entry()


func open_tab(key: String) -> void:
	tab = key
	index = 0
	focus = null
	_size_ribbons()
	_build_index()
	_show_entry()


func turn_page(step: int) -> void:
	var count: int = _entries[tab].size()
	index = posmod(index + step, count)
	focus = null
	_show_entry()


func progress_text() -> String:
	if tab == "guide":
		return "How things work"
	var known := 0
	for entry in _entries[tab]:
		known += int(_is_known(entry))
	return "Recorded %d of %d" % [known, _entries[tab].size()]


func detail_lines() -> Array[String]:
	## Right-page text, top to bottom: name, subtitle, description, then stats
	if focus:
		return _upgrade_lines(focus)
	var entry: Resource = _entries[tab][index]
	var lines: Array[String] = [_title(entry)]
	if entry is GuidePage:
		lines.append_array([entry.subtitle, entry.words])
		return lines
	if tab == "bestiary":
		if not _is_known(entry):
			lines.append("Bestiary entry  ·  unrecorded")
			lines.append("Not yet encountered. Survive its wave to learn its ways.")
			return lines
		return lines + _enemy_lines(entry)
	if not _is_known(entry):
		lines.append("Defense  ·  unrecorded")
		lines.append("Build one in battle to record its secrets.")
		return lines
	return lines + _defense_lines(entry)


## A line of lore under the name of a recorded entry
func flavor() -> String:
	var entry: Resource = _entries[tab][index]
	if focus or entry is GuidePage or not _is_known(entry):
		return ""
	if entry is EnemyData:
		return entry.flavor
	return DefenseSkin.lore(entry.id, ProgressionManager.side())


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	# Closing the book takes it out of the tree, where get_viewport() finds nothing.
	var viewport := get_viewport()
	match event.keycode:
		KEY_ESCAPE:
			_on_close_pressed()
		KEY_LEFT:
			turn_page(-1)
		KEY_RIGHT:
			turn_page(1)
		KEY_TAB:
			open_tab(TABS.keys()[(TABS.keys().find(tab) + 1) % TABS.size()])
		_:
			return
	viewport.set_input_as_handled()


func _is_known(entry: Resource) -> bool:
	if entry is GuidePage:
		return true
	if entry is EnemyData:
		return ProgressionManager.codex.knows("enemies", entry.id)
	return ProgressionManager.codex.knows("towers", entry.id)


func _defense_lines(entry: Resource) -> Array[String]:
	var lines: Array[String] = []
	if entry is WallData:
		lines.append("Defense  ·  %d gold" % entry.base_cost)
		lines.append(FieldGuide.text(entry))
		lines.append("Health  %d" % entry.hp)
		lines.append("Blocks the road for ground foes")
		return lines
	lines.append("%s  ·  %d gold" % [entry.display_name, entry.base_cost])
	lines.append(FieldGuide.text(entry))
	lines.append_array(_attack_lines(entry))
	return lines


func _attack_lines(tower: TowerData, upgrade: TowerUpgradeData = null) -> Array[String]:
	## Shows what the simulated tower has after buying the upgrade and its parent.
	var stats := SimTower.new()
	stats.initialize(tower, Vector2i.ZERO)
	if upgrade:
		for parent: TowerUpgradeData in tower.upgrades:
			if upgrade.tier == 3 and parent.tier == 2 and parent.branch == upgrade.parent_branch:
				stats.apply_upgrade(parent)
		stats.apply_upgrade(upgrade)
	# Only support towers have an aura
	if stats.is_support_tower():
		return ["Aura range  %d tiles" % stats.range_tiles]
	var lines: Array[String] = [
		"Damage  %.1f" % (stats.damage / 1000.0),
		"Attacks every  %.1f s" % (stats.attack_speed_ms / 1000.0),
		"Range  %d tiles" % stats.range_tiles,
	]
	if stats.aoe_radius > 0:
		lines.append("Splash  %.1f tiles" % (stats.aoe_radius / 1000.0))
	return lines


func _upgrade_lines(upgrade: Resource) -> Array[String]:
	var base: Resource = _entries[tab][index]
	var cost: int = base.upgrade_cost_t2 if upgrade.tier == 2 else base.upgrade_cost_t3
	var lines: Array[String] = [
		_title(upgrade),
		"Tier %d upgrade  ·  %d gold" % [upgrade.tier, cost],
		FieldGuide.text(upgrade),
	]
	if upgrade is TowerUpgradeData:
		lines.append_array(_attack_lines(base, upgrade))
	if upgrade.hp > 0:
		lines.append("Health  %d" % upgrade.hp)
	return lines


func _enemy_lines(enemy: EnemyData) -> Array[String]:
	var lines: Array[String] = [
		"Boss" if enemy.is_boss else "Foe",
		FieldGuide.text(enemy),
		"Health  %d" % enemy.hp,
		"Armor  %d%%" % (enemy.armor / 10),
		"Speed  %.1f tiles/s" % (enemy.speed / 1000.0),
		"Bounty  %d gold" % enemy.gold_value,
	]
	if enemy.special.has("structure_damage"):
		lines.append("Blow  %d to a wall or tower" % enemy.special.structure_damage)
	lines.append_array(AffinityText.for_enemy(enemy))
	var traits := PackedStringArray()
	var special := enemy.special
	for key in [
		["flying", "Flies over walls"],
		["stealth", "Hidden until revealed"],
		["wall_breaker", "Follows the red trail"],
		["heal_per_sec", "Heals allies"],
		["regen_per_sec", "Regenerates"],
		["shield_hp", "Shielded"],
		["splits_into", "Splits on death"],
		["cc_immune", "Cannot be slowed or stunned"],
		["freeze_towers_range", "Freezes towers"],
		["resurrect_range", "Raises the dead"],
		["spawns_enemy", "Summons the swarm"],
		["teleport_interval_ms", "Blinks forward"],
	]:
		if special.has(key[0]):
			traits.append(key[1])
	if not traits.is_empty():
		lines.append("  ·  ".join(traits))
	return lines


func _show_entry() -> void:
	for i in _index_buttons.size():
		_style_index_button(_index_buttons[i], i == index)
	_build_tree()
	# Next frame, so a rebuilt list has its new scroll range
	if not get_tree().process_frame.is_connected(_follow_selection):
		get_tree().process_frame.connect(_follow_selection, CONNECT_ONE_SHOT)
	turn = 1.0
	create_tween().tween_property(self, "turn", 0.0, 0.22).set_ease(Tween.EASE_OUT)
	queue_redraw()


## Scrolls the index just enough to show the open entry's row. Rows take no focus,
## so the scroll container's follow_focus cannot do this.
func _follow_selection() -> void:
	if index >= _index_buttons.size():
		return
	var row := _index_buttons[index]
	var top := int(row.position.y)
	var bottom := int(row.position.y + row.size.y)
	var height := int(_index_scroll.size.y)
	if top < _index_scroll.scroll_vertical:
		_index_scroll.scroll_vertical = top
	elif bottom > _index_scroll.scroll_vertical + height:
		_index_scroll.scroll_vertical = bottom - height


func _size_ribbons() -> void:
	var step := RIBBON_STEP.y if _portrait else RIBBON_STEP.x
	for ribbon_key in _ribbons:
		var ribbon: Button = _ribbons[ribbon_key]
		ribbon.add_theme_font_size_override("font_size", 21 if _portrait else 17)
		ribbon.position.x = 96 + step * _ribbons.keys().find(ribbon_key)
		ribbon.size.x = 102 if _portrait else 138
		var chosen: bool = ribbon_key == tab
		ribbon.size.y = (76 if chosen else 64) if _portrait else (64 if chosen else 46)


## Wide fits long lists in two columns. Tall uses one column and the list scrolls.
func _build_index() -> void:
	for b in _index_buttons:
		_index_list.remove_child(b)
		b.queue_free()
	_index_buttons.clear()
	var entries: Array = _entries[tab]
	var two_columns := entries.size() > 8 and not _portrait
	var rows := ceili(entries.size() / 2.0) if two_columns else entries.size()
	var step := TALL_ROW if _portrait else (44 if two_columns else 56)
	var width := TALL_LIST.size.x if _portrait else 250.0
	for i in entries.size():
		var entry: Resource = entries[i]
		var column := i / rows if two_columns else 0
		var rect := Rect2(column * 262, (i % rows) * step, width, step - 6)
		var b := _flat_button(
			_title(entry), rect, 24 if _portrait else 16, _on_entry_pressed.bind(i)
		)
		b.reparent(_index_list, false)
		# Pass touches on so dragging a row scrolls the list
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = _art(entry)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 52 if _portrait else 36)
		var known := _is_known(entry)
		b.add_theme_color_override("icon_normal_color", Color.WHITE if known else SILHOUETTE)
		b.add_theme_color_override("icon_hover_color", Color.WHITE if known else SILHOUETTE)
		b.add_theme_color_override("font_color", INK if known else FADED)
		_index_buttons.append(b)
	# No width of its own: the box would grow to fit it and a scroll bar on every turn of
	# the phone.
	_index_list.custom_minimum_size = Vector2(0, rows * step)
	_index_scroll.scroll_vertical = 0


func _build_tree() -> void:
	for b in tree_buttons.values():
		b.queue_free()
	tree_buttons.clear()
	var entry: Resource = _entries[tab][index]
	if tab != "defenses":
		return
	var root := _flat_button("Tier 1", _node_rect(""), 14, _on_tree_root_pressed)
	tree_buttons[""] = root
	root.reparent(_tree_layer, false)
	var known := _is_known(entry)
	root.disabled = not known
	for upgrade in entry.upgrades:
		var learned := known and ProgressionManager.codex.knows("upgrades", upgrade.id)
		var caption: String = _title(upgrade) if learned else "? ? ?"
		var b := _flat_button(
			caption, _node_rect(upgrade.branch), 14, _on_upgrade_pressed.bind(upgrade)
		)
		b.reparent(_tree_layer, false)
		b.disabled = not learned
		_style_tree_button(b, learned, upgrade == focus)
		tree_buttons[upgrade.id] = b
	_style_tree_button(root, known, focus == null)


func _node_rect(branch: String) -> Rect2:
	if _portrait:
		return TALL_TREE[branch]
	return Rect2(TREE[branch] - Vector2(70, 17), Vector2(140, 34))


## The large picture on the right page: the open entry, or its upgrade in focus.
func shown_art() -> Texture2D:
	var entry: Resource = _entries[tab][index]
	if focus:
		_picture = DefenseSkin.upgraded(entry.id, focus.branch, ProgressionManager.side())
	else:
		_picture = _art(entry)
	return _picture


func _art(entry: Resource) -> Texture2D:
	if entry is GuidePage:
		return entry.picture(ProgressionManager.side())
	if entry is EnemyData:
		return load("res://assets/pixel/%s.png" % entry.id)
	return DefenseSkin.texture(entry.id, ProgressionManager.side())


## Defenses and upgrades go by the active side's names, enemies by their own.
func _title(entry: Resource) -> String:
	if entry is GuidePage:
		return entry.title
	if entry is EnemyData:
		return entry.display_name
	return DefenseSkin.title(entry.id, ProgressionManager.side())


func _on_ribbon_pressed(key: String) -> void:
	open_tab(key)


func _on_entry_pressed(i: int) -> void:
	index = i
	focus = null
	_show_entry()


func _on_turn_pressed(step: int) -> void:
	turn_page(step)


func _on_tree_root_pressed() -> void:
	focus = null
	_build_tree()
	queue_redraw()


func _on_upgrade_pressed(upgrade: Resource) -> void:
	focus = upgrade
	_build_tree()
	queue_redraw()


func _on_close_pressed() -> void:
	get_tree().change_scene_to_file(HUB)


func _process(_delta: float) -> void:
	if turn > 0:
		queue_redraw()


func _flat_button(caption: String, rect: Rect2, px: int, action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE  # Tab and arrows turn pages instead
	b.position = rect.position
	b.size = rect.size
	b.text = caption
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", RUBRIC)
	b.add_theme_color_override("font_disabled_color", FADED)
	b.add_theme_color_override("font_focus_color", INK)
	_style_index_button(b, false)
	b.pressed.connect(action)
	var layer := _detail_layer if rect.position.x >= 640 else _index_layer
	layer.add_child(b)
	return b


func _style_index_button(b: Button, chosen: bool) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.55, 0.35, 0.15, 0.0)
		if chosen or state in ["hover", "pressed"]:
			style.bg_color.a = 0.16
		if state == "focus":
			style.draw_center = false
		if chosen:
			style.border_width_bottom = 2
			style.border_color = RUBRIC
		style.content_margin_left = 8
		b.add_theme_stylebox_override(state, style)


func _style_tree_button(b: Button, learned: bool, chosen: bool) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("f3e6c6") if learned else Color("dccaa0")
		if chosen:
			style.bg_color = Color("f7d9a8")
		style.set_border_width_all(2 if chosen else 1)
		style.border_color = RUBRIC if chosen else Color(0.23, 0.16, 0.1, 0.6)
		style.set_corner_radius_all(3)
		b.add_theme_stylebox_override(state, style)


func _ribbon(caption: String, x: int, action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(x, 18)
	b.size = Vector2(138, 46)
	b.text = caption
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color("f6e7c8"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	var colors := {
		"Defenses": Color("7c2a22"), "Bestiary": Color("2f5a3a"), "Guide": Color("2c4a6e")
	}
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = colors[caption].lightened(0.12 if state == "hover" else 0.0)
		style.corner_radius_bottom_left = 2
		style.corner_radius_bottom_right = 2
		style.border_width_bottom = 3
		style.border_color = colors[caption].darkened(0.35)
		style.content_margin_top = 10
		b.add_theme_stylebox_override(state, style)
	b.pressed.connect(action)
	_index_layer.add_child(b)
	return b


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if _portrait:
		draw_rect(Rect2(8, 4, 744, 1352), Color("4a2a1a"))
		draw_rect(Rect2(16, 12, 728, 1336), Color("a8794a"), false, 2)
		draw_set_transform(_index_layer.position)
		_draw_page(Rect2(LEFT_PAGE.position, Vector2(LEFT_PAGE.size.x, 480)))
		_draw_index(font)
		draw_set_transform(_detail_layer.position, 0.0, _detail_layer.scale)
		_draw_page(RIGHT_PAGE)
		_draw_detail(font)
		return
	var cover := Rect2(40, 28, 1200, 664)
	draw_rect(cover, Color("4a2a1a"))
	draw_rect(cover.grow(-10), Color("a8794a"), false, 2)
	draw_rect(cover.grow(-16), Color("6b4128"), false, 1)
	for page in [LEFT_PAGE, RIGHT_PAGE]:
		_draw_page(page)
	for i in 26:
		var shade := Color(0.25, 0.15, 0.08, 0.38 * (1.0 - i / 26.0))
		draw_line(Vector2(640 - i, 52), Vector2(640 - i, 668), shade)
		draw_line(Vector2(640 + i, 52), Vector2(640 + i, 668), shade)
	_draw_index(font)
	_draw_detail(font)


func _draw_index(font: Font) -> void:
	draw_string(font, Vector2(96, 128), TABS[tab], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, RUBRIC)
	draw_string(font, Vector2(96, 152), progress_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	_draw_rule(Vector2(96, 160), 520)


func _draw_page(page: Rect2) -> void:
	draw_rect(page, PAPER)
	for i in 14:
		draw_rect(page.grow(-i), Color(0.45, 0.3, 0.15, 0.07 * (14 - i) / 14.0), false, 1)
	for edge in 3:
		var y := page.end.y + 2 + edge * 2
		draw_line(Vector2(page.position.x + 4, y), Vector2(page.end.x - 4, y), Color("c9b48a"))
	for dot in _speckles:
		if page.has_point(Vector2(dot.x, dot.y)):
			draw_circle(Vector2(dot.x, dot.y), dot.z, Color(0.55, 0.4, 0.2, 0.12))


func _draw_rule(start: Vector2, width: float) -> void:
	var mid := start + Vector2(width / 2, 0)
	draw_line(start, mid - Vector2(8, 0), RUBRIC, 1)
	draw_line(mid + Vector2(8, 0), start + Vector2(width, 0), RUBRIC, 1)
	var diamond := PackedVector2Array(
		[mid + Vector2(0, -5), mid + Vector2(5, 0), mid + Vector2(0, 5), mid + Vector2(-5, 0)]
	)
	draw_colored_polygon(diamond, RUBRIC)


func _draw_detail(font: Font) -> void:
	var fade := 1.0 - turn
	var entry: Resource = _entries[tab][index]
	var known := _is_known(entry)
	var lines := detail_lines()
	var art := shown_art()
	if art:
		draw_texture_rect(
			art, Rect2(684, 92, 96, 96), false, Color(1, 1, 1, fade) if known else SILHOUETTE
		)
	var ink := Color(INK, fade)
	draw_string(font, Vector2(808, 128), lines[0], HORIZONTAL_ALIGNMENT_LEFT, 380, 30, ink)
	draw_string(
		font, Vector2(808, 158), lines[1], HORIZONTAL_ALIGNMENT_LEFT, 380, 16, Color(RUBRIC, fade)
	)
	draw_multiline_string(
		font,
		Vector2(808, 180),
		flavor(),
		HORIZONTAL_ALIGNMENT_LEFT,
		380,
		14,
		2,
		Color(INK, fade * 0.75)
	)
	_draw_rule(Vector2(676, 214), 504)
	draw_multiline_string(
		font,
		Vector2(676, 248),
		lines[2],
		HORIZONTAL_ALIGNMENT_LEFT,
		504,
		17,
		GUIDE_LINES if tab == "guide" else 3,
		ink
	)
	for i in range(3, lines.size()):
		var row := i - 3
		var pos := Vector2(676 + (row % 2) * 256, 330 + (row / 2) * 26)
		if i == lines.size() - 1 and lines[i].contains("·"):
			pos = Vector2(676, 330 + ceili(row / 2.0) * 26)
		draw_string(font, pos, lines[i], HORIZONTAL_ALIGNMENT_LEFT, 504, 16, ink)
	if tab == "defenses":
		_draw_tree(fade)
	draw_string(
		font,
		Vector2(644, 644),
		"— %d —" % (index + 1),
		HORIZONTAL_ALIGNMENT_CENTER,
		566,
		15,
		Color(INK, 0.7)
	)
	if turn > 0:
		var edge := RIGHT_PAGE.position.x + RIGHT_PAGE.size.x * (1.0 - turn)
		draw_rect(Rect2(edge, 52, RIGHT_PAGE.end.x - edge, 616), PAPER.darkened(0.05))
		draw_line(Vector2(edge, 52), Vector2(edge, 668), Color(0.3, 0.2, 0.1, 0.4), 3)
	_tree_layer.modulate.a = fade


func _draw_tree(fade: float) -> void:
	var line := Color(INK, 0.55 * fade)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(676, 444) if _portrait else Vector2(676, 418),
		"Upgrade tree",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		15,
		Color(RUBRIC, fade)
	)
	for branch in ["A", "B"]:
		_draw_branch("", branch, line)
		for leaf in [branch + "1", branch + "2"]:
			_draw_branch(branch, leaf, line)


func _draw_branch(parent: String, child: String, color: Color) -> void:
	if not _portrait:
		_draw_link(TREE[parent], TREE[child], color)
		return
	# Down from the parent's bottom edge, across, then down into the child's top edge
	var from: Rect2 = TALL_TREE[parent]
	var to: Rect2 = TALL_TREE[child]
	var start := Vector2(from.get_center().x, from.end.y)
	var finish := Vector2(to.get_center().x, to.position.y)
	var bend := (start.y + finish.y) / 2
	draw_polyline(
		PackedVector2Array([start, Vector2(start.x, bend), Vector2(finish.x, bend), finish]),
		color,
		1.5
	)


func _draw_link(from: Vector2, to: Vector2, color: Color) -> void:
	var start := from + Vector2(70, 0)
	var finish := to - Vector2(70, 0)
	var bend := Vector2((start.x + finish.x) / 2, 0)
	draw_polyline(
		PackedVector2Array([start, Vector2(bend.x, start.y), Vector2(bend.x, finish.y), finish]),
		color,
		1.5
	)

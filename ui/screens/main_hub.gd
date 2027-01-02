extends Control

const BATTLE_SCENE := "res://ui/screens/battle_screen.tscn"
const TALENTS_SCENE := "res://ui/screens/talents.tscn"
const SETTINGS_SCENE := "res://ui/screens/settings.tscn"
const SIDE_PICKER_SCENE := "res://ui/screens/team_select.tscn"
const LESSONS_SCENE := "res://ui/screens/lessons.tscn"
const ROW := preload("res://ui/screens/level_select.gd")
## The defense drawn beside each chapter's name, in the saved side's skin
const BADGES := ["archer", "flame", "lightning"]
const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const PANEL := Color("14182ff2")
## Upright, a panel per chapter stands under the last one: its heading, then its levels
const TALL_TOP := 144.0
const TALL_HEADING := 76.0
const TALL_ROW := 70.0
const TALL_ROW_SCALE := 1.1
const TALL_PAD := 8.0

var cleared := 0
var sound: Button
var music: Button
## The saved side's name, or "" for a player who has not picked one.
var side_name := ""
## The saved side's castle, or the original keep before a side is picked.
var castle := CastleArt.texture("")
## Tests set this to see where the buttons and levels go without changing scene.
var navigate := Callable()
var _portrait := false
var _badges: Array[Texture2D] = []
var _rows: Array[Button] = []
## One story button per chapter
var _stories: Array[Button] = []
var _wide_rows: Array[Vector2] = []


func _ready() -> void:
	ValleyBackdrop.behind(self, ProgressionManager.side())
	for id: String in BADGES:
		_badges.append(DefenseSkin.texture(id, ProgressionManager.side()))
	var number := 0
	var recommended: Button
	for i in ProgressionManager.all_chapters.size():
		var chapter: ChapterData = ProgressionManager.all_chapters[i]
		for j in chapter.levels.size():
			var level: LevelData = chapter.levels[j]
			number += 1
			var complete := ProgressionManager.best_stars(level) > 0
			cleared += int(complete)
			var row := ROW.new()
			row.setup(level, number, not complete and not recommended)
			var left := BattleKeeper.on_file(level)
			if not row.disabled and not left.is_empty():
				row.mark_unfinished(left.wave)
			row.position = Vector2(80 + 384 * i, 306 + 72 * j)
			row.pressed.connect(_play.bind(level))
			add_child(row)
			_rows.append(row)
			_wide_rows.append(row.position)
			if not row.disabled and not complete and not recommended:
				recommended = row
	var best := ProgressionManager.best_wave
	var record := "best wave %d" % best if best else "no last wave"
	var run := BattleKeeper.on_file(null)
	if not run.is_empty():
		record = "wave %d ›" % run.wave
	var demo := _button("Endless play    •    " + record, Vector2(64, 618), 368, _play.bind(null))
	demo.name = "QuickPlay"
	demo.tooltip_text = "A hard siege from three gates. It does not change campaign progress."
	var learn := _button(_learn_caption(), Vector2(448, 618), 368, _go.bind(LESSONS_SCENE))
	learn.name = "Learn"
	learn.tooltip_text = "Three short lessons on every tower, the wall and the enemies"
	if cleared == 0 and ProgressionManager.lessons_done.is_empty():
		learn.add_theme_color_override("font_color", GOLD)
	sound = _button("", Vector2(1081, 42), 135, _toggle_sound)
	music = _button("", Vector2(1081, 96), 135, _toggle_music)
	music.name = "Music"
	_button("Codex", Vector2(934, 42), 135, _open_codex).name = "Codex"
	_button("Settings", Vector2(934, 96), 135, _go.bind(SETTINGS_SCENE)).name = "Settings"
	var title := _button("Title screen", Vector2(787, 96), 135, back_to_title)
	title.name = "Title"
	title.tooltip_text = "Return to the title screen. Escape also goes back."
	var unspent := ProgressionManager.talent_points_available()
	var caption := "Talents" if unspent <= 0 else "Talents  •  %d" % unspent
	var talents := _button(caption, Vector2(787, 42), 135, _go.bind(TALENTS_SCENE))
	talents.name = "Talents"
	talents.tooltip_text = "Spend the talent points you earn by clearing levels"
	_sound_label()
	_show_cloud()
	CloudSave.changed.connect(_show_cloud)
	_show_side()
	_layout(false)
	if recommended:
		recommended.grab_focus()
	else:
		demo.grab_focus()
	PortraitLayout.bind(self, _layout)


func _layout(tall: bool) -> void:
	_portrait = tall
	var tall_rows := _tall_rows()
	for i in _rows.size():
		var row := _rows[i]
		row.position = tall_rows[i] if tall else _wide_rows[i]
		row.scale = Vector2.ONE * (TALL_ROW_SCALE if tall else 1.0)
		row.size.x = 672 / TALL_ROW_SCALE if tall else 336.0
		row.set_status_position(512 if tall else 251)
	var controls := [
		get_node_or_null("Story"),
		get_node("Talents"),
		get_node("Codex"),
		sound,
		music,
		get_node("Settings"),
		get_node("Title"),
		get_node_or_null("SwitchSide"),
		get_node("QuickPlay"),
		get_node("Learn")
	]
	for i in _stories.size():
		var story := _stories[i]
		# The caption goes first: a button never gets smaller than the words it holds.
		story.text = "New story" if _has_new_story(i + 1) else "Story"
		story.add_theme_font_size_override("font_size", 20 if tall else 16)
		story.position = (
			Vector2(576, _tall_panel(i).position.y + 8) if tall else Vector2(326 + 384 * i, 238)
		)
		story.size = Vector2(140, 64) if tall else Vector2(96, 46)
	for i in controls.size():
		var button: Button = controls[i]
		if not button:
			continue
		if not button.has_meta("wide_rect"):
			button.set_meta("wide_rect", button.get_rect())
		var box: Rect2 = button.get_meta("wide_rect")
		if tall:
			box = (
				Rect2(32 + 178 * (i % 4), 1198 + 76 * floori(i / 4.0), 162, 66)
				if i < 8
				else Rect2(32 + 353 * (i - 8), 1122, 343, 66)
			)
		var tall_px := 20 if i >= 8 else 22  # The last two hold the longest words
		button.add_theme_font_size_override("font_size", tall_px if tall else 18)
		button.position = box.position
		button.size = box.size
	queue_redraw()


## Points a player who has done nothing yet to the lessons
func _learn_caption() -> String:
	var done := ProgressionManager.lessons_done.size()
	if done > 0:
		return "Learn to play    •    %d / %d" % [mini(done, Lessons.count()), Lessons.count()]
	return "Learn to play" if cleared else "New here?  Learn to play"


func _draw_portrait() -> void:
	draw_texture_rect(castle, Rect2(40, 22, 120, 120), false)
	_draw_logo()
	if side_name != "":
		RuneBox.paint(self, Rect2(163, 100, 362, 36), PANEL, Color("6d76a0"))
		_text(211, 125, side_name, 19, FactionCard.SIDES[ProgressionManager.side()].accent)
	RuneBox.paint(self, Rect2(540, 100, 188, 36), PANEL, Color("6d76a0"))
	_text(560, 126, "%d / 10 cleared" % cleared, 20, GOLD)
	for i in ProgressionManager.all_chapters.size():
		var box := _tall_panel(i)
		RuneBox.paint(self, box, PANEL, GOLD)
		draw_texture_rect(_badges[i], Rect2(box.position + Vector2(12, 8), Vector2(64, 64)), false)
		var y := int(box.position.y)
		_text(122, y + 31, "CHAPTER  %02d" % (i + 1), 18, GOLD)
		_text(122, y + 61, ProgressionManager.all_chapters[i].display_name, 27)


## Where chapter `index`'s panel lies on a tall screen
func _tall_panel(index: int) -> Rect2:
	var box := Rect2(32, TALL_TOP, 696, 0)
	for i in index + 1:
		box.position.y = box.end.y + (TALL_PAD if i > 0 else 0.0)
		var levels: int = ProgressionManager.all_chapters[i].levels.size()
		box.size.y = TALL_HEADING + TALL_ROW * levels + TALL_PAD
	return box


func _tall_rows() -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for i in ProgressionManager.all_chapters.size():
		var top := _tall_panel(i).position.y + TALL_HEADING
		for j in ProgressionManager.all_chapters[i].levels.size():
			spots.append(Vector2(44, top + TALL_ROW * j))
	return spots


func _button(caption: String, pos: Vector2, width: int, action: Callable) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(width, 50)
	b.text = caption
	b.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "hover", "pressed"]:
		var fill := Color("303655") if state == "normal" else Color("455379")
		var raised := 2.0 if state == "pressed" else 4.0
		var edge := Color("6d76a0") if state == "normal" else SceneManager.FOCUS_GOLD
		b.add_theme_stylebox_override(state, RuneBox.button(fill, edge, raised))
	b.add_theme_stylebox_override("focus", SceneManager.focus_ring)
	b.pressed.connect(action)
	add_child(b)
	return b


## Marks Settings while online saving waits for the player to do something there.
func _show_cloud() -> void:
	var button: Button = get_node("Settings")
	var waiting := CloudSave.needs_player()
	button.text = "Settings  !" if waiting else "Settings"
	button.tooltip_text = "Online saving has stopped and needs you" if waiting else ""
	button.add_theme_color_override("font_color", GOLD if waiting else WHITE)


func _show_side() -> void:
	var side := ProgressionManager.side()
	if side == "":
		return
	castle = CastleArt.texture(side)
	side_name = FactionCard.SIDES[side].title
	var badge := FactionCard.Emblem.new(side, 28)
	badge.name = "SideBadge"
	badge.position = Vector2(173, 104)
	add_child(badge)
	var story := _button("Story", Vector2(640, 42), 135, _watch.bind(0))
	story.name = "Story"
	story.tooltip_text = "Watch every part of your side's story so far"
	for i in ProgressionManager.all_chapters.size():
		var part := _button("", Vector2.ZERO, 96, _watch.bind(i + 1))
		part.name = "Story%d" % (i + 1)
		part.disabled = ComicLibrary.chapter(i + 1).is_empty()
		part.tooltip_text = "Watch this chapter's story"
		if part.disabled:
			part.tooltip_text = "Clear this chapter to unlock its story"
			part.add_theme_stylebox_override(
				"disabled", RuneBox.button(Color("1f2540"), Color("2c3352"), 0)
			)
		elif _has_new_story(i + 1):
			part.add_theme_color_override("font_color", GOLD)
		_stories.append(part)
	var switch := _button("Switch side", Vector2(640, 96), 135, _go.bind(SIDE_PICKER_SCENE))
	switch.name = "SwitchSide"
	switch.tooltip_text = "Play the other side. Each side keeps its own progress."


func _has_new_story(number: int) -> bool:
	return ComicLibrary.chapter(number).any(
		func(id: String) -> bool: return not ProgressionManager.has_seen_story(id)
	)


## Plays one chapter's story, or with 0 everything unlocked so far, and comes back here.
func _watch(number: int) -> void:
	var ids := ComicLibrary.unlocked() if number == 0 else ComicLibrary.chapter(number)
	_go(ComicLibrary.route_all(ids, SceneManager.HUB_SCENE))


## The level list is the top menu, so its way back leads to the title.
func back_to_title() -> void:
	_go(SceneManager.TITLE_SCENE)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_to_title()


func _go(scene: String) -> void:
	SceneManager.go_to(scene, navigate)


func _toggle_sound() -> void:
	SceneManager.toggle_sfx_mute()
	_sound_label()


func _toggle_music() -> void:
	SceneManager.toggle_music_mute()
	_sound_label()


func _sound_label() -> void:
	sound.text = "Sound off" if SceneManager.sfx_muted else "Sound on"
	music.text = "Music off" if SceneManager.music_muted else "Music on"


func _open_codex() -> void:
	get_tree().change_scene_to_file("res://ui/screens/codex.tscn")


func _play(level: LevelData) -> void:
	if level and not ProgressionManager.is_level_unlocked(level.id):
		return
	ProgressionManager.current_level = level
	ProgressionManager.current_difficulty = "normal"
	ProgressionManager.last_battle_result = null
	_go(ComicLibrary.route(ComicLibrary.before_level(level), BATTLE_SCENE))


func _text(x: int, y: int, caption: String, px: int, color := WHITE) -> void:
	var font := ThemeDB.fallback_font
	draw_string(
		font, Vector2(x, y + 2), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("14182f")
	)
	draw_string(font, Vector2(x, y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## The title without its rune line, which the side's name covers.
func _draw_logo() -> void:
	var logo := ValleyArt.logo(ProgressionManager.side())
	draw_texture_rect_region(logo, Rect2(150, -2, 380, 104), Rect2(0, 0, 190, 52))


func _draw() -> void:
	if _portrait:
		_draw_portrait()
		return
	draw_texture_rect(castle, Rect2(36, 28, 120, 120), false)
	_draw_logo()
	if side_name != "":
		var width := ThemeDB.fallback_font.get_string_size(side_name, 0, -1, 19).x
		RuneBox.paint(self, Rect2(163, 100, width + 62, 36), PANEL, Color("6d76a0"))
		_text(211, 125, side_name, 19, FactionCard.SIDES[ProgressionManager.side()].accent)
	RuneBox.paint(self, Rect2(64, 152, 1136, 58), PANEL, Color("6d76a0"))
	_text(84, 189, "Choose a level", 23, GOLD)
	_text(301, 188, "Survive ten waves to unlock the next level.", 18)
	_text(1036, 188, "%d / 10 cleared" % cleared, 18, GOLD)
	for i in ProgressionManager.all_chapters.size():
		var chapter: ChapterData = ProgressionManager.all_chapters[i]
		var x := 64 + 384 * i
		RuneBox.paint(self, Rect2(x, 224, 368, 374), PANEL, GOLD)
		draw_texture_rect(_badges[i], Rect2(x + 10, 234, 64, 64), false)
		_text(x + 78, 257, "CHAPTER  %02d" % (i + 1), 14, GOLD)
		_text(x + 78, 283, chapter.display_name, 22)
	RuneBox.paint(self, Rect2(832, 618, 368, 50), PANEL, Color("6d76a0"))
	_text(850, 650, "Neither changes campaign progress.", 17)

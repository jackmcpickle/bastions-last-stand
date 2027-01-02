class_name LessonCoach
extends Control

## The teacher of a Learn to play battle: a panel beside the board with one card at a time, a
## gold edge on the button to press next and the step in a few words. LessonMarks marks the
## board. LessonProgress decides which card comes up; this only shows it. The board makes room
## for the panel, so it never covers a tile.

const LESSONS_SCENE := "res://ui/screens/lessons.tscn"
const WIDE := Rect2(16, 606, 1248, 108)
## Upright it lies at the foot of the board, and above the build list while that is open. The
## whole board stands above the details of a selected defense, so they cover no mark.
const TALL := Rect2(72, 740, 736, 298)
const TALL_LISTED := Rect2(72, 468, 736, 270)
## Space between the board's view and the panel
const GAP := 8.0
const ICON := 64.0
const GOLD := BattleScreen.GOLD
const MINT := BattleScreen.MINT
const INK := BattleScreen.INK
const WARM := BattleScreen.WARM
## The edge of a button and of a wheel option, and how wide it is on one the card asks for
const BUTTON_EDGE := Color("5d6794")
const PLAIN_EDGE := Color("7f89b8")
const WANTED_WIDTH := 4

## Counted from 1
var number := 0
var progress: LessonProgress
var marks: LessonMarks
var next_button: Button
var _battle: BattleScreen


## Turns a battle that is about to start into the chosen lesson. Null when none is chosen.
static func adopt(battle: BattleScreen) -> LessonCoach:
	var chosen: int = ProgressionManager.current_lesson
	if battle.level or battle.map or chosen < 1:
		return null
	var coach := LessonCoach.new()
	coach.number = chosen
	coach._battle = battle
	battle.map = Lessons.map_for(chosen)
	battle.waves = Lessons.waves_for(chosen)
	battle.config = Lessons.config_for(chosen)
	battle.kit = Lessons.kit_for(chosen)
	return coach


func _init() -> void:
	name = "Coach"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	next_button = FactionCard.action_button("Next", Rect2(), GOLD)
	next_button.name = "Next"
	next_button.focus_mode = Control.FOCUS_NONE
	next_button.pressed.connect(read_on)
	add_child(next_button)


## Call once the battle's state is set up and before anything listens to it.
func begin() -> void:
	Lessons.prepare(_battle.game_state, number)
	progress = LessonProgress.new(_battle.game_state, number)
	marks = LessonMarks.new(_battle, progress)


func title() -> String:
	return Lessons.lesson(number).title


## The campaign level whose plants and weather the lesson borrows
func stage() -> int:
	return Lessons.lesson(number).stage


func ground() -> Texture2D:
	return load("res://assets/pixel/terrain_lesson_%s.png" % Lessons.lesson(number).map)


func spot() -> Rect2:
	if not _battle.portrait:
		return WIDE
	return TALL_LISTED if _battle.adding else TALL


## What the panel leaves of the board's view: all of it once the battle has ended
func room(view: Rect2) -> Rect2:
	if _battle.ended:
		return view
	view.end.y = spot().position.y - GAP
	return view


func place() -> void:
	var tall := _battle.portrait
	position = spot().position
	size = spot().size
	# The font goes first: a button never gets smaller than the words it holds.
	next_button.add_theme_font_size_override("font_size", 26 if tall else 20)
	next_button.size = Vector2(210, 74) if tall else Vector2(170, 56)
	next_button.position = size - next_button.size - Vector2(18, 16)
	queue_redraw()


func covers(point: Vector2) -> bool:
	return visible and get_rect().has_point(point)


## Lets the lesson catch up with the battle. Call it before the screen shows gold and prices,
## as a card may bring gold.
func advance() -> void:
	if _battle.inspected:
		progress.note_inspected()
	progress.update()


## Shows the current card and holds the wave back while it waits. Call it last.
func refresh() -> void:
	# Upright, the details of a defense or an enemy take the panel's place
	var details := _battle.selected != null or _battle.inspected != null
	visible = not _battle.ended and not (_battle.portrait and details)
	next_button.visible = progress.waits_for_next()
	if progress.holds_wave() and not _battle.ended:
		_battle.launch.disabled = true
		_battle.launch.text = "See the note"
		_battle.launch.icon = null
	var asked := asked_buttons()
	var all: Array = _battle.wheel.items.values() + _battle.buttons.values() + _battle.actions
	all.append_array(_battle.selection_actions.upgrades)
	all.append_array([_battle.repair_button, _battle.selection_actions.repair, _battle.launch])
	for button: Button in all:
		_edge(button, button in asked)
	queue_redraw()


## The buttons that do what the card asks, once the player has come that far
func asked_buttons() -> Array[Button]:
	var asked: Array[Button] = []
	if _battle.ended or _battle.game_state.wave_in_progress:
		return asked
	if not progress.holds_wave():
		asked.append(_battle.launch)
	elif progress.wanted():
		if _misplaced():
			return asked
		asked.append_array([_battle.wheel.items[progress.wanted()]])
		asked.append_array([_battle.buttons[progress.wanted()]])
	elif _battle.selected in progress.targets():
		if progress.card().goal == "mend":
			asked.append_array([_battle.repair_button, _battle.selection_actions.repair])
		else:
			asked.append_array(_battle.actions.slice(0, 2) + _battle.selection_actions.upgrades)
	return asked


## The wheel is open on a tile where the wall would not bend the road
func _misplaced() -> bool:
	var tile := _battle.build_tile
	var bending: bool = progress.card().get("goal") == "detour"
	return bending and tile != BattleScreen.NO_TILE and tile not in progress.places()


func _edge(button: Button, asked: bool) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		var box := button.get_theme_stylebox(state)
		if box is StyleBoxFlat:  # A wheel option
			box.border_color = GOLD if asked else PLAIN_EDGE
			box.set_border_width_all(WANTED_WIDTH if asked else 2)
		elif state == "normal":
			box.bold = asked
			box.border_color = GOLD if asked else BUTTON_EDGE


## The step to do now in a few words, or "" while a wave is fought. It stays on screen when
## the panel makes way for the details of something else.
func task() -> String:
	if _battle.ended or _battle.game_state.wave_in_progress:
		return ""
	if not progress.holds_wave():
		return "Press Start wave when you are ready"
	if progress.waits_for_next():
		return "Read the note, then press Next"
	if progress.wanted():
		return _building_task(_battle.skin_name(progress.wanted()))
	return _tapping_task(progress.card())


func _tapping_task(card: Dictionary) -> String:
	var chosen := _battle.selected in progress.targets()
	match card.goal:
		"mend":
			return "Press Repair" if chosen else "Tap a gold defense to repair it"
		"upgrade":
			var what := "defense" if card.what == "any" else _battle.skin_name(card.what)
			return "Choose an upgrade" if chosen else "Tap a gold %s to upgrade it" % what
	return "Sell a defense to open a way"


func _building_task(title: String) -> String:
	if _battle.build_tile != BattleScreen.NO_TILE and not _misplaced():
		return "Tap the %s" % title
	if progress.places().is_empty():
		return "Build a %s" % title
	if _battle.choice == progress.wanted():
		return "Tap a gold tile"
	if _battle.adding:
		return "Tap the %s, then a gold tile" % title
	return "Build a %s on a gold tile" % title


## Only what the lesson put up stands, and no wave has started, so leaving loses nothing
func untouched() -> bool:
	var state := _battle.game_state
	var standing := state.towers.size() + state.walls.size()
	return (
		state.current_wave == 0
		and state.total_gold_spent == 0
		and standing == Lessons.lesson(number).built.size()
	)


func holds_wave() -> bool:
	return progress.holds_wave()


## Next, or Space on a card that is only there to read
func read_on() -> void:
	if _battle.paused or _battle.leave_dialog.visible or not progress.waits_for_next():
		return
	progress.next()
	_battle._refresh()


func heading() -> String:
	var card := progress.card()
	var caption: String = card.get("title", "")
	if card.has("meet"):
		caption = "New enemy: " + _enemy(card).display_name
	var rounds := _battle.game_state.wave_data.get_total_waves()
	return "Round %d of %d   •   %s" % [progress.round_number, rounds, caption]


## What the lesson says about an enemy, without defenses the player has not reached
func enemy_words(data: EnemyData) -> String:
	var own: Dictionary = Lessons.lesson(number).get("words", {})
	return own.get(data.id, FieldGuide.text(data))


func words_of(card: Dictionary) -> String:
	if card.has("meet"):
		return enemy_words(_enemy(card))
	var names := {}
	for key: String in BattleScreen.KIT:
		names[key] = _battle.skin_name(key)
	return card.say.format(names)


## Keeps a win in the save. Call it once the battle has ended.
func finish() -> void:
	var id: String = Lessons.lesson(number).id
	if won() and id not in ProgressionManager.lessons_done:
		ProgressionManager.lessons_done.append(id)


func won() -> bool:
	return _battle.ended and not _battle.game_state.is_game_over()


func is_last() -> bool:
	return number >= Lessons.count()


func banner() -> String:
	return "Lesson complete" if won() else "Shrine lost"


func prompt() -> String:
	if not won():
		return "Try again with what you learned"
	if is_last():
		return "You are ready for the campaign"
	return "Next   •   " + Lessons.lesson(number + 1).title


## What the launch button says and does once the lesson is over
func onward_text() -> String:
	if not won():
		return "Retry"
	return "Choose a level" if is_last() else "Next lesson"


func go_on() -> void:
	var scene := BattleScreen.SCENE
	if won():
		ProgressionManager.current_lesson = 0 if is_last() else number + 1
		scene = SceneManager.HUB_SCENE if is_last() else scene
	SceneManager.go_to(scene, _battle.castle.navigate)


func _enemy(card: Dictionary) -> EnemyData:
	return _battle.game_state.get_enemy_data(card.meet)


func _process(_delta: float) -> void:
	if visible and not SceneManager.reduced_motion:
		queue_redraw()


func text_px() -> int:
	return 23 if _battle.portrait else 16


## Where a card's words go: beside its enemy, and clear of the Next button
func text_box(card: Dictionary) -> Rect2:
	var left := 22.0 + (ICON + 6 if card.has("meet") else 0.0)
	var box := Rect2(left, 52, size.x - 22 - left, size.y - 62)
	if _battle.portrait:
		if not card.has("goal"):
			box.size.y = next_button.position.y - box.position.y
	else:
		box.position.y = 40
		box.size = Vector2(box.size.x - 186, size.y - 48)
	return box


func _draw() -> void:
	RuneBox.paint(self, Rect2(Vector2.ZERO, size), Color("11162bf7"), GOLD)
	var font := ThemeDB.fallback_font
	var px := text_px()
	var card := progress.card()
	var box := text_box(card)
	if card.has("meet"):
		draw_texture_rect(_battle.art[card.meet], Rect2(16, 24, ICON, ICON), false)
	var top := box.position.y - 10
	draw_string(font, Vector2(box.position.x, top), heading(), 0, -1, px + 2, GOLD)
	if progress.gift > 0:
		var at := Vector2(22, size.y - 44) if _battle.portrait else Vector2(size.x - 190, 32)
		draw_string(font, at, "+%d gold" % progress.gift, 0, -1, px + 2, MINT)
	draw_multiline_string(
		font,
		box.position + Vector2(0, font.get_ascent(px)),
		words_of(card),
		HORIZONTAL_ALIGNMENT_LEFT,
		box.size.x,
		px,
		-1,
		WARM
	)

class_name LessonCard
extends Button

## One lesson on the Learn to play screen: what it teaches, the defenses it offers and the
## enemies it sends. The whole card is the button.

const WIDE := Vector2(368, 424)
const TALL := Vector2(688, 300)
const GOLD := FactionCard.SIDES.light.accent
const MINT := Color("83ead0")
const ICON := 40.0

var number := 0
var done := false
## The lesson to play next, which stands out
var recommended := false
## Defense or enemy id -> its picture. Drawing does not keep a texture alive by itself.
var art: Dictionary[String, Texture2D] = {}


func setup(p_number: int, p_done: bool, p_recommended: bool) -> void:
	number = p_number
	done = p_done
	recommended = p_recommended
	name = "Lesson%d" % number
	size = WIDE
	for id: String in Lessons.lesson(number).kit:
		art[id] = DefenseSkin.texture(id, ProgressionManager.side())
	for id in enemies(number):
		art[id] = load("res://assets/pixel/%s.png" % id)
	for state in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(
			state, FactionCard.panel_style(GOLD if recommended else Color("6d76a0"), state)
		)
	add_theme_stylebox_override("focus", SceneManager.focus_ring)


func status() -> String:
	if done:
		return "Done  •  play again"
	return "Start here" if recommended and number == 1 else "Play"


## The enemies of every round, each once, in the order they come
static func enemies(number_of: int) -> Array[String]:
	var found: Array[String] = []
	for wave in Lessons.waves_for(number_of).waves:
		for id in wave.get_enemy_types():
			if id not in found:
				found.append(id)
	return found


func _draw() -> void:
	var lesson := Lessons.lesson(number)
	var font := ThemeDB.fallback_font
	var tall := size.x > WIDE.x
	var width := size.x - 48
	draw_string(font, Vector2(24, 40), "LESSON  %d" % number, 0, -1, 16, GOLD)
	draw_string(font, Vector2(24, 76), lesson.title, 0, -1, 28, FactionCard.WHITE)
	draw_multiline_string(
		font, Vector2(24, 112), lesson.about, 0, width, 20 if tall else 18, -1, FactionCard.MUTED
	)
	var top := 180.0 if tall else 208.0
	_icons("Defenses", lesson.kit, Vector2(24, top), width / 2 - 20 if tall else width)
	var beside := Vector2(24 + width / 2, top) if tall else Vector2(24, top + 84)
	_icons("Enemies", enemies(number), beside, width / 2 if tall else width)
	var color := MINT if done else GOLD
	draw_string(font, Vector2(24, size.y - 24), status(), 0, -1, 20, color)
	if done:
		UiGlyphs.draw_star(self, Vector2(size.x - 40, size.y - 32), 14, GOLD, true)


func _icons(caption: String, ids: Array, at: Vector2, room: float) -> void:
	draw_string(ThemeDB.fallback_font, at, caption, 0, -1, 15, FactionCard.MUTED)
	var step := minf(ICON + 6, (room - ICON) / maxi(1, ids.size() - 1))
	for i in ids.size():
		var box := Rect2(at + Vector2(i * step, 10), Vector2(ICON, ICON))
		draw_texture_rect(art[ids[i]], box, false)

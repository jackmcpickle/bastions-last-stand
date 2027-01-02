class_name TalentCard
extends OmenCard

## One talent on offer in Endless play: the defense it is about, its name and school, and
## what it does once learned in full.

const TEXT_LINES := 3


func _draw() -> void:
	var emblem := Rect2(18, roundf((size.y - EMBLEM) / 2) - 2, EMBLEM, EMBLEM)
	RuneBox.button(Color("0a0e22"), GOLD.darkened(0.35), 0)._draw(get_canvas_item(), emblem)
	draw_texture_rect(TalentNode.picture(id), emblem.grow(-8), false)
	var px := words_size()
	var font := ThemeDB.fallback_font
	var talent: Dictionary = TalentTable.TALENTS[id]
	draw_string(font, Vector2(TEXT_LEFT, 38), talent.name, 0, -1, px + 5, GOLD)
	var school: String = talent.school.capitalize()
	draw_string(font, Vector2(TEXT_LEFT, 38), school, 2, words_width(), px - 2, MINT)
	var at := Vector2(TEXT_LEFT, 72)
	draw_multiline_string(font, at, words(id), 0, words_width(), px, TEXT_LINES, CREAM)


static func words(talent_id: String) -> String:
	return TalentText.describe(talent_id, TalentDraft.FULL_RANK)


func words_width() -> float:
	return size.x - TEXT_LEFT - 16


func words_size() -> int:
	return 21 if large else 18

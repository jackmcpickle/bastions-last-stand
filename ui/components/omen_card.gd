class_name OmenCard
extends Button

## One omen on offer: its emblem and name with the power above the threat. The words
## POWER and THREAT carry the meaning, so it never rests on colour alone.

const GOLD := Color("ffd585")
const MINT := Color("82ecd3")
const CORAL := Color("ff9a88")
const CREAM := Color("fff4de")
const EMBLEM := 80.0
const TEXT_LEFT := 116.0
const LABEL_WIDTH := 86.0
const LINES := 2

var id := ""
var chosen := false:
	set(value):
		chosen = value
		_restyle()
## Portrait screens are read on phones, so their text is larger
var large := false:
	set(value):
		large = value
		queue_redraw()


func _init(omen: String) -> void:
	id = omen
	focus_mode = Control.FOCUS_NONE
	tooltip_text = ""
	_restyle()


func _restyle() -> void:
	var edge := GOLD if chosen else Color("5d6794")
	var fill := Color("2f4a63") if chosen else Color("252b49")
	for state in ["normal", "hover", "pressed"]:
		var shade := fill if state == "normal" else fill.lightened(0.08)
		add_theme_stylebox_override(state, RuneBox.button(shade, edge))
	queue_redraw()


func _draw() -> void:
	var emblem := Rect2(18, roundf((size.y - EMBLEM) / 2) - 2, EMBLEM, EMBLEM)
	OmenArt.paint(self, id, emblem)
	var px := 21 if large else 18
	draw_string(
		ThemeDB.fallback_font, Vector2(TEXT_LEFT, 38), OmenText.title(id), 0, -1, px + 5, GOLD
	)
	_clause("POWER", OmenText.power(id), 70, px, MINT)
	_clause("THREAT", OmenText.threat(id), 112, px, CORAL)


func _clause(label: String, words: String, y: float, px: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(TEXT_LEFT, y), label, 0, -1, px - 4, color)
	var width := size.x - TEXT_LEFT - LABEL_WIDTH - 16
	draw_multiline_string(
		font, Vector2(TEXT_LEFT + LABEL_WIDTH, y), words, 0, width, px, LINES, CREAM
	)

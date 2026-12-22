class_name FactionCard
extends Button

## One side on the side picker. The whole card is the button, so it is a large touch
## target. The emblem is drawn because the default font has no sun or moon.

const SIDES := {
	"light":
	{
		"title": "The Radiant Order",
		"tagline": "Guardians of the Lightwell",
		"about": "Hold the line and keep the Lightwell's holy radiance burning.",
		"schools": "Talent schools: Purity and Righteousness",
		## A short part of the side's intro for the confirmation before the pick is saved.
		"lore":
		(
			"For centuries the Lightwell has protected these lands. Now the corruption "
			+ "spreads, and twisted creatures seek to put out its light forever. "
			+ "You are the last defender."
		),
		"accent": Color("ffd585"),
	},
	"dark":
	{
		"title": "The Shadow Covenant",
		"tagline": "Keepers of the Soul Crucible",
		"about": "Exiles who draw forbidden power from the Soul Crucible.",
		"schools": "Talent schools: Nightmare and Infernal",
		"lore":
		(
			"They called us heretics and exiled us to the wastes. In the darkness we found "
			+ "the Soul Crucible. Now the crusaders come to destroy everything we've built."
		),
		"accent": Color("e07a9b"),
	},
}
const CARD_SIZE := Vector2(520, 440)
const PANEL := Color("14182ff5")
const WHITE := Color("fff4de")
const MUTED := Color("a5adc5")

var side := ""
var title := ""
var tagline := ""
var about := ""
var schools := ""
var accent := WHITE
## The line at the foot of the card, such as how far this side's campaign has got.
var progress := "Choose this side"


func setup(new_side: String) -> void:
	var info: Dictionary = SIDES[new_side]
	side = new_side
	name = new_side
	title = info.title
	tagline = info.tagline
	about = info.about
	schools = info.schools
	accent = info.accent
	size = CARD_SIZE
	tooltip_text = "%s. %s" % [title, schools]
	for state in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, panel_style(accent, state))
	add_theme_stylebox_override("focus", SceneManager.focus_ring)


## The navy panel with a coloured edge that the hub and these screens share.
static func panel_style(edge: Color, state := "normal") -> RuneBox:
	var fill := PANEL.lightened(0.1) if state in ["hover", "pressed"] else PANEL
	return RuneBox.panel(fill, edge if state != "disabled" else edge.darkened(0.5))


## A large button in the hub's colours, tall enough for a thumb on a phone.
static func action_button(caption: String, rect: Rect2, edge: Color) -> Button:
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.text = caption
	button.add_theme_font_size_override("font_size", 22)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, WHITE)
	for state in ["normal", "hover", "pressed"]:
		var fill := Color("303655") if state == "normal" else Color("455379")
		var raised := 2.0 if state == "pressed" else 4.0
		var rim := edge if state == "normal" else SceneManager.FOCUS_GOLD
		button.add_theme_stylebox_override(state, RuneBox.button(fill, rim, raised))
	button.add_theme_stylebox_override("focus", SceneManager.focus_ring)
	return button


static func draw_emblem(
	canvas: CanvasItem, emblem_side: String, center: Vector2, radius: float, color: Color
) -> void:
	if emblem_side == "dark":
		canvas.draw_colored_polygon(moon_points(center, radius), color)
		return
	canvas.draw_circle(center, radius * 0.5, color)
	for i in 8:
		var out := Vector2.from_angle(i * PI / 4)
		var across := out.orthogonal() * radius * 0.13
		var ray := PackedVector2Array(
			[
				center + out * radius * 0.66 + across,
				center + out * radius,
				center + out * radius * 0.66 - across,
			]
		)
		canvas.draw_colored_polygon(ray, color)


## A crescent: the part of a disc that a second, offset disc leaves uncovered.
static func moon_points(center: Vector2, radius: float) -> PackedVector2Array:
	var bite_offset := 0.45
	var bite_radius := 0.8
	var cross := (bite_offset * bite_offset + 1.0 - bite_radius * bite_radius) / (2 * bite_offset)
	var outer := acos(cross)
	var inner := atan2(sin(outer), cross - bite_offset)
	var points := PackedVector2Array()
	var steps := 20
	for i in steps + 1:
		var angle := lerpf(outer, TAU - outer, float(i) / steps)
		points.append(Vector2.from_angle(angle))
	for i in range(1, steps):
		var angle := lerpf(TAU - inner, inner, float(i) / steps)
		points.append(Vector2(bite_offset, 0) + Vector2.from_angle(angle) * bite_radius)
	for i in points.size():
		points[i] = center + points[i].rotated(-0.6) * radius
	return points


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var faded := 0.45 if disabled else 1.0
	var width := size.x
	draw_emblem(self, side, Vector2(width / 2, 92), 52, Color(accent, faded))
	_line(font, 196, title, 32, Color(WHITE, faded))
	_line(font, 230, tagline, 20, Color(accent, faded))
	draw_multiline_string(
		font,
		Vector2(40, 280),
		about,
		HORIZONTAL_ALIGNMENT_CENTER,
		width - 80,
		22,
		3,
		Color(WHITE, faded)
	)
	_line(font, 364, schools, 20, Color(MUTED, faded))
	draw_rect(Rect2(width / 2 - 220, 384, 440, 40), Color(accent, 0.16 * faded))
	_line(font, 411, progress, 20, Color(accent, faded))


func _line(font: Font, y: float, caption: String, px: int, color: Color) -> void:
	draw_string(font, Vector2(0, y), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, color)


## The emblem on its own, for the hub badge and the intro heading.
class Emblem:
	extends Control

	var side := ""

	func _init(emblem_side: String, diameter: float) -> void:
		side = emblem_side
		size = Vector2(diameter, diameter)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		FactionCard.draw_emblem(self, side, size / 2, size.x / 2, FactionCard.SIDES[side].accent)

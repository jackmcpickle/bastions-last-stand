class_name StarRating
extends Control

## Draws a three-star score. See UiGlyphs for why stars are not text.

var filled := 0
var radius := 8.0
var color := Color("ffd585")


func _init(stars := 0, star_radius := 8.0, star_color := Color("ffd585")) -> void:
	filled = stars
	radius = star_radius
	color = star_color
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(radius * 7.2, radius * 2.2)


func _draw() -> void:
	UiGlyphs.draw_stars(self, Vector2(radius, size.y / 2), filled, radius, color)

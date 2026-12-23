class_name WideMap
extends RefCounted

## An 18x9 map that fills a landscape phone screen at the usual tile size.
## Enemies enter at the upper left and the lower right, with the shrine in the middle.


static func create() -> MapData:
	var map := MapData.new()
	map.id = "wide_18x9"
	map.display_name = "Full screen (18x9)"
	map.width = 18
	map.height = 9
	map.spawn_points = [Vector2i(0, 1), Vector2i(17, 7)]
	map.shrine_zone_start = Vector2i(8, 4)
	map.shrine_zone_end = Vector2i(9, 5)
	map.blocked_tiles = []
	map.pre_placed_walls = []
	return map

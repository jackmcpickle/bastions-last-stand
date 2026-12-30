class_name BoardGeometry
extends RefCounted

## Where the battle board sits before the camera moves it, and how its points map to tiles.
## A battle calls fit() for its map first.

## The board's top left corner, under the bar of controls
const ORIGIN := Vector2(28, 92)
const TILE := preload("res://visuals/effects/battle_effects.gd").TILE
## A tile that is never on the board, for "no tile chosen"
const NO_TILE := Vector2i(-1, -1)

static var board := Rect2(ORIGIN, Vector2.ZERO)


static func fit(map: MapData) -> void:
	board = Rect2(ORIGIN, Vector2(map.width, map.height) * TILE)


## The tile under a screen point. Points off the board give tiles outside it.
static func tile_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - ORIGIN) / TILE).floor())


## The way an enemy gate on the edge of the ground faces: onto it, diagonally from a corner.
## A gate off the edge faces down.
static func inward(gate: Vector2i, map: MapData) -> Vector2:
	var direction := Vector2.ZERO
	for way: Vector2i in SimPathfinding.DIRECTIONS:
		if not map.is_ground(gate + way):
			direction -= Vector2(way)
	return direction.normalized() if direction else Vector2.DOWN


## The screen point at the middle of `cell`.
static func center(cell: Vector2) -> Vector2:
	return ORIGIN + (cell + Vector2(0.5, 0.5)) * TILE

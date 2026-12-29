class_name BoardGeometry
extends RefCounted

## Where the battle board sits on screen and how screen points map to tiles. ORIGIN and
## BOARD are the standard 10x10 board. A battle calls fit() for its own map first.

const ORIGIN := Vector2(100, 20)
const TILE := preload("res://visuals/effects/battle_effects.gd").TILE
const SIZE := 10
const BOARD := Rect2(ORIGIN, Vector2.ONE * TILE * SIZE)
## A tile that is never on the board, for "no tile chosen"
const NO_TILE := Vector2i(-1, -1)
## A map wider than the standard board fills the screen under a bar of controls
const WIDE_ORIGIN := Vector2(28, 92)

static var origin := ORIGIN
static var board := BOARD


## Lay the board out for `map`, or as the standard board without one.
static func fit(map: MapData = null) -> void:
	origin = WIDE_ORIGIN if is_wide(map) else ORIGIN
	board = Rect2(origin, Vector2(map.width, map.height) * TILE if map else BOARD.size)


static func is_wide(map: MapData) -> bool:
	return map != null and map.width > SIZE


## The tile under a screen point. Points off the board give tiles outside it.
static func tile_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - origin) / TILE).floor())


## The way an enemy gate on the edge of the ground faces: onto it, diagonally from a corner.
## A gate off the edge faces down, as the original top gates did.
static func inward(gate: Vector2i, map: MapData) -> Vector2:
	var direction := Vector2.ZERO
	for way: Vector2i in SimPathfinding.DIRECTIONS:
		if not map.is_ground(gate + way):
			direction -= Vector2(way)
	return direction.normalized() if direction else Vector2.DOWN


## The screen point at the middle of `cell`.
static func center(cell: Vector2) -> Vector2:
	return origin + (cell + Vector2(0.5, 0.5)) * TILE

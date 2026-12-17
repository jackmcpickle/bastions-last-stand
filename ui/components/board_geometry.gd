class_name BoardGeometry
extends RefCounted

## Where the battle board sits on screen and how screen points map to tiles.

const ORIGIN := Vector2(100, 20)
const TILE := preload("res://visuals/effects/battle_effects.gd").TILE
const SIZE := 10
const BOARD := Rect2(ORIGIN, Vector2.ONE * TILE * SIZE)
## A tile that is never on the board, for "no tile chosen"
const NO_TILE := Vector2i(-1, -1)


## The tile under a screen point. Points off the board give tiles outside it.
static func tile_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - ORIGIN) / TILE).floor())


## The screen point at the middle of `cell`.
static func center(cell: Vector2) -> Vector2:
	return ORIGIN + (cell + Vector2(0.5, 0.5)) * TILE

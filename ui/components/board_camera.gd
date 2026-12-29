class_name BoardCamera
extends RefCounted

## Which part of a full-screen board the player sees, and how close.
##
## BoardGeometry keeps placing the board as if nothing moved. The camera turns those board
## points into screen points and back, so the drawing uses one transform and every press is
## read through it. It rests on the whole board, never goes further out than that and never
## shows ground past the frame. A standard board has a camera that cannot move.

## The part of the screen the board shows through, under the bar of controls
const VIEW := Rect2(16, 80, 1248, 636)
## The same on a phone held upright, between the heading and the panel of controls
const TALL_VIEW := Rect2(62, 4, 756, 705)
## The stone frame round the board, which stays in view at its edges
const FRAME := 12.0
## Closest view: a tile is then 170 px, about a third of the phone's height
const CLOSEST := 2.5
## How much one press of a zoom button or key, and one notch of a mouse wheel, moves it
const STEP := 1.35
const NOTCH := 1.12
## How far an arrow key moves it, in screen pixels
const NUDGE := 120.0

var view := VIEW
var zoom := 1.0
## Where the board's point (0, 0) is on screen
var offset := Vector2.ZERO
## False for a standard board
var free := false


## Shows the whole board. Only a map that fills the screen can be moved.
func fit(movable: bool) -> void:
	free = movable
	zoom = furthest()
	offset = Vector2.ZERO
	_settle()


## Moves to another part of the screen, keeping the middle of the view where it was.
func frame(place: Rect2) -> void:
	if not free or place == view:
		return
	var held := to_board(view.get_center())
	view = place
	zoom = clampf(zoom, furthest(), CLOSEST)
	offset = view.get_center() - held * zoom
	_settle()


## Comes close enough to play around `cell`, with every tile at its usual size.
func look_at(cell: Vector2) -> void:
	if not free:
		return
	zoom = maxf(1.0, furthest())
	offset = view.get_center() - BoardGeometry.center(cell) * zoom
	_settle()


## The zoom that shows the whole board, frame included
func furthest() -> float:
	if not free:
		return 1.0
	var whole := BoardGeometry.board.grow(FRAME).size
	return minf(1.0, minf(view.size.x / whole.x, view.size.y / whole.y))


## True while part of the board is out of view, so there is somewhere to move to
func is_close() -> bool:
	return free and zoom > furthest() + 0.001


func to_screen(point: Vector2) -> Vector2:
	return point * zoom + offset


func to_board(point: Vector2) -> Vector2:
	return (point - offset) / zoom


## The tile under a screen point. Points off the board give tiles outside it.
func tile_at(point: Vector2) -> Vector2i:
	return BoardGeometry.tile_at(to_board(point))


## The screen point at the middle of `cell`
func center(cell: Vector2) -> Vector2:
	return to_screen(BoardGeometry.center(cell))


## The side of a tile on screen
func tile_size() -> float:
	return BoardGeometry.TILE * zoom


## The part of the screen that belongs to the board, for banners and results
func area() -> Rect2:
	return view if free else BoardGeometry.board


## The board's visible part, in screen points
func shown() -> Rect2:
	var board := Rect2(to_screen(BoardGeometry.board.position), BoardGeometry.board.size * zoom)
	return board.intersection(view) if free else board


func transform() -> Transform2D:
	return Transform2D(0, Vector2.ONE * zoom, 0, offset)


## Zooms by `factor`, keeping the ground under screen point `at` where it is.
## Returns true when the view changed.
func zoom_by(factor: float, at := view.get_center()) -> bool:
	if not free:
		return false
	var held := to_board(at)
	var before := transform()
	zoom = clampf(zoom * factor, furthest(), CLOSEST)
	offset = at - held * zoom
	_settle()
	return transform() != before


## Moves the ground by `delta` screen pixels. Returns true when the view changed.
func pan(delta: Vector2) -> bool:
	if not free:
		return false
	var before := offset
	offset += delta
	_settle()
	return offset != before


## Holds the board's edges to the edges of the view, and centers a side that fits inside.
func _settle() -> void:
	if not free:
		return
	var whole := BoardGeometry.board.grow(FRAME)
	for axis in 2:
		var room := view.size[axis] - whole.size[axis] * zoom
		var near := view.position[axis] - whole.position[axis] * zoom
		if room >= 0:
			offset[axis] = near + room / 2
		else:
			offset[axis] = clampf(offset[axis], near + room, near)

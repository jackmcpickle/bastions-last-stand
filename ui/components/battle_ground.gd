class_name BattleGround
extends Control

## The living ground under a battle: the frame that follows the ground's shape, the terrain,
## grass that bends in the wind, cloud shadows and the rifts enemies come through. The
## battle draws its units on top and does not repaint this, nor this them.

const TUFTS := preload("res://assets/pixel/tufts.png")
const PORTAL := preload("res://assets/pixel/portal.png")
const TILE := BoardGeometry.TILE
const FRAME := 1.0 / 12.0
const INK := Color("12152d")
const STONE := Color("4b5278")
const NIGHT_ROW := 4
const TUFT_COUNT := 130
## How far the rock under the ground's lower edges reaches down
const CLIFF := 16

## Each cloud's shadow as rectangles in art pixels, so it keeps the ground's grain
const CLOUD: Array[Rect2] = [
	Rect2(14, 0, 30, 6),
	Rect2(6, 6, 58, 6),
	Rect2(0, 12, 76, 8),
	Rect2(4, 20, 66, 6),
	Rect2(18, 26, 34, 5)
]

var clock := 0.0
var _terrain: Texture2D
var _gates: Array[Vector2i] = []
var _tufts: Array[Vector3i] = []
## The ground's rows of tiles, one box for each unbroken stretch
var _strips: Array[Rect2] = []
## Points round the frame, in order, for its rune lights
var _rim: Array[Vector2] = []
var _row := 0
var _accent := Color("ffd585")
var _wait := 0.0


func _init(terrain: Texture2D, stage: int, map: MapData, side: String) -> void:
	name = "Ground"
	show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = (BoardGeometry.board.end + Vector2(12, 12 + CLIFF)).max(Vector2(880, 720))
	_terrain = terrain
	_gates.assign(map.spawn_points)
	_row = biome(stage, side)
	_accent = Color("ff9ad6") if side == "dark" else Color("ffd585")
	_strips = strips(map)
	_rim = rim(map)
	_plant()


## The row of tufts and the weather for a stage. Quick play follows the player's side.
static func biome(stage: int, side: String) -> int:
	if stage < 1:
		return NIGHT_ROW if side == "dark" else 0
	return mini(floori((stage - 1) / 3.0), 3)


## Scatter tufts, keeping to pixels the terrain art marks as open ground.
func _plant() -> void:
	var image := _terrain.get_image()
	var rng := RandomNumberGenerator.new()
	rng.seed = 411
	var area := image.get_size()
	var count := TUFT_COUNT * area.x * area.y / (340 * 340)
	for i in count * 2:
		if _tufts.size() >= count:
			break
		var at := Vector2i(rng.randi_range(6, area.x - 8), rng.randi_range(10, area.y - 4))
		if image.get_pixelv(at).a8 == 255:
			_tufts.append(Vector3i(at.x, at.y, rng.randi_range(0, 1)))
	_tufts.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)


func tuft_count() -> int:
	return _tufts.size()


func _process(delta: float) -> void:
	if SceneManager.reduced_motion:
		return
	clock += delta
	_wait += delta
	if _wait >= FRAME:
		_wait = fmod(_wait, FRAME)
		queue_redraw()


func _draw() -> void:
	_draw_frame()
	draw_texture_rect(_terrain, BoardGeometry.board, false)
	for tuft in _tufts:
		var lean := clampi(ValleyBackdrop.bend(tuft.x * 1.6 + tuft.y * 0.5, clock), -2, 2)
		draw_texture_rect_region(
			TUFTS,
			Rect2(
				BoardGeometry.board.position + Vector2(tuft.x - 6, tuft.y - 9) * 2, Vector2(24, 20)
			),
			Rect2((lean + 2) * 12, (_row * 2 + tuft.z) * 10, 12, 10)
		)
	for gate in _gates:
		_draw_gate(gate)
	for i in 3:
		_draw_cloud(i)


## One box in screen points for every unbroken stretch of ground in a row of `map`.
static func strips(map: MapData) -> Array[Rect2]:
	var found: Array[Rect2] = []
	for y in map.height:
		var start := -1
		for x in map.width + 1:
			var ground := map.is_ground(Vector2i(x, y))
			if ground and start < 0:
				start = x
			elif not ground and start >= 0:
				var corner := BoardGeometry.origin + Vector2(start, y) * TILE
				found.append(Rect2(corner, Vector2(x - start, 1) * TILE))
				start = -1
	return found


## The middle of every tile side along the edge of the ground, moved out onto the frame.
## They follow each edge clockwise, one edge after another.
static func rim(map: MapData) -> Array[Vector2]:
	var sides := {}  # Corner a side starts from -> [corner it ends at, way out]
	for y in map.height:
		for x in map.width:
			var tile := Vector2i(x, y)
			if not map.is_ground(tile):
				continue
			for out: Vector2i in SimPathfinding.DIRECTIONS:
				if map.is_ground(tile + out):
					continue
				var along := Vector2i(-out.y, out.x)
				# Twice the tile's corner, so halves stay whole numbers
				var middle := tile * 2 + Vector2i.ONE + out
				sides.get_or_add(middle - along, []).append([middle + along, out])
	var points: Array[Vector2] = []
	while not sides.is_empty():
		var corner: Vector2i = sides.keys()[0]
		while sides.has(corner):
			var side: Array = sides[corner].pop_back()
			if sides[corner].is_empty():
				sides.erase(corner)
			var middle := Vector2(corner + side[0]) / 4
			points.append(BoardGeometry.origin + middle * TILE + Vector2(side[1]) * 6.5)
			corner = side[0]
	return points


## A stone frame with runes that light in turn, like a pulse running round the board, on a
## foot of rock where the ground ends.
func _draw_frame() -> void:
	for strip in _strips:
		draw_rect(strip.grow(12).grow_side(SIDE_BOTTOM, CLIFF), INK)
	for strip in _strips:
		draw_rect(strip.grow(10).grow_side(SIDE_BOTTOM, CLIFF), STONE.darkened(0.62))
	for layer: Array in [[12, INK], [10, STONE], [8, STONE.darkened(0.35)], [3, INK]]:
		for strip in _strips:
			draw_rect(strip.grow(layer[0]), layer[1])
	for i in _rim.size():
		var pulse := pow(maxf(0, cos((i / float(_rim.size()) - clock * 0.06) * TAU)), 8)
		draw_rect(
			Rect2(_rim[i].round() - Vector2(2, 2), Vector2(4, 4)),
			STONE.lightened(0.15).lerp(_accent, pulse)
		)


func _draw_gate(gate: Vector2i) -> void:
	var center := BoardGeometry.center(gate)
	var glow := 0.16 + 0.08 * sin(clock * 2.2 + gate.x)
	draw_rect(Rect2(center - Vector2.ONE * 34, Vector2.ONE * 68), Color(0.85, 0.16, 0.35, glow))
	draw_texture_rect_region(
		PORTAL,
		Rect2(center - Vector2(34, 34), Vector2(68, 68)),
		Rect2(int(clock * 7) % 8 * 34, 0, 34, 34)
	)


func _draw_cloud(i: int) -> void:
	var art := BoardGeometry.board.size / 2
	var span := art.x + 90.0
	var x := fposmod(i * 171.0 + clock * (5.0 + i), span) - 85.0
	var y := fposmod(i * 131.0 + 20, art.y - 40.0)
	for part in CLOUD:
		var spot := Rect2(
			BoardGeometry.board.position + (part.position + Vector2(x, y).floor()) * 2,
			part.size * 2
		)
		for strip in _strips:
			if strip.intersects(spot):
				draw_rect(spot.intersection(strip), Color(0.05, 0.06, 0.2, 0.13))

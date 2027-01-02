class_name SimPathfinding
extends RefCounted

## Pathfinding for the simulation grid.
## One search outward from the shrine measures every tile, and each road then walks
## downhill from its start, so a hundred enemies cost little more than one. Searches and
## roads are kept until a tile is blocked or freed.

const DIRECTIONS := [
	Vector2i(0, -1),  # Up
	Vector2i(0, 1),  # Down
	Vector2i(-1, 0),  # Left
	Vector2i(1, 0),  # Right
]
const UNSEEN := -1
const CLOSED := 0x7fffffff  # Blocked, or in the border around the grid

var _width: int
var _height: int
var _blocked: Dictionary = {}  # Vector2i -> bool
var _air: Dictionary = {}  # Blocked tiles with no ground, which nothing can clear
var _path_cache: Dictionary = {}  # spawn_point (Vector2i) -> path (Array[Vector2i])
var _siege_cache: Dictionary = {}  # start (Vector2i) -> path through breakable tiles
var _breaker_cache: Dictionary = {}  # start (Vector2i) -> path; structures never change it
var _breaker_field := PackedInt32Array()  # Like _field, as if nothing were built
var _field := PackedInt32Array()  # See _measure. Empty until a road is asked for
var _siege_field := PackedInt32Array()
var _siege_costs := {}  # The breach costs _siege_field was measured with
var _shrine_pos: Vector2i


func _init(width: int, height: int) -> void:
	_width = width
	_height = height


func set_shrine_position(pos: Vector2i) -> void:
	_shrine_pos = pos
	_breaker_cache.clear()
	_breaker_field.clear()
	invalidate_cache()


func get_shrine_position() -> Vector2i:
	return _shrine_pos


func set_blocked(pos: Vector2i, blocked: bool) -> void:
	if blocked:
		_blocked[pos] = true
	else:
		_blocked.erase(pos)
	invalidate_cache()


func set_air(pos: Vector2i) -> void:
	## Closes a tile for good: it has no ground to walk or build on
	_air[pos] = true
	_breaker_cache.clear()
	_breaker_field.clear()
	set_blocked(pos, true)


func is_blocked(pos: Vector2i) -> bool:
	return _blocked.has(pos)


func is_walkable(pos: Vector2i) -> bool:
	return _in_grid(pos) and not _blocked.has(pos)


func get_path(from: Vector2i) -> Array[Vector2i]:
	## Returns cached path or computes new one
	if _path_cache.has(from):
		return _path_cache[from]

	if _field.is_empty():
		_field = _measure({})
	var path := _walk(from, _field)
	_path_cache[from] = path
	return path


func has_valid_path(from: Vector2i) -> bool:
	var path := get_path(from)
	return not path.is_empty()


func get_siege_path(from: Vector2i, breach_costs: Dictionary) -> Array[Vector2i]:
	## Cheapest route to the shrine when blocked tiles listed in breach_costs
	## (tile -> extra steps to break it) may be crossed. Cached until a tile
	## is blocked or freed, so every enemy from one tile picks the same breach. A new
	## start weighs the breaches as they are now, since damage makes them cheaper.
	if not _siege_cache.has(from):
		if _siege_field.is_empty() or breach_costs != _siege_costs:
			_siege_field = _measure(breach_costs)
			_siege_costs = breach_costs.duplicate()
		_siege_cache[from] = _walk(from, _siege_field)
	return _siege_cache[from]


## The breaches already chosen. They were weighed by the health of that moment, so they
## cannot be worked out again later.
func remember_sieges() -> Dictionary:
	return {
		"roads": _siege_cache.duplicate(true),
		"field": _siege_field.duplicate(),
		"costs": _siege_costs.duplicate()
	}


func recall_sieges(memory: Dictionary) -> void:
	for from: Vector2i in memory.roads:
		var road: Array[Vector2i] = []
		road.assign(memory.roads[from])
		_siege_cache[from] = road
	_siege_field = memory.field
	_siege_costs = memory.costs


func get_breaker_path(from: Vector2i) -> Array[Vector2i]:
	## The road of a wall breaker, tile by tile like any other. It ignores structures, goes
	## around open air and, of all the shortest roads, keeps closest to the straight line to
	## the shrine, so it never turns away to spare or to seek a building.
	if not _breaker_cache.has(from):
		if _breaker_field.is_empty():
			_breaker_field = _ground(_air)._measure({})
		var road := _walk_straight(from, _breaker_field)
		if road.is_empty():  # Cut off by open air, which then counts as ground
			road = _walk_straight(from, _ground({})._measure({}))
		_breaker_cache[from] = road
	return _breaker_cache[from]


func _ground(air: Dictionary) -> SimPathfinding:
	## This grid without its structures
	var ground := SimPathfinding.new(_width, _height)
	for tile: Vector2i in air:
		ground.set_blocked(tile, true)
	ground.set_shrine_position(_shrine_pos)
	return ground


func _walk_straight(start: Vector2i, field: PackedInt32Array) -> Array[Vector2i]:
	## The shortest road that strays least from the line between `start` and the shrine.
	## Between two tiles just as far from it the earlier entry in DIRECTIONS wins.
	var path: Array[Vector2i] = []
	if not _in_grid(start) or field[_index(start)] in [UNSEEN, CLOSED]:
		return path
	path.append(start)
	var line := _shrine_pos - start
	var current := start
	while current != _shrine_pos:
		var nearest := CLOSED
		var next := current
		for direction: Vector2i in DIRECTIONS:
			var tile := current + direction
			if field[_index(tile)] != field[_index(current)] - 1:
				continue
			var offset := tile - start
			var stray := absi(line.x * offset.y - line.y * offset.x)
			if stray < nearest:
				nearest = stray
				next = tile
		current = next
		path.append(current)
	return path


func invalidate_cache() -> void:
	_path_cache.clear()
	_siege_cache.clear()
	_field.clear()
	_siege_field.clear()


func _measure(breach_costs: Dictionary) -> PackedInt32Array:
	## For every tile, the steps from a neighbor to the shrine by way of that tile.
	## Tiles in breach_costs are passable at 1 + their extra cost. The grid has a closed
	## border one tile wide, so a neighbor's index is always valid.
	var stride := _width + 2
	var field := PackedInt32Array()
	field.resize(stride * (_height + 2))
	field.fill(CLOSED)
	for y in _height:
		for x in _width:
			field[_index(Vector2i(x, y))] = UNSEEN
	for tile: Vector2i in _blocked:
		if _in_grid(tile) and not breach_costs.has(tile):
			field[_index(tile)] = CLOSED
	var extra := {}  # index -> extra steps
	for tile: Vector2i in breach_costs:
		if _in_grid(tile):
			extra[_index(tile)] = breach_costs[tile]

	var goal := _index(_shrine_pos)
	if not _in_grid(_shrine_pos) or field[goal] == CLOSED:
		return field
	field[goal] = 1 + extra.get(goal, 0)
	# Tiles by their value. Taking the lowest first means the first tile to reach a
	# neighbor is on its shortest road, so each tile is measured once.
	var waiting := {field[goal]: PackedInt32Array([goal])}
	var steps: int = field[goal]
	while not waiting.is_empty():
		if not waiting.has(steps):
			steps += 1
			continue
		var tiles: PackedInt32Array = waiting[steps]
		waiting.erase(steps)
		for index in tiles:
			for neighbor: int in [index - stride, index + stride, index - 1, index + 1]:
				if field[neighbor] != UNSEEN:
					continue
				var value: int = steps + 1 + extra.get(neighbor, 0)
				field[neighbor] = value
				if not waiting.has(value):
					waiting[value] = PackedInt32Array()
				waiting[value].append(neighbor)
		steps += 1
	return field


func _walk(start: Vector2i, field: PackedInt32Array) -> Array[Vector2i]:
	## The shortest road from `start`. Between equal roads the earlier entry in
	## DIRECTIONS wins, so walkers close the vertical gap first.
	var path: Array[Vector2i] = []
	if not is_walkable(start) or field[_index(start)] in [UNSEEN, CLOSED]:
		return path
	path.append(start)
	var current := start
	while current != _shrine_pos:
		var best := CLOSED
		var next := current
		for direction: Vector2i in DIRECTIONS:
			var value := field[_index(current + direction)]
			if value < best:
				best = value
				next = current + direction
		current = next
		path.append(current)
	return path


func _index(tile: Vector2i) -> int:
	return (tile.y + 1) * (_width + 2) + tile.x + 1


func _in_grid(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.x < _width and tile.y >= 0 and tile.y < _height


## Debug: Get all blocked positions
func get_all_blocked() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for pos in _blocked.keys():
		result.append(pos)
	return result


## Get path length (for AI evaluation)
func get_path_length(from: Vector2i) -> int:
	var path := get_path(from)
	if path.is_empty():
		return -1  # No valid path
	return path.size()

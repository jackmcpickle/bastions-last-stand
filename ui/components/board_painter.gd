class_name BoardPainter
extends RefCounted

## Draws a battle's units, routes and markers over the living ground.
##
## The simulation steps ten times a second. The painter glides each enemy between its
## last two steps, plays walk and idle cycles and adds small reactions. It only reads the
## battle, so none of this changes a result.

const ENEMIES := preload("res://assets/pixel/enemies.png")
const CASTLES := preload("res://assets/pixel/castles.png")
const TOWER_ROWS := DefenseSkin.ROWS
const CASTLE_ROWS: Array[String] = ["", "light", "dark"]
const TILE := BoardGeometry.TILE
const GOLD := Color("ffd585")
const MINT := Color("82ecd3")
const INK := Color("14182f")
const CORAL := Color("ff806c")
## The trail under the route arrows, dark enough to stand out from every painted road
const TRAIL := Color(0.08, 0.07, 0.2, 0.5)
const TRAIL_WIDTH := 16.0
const SHADE := Color(0.06, 0.05, 0.2, 0.32)
## Tint of a stealth enemy that no tower can aim at yet
const HIDDEN := Color(1, 1, 1, 0.35)
const FLASH := Color(1.7, 1.55, 1.4)
const POP_TIME := 0.34
const COIN_TIME := 0.6
const BANNER_TIME := 1.9
## Enemies that float, so they bob clear of their shadow
const FLOATING: Array[String] = ["flyer", "swarm_queen", "phase_phantom", "stealth"]

## Runs whenever the battle is not paused, including between waves
var clock := 0.0
var _battle: BattleScreen
## The idle frames of the side's towers and wall
var _towers: Texture2D
## The same with each upgrade's changes
var _upgrades: Texture2D
## Where each enemy stood one step ago, whether it faces left and when it was last hurt
var _before := {}
var _left := {}
var _hurt := {}
var _hp := {}
## When each structure was built or upgraded
var _popped := {}
var _coins: Array[Array] = []
var _struck := -10.0
var _banner := ""
var _banner_at := -10.0
## The ways enemies leave each cell on their routes, and how many steps they have left there.
## Routes from different gates can share a cell and part again.
var _headings: Dictionary[Vector2i, Array] = {}
var _steps_left: Dictionary[Vector2i, int] = {}
var _breaches: Array[Vector2i] = []
## See breaker_roads()
var _breaker_roads: Array[Array] = []
var _planned := false


func _init(battle: BattleScreen) -> void:
	_battle = battle
	_towers = DefenseSkin.sheet(battle._music_side())
	_upgrades = DefenseSkin.upgrade_sheet(battle._music_side())
	var state := battle.game_state
	state.tower_placed.connect(pop)
	state.wall_placed.connect(pop)
	state.enemy_killed.connect(_on_state_enemy_killed)
	state.shrine_damaged.connect(_on_state_shrine_damaged)
	state.wave_started.connect(_on_state_wave_started)


## Where an enemy appears: `share` of the way from its last step to this one.
static func glide(before: Vector2, now: Vector2, share: float) -> Vector2:
	# A jump of more than a tile is a teleport, not a step.
	if before.distance_to(now) > 1.0:
		return now
	return before.lerp(now, clampf(share, 0, 1))


## Note where everyone stands, just before the simulation takes a step.
func remember() -> void:
	var before := {}
	for enemy in _battle.game_state.enemies:
		before[enemy.get_instance_id()] = enemy.grid_pos
	_before = before


## Compare with the last step to find who turned and who was hurt.
func observe() -> void:
	var hp := {}
	for enemy in _battle.game_state.enemies:
		var id := enemy.get_instance_id()
		var moved: float = enemy.grid_pos.x - _before.get(id, enemy.grid_pos).x
		if absf(moved) > 0.001:
			_left[id] = moved < 0
		# A slow burn would flash without end, so only a real blow counts.
		if _hp.get(id, enemy.hp) - enemy.hp > enemy.max_hp * 0.04:
			_hurt[id] = clock
		hp[id] = enemy.hp
	_hp = hp
	for id: int in _left.keys():
		if not hp.has(id):
			_left.erase(id)
			_hurt.erase(id)


func advance(delta: float) -> void:
	clock += delta
	_coins = _coins.filter(func(coin: Array) -> bool: return clock - coin[1] < COIN_TIME)


## The structures changed, so work the routes out again before the next drawing.
func forget_routes() -> void:
	_planned = false


## A squash and a ring of dust, for a new or upgraded structure.
func pop(structure: RefCounted) -> void:
	_popped[structure.get_instance_id()] = clock


## Every way enemies will walk out of each cell between the gates and the shrine.
func route_headings() -> Dictionary[Vector2i, Array]:
	_plan()
	return _headings


func breaches() -> Array[Vector2i]:
	_plan()
	return _breaches


func _plan() -> void:
	if _planned:
		return
	_planned = true
	_headings.clear()
	_steps_left.clear()
	var state := _battle.game_state
	for gate in state.map_data.spawn_points:
		var route := Siege.route(state, gate)
		for i in route.size() - 1:
			var ways: Array = _headings.get_or_add(route[i], [])
			var heading := route[i + 1] - route[i]
			if heading not in ways:
				ways.append(heading)
			_steps_left[route[i]] = route.size() - 1 - i
	_breaches = _battle._preview_breaches()
	_breaker_roads.clear()
	if not _breakers_come():
		return
	for gate in state.map_data.spawn_points:
		var road := state.pathfinding.get_breaker_path(gate)
		_breaker_roads.append(road)
		for cell in road:
			if state.structure_at(cell) and cell not in _breaches:
				_breaches.append(cell)


## Whether wall breakers march in the wave being fought, or else in the next one
func _breakers_come() -> bool:
	var state := _battle.game_state
	var number := state.current_wave + int(not state.wave_in_progress)
	if number > state.wave_data.get_total_waves():
		return false
	return state.wave_data.get_wave(number).spawns.any(
		func(group: WaveSpawnData) -> bool:
			return state.get_enemy_data(group.enemy_id).special.get("wall_breaker", false)
	)


## The ways wall breakers take in this wave or the next, or none when it has no breakers.
func breaker_roads() -> Array[Array]:
	_plan()
	return _breaker_roads


func enemy_point(enemy: SimEnemy) -> Vector2:
	var before: Vector2 = _before.get(enemy.get_instance_id(), enemy.grid_pos)
	return BoardGeometry.center(glide(before, enemy.grid_pos, _battle.elapsed / 0.1))


## The clock for lights and rings that never stop. Reduced motion holds it still.
func beat_clock() -> float:
	return 0.0 if SceneManager.reduced_motion else clock


func draw() -> void:
	var state := _battle.game_state
	var moving := not SceneManager.reduced_motion
	if not state.wave_in_progress:
		_draw_routes()
	if not _battle.ended:
		_draw_breaker_roads()
	for gate in state.map_data.spawn_points:
		var heading := BoardGeometry.inward(gate, state.map_data)
		var nudge := heading * roundf(sin(clock * 3) * 2) if moving else Vector2.ZERO
		var at := BoardGeometry.center(gate) + nudge
		UiGlyphs.draw_arrow(_battle, at + Vector2(0, 2), 20, INK, heading)
		UiGlyphs.draw_arrow(_battle, at, 16, GOLD, heading)
	draw_castle()
	for wall in state.walls:
		var point := BoardGeometry.center(wall.position)
		_draw_structure(wall, "wall", point, moving)
	for tower in state.towers:
		_draw_tower(tower, moving)
	_draw_plans()
	if moving and state.wave_in_progress:
		for patch in burning_ground():
			_battle.effects.draw_ground_burn(
				_battle, BoardGeometry.center(patch.position), patch.radius
			)
	for enemy in state.enemies:
		_draw_enemy(enemy, moving)
	if moving:
		_battle.effects.draw(_battle)
		for coin in _coins:
			_draw_coin(coin[0], (clock - coin[1]) / COIN_TIME)


## The burning patches worth drawing: the newest on each tile. Patches pile up under several
## flame towers, and every one still burns.
func burning_ground() -> Array:
	var newest := {}
	for patch in _battle.game_state.ground_effects:
		if patch.source_tower_id == "flame":
			newest[Vector2i(patch.position.round())] = patch
	return newest.values()


## A dark trail from each gate to the shrine with an arrow on every open tile. The painted
## roads are only scenery, so the trail has to read as the route on its own.
func _draw_routes() -> void:
	var headings := route_headings()
	var width := Vector2.ONE * TRAIL_WIDTH
	for cell in headings:
		var center := BoardGeometry.center(cell)
		# Squares on the tiles and bars between them never overlap, so the shade stays even.
		_battle.draw_rect(Rect2(center - width / 2, width), TRAIL)
		for way: Vector2i in headings[cell]:
			var along := Vector2(way).abs()
			var bar := along * (TILE - TRAIL_WIDTH) + (Vector2.ONE - along) * TRAIL_WIDTH
			_battle.draw_rect(Rect2(center + Vector2(way) * TILE / 2 - bar / 2, bar), TRAIL)
	var state := _battle.game_state
	for cell in headings:
		if cell in state.map_data.spawn_points or state.structure_at(cell):
			continue
		# A light runs along the arrows toward the shrine.
		var beat := pow(maxf(0, cos(_steps_left[cell] * 0.9 + beat_clock() * 3.4)), 4)
		# Where routes part, each arrow moves toward its own exit so both can be read.
		var spread := 14.0 if headings[cell].size() > 1 else 0.0
		for way: Vector2i in headings[cell]:
			var heading := Vector2(way)
			var center := BoardGeometry.center(cell) + heading * (spread + roundf(beat * 2) * 2)
			_chevron(center, heading, 2, INK)
			_chevron(center, heading, 0, GOLD.lerp(Color.WHITE, beat * 0.7))


## Coral beads between the tiles of each wall breaker's road, which may leave the other.
func _draw_breaker_roads() -> void:
	for road in breaker_roads():
		for i in road.size() - 1:
			var middle := BoardGeometry.center((Vector2(road[i]) + Vector2(road[i + 1])) / 2)
			_diamond(middle, 8, INK)
			_diamond(middle, 5, CORAL)


## A thick arrowhead on the two-pixel grid pointing along `heading`, `grow` pixels fatter.
func _chevron(center: Vector2, heading: Vector2, grow: float, color: Color) -> void:
	var across := heading.orthogonal()
	for i in range(-5, 6):
		var spot := center + across * i * 2 + heading * (5 - absi(i) * 2)
		var size := heading.abs() * 8 + across.abs() * 2
		_battle.draw_rect(Rect2(spot - size / 2, size).grow(grow), color)


## A small lozenge on the two-pixel grid.
func _diamond(center: Vector2, reach: int, color: Color) -> void:
	for row in range(-reach, reach + 1, 2):
		var half := reach - absi(row) + 1
		_battle.draw_rect(Rect2(center + Vector2(-half, row - 1), Vector2(half * 2, 2)), color)


## The castle matches the towers. Quick play has no talent side, so this must not ask it.
func castle_row() -> int:
	return CASTLE_ROWS.find(DefenseSkin.resolve(_battle._music_side()))


func draw_castle() -> void:
	var moving := not SceneManager.reduced_motion
	var state := _battle.game_state
	var center := BoardGeometry.center(state.shrine.position)
	var dark: bool = _battle._music_side() == "dark"
	var tint := Color("f79dd5") if dark else GOLD
	# Rune lights circle the shrine and quicken while it is under attack.
	var spin := clock * (0.9 if state.wave_in_progress else 0.35) if moving else 0.0
	for i in 16:
		var out := Vector2.from_angle(i * TAU / 16 + spin) * Vector2(44, 30)
		var lit := 0.35 + 0.35 * sin(i * 1.2 + beat_clock() * 2)
		_battle.draw_rect(
			Rect2((center + Vector2(0, 14) + out).round() - Vector2(2, 2), Vector2(4, 4)),
			Color(tint, lit)
		)
	var ache := clampf(1 - (clock - _struck) / 0.35, 0, 1) if moving else 0.0
	var shake := Vector2(roundf(sin(clock * 70) * 4 * ache), 0)
	var row := castle_row()
	_battle.draw_texture_rect_region(
		CASTLES,
		Rect2(center + Vector2(-40, -50) + shake, Vector2(80, 80)),
		Rect2(_frame(5, 0, moving) * 40, row * 40, 40, 40),
		Color.WHITE.lerp(Color(1.7, 0.7, 0.7), ache)
	)
	if state.wave_in_progress and not _battle.ended and moving:
		_battle.effects.draw_shrine(_battle, center, tint)


func _frame(rate: float, offset: float, moving: bool) -> int:
	return posmod(int(clock * rate + offset), 4) if moving else 0


func _draw_tower(tower: SimTower, moving: bool) -> void:
	var center := BoardGeometry.center(tower.position)
	var kick: Vector2 = _battle.effects.offset(tower) if moving else Vector2.ZERO
	_draw_structure(tower, tower.data.id, center, moving, kick)
	if moving and tower.is_support_tower():
		if _battle.game_state.wave_in_progress and not _battle.ended:
			_battle.effects.draw_aura(_battle, center)
	if tower == _battle.selected:
		var reach := tower.range_tiles * TILE
		_battle.draw_circle(center, reach, Color("86ffe31c"))
		for i in 48:
			var out := Vector2.from_angle(i * TAU / 48 + beat_clock() * 0.12) * reach
			var spot := Rect2((center + out).round() - Vector2(2, 2), Vector2(4, 4))
			if BoardGeometry.board.encloses(spot):
				_battle.draw_rect(spot.grow(1), Color(INK, 0.6))
				_battle.draw_rect(spot, MINT)


func _draw_structure(
	structure: RefCounted, key: String, center: Vector2, moving: bool, kick := Vector2.ZERO
) -> void:
	_shadow(center + Vector2(0, 25), 52)
	var age: float = (clock - _popped.get(structure.get_instance_id(), -10.0)) / POP_TIME
	var stretch := Vector2.ONE
	if moving and age < 1.0:
		var bounce := sin(age * PI * 2.5) * (1 - age) * 0.3
		stretch = Vector2(1 - bounce, 1 + bounce) * (0.55 + 0.45 * minf(1, age * 3))
		for i in 10:
			var out := Vector2.from_angle(i * TAU / 10) * Vector2(20 + 22 * age, 9 + 8 * age)
			var puff := roundf(8 * (1 - age))
			_battle.draw_rect(
				Rect2((center + Vector2(0, 24) + out).round(), Vector2(puff, puff)),
				Color(1, 0.96, 0.86, 0.7 * (1 - age))
			)
	var size := (Vector2(64, 64) * stretch).round()
	# Feet stay planted while the body stretches.
	var foot := center + Vector2(0, 31) + kick
	var frame := _frame(4.5, structure.position.x * 1.7 + structure.position.y, moving)
	_battle.draw_texture_rect_region(
		_towers if structure.branch == "" else _upgrades,
		Rect2((foot - Vector2(size.x / 2, size.y)).round(), size),
		DefenseSkin.region(TOWER_ROWS.find(key), structure.branch, frame)
	)
	_draw_tier(structure, center)


func _shadow(center: Vector2, width: float) -> void:
	for row: Vector2 in [Vector2(-4, 0.7), Vector2(-2, 1), Vector2(0, 1), Vector2(2, 0.7)]:
		var half := roundf(width * row.y / 2)
		_battle.draw_rect(
			Rect2((center + Vector2(-half, row.x)).round(), Vector2(half * 2, 2)), SHADE
		)


func _draw_tier(structure: RefCounted, center: Vector2) -> void:
	if structure.hp < structure.max_hp:
		_bar(center + Vector2(0, 29), 44, float(structure.hp) / structure.max_hp)
	if structure.tier > 1:
		for i in structure.tier - 1:
			_diamond(center + Vector2(-24 + i * 14, 24), 7, INK)
			_diamond(center + Vector2(-24 + i * 14, 24), 5, GOLD)
			_diamond(center + Vector2(-25 + i * 14, 23), 1, Color.WHITE)
	if structure == _battle.selected:
		var grow := 0.0 if SceneManager.reduced_motion else roundf(1 + sin(clock * 5))
		_corners(Rect2(center - Vector2(32, 32), Vector2(64, 64)).grow(grow), MINT)


func _corners(box: Rect2, color: Color) -> void:
	for corner in 4:
		var turn := Vector2(1 - corner % 2 * 2, 1 - (corner >> 1) * 2)
		var at := Vector2(
			box.position.x if corner % 2 == 0 else box.end.x,
			box.position.y if corner < 2 else box.end.y
		)
		for arm: Vector2 in [Vector2(16, 4), Vector2(4, 16)]:
			_battle.draw_rect(Rect2(at, arm * turn).abs(), color)


func _bar(center: Vector2, width: float, share: float) -> void:
	var box := Rect2((center - Vector2(width / 2, 3)).round(), Vector2(width, 6))
	_battle.draw_rect(box, INK)
	var inner := box.grow(-1)
	inner.size.x = roundf(inner.size.x * clampf(share, 0, 1))
	_battle.draw_rect(inner, CORAL)
	inner.size.y = 1
	_battle.draw_rect(inner, Color("ffc2a8"))


## What the next wave will break, and the tool in the player's hand.
func _draw_plans() -> void:
	var state := _battle.game_state
	if not state.wave_in_progress and not _battle.ended:
		for cell in breaches():
			var center := BoardGeometry.center(cell)
			for side: int in [-1, 1]:
				var arm := Vector2(12, 12 * side)
				_battle.draw_line(center - arm, center + arm, INK, 8)
				_battle.draw_line(center - arm, center + arm, CORAL, 4)
	var hover := _battle.hover
	if _battle.choice.is_empty() or _battle.ended or not state.map_data.is_ground(hover):
		return
	var valid := _battle._valid_preview()
	var box := Rect2(BoardGeometry.ORIGIN + Vector2(hover) * TILE, Vector2.ONE * TILE)
	if valid and not _battle.dragging:
		_battle.draw_texture_rect(
			_battle.art[_battle.choice], box.grow(-2), false, Color(1, 1, 1, 0.55)
		)
	_corners(box.intersection(BoardGeometry.board), MINT if valid else Color("ff897c"))


func _draw_enemy(enemy: SimEnemy, moving: bool) -> void:
	var id := enemy.get_instance_id()
	var point := enemy_point(enemy) if moving else BoardGeometry.center(enemy.grid_pos)
	point = point.round()
	var boss: bool = enemy.data.is_boss
	var width := 64 if boss else 48
	var phase := id % 7 * 0.6
	_shadow(point + Vector2(0, 28 if boss else 20), width * 0.62)
	var lift := 0.0
	if enemy.data.id in FLOATING and moving:
		lift = roundf(4 + 2 * sin(clock * 3 + phase))
	# A unit held at a breach throws itself forward and back.
	if enemy.is_breaching and moving:
		lift += absf(roundf(sin(clock * 9) * 4))
	var tint := Color.WHITE if enemy.is_targetable() else HIDDEN
	if moving and clock - _hurt.get(id, -1.0) < 0.09:
		tint = tint * FLASH
	if enemy == _battle.inspected:
		for i in 20:
			var out := Vector2.from_angle(i * TAU / 20 + beat_clock() * 0.8) * (width / 2.0 + 6)
			_battle.draw_rect(Rect2((point + out).round() - Vector2(2, 2), Vector2(4, 4)), GOLD)
	var still := enemy.is_stunned or not moving
	var box := Rect2(point - Vector2(32, 32 + lift), Vector2(64, 64))
	# Every sprite faces right except the wyrm, which rears to the left.
	if _left.get(id, false) != (enemy.data.id == "frost_wyrm"):
		box.size.x = -64
	_battle.draw_texture_rect_region(
		ENEMIES,
		box,
		Rect2(
			_frame(5 if boss else 8, phase, not still) * 32,
			_battle.EFFECTS.ROWS.find(enemy.data.id) * 32,
			32,
			32
		),
		tint
	)
	if moving:
		_battle.effects.draw_status(_battle, enemy, point)
	if SceneManager.health_bars:
		_bar(point - Vector2(0, width / 2.0 + lift + 2), 40, float(enemy.hp) / enemy.max_hp)


func _draw_coin(from: Vector2, t: float) -> void:
	var at := (from - Vector2(0, 46 * sin(t * PI * 0.62))).round()
	var half := maxf(1, roundf(absf(cos(t * 14)) * 5))
	var fade := minf(1, (1 - t) * 4)
	_battle.draw_rect(Rect2(at - Vector2(half + 1, 6), Vector2(half * 2 + 2, 12)), Color(INK, fade))
	_battle.draw_rect(
		Rect2(at - Vector2(half, 5), Vector2(half * 2, 10)),
		Color("ffc84a").lerp(Color.WHITE, t / 3)
	)


## "Wave 3" between two lines that draw outward, like the name of a place just reached.
## It stays put on screen however close the camera is.
func draw_banner() -> void:
	if SceneManager.reduced_motion:
		return
	var t := (clock - _banner_at) / BANNER_TIME
	if t >= 1.0 or _battle.ended:
		return
	var fade := clampf(minf(t * 5, (1 - t) * 4), 0, 1)
	var area := _battle.camera.view
	var middle := Vector2(area.get_center().x, area.position.y + 150)
	for i in 6:
		_battle.draw_rect(
			Rect2(area.position.x + i * 34, middle.y - 38, area.size.x - i * 68, 58),
			Color(INK, 0.13 * fade)
		)
	var reach := 210 * (1 - pow(1 - minf(1, t * 3), 3))
	for y: float in [-36, 16]:
		_battle.draw_rect(
			Rect2(middle + Vector2(-reach, y), Vector2(reach * 2, 2)), Color(GOLD, fade)
		)
	for drop: Array in [[3, Color(INK, fade)], [0, Color("fff4de", fade)]]:
		_battle.draw_string(
			ThemeDB.fallback_font,
			Vector2(area.position.x, middle.y + 4 + drop[0]),
			_banner,
			HORIZONTAL_ALIGNMENT_CENTER,
			area.size.x,
			36,
			drop[1]
		)


func _on_state_enemy_killed(enemy: SimEnemy, gold_earned: int) -> void:
	if gold_earned > 0:
		_coins.append([enemy_point(enemy), clock])


func _on_state_shrine_damaged(_damage: int, _current_hp: int) -> void:
	_struck = clock


func _on_state_wave_started(number: int) -> void:
	var rush: bool = _battle.game_state.wave_data.get_wave(number).is_rush
	_banner = "Wave %d%s" % [number, "  •  Rush" if rush else ""]
	_banner_at = clock
	_popped.clear()

extends RefCounted

## Presentation time runs independently of the simulation's fixed damage ticks.
const SHEET := preload("res://assets/pixel/deaths.png")
const ROWS := [
	"grunt",
	"runner",
	"tank",
	"flyer",
	"swarm",
	"stealth",
	"breaker",
	"siege_golem",
	"battering_ram",
	"healer",
	"shielded",
	"splitter",
	"regen",
	"mini",
	"boss_golem",
	"swarm_queen",
	"frost_wyrm",
	"phase_phantom",
	"necromancer",
	"iron_colossus"
]
## Each side's shots, blasts and auras. Fire stays warm and frost stays cold on both. The Dark
## aura is ember so it does not blur into the violet light its towers stand on.
const COLORS := {
	"light":
	{
		"archer": Color("ffe9a8"),
		"cannon": Color("ffc04a"),
		"flame": Color("ff9a2e"),
		"frost": Color("71e6ff"),
		"lightning": Color("fff27a"),
		"support": Color("ffe08a")
	},
	"dark":
	{
		"archer": Color("c98bff"),
		"cannon": Color("ff7a2a"),
		"flame": Color("f0352a"),
		"frost": Color("9fc4ff"),
		"lightning": Color("b86bff"),
		"support": Color("ffa04a")
	}
}
const EMBER := Color("ffe497")
const TILE := 68
## One frame of the sheet in art pixels, drawn at two screen pixels each like every unit
const CELL := 72
const IVORY := Color("fffadc")
const INK := Color("18172b")

var shots: Array[Dictionary] = []
var deaths: Array[Dictionary] = []
var time := 0.0
var _origin: Vector2
var _colors: Dictionary = COLORS.light
var _arrival := {}
var _kick := {}


func bind(state: GameState, origin: Vector2, side := "") -> void:
	_origin = origin
	_colors = COLORS[DefenseSkin.resolve(side)]
	state.volley_fired.connect(_fire)
	state.enemy_killed.connect(_die)
	state.blast_triggered.connect(_blast)


func _point(cell: Vector2) -> Vector2:
	return _origin + (cell + Vector2(0.5, 0.5)) * TILE


func _fire(tower: SimTower, target: SimEnemy, hits: Array) -> void:
	var key := tower.data.id
	var source := _point(tower.position) - Vector2(0, 11)
	var end := _point(target.grid_pos) if target else source
	var flight := clampf(source.distance_to(end) / 1400.0, 0.08, 0.19)
	if key == "cannon":
		flight += 0.07
	if key == "lightning":
		flight = 0.0
	var path := PackedVector2Array([source])
	for enemy in hits:
		_arrival[enemy.get_instance_id()] = time + flight
		if key == "lightning":
			path.append(_point(enemy.grid_pos))
	_kick[tower.get_instance_id()] = [time, source.direction_to(end)]
	var beam: bool = tower.special.get("beam", false)
	if beam and _hold_beam(tower, end, path):
		return
	shots.append(
		{
			"key": key,
			"start": source,
			"end": end,
			"path": path,
			"target": target if key in ["archer", "flame", "frost"] else null,
			"flight": flight,
			"born": time,
			"radius": clampf(tower.aoe_radius * TILE / 1000.0, 22, 105),
			"pulse": target == null,
			"beam": beam,
			"source": tower.get_instance_id()
		}
	)


## A beam fires every tick. Moves the one its tower already has instead of drawing another
## over it. False when the tower has none.
func _hold_beam(tower: SimTower, end: Vector2, path: PackedVector2Array) -> bool:
	for shot in shots:
		if shot.get("beam", false) and shot.source == tower.get_instance_id():
			shot.end = end
			shot.path = path
			shot.born = time
			return true
	return false


func _blast(pos: Vector2, radius: float) -> void:
	shots.append(
		{
			"key": "cannon",
			"start": _point(pos),
			"end": _point(pos),
			"flight": 0.0,
			"born": time,
			"radius": clampf(radius * TILE, 18, 72),
			"pulse": false
		}
	)


func _die(enemy: SimEnemy, _gold: int) -> void:
	var id := enemy.get_instance_id()
	var start: float = _arrival.get(id, time)
	deaths.append(
		{
			"pos": _point(enemy.grid_pos),
			"row": ROWS.find(enemy.data.id),
			"born": maxf(time, start),
			"duration": 0.94 if enemy.data.is_boss else 0.56
		}
	)
	_arrival.erase(id)


func advance(delta: float) -> void:
	time += delta
	for i in range(shots.size() - 1, -1, -1):
		var shot := shots[i]
		# Direct shots follow a moving target up to impact. Shells land at the blast center.
		if shot.get("target"):
			shot.end = _point(shot.target.grid_pos)
			if time >= shot.born + shot.flight:
				shot.target = null
		if time >= shot.born + shot.flight + 0.32:
			shots.remove_at(i)
	for i in range(deaths.size() - 1, -1, -1):
		if time >= deaths[i].born + deaths[i].duration:
			deaths.remove_at(i)
	for id in _arrival.keys():
		if time > _arrival[id] + 0.12:
			_arrival.erase(id)
	for id in _kick.keys():
		if time > _kick[id][0] + 0.19:
			_kick.erase(id)


func offset(tower: SimTower) -> Vector2:
	var kick: Array = _kick.get(tower.get_instance_id(), [])
	if kick.is_empty():
		return Vector2.ZERO
	var strength := 4 if tower.data.id == "cannon" else 2
	var t := clampf((time - float(kick[0])) / 0.19, 0, 1)
	return (-Vector2(kick[1]) * strength * sin(sqrt(t) * PI)).round()


func draw_status(canvas: CanvasItem, enemy: SimEnemy, point: Vector2) -> void:
	var arrival: float = _arrival.get(enemy.get_instance_id(), INF)
	if time < arrival and arrival != INF:
		return
	if enemy.slow_duration_ms > 0:
		_ring(canvas, point + Vector2(0, 14), 19, _colors.frost, 0.38)
	if enemy.burn_duration_ms > 0 or not enemy.burn_stacks.is_empty():
		for j in 4:
			var t := fmod(time * 3 + j * 0.27, 1.0)
			_dot(
				canvas,
				point + Vector2(sin(j * 5 + t) * 12, 14 - 25 * t),
				4,
				_colors.flame if j % 2 else EMBER
			)
	if arrival != INF:
		_sparks(canvas, point, (time - arrival) / 0.12, 15, IVORY, 5)


func draw_ground_burn(canvas: CanvasItem, point: Vector2, radius: float) -> void:
	_ring(canvas, point, radius * TILE, Color(_colors.flame, 0.5), 0.8)
	for i in 15:
		var t := fmod(time * 2.1 + i * 0.37, 1.0)
		var p := point + Vector2.from_angle(i * 2.4) * radius * TILE * sqrt(i / 15.0)
		p.y -= t * 18
		_dot(canvas, p, 10 - 8 * t, Color(_colors.flame, 1 - t))
		_dot(canvas, p - Vector2(0, 3), 5 - 4 * t, Color(EMBER, 1 - t))


func draw_shrine(canvas: CanvasItem, center: Vector2, tint: Color) -> void:
	# Three rising glints share the existing combat clock. No particle nodes or timers.
	for i in 3:
		var t := fmod(time * 0.55 + i / 3.0, 1.0)
		var p := center + Vector2(24 if i % 2 else -24, 23 - t * 54).round()
		var r := roundf(5 * sin(t * PI))
		canvas.draw_rect(Rect2(p - Vector2(r, 1), Vector2(2 * r, 2)), tint)
		canvas.draw_rect(Rect2(p - Vector2(1, r), Vector2(2, 2 * r)), IVORY)


func draw_aura(canvas: CanvasItem, point: Vector2) -> void:
	var t := fmod(time, 1.3) / 1.3
	_ring(canvas, point + Vector2(0, 17), 32 + 28 * t, Color(_colors.support, 1 - t), 0.5)
	for i in 3:
		var p := point + Vector2((i - 1) * 29, 18 - fmod(t + i * 0.3, 1.0) * 53)
		_line(canvas, p - Vector2(4, 0), p + Vector2(4, 0), _colors.support, 3)
		_line(canvas, p - Vector2(0, 4), p + Vector2(0, 4), _colors.support, 3)


func draw(canvas: CanvasItem) -> void:
	for death in deaths:
		if death.row < 0:
			continue
		var t := clampf((time - death.born) / death.duration, 0, 0.999)
		var rect := Rect2(Vector2(death.pos).round() - Vector2.ONE * CELL, Vector2.ONE * CELL * 2)
		canvas.draw_texture_rect_region(
			SHEET, rect, Rect2(int(t * 24) * CELL, death.row * CELL, CELL, CELL)
		)
	for shot in shots:
		var age: float = time - shot.born
		if age < shot.flight:
			_projectile(canvas, shot, age / shot.flight)
		else:
			_impact(canvas, shot, (age - shot.flight) / 0.32)


func _projectile(c: CanvasItem, shot: Dictionary, t: float) -> void:
	var a: Vector2 = shot.start
	var b: Vector2 = shot.end
	var p := a.lerp(b, t)
	var dir := a.direction_to(b)
	var side := dir.orthogonal()
	var color: Color = _colors[shot.key]
	if t < 0.38:
		_sparks(c, a, t / 0.38, 16, color, 6)
	match shot.key:
		"archer":
			_line(c, p - dir * 38, p, Color(color, 0.38), 3)
			_line(c, p - dir * 22, p, color, 3)
			for signum in [-1, 1]:
				_line(c, p, p - dir * 7 + side * signum * 6, IVORY, 3)
				_line(c, p - dir * 16, p - dir * 23 + side * signum * 4, Color("ff846a"), 3)
		"cannon":
			for i in 6:
				var u := maxf(0, t - i * 0.045)
				var trail := a.lerp(b, u) - Vector2(0, 180 * u * (1 - u))
				_dot(c, trail, 10 - i, Color("e2ccb2", 0.65 - i * 0.1))
			p.y -= 180 * t * (1 - t)
			_dot(c, p, 16, INK)
			_dot(c, p - Vector2(2, 2), 9, Color("566180"))
			_dot(c, p - Vector2(4, 4), 4, IVORY)
			_dot(c, p + Vector2(6, -8), 6, color)
		"flame":
			for i in range(20, -1, -1):
				var u := maxf(0, t - i * 0.026)
				var ember := a.lerp(b, u) + side * sin(i * 2.2 + time * 24) * (4 + u * 8)
				_dot(c, ember, 14 - i * 0.5, color)
				_dot(c, ember, 8 - i * 0.25, EMBER if i % 3 else IVORY)
		"frost":
			for i in 5:
				_dot(
					c,
					p - dir * (6 + i * 7) + side * sin(i * 3.7) * 8,
					6 - i,
					Color(color, 1 - i * 0.15)
				)
			for i in range(-4, 5):
				_dot(c, p + dir * i * 3, 12 - abs(i) * 2, color)
			_line(c, p - dir * 6, p + dir * 7, IVORY, 3)


func _impact(c: CanvasItem, shot: Dictionary, t: float) -> void:
	var p: Vector2 = shot.end
	var color := Color(_colors[shot.key], 1 - t * t)
	match shot.key:
		"archer":
			_sparks(c, p, t, 25, color, 7)
		"cannon":
			var r: float = shot.radius
			_ring(c, p, r * sqrt(t), color, 0.78)
			for i in 9:
				var dir := Vector2.from_angle(TAU * i / 9)
				var q := p + dir * r * 0.45 * sqrt(t) - Vector2(0, t * t * 16)
				_dot(c, q, 22 * (1 - t), Color("764456", 1 - t) if t > 0.54 else color)
				_dot(c, q, 13 * (1 - t), Color(IVORY, 1 - t))
			_sparks(c, p, t, r * 0.9, color, 12)
		"flame":
			for i in 12:
				var q := p + Vector2(sin(i * 8.6 + t) * 18, 10 - t * (21 + i * 3))
				_dot(c, q, 10 * (1 - t), color if i % 2 else Color(EMBER, 1 - t))
		"frost":
			_ring(c, p, shot.radius * sqrt(t), color, 0.6)
			for i in 6:
				var dir := Vector2.from_angle(i * TAU / 6)
				var tip := p + dir * (9 + 23 * sqrt(t))
				_line(c, p + dir * 9 * t, tip, color, 4)
				for signum in [-1, 1]:
					_line(c, tip - dir * 9, tip + dir.orthogonal() * signum * 6 - dir * 5, color, 3)
		"lightning":
			if shot.pulse:
				_ring(c, p, shot.radius * sqrt(t), color, 0.8)
			if t < 0.63:
				for i in range(1, shot.path.size()):
					var a: Vector2 = shot.start if shot.pulse else shot.path[i - 1]
					var b: Vector2 = shot.path[i]
					_bolt(c, a, b, color, shot.beam)
					_sparks(c, b, t, 24, color, 6)


func _bolt(c: CanvasItem, a: Vector2, b: Vector2, color: Color, beam: bool) -> void:
	var prev := a
	var count := maxi(2, roundi(a.distance_to(b) / 14))
	for j in range(1, count + 1):
		var q := a.lerp(b, float(j) / count)
		if j < count and not beam:
			q += a.direction_to(b).orthogonal() * sin(j * 36.2 + floor(time * 24) * 5) * 9
		_line(c, prev, q, color, 7)
		_line(c, prev, q, IVORY, 3)
		prev = q


func _sparks(c: CanvasItem, p: Vector2, t: float, r: float, color: Color, count: int) -> void:
	for j in count:
		var dir := Vector2.from_angle(TAU * j / count + 0.4)
		var tip := p + dir * r * sqrt(t)
		_line(c, tip - dir * 9 * (1 - t), tip, color, 3)


func _ring(c: CanvasItem, p: Vector2, r: float, color: Color, aspect: float) -> void:
	for j in 32:
		var dir := Vector2.from_angle(j * TAU / 32)
		_dot(c, p + dir * r * Vector2(1, aspect), 4, color)


func _line(c: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var steps := maxi(1, ceili(a.distance_to(b) / width))
	for i in range(steps + 1):
		_dot(c, a.lerp(b, float(i) / steps), width, color)


func _dot(c: CanvasItem, p: Vector2, size: float, color: Color) -> void:
	c.draw_rect(
		Rect2((p - Vector2.ONE * size / 2).round(), Vector2.ONE * maxi(1, roundi(size))), color
	)

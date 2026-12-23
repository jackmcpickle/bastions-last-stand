class_name BattleGround
extends Control

## The living ground under a battle: the frame, the terrain, grass that bends in the
## wind, cloud shadows and the rifts enemies come through. The battle draws its units on
## top and does not repaint this, nor this them.

const TUFTS := preload("res://assets/pixel/tufts.png")
const PORTAL := preload("res://assets/pixel/portal.png")
const TILE := BoardGeometry.TILE
const FRAME := 1.0 / 12.0
const INK := Color("12152d")
const STONE := Color("4b5278")
const NIGHT_ROW := 4
const TUFT_COUNT := 130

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
var _row := 0
var _accent := Color("ffd585")
var _wait := 0.0


func _init(terrain: Texture2D, stage: int, map: MapData, side: String) -> void:
	name = "Ground"
	show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(maxf(880, BoardGeometry.board.end.x + 12), 720)
	_terrain = terrain
	_gates.assign(map.spawn_points)
	_row = biome(stage, side)
	_accent = Color("ff9ad6") if side == "dark" else Color("ffd585")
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


## A stone frame with runes that light in turn, like a pulse running round the board.
func _draw_frame() -> void:
	draw_rect(BoardGeometry.board.grow(12), INK)
	draw_rect(BoardGeometry.board.grow(10), STONE.darkened(0.35))
	draw_rect(BoardGeometry.board.grow(10), STONE, false, 2)
	draw_rect(BoardGeometry.board.grow(3), INK)
	var rim := BoardGeometry.board.grow(6.5)
	for i in 40:
		var along := (i % 10 + 0.5) / 10.0
		var at := rim.position + Vector2(rim.size.x * along, 0)
		if i >= 30:
			at = rim.position + Vector2(0, rim.size.y * (1 - along))
		elif i >= 20:
			at = rim.end - Vector2(rim.size.x * along, 0)
		elif i >= 10:
			at = Vector2(rim.end.x, rim.position.y + rim.size.y * along)
		var pulse := pow(maxf(0, cos((i / 40.0 - clock * 0.06) * TAU)), 8)
		draw_rect(
			Rect2(at.round() - Vector2(2, 2), Vector2(4, 4)),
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
		draw_rect(spot.intersection(BoardGeometry.board), Color(0.05, 0.06, 0.2, 0.13))

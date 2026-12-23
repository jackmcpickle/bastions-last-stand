class_name BoardWeather
extends Control

## A little weather over the board: petals, autumn leaves, snow, embers or fireflies.
## Few and faint, so they never hide a unit.

const COLORS: Array[Array] = [
	[Color("ffc4d8"), Color("fff4e6")],
	[Color("f7a03e"), Color("d9582f")],
	[Color("ffffff"), Color("d9f2ff")],
	[Color("ffb347"), Color("ff6a3c")],
	[Color("b8ffe6"), Color("ff9ad6")]
]
const COUNTS: Array[int] = [16, 18, 34, 22, 20]

var clock := 0.0
var _kind := 0


func _init(stage: int, side: String) -> void:
	name = "Weather"
	_kind = BattleGround.biome(stage, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = BoardGeometry.board.position
	size = BoardGeometry.board.size
	clip_contents = true


func _process(delta: float) -> void:
	modulate.a = 0.0 if SceneManager.reduced_motion else 1.0
	if modulate.a > 0 and visible:
		clock += delta
		queue_redraw()


func _draw() -> void:
	for i in COUNTS[_kind]:
		var seed_x := fposmod(i * 0.618034, 1.0)
		var phase := fposmod(i * 0.38197 + clock * (0.045 + (i % 5) * 0.009), 1.0)
		var tint: Color = COLORS[_kind][i % 2]
		if _kind >= 3:
			_draw_glow(i, seed_x, phase, tint)
			continue
		var drift := 150.0 if _kind < 2 else 60.0
		var at := Vector2(
			(
				fposmod(
					seed_x * (size.x + 80) + phase * drift + sin(clock * 1.4 + i) * 14, size.x + 40
				)
				- 20
			),
			phase * (size.y + 40) - 20
		)
		at = (at / 2).floor() * 2
		tint.a = 0.75 * minf(1.0, sin(phase * PI) * 3)
		if _kind == 2:
			draw_rect(Rect2(at, Vector2.ONE * (4 if i % 3 == 0 else 2)), tint)
			continue
		# A petal or leaf turns over as it falls, so it is wide, then narrow.
		var turn := absf(sin(clock * 2.2 + i * 1.7))
		draw_rect(Rect2(at, Vector2(6 if turn > 0.45 else 2, 4 if turn < 0.7 else 2)), tint)


## Embers climb; fireflies wander. Both glow and fade.
func _draw_glow(i: int, seed_x: float, phase: float, tint: Color) -> void:
	var at := Vector2(
		seed_x * size.x + sin(clock + i * 2.0) * 18, size.y + 10 - phase * (size.y + 20)
	)
	if _kind == 4:
		at.y = fposmod(i * 0.754, 1.0) * size.y + sin(clock * 0.7 + i) * 22
	at = (at / 2).floor() * 2
	var glow := clampf(sin(phase * PI) * (0.65 + 0.35 * sin(clock * 5 + i)), 0, 1)
	draw_rect(Rect2(at - Vector2(2, 2), Vector2(6, 6)), Color(tint, glow * 0.2))
	draw_rect(Rect2(at, Vector2(2, 2)), Color(tint, glow))

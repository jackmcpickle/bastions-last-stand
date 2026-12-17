extends Control

## Preview a side without changing progression. Only the picker can commit a choice.
const TEAM_SELECT_SCENE := "res://ui/screens/team_select.tscn"
const WHITE := Color("fff4de")
const SHADOW := Color("101328")
const LIGHT := Rect2(336, 452, 296, 76)
const DARK := Rect2(648, 452, 296, 76)
const CONTINUE_BOX := Rect2(464, 606, 352, 68)
const SCREEN := Rect2(0, 0, 1280, 720)

var navigate := Callable()
var _portrait := false
var _leaving := false
var _pulse := 0.0
var _elapsed := 0.0
var _night := 0.0


func _ready() -> void:
	PortraitLayout.bind(self, _layout)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview("dark" if ProgressionManager.side() == "dark" else "light")
	_night = _target()


func _layout(tall: bool) -> void:
	_portrait = tall
	queue_redraw()


func _controls_offset() -> Vector2:
	return Vector2(-260, 418) if _portrait else Vector2.ZERO


func _target() -> float:
	return 1.0 if SceneManager.preview_side == "dark" else 0.0


func _preview(side: String) -> void:
	SceneManager.preview_side = side
	MusicPlayer.play_calm(side)
	if SceneManager.reduced_motion:
		_night = _target()
		set_process(false)
	queue_redraw()


func advance() -> void:
	if _leaving:
		return
	_leaving = true
	if navigate.is_valid():
		navigate.call(TEAM_SELECT_SCENE)
	else:
		get_tree().change_scene_to_file(TEAM_SELECT_SCENE)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 1.0 / 30.0:
		return
	_pulse += _elapsed
	_night = move_toward(_night, _target(), _elapsed * 1.6)
	_elapsed = 0.0
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _leaving:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT:
				_preview("light")
			KEY_RIGHT:
				_preview("dark")
			_:
				advance()
	elif (
		event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	):
		if LIGHT.has_point(event.position - _controls_offset()):
			_preview("light")
		elif DARK.has_point(event.position - _controls_offset()):
			_preview("dark")
		elif CONTINUE_BOX.has_point(event.position - _controls_offset()):
			advance()


func castle() -> Texture2D:
	return CastleArt.texture(SceneManager.preview_side)


func _draw() -> void:
	var side := SceneManager.preview_side
	var accent: Color = FactionCard.SIDES[side].accent
	if _portrait:
		draw_set_transform(Vector2(-830, 0), 0, Vector2.ONE * 1.89)
	if _night < 1.0:
		draw_texture_rect(ValleyArt.DAWN, SCREEN, false)
	if _night > 0.0:
		var edge := 1280.0 * (1.0 - smoothstep(0.0, 1.0, _night))
		var reveal := Rect2(edge, 0, 1280 - edge, 720)
		draw_texture_rect_region(
			ValleyArt.NIGHT, reveal, Rect2(reveal.position / 4, reveal.size / 4)
		)
		if edge > 0:
			draw_rect(Rect2(edge, 0, 4, 720), WHITE)
	if _portrait:
		draw_set_transform(Vector2(-260, 150))
	draw_texture_rect(castle(), Rect2(544, 84, 192, 192), false)
	if not SceneManager.reduced_motion:
		_flares(accent)
	if _portrait:
		draw_set_transform(Vector2(-260, 280))
	draw_rect(Rect2(0, 292, 1280, 140), Color(SHADOW, 0.82))
	_line(366, "Bastion’s Last Stand", 60 if _portrait else 68, WHITE)
	_line(410, FactionCard.SIDES[side].title, 25, accent)
	draw_set_transform(_controls_offset())
	_option(LIGHT, "light", "Light")
	_option(DARK, "dark", "Dark")
	_line(
		580,
		"Tap a side to preview" if _portrait else "Tap a side or use the left and right arrows",
		23 if _portrait else 20,
		WHITE
	)
	draw_rect(CONTINUE_BOX, accent)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(464, 650),
		"Choose your side",
		HORIZONTAL_ALIGNMENT_CENTER,
		352,
		26,
		SHADOW
	)


func _option(box: Rect2, side: String, caption: String) -> void:
	var active := side == SceneManager.preview_side
	var tint: Color = FactionCard.SIDES[side].accent
	var ink := SHADOW if active else tint
	draw_rect(box, tint if active else SHADOW)
	draw_rect(box, tint, false, 3)
	var center := box.position + Vector2(76, 38)
	draw_circle(center, 15, ink)
	if side == "dark":
		draw_circle(center + Vector2(6, -4), 13, tint if active else SHADOW)
	else:
		for i in 8:
			var ray := Vector2.RIGHT.rotated(i * PI / 4)
			draw_line(center + ray * 19, center + ray * 24, ink, 3)
	draw_string(
		ThemeDB.fallback_font,
		box.position + Vector2(116, 49),
		caption,
		HORIZONTAL_ALIGNMENT_LEFT,
		150,
		30,
		ink
	)


func _flares(tint: Color) -> void:
	for i in 16:
		var phase := fposmod(i * 0.38197 + _pulse * 0.17, 1.0)
		var p := Vector2(48 + i * 79 + sin(_pulse + i) * 10, 285 - phase * 264).round()
		var radius := roundf(7 * sin(phase * PI))
		draw_rect(Rect2(p - Vector2(radius, 1), Vector2(radius * 2, 2)), tint)
		draw_rect(Rect2(p - Vector2(1, radius), Vector2(2, radius * 2)), WHITE)


func _line(y: float, caption: String, px: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var centered := HORIZONTAL_ALIGNMENT_CENTER
	draw_string(font, Vector2(0, y + 3), caption, centered, 1280, px, SHADOW)
	draw_string(font, Vector2(0, y), caption, centered, 1280, px, color)

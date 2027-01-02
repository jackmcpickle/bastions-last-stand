extends Control

## The title. Any tap, click or key moves on: a new player to the side picker, which
## is the only place a side is chosen, and a player with a saved side to the level list.
const TEAM_SELECT_SCENE := "res://ui/screens/team_select.tscn"
const MAIN_HUB_SCENE := "res://ui/screens/main_hub.tscn"
const WHITE := Color("fff4de")
const SHADOW := Color("101328")
const CONTINUE_BOX := Rect2(464, 606, 352, 68)

var navigate := Callable()
var input_grace := InputGrace.new()
var _portrait := false
var _leaving := false
var _pulse := 0.0
var _elapsed := 0.0


func _ready() -> void:
	PortraitLayout.bind(self, _layout)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# A side previewed on the picker but not joined must not colour the title
	var side := ProgressionManager.side()
	SceneManager.preview_side = side if side != "" else "light"
	MusicPlayer.play_calm(SceneManager.preview_side)
	ValleyBackdrop.behind(self, SceneManager.preview_side)
	if SceneManager.reduced_motion:
		set_process(false)


func _layout(tall: bool) -> void:
	_portrait = tall
	queue_redraw()


func _controls_offset() -> Vector2:
	return Vector2(-260, 418) if _portrait else Vector2.ZERO


## Where the title leads: the picker until a side is saved, then the level list.
func next_scene() -> String:
	return TEAM_SELECT_SCENE if ProgressionManager.side() == "" else MAIN_HUB_SCENE


func advance() -> void:
	if _leaving:
		return
	_leaving = true
	SceneManager.go_to(next_scene(), navigate)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 1.0 / 30.0:
		return
	_pulse += _elapsed
	_elapsed = 0.0
	queue_redraw()


func _input(event: InputEvent) -> void:
	# A touch also arrives as a left click. Back stays on the title: it is the first screen.
	if _leaving or input_grace.blocks(event) or event.is_action_pressed("ui_cancel"):
		return
	var key: bool = event is InputEventKey and event.pressed and not event.echo
	var click: bool = (
		event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	)
	if key or click:
		advance()


func castle() -> Texture2D:
	return CastleArt.texture(SceneManager.preview_side)


func _draw() -> void:
	var side := SceneManager.preview_side
	var accent: Color = FactionCard.SIDES[side].accent
	var middle := 380.0 if _portrait else 640.0
	var top := 200.0 if _portrait else 24.0
	var moving := not SceneManager.reduced_motion
	var bob := roundf(sin(_pulse * 1.1) * 1.5) * 4 if moving else 0.0
	_draw_rays(Vector2(middle, top + 110), accent)
	draw_texture_rect(castle(), Rect2(middle - 100, top + bob, 200, 200), false)
	_draw_logo(side, Vector2(middle, top + 206))
	draw_set_transform(Vector2(-260, 130) if _portrait else Vector2.ZERO)
	var saved := ProgressionManager.side() != ""
	var subtitle: String = (
		FactionCard.SIDES[side].title if saved else "Two sides. One shrine. Ten waves."
	)
	RuneBox.plaque(self, Vector2(640, 526), subtitle, 25)
	_line(526, subtitle, 25, accent)
	draw_set_transform(_controls_offset())
	var prompt := "Tap anywhere" if _portrait or TouchMode.on else "Tap, click or press any key"
	var breath := 0.88 + 0.12 * sin(_pulse * 2.6) if moving else 1.0
	_line(586, prompt, 23 if _portrait else 20, Color(WHITE, breath))
	RuneBox.button(accent, WHITE, 6)._draw(get_canvas_item(), CONTINUE_BOX)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(464, 648),
		"Continue" if saved else "Choose your side",
		HORIZONTAL_ALIGNMENT_CENTER,
		352,
		26,
		SHADOW
	)


## The logo at a whole pixel scale, with a glint that crosses it now and then.
func _draw_logo(side: String, at: Vector2) -> void:
	var logo := ValleyArt.logo(side)
	var px := 3 if _portrait else 4
	var box := Rect2(at - Vector2(95 * px, 0), Vector2(190, 66) * px)
	draw_texture_rect(logo, box, false)
	var sweep := int(fmod(_pulse, 5.0) * 150) - 40
	if SceneManager.reduced_motion or sweep > 190:
		return
	for row in 54:
		var x := sweep - floori(row / 2.0)
		var from := clampi(x, 0, 190)
		var width := clampi(x + 9, 0, 190) - from
		if width > 0:
			draw_texture_rect_region(
				logo,
				Rect2(box.position + Vector2(from, row) * px, Vector2(width, 1) * px),
				Rect2(from, row, width, 1),
				Color(1.35, 1.35, 1.35)
			)


## Slow shafts of light turning behind the castle.
func _draw_rays(center: Vector2, tint: Color) -> void:
	for i in 10:
		var out := Vector2.from_angle(i * TAU / 10 + _pulse * 0.07)
		for step in range(14, 52):
			var spot := (center + out * step * 8).snapped(Vector2.ONE * 4)
			var wide := 4.0 + floorf(step / 7.0) * 4
			var fade := 0.13 * (1.0 - step / 52.0)
			draw_rect(Rect2(spot - Vector2.ONE * wide / 2, Vector2.ONE * wide), Color(tint, fade))


func _line(y: float, caption: String, px: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var centered := HORIZONTAL_ALIGNMENT_CENTER
	draw_string(font, Vector2(0, y + 3), caption, centered, 1280, px, SHADOW)
	draw_string(font, Vector2(0, y), caption, centered, 1280, px, color)

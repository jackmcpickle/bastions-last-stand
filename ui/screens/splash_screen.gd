extends Control

## Title screen. A player who has not picked a side sees it first; any tap or key
## opens the side picker.

const TEAM_SELECT_SCENE := "res://ui/screens/team_select.tscn"
const SKY := preload("res://assets/pixel/valley.png")
const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const SHADOW := Color("14182f")

## Tests set this to see where the screen goes without changing scene.
var navigate := Callable()
var _leaving := false
var _pulse := 0.0


func advance() -> void:
	if _leaving:
		return
	_leaving = true
	if navigate.is_valid():
		navigate.call(TEAM_SELECT_SCENE)
	else:
		get_tree().change_scene_to_file(TEAM_SELECT_SCENE)


func _process(delta: float) -> void:
	if SceneManager.reduced_motion:
		return
	_pulse += delta
	queue_redraw()


func _input(event: InputEvent) -> void:
	# A touch also arrives as a mouse click, so touches need no case of their own
	var key: bool = event is InputEventKey and event.pressed and not event.echo
	if key or (event is InputEventMouseButton and event.pressed):
		advance()


## The saved side's castle, or the original keep before a side is picked.
func castle() -> Texture2D:
	return CastleArt.texture(ProgressionManager.side())


func _draw() -> void:
	draw_texture_rect(SKY, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(SHADOW, 0.45))
	draw_texture_rect(castle(), Rect2(544, 96, 192, 192), false)
	_line(382, "Bastion’s Last Stand", 72, WHITE)
	_line(436, "Defend the Light. Embrace the Shadow.", 26, GOLD)
	draw_rect(Rect2(400, 548, 480, 68), Color(SHADOW, 0.9))
	draw_rect(Rect2(400, 548, 480, 4), GOLD)
	var glow := 0.75 + 0.25 * cos(_pulse * 3.0)
	_line(592, "Tap or press any key to begin", 24, Color(WHITE, glow))


func _line(y: float, caption: String, px: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var centered := HORIZONTAL_ALIGNMENT_CENTER
	draw_string(font, Vector2(0, y + 3), caption, centered, 1280, px, SHADOW)
	draw_string(font, Vector2(0, y), caption, centered, 1280, px, color)

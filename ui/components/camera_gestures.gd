class_name CameraGestures
extends RefCounted

## Turns fingers, the mouse and keys into camera moves.
##
## Two fingers pinch and drag the board. Once it is closer than the whole board, one finger
## or the left button drags it too, unless the press is held still long enough to open the
## wheel. The middle button always drags. The mouse wheel, a trackpad pinch, + and - zoom;
## 0 shows the whole board and the arrow keys move the view.

const KEYS := {
	KEY_LEFT: Vector2.RIGHT, KEY_RIGHT: Vector2.LEFT, KEY_UP: Vector2.DOWN, KEY_DOWN: Vector2.UP
}
const ZOOM_IN: Array[Key] = [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]
const ZOOM_OUT: Array[Key] = [KEY_MINUS, KEY_KP_SUBTRACT]
const WHOLE: Array[Key] = [KEY_0, KEY_KP_0]

## The player has zoomed with two fingers, so they need no telling how
static var pinched := false

## One finger or button is dragging the ground
var dragging := false
var _battle: BattleScreen
## Touch index -> where that finger is
var _fingers := {}
## True from a second finger until every finger lifts, so the last one never builds
var _pinching := false
var _last := Vector2.ZERO


func _init(battle: BattleScreen) -> void:
	_battle = battle


## Forgets every finger, for when the board stops seeing input before they lift.
func forget() -> void:
	_fingers.clear()
	_pinching = false
	dragging = false


## Starts dragging the ground from `point`, when there is somewhere to move it.
func grab(point: Vector2) -> void:
	dragging = _battle.camera.is_close()
	_last = point


## Takes an event that moves the camera. Returns true when the board must not act on it.
func take(event: InputEvent) -> bool:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if _pinch(event):
			return true
	elif event is InputEventMagnifyGesture:
		_moved(_battle.camera.zoom_by(event.factor, event.position))
		return true
	elif event is InputEventPanGesture:
		_moved(_battle.camera.pan(-event.delta * BoardGeometry.TILE / 4))
		return true
	elif event is InputEventMouseButton and _turned(event):
		return true
	return _drag(event)


## Returns true when the key belongs to the camera.
func key(keycode: Key) -> bool:
	var camera := _battle.camera
	if keycode in ZOOM_IN:
		_moved(camera.zoom_by(BoardCamera.STEP))
	elif keycode in ZOOM_OUT:
		_moved(camera.zoom_by(1 / BoardCamera.STEP))
	elif keycode in WHOLE:
		_moved(camera.zoom_by(0.0))
	elif KEYS.has(keycode):
		_moved(camera.pan(KEYS[keycode] * BoardCamera.NUDGE))
	else:
		return false
	return true


## Follows every finger. Two or more hold the board between the first two.
func _pinch(event: InputEvent) -> bool:
	if event is InputEventScreenTouch and not event.pressed:
		_fingers.erase(event.index)
		var held := _pinching
		if _fingers.is_empty():
			_pinching = false
		return held
	if event is InputEventScreenDrag and not _fingers.has(event.index):
		return _pinching
	var before := _grip()
	_fingers[event.index] = event.position
	if _fingers.size() < 2:
		return _pinching
	if not _pinching:
		_pinching = true
		dragging = false
		_battle.wheel.cancel()
		_battle.board.release_finger()
	if event is InputEventScreenDrag:
		var after := _grip()
		var moved := _battle.camera.pan(after[0] - before[0])
		if before[1] > 1.0:
			pinched = pinched or absf(after[1] - before[1]) > 1.0
			moved = _battle.camera.zoom_by(after[1] / before[1], after[0]) or moved
		_moved(moved)
	return true


## The middle of the first two fingers and how far apart they are
func _grip() -> Array:
	var spots := _fingers.values()
	if spots.size() < 2:
		return [Vector2.ZERO, 0.0]
	return [(spots[0] + spots[1]) / 2, spots[0].distance_to(spots[1])]


func _turned(event: InputEventMouseButton) -> bool:
	var ways := {MOUSE_BUTTON_WHEEL_UP: 1.0, MOUSE_BUTTON_WHEEL_DOWN: -1.0}
	if event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed:
		grab(event.position)
		return true
	if not ways.has(event.button_index):
		return false
	if event.pressed:
		# A trackpad in the browser sends many small turns, each a fraction of a notch
		var notches := minf(event.factor, 1.0) if event.factor > 0 else 1.0
		var factor := pow(BoardCamera.NOTCH, ways[event.button_index] * notches)
		_moved(_battle.camera.zoom_by(factor, event.position))
	return true


func _drag(event: InputEvent) -> bool:
	if not dragging:
		return false
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		var delta: Vector2 = event.position - _last
		_last = event.position
		_moved(_battle.camera.pan(delta))
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed:
			return false
		dragging = false
		_battle.board.release_finger()
	return true


func _moved(changed: bool) -> void:
	if changed:
		_battle.show_view()

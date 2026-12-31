class_name InputGrace
extends RefCounted

## A short pause after a menu screen opens. A double tap, double click or quick second
## key press would otherwise act on the screen that just opened: the title would leave
## again, or a side card would open its confirmation before the player saw it.

const DURATION_MS := 350

## Tests set this to 0 to send input at once.
var duration_ms := DURATION_MS
## The time in milliseconds. Tests set their own, so they never wait.
var clock: Callable = Time.get_ticks_msec
var _opened_ms: int = clock.call()


## Starts the pause again, when a button changes its meaning under the player's finger.
func restart() -> void:
	_opened_ms = clock.call()


## Like blocks(), but a press starts the pause again, so quick repeated presses stay
## blocked until the player stops. For a screen where one stray press costs something.
func holds(event: InputEvent) -> bool:
	if not blocks(event):
		return false
	restart()
	return true


## True while presses from before the screen opened may still arrive.
func blocks(event: InputEvent) -> bool:
	if clock.call() - _opened_ms >= duration_ms:
		return false
	return (
		(event is InputEventKey and event.pressed)
		or (event is InputEventMouseButton and event.pressed)
		or (event is InputEventScreenTouch and event.pressed)
		or (event is InputEventAction and event.pressed)
	)

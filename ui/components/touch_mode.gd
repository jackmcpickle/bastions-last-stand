class_name TouchMode
extends RefCounted

## Whether the player is using a touchscreen. A phone has no keys to press and zooms with two
## fingers, so its battles leave out the key hints and the zoom buttons.
##
## It starts from the device and then follows the last finger or mouse button, so a laptop
## with a touchscreen shows what fits the hand in use. Godot's own is_touchscreen_available()
## is no help: the project turns mouse presses into touches, which makes it true everywhere.

static var on := by_device()


## True on phones and tablets, in the app or in a browser
static func by_device() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches", true))
	return OS.has_feature("mobile")


## Follows a press once it lifts, so the controls never move under it. Returns true when it
## changed the answer.
static func follow(event: InputEvent) -> bool:
	if event.device == InputEvent.DEVICE_ID_EMULATION or event.is_pressed():
		return false
	var finger := event is InputEventScreenTouch
	if on == finger or not (finger or event is InputEventMouseButton):
		return false
	on = finger
	return true


## `hint` about a key, or nothing for a player without keys
static func keys(hint: String) -> String:
	return "" if on else hint

class_name BattleFocus
extends RefCounted

## What the battle screen is pointing at: the defense tool in hand, the selected structure,
## the inspected enemy, the tile the build wheel is open on and the hint under the board.
##
## Each player action is one transition here, so the rules about which of these can be set
## together live in one place. This is screen state only; gameplay rules stay in
## simulation/.

## The defense key in hand, or "" for none
var choice := ""
## True while Shift keeps the tool after each build
var repeating := false
## True while the build list is open
var adding := false
## The tile the build wheel is open on
var build_tile := BoardGeometry.NO_TILE
var selection: DefenseSelection.PanelData
var inspected: SimEnemy
var hint := ""
## The selected tower or wall. Selecting a structure stops inspecting an enemy.
var selected: RefCounted:
	get:
		return selection.target() if selection else null
	set(value):
		selection = DefenseSelection.create(value)
		if value:
			inspected = null


## Take `key` in hand to build with, dropping any selection and open wheel.
func hold_tool(key: String) -> void:
	build_tile = BoardGeometry.NO_TILE
	selected = null
	inspected = null
	choice = key


## Pick `key` from the build list or hotkeys: a second pick of the same key puts it down,
## and "" also closes the build list.
func toggle_tool(key: String) -> void:
	build_tile = BoardGeometry.NO_TILE
	if key.is_empty():
		adding = false
	repeating = false
	choice = "" if choice == key else key
	selected = null
	inspected = null
	hint = ""


## Select `structure` (or nothing) and put any tool down.
func select(structure: RefCounted) -> void:
	choice = ""
	repeating = false
	adding = false
	build_tile = BoardGeometry.NO_TILE
	selected = structure


## A held tile opens a wheel: select what stands there, or open the build wheel on `tile`.
func open_wheel(structure: RefCounted, tile: Vector2i) -> void:
	adding = false
	hint = ""
	inspected = null
	selected = structure
	build_tile = tile


## Shift is released after repeated builds: put the tool down and clear the hint.
func stop_repeating() -> void:
	repeating = false
	choice = ""
	hint = ""


## A dragged defense was dropped or the drag was cancelled: put the tool down.
func drop_tool() -> void:
	choice = ""


## A wave starts: put everything down but keep watching an inspected enemy.
func start_wave() -> void:
	build_tile = BoardGeometry.NO_TILE
	adding = false
	choice = ""
	repeating = false
	selected = null
	hint = ""


## The battle ended: nothing stays in hand, selected or inspected.
func finish() -> void:
	build_tile = BoardGeometry.NO_TILE
	adding = false
	selected = null
	inspected = null
	choice = ""
	repeating = false

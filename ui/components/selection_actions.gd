class_name SelectionActions
extends RefCounted

## The selection panel's buttons: one Upgrade button per upgrade path, Repair
## and Sell.
##
## Touch and browser players have no hotkeys, so the panel offers the wheel's actions as
## buttons. A button presses the same wheel option its hotkey presses and copies that
## option's enabled state, so Purchases and the battle screen keep the only copy of the
## rules. Each button shows its price, and a refused one shows why on its second line.

## Landscape: upgrade buttons stack under the selection title. Sell and Repair share the
## row above the title.
const WIDE_UPGRADE := Rect2(880, 340, 340, 50)
const WIDE_SELL := Rect2(880, 222, 166, 50)
const WIDE_REPAIR := Rect2(1054, 222, 166, 50)
## What the first button says when the simulation offers no further upgrade
const MAX_TIER := "Max tier"
## A landscape path's effect: wrapped to the button's width under it, at most three lines
const DESCRIPTION_FONT := 14
const DESCRIPTION_LINES := 3
## Space between a landscape button and the text or button below it
const WIDE_GAP := 6
## Portrait: the visible buttons stack in the right column of the bottom panel.
const TALL_BUTTON := Rect2(464, 930, 316, 66)
const TALL_STEP := 76

## One button per upgrade path; the first says "Max tier" when nothing is left to buy.
var upgrades: Array[Button] = []
var repair: Button
var sell: Button
## Why the selection cannot be upgraded, or "" when it can
var reason := ""
## Why the selection cannot be repaired, or "" when it can
var repair_reason := ""
## Why the selection cannot be sold, or "" when it can
var sell_reason := ""
## The gold these buttons last showed, so a battle tick can tell they are out of date
var gold := -1

var _battle: BattleScreen


func _init(screen: BattleScreen) -> void:
	_battle = screen
	for i in 2:
		upgrades.append(_make(screen.actions[i]))
	repair = _make(screen.repair_button)
	sell = _make(screen.actions[2])


func refresh() -> void:
	## Show, price and enable the buttons for the current selection.
	var selected: RefCounted = _battle.selected
	var state: GameState = _battle.game_state
	gold = state.gold
	reason = ""
	repair_reason = ""
	sell_reason = ""
	var options: Array = _battle._options()
	if selected and options.is_empty():
		reason = MAX_TIER
	elif selected:
		reason = RefusalText.of(Purchases.upgrade_refusal(state, selected))
	for i in upgrades.size():
		var button := upgrades[i]
		var option: Button = _battle.actions[i]
		button.visible = selected != null and (i < options.size() or i == 0)
		if not button.visible:
			continue
		if i < options.size():
			var price := Economy.upgrade_price(selected.data, options[i].tier, state.talents)
			button.text = "%s   ·   %d g" % [_battle.skin_name(options[i].id), price]
			button.disabled = option.disabled
			button.tooltip_text = option.tooltip_text
		else:
			button.text = reason
			button.disabled = true
			button.tooltip_text = ""
		if button.disabled and i < options.size():
			button.text += "\n" + reason
	repair.visible = selected != null
	if repair.visible:
		repair.disabled = _battle.repair_button.disabled
		repair.text = "Repair   ·   %d g" % Economy.repair_price(selected)
		if repair.disabled:
			repair_reason = RefusalText.of(Purchases.repair_refusal(state, selected))
			repair.text += "\n" + repair_reason
		repair.tooltip_text = _battle.repair_button.tooltip_text
	sell.visible = selected != null
	if sell.visible:
		# The wheel shows its Sell option only when the sale is allowed
		var option: Button = _battle.actions[2]
		sell.disabled = not option.visible
		sell.text = "Sell   ·   +%d g" % _battle.selection.sell_value(state)
		if sell.disabled:
			sell_reason = RefusalText.SELL_BETWEEN_WAVES
			sell.text += "\n" + sell_reason
		sell.tooltip_text = option.tooltip_text
	_place()


func description_rect(i: int) -> Rect2:
	## Where landscape draws upgrade path `i`'s effect: under its button, as tall as the
	## wrapped text, so the next button can start below it.
	var button := upgrades[i]
	var size := ThemeDB.fallback_font.get_multiline_string_size(
		_battle.actions[i].tooltip_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		button.size.x,
		DESCRIPTION_FONT,
		DESCRIPTION_LINES
	)
	var top := button.position + Vector2(0, button.size.y + WIDE_GAP)
	return Rect2(top, Vector2(button.size.x, size.y))


func _make(option: Button) -> Button:
	var button: Button = _battle._button(Vector2.ZERO, 340, "", _press.bind(option))
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.hide()
	return button


func _press(option: Button) -> void:
	## The hotkey's path: press the wheel option, which does nothing if it is refused.
	if option.visible and not option.disabled:
		_battle.wheel.cancel()
		option.pressed.emit()


func _place() -> void:
	if _battle.portrait:
		var row := 0
		for button: Button in upgrades + [repair, sell]:
			if button.visible:
				var box := TALL_BUTTON
				box.position.y += row * TALL_STEP
				_fit(button, box, 20)
				row += 1
		return
	var shift: Vector2 = _battle.hud.shift()
	_fit(sell, Rect2(WIDE_SELL.position + shift, WIDE_SELL.size), 14)
	_fit(repair, Rect2(WIDE_REPAIR.position + shift, WIDE_REPAIR.size), 14)
	for i in upgrades.size():
		var box := Rect2(WIDE_UPGRADE.position + shift, WIDE_UPGRADE.size)
		if i > 0:
			box.position.y = description_rect(i - 1).end.y + WIDE_GAP
		_fit(upgrades[i], box, 15)


static func _fit(button: Button, box: Rect2, font: int) -> void:
	# The font goes first: a button never gets smaller than the words it holds.
	button.add_theme_font_size_override("font_size", font)
	button.position = box.position
	button.size = box.size

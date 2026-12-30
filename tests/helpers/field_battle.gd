class_name FieldBattle
extends RefCounted

## A battle screen on a plain open field, with ten easy waves, 200 gold and no omens, for
## the suites that check touches, the wheel and the controls on fixed tiles. The field is as
## large as level 1's map, so in landscape the camera shows all of it and a tile's point on
## screen is BoardGeometry.center().

const SCREEN := preload("res://ui/screens/battle_screen.tscn")


## Add it to the tree to start the battle.
static func create() -> BattleScreen:
	var battle: BattleScreen = SCREEN.instantiate()
	battle.map = field()
	battle.waves = Waves1To10.create()
	battle.config = BalanceConfig.new()
	battle.config.starting_gold = 200
	battle.ready.connect(func() -> void: battle.game_state.omens = BattleOmens.new())
	return battle


## Turns the battle to the tall layout with the castle in the middle of the view.
static func stand_up(battle: BattleScreen) -> void:
	battle._layout(true)
	battle.camera.look_at(battle.game_state.shrine.position)
	battle.show_view()


## The test map's gates and shrine on ground of 18x9 tiles.
static func field() -> MapData:
	var map := TestMap.create()
	map.width = 18
	map.height = 9
	return map

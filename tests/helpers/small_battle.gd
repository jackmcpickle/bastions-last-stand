class_name SmallBattle
extends RefCounted

## A battle screen on the 10x10 test board, with ten easy waves and 200 gold. The suites
## for touches, the wheel and the controls beside a small board tap fixed tiles on it. No
## mode of the game uses this board.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")


## Add it to the tree to start the battle.
static func create() -> BattleScreen:
	var battle: BattleScreen = SCREEN.instantiate()
	battle.map = TestMap.create()
	battle.waves = Waves1To10.create()
	battle.config = BalanceConfig.new()
	battle.config.starting_gold = 200
	return battle

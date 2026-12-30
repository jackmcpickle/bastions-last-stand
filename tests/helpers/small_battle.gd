class_name SmallBattle
extends RefCounted

## A battle screen on the 10x10 test board, with ten easy waves, 200 gold and no omens. The suites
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
	battle.ready.connect(func() -> void: battle.game_state.omens = BattleOmens.new())
	return battle

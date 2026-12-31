class_name WaveWarning
extends RefCounted

## Warns before a wave about the enemies that need their own answer: stealth, wall breakers
## and flyers. A kind the level has not sent before is marked as new.

## Enemy trait -> [name, what to do about it]
const THREATS := {
	"stealth": ["Stealth", "Support towers reveal them"],
	"wall_breaker": ["Wall breakers", "Kill them early or upgrade walls"],
	"flying": ["Flyers", "Walls do not stop them"],
}
const LINE := 24
const CORAL := Color("ff897c")


## One entry per threat in `wave`: its trait, the enemy to draw, how many come and whether
## this is the first wave with it.
static func threats(state: GameState, wave: SingleWaveData) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for kind: String in THREATS:
		var count := 0
		var enemy_id := ""
		for spawn in wave.spawns:
			if _has_trait(state, spawn.enemy_id, kind):
				count += spawn.count
				enemy_id = enemy_id if enemy_id else spawn.enemy_id
		if count > 0:
			var fresh := not _seen_before(state, wave.wave_number, kind)
			found.append({"kind": kind, "enemy": enemy_id, "count": count, "fresh": fresh})
	return found


static func title(threat: Dictionary) -> String:
	var caption := "%s x%d" % [THREATS[threat.kind][0], threat.count]
	return "NEW  " + caption if threat.fresh else caption


static func advice(threat: Dictionary) -> String:
	return THREATS[threat.kind][1]


## Under the field guide of a tall screen, where two lines per threat fit
static func draw_tall(battle: BattleScreen) -> void:
	var state := battle.game_state
	var y := 1112
	for threat in threats(state, OmenEffects.wave(state, state.current_wave + 1)):
		battle._text(464, y, title(threat), 19, CORAL if threat.fresh else battle.GOLD)
		battle._text(464, y + 19, advice(threat), 17)
		y += 43


static func _has_trait(state: GameState, enemy_id: String, kind: String) -> bool:
	var data := state.get_enemy_data(enemy_id)
	return data != null and data.special.get(kind, false)


static func _seen_before(state: GameState, wave_number: int, kind: String) -> bool:
	for number in range(1, wave_number):
		for enemy_id in state.wave_data.get_wave(number).get_enemy_types():
			if _has_trait(state, enemy_id, kind):
				return true
	return false

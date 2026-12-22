class_name OmenEffects
extends RefCounted

## Applies the omens of a battle. Each call returns what the battle would have had anyway
## while no omen that matters to it is taken, and none draws from the combat random stream.
## The rules are written out in OmenTable.

const BURST_RADIUS := 1.5
## Percent of its max health a risen enemy has
const RISEN_HP := 50


## Takes one of the cards on offer. Returns false, and changes nothing, for any other id.
static func take(state: GameState, id: String) -> bool:
	if id not in state.omens.offer(state):
		return false
	grant(state, id)
	return true


## Puts an omen in force without an offer. Answers the current round's offer if one is due.
static func grant(state: GameState, id: String) -> void:
	state.omens.add(id, state.current_wave)
	for tower in state.towers:
		tower.join_omen(OmenTable.OMENS[id].power)


## Whether both halves of an omen would still do something in this battle.
static func matters(state: GameState, id: String) -> bool:
	var omen: Dictionary = OmenTable.OMENS[id]
	if omen.has("needs") and not state.kit.allows(omen.needs):
		return false
	var flyers: int = omen.threat.get("flyer_count_pct", 0)
	var ground: int = omen.threat.get("ground_count_pct", 0)
	if flyers == 0 and ground == 0:
		return true
	for number in range(state.current_wave + 1, state.wave_data.get_total_waves() + 1):
		var authored := state.wave_data.get_wave(number)
		var raised := _raised(state, authored, flyers, ground)
		if raised.get_total_enemy_count() > authored.get_total_enemy_count():
			return true
	return false


## The wave as it will spawn. The authored wave is shared by every attempt, so a changed
## one is always a copy.
static func wave(state: GameState, number: int) -> SingleWaveData:
	var authored := state.wave_data.get_wave(number)
	var flyers := state.omens.value("flyer_count_pct")
	var ground := state.omens.value("ground_count_pct")
	if not authored or (flyers == 0 and ground == 0):
		return authored
	return _raised(state, authored, flyers, ground)


## Max health an enemy spawns with in `authored`, or outside any wave when it is null.
static func enemy_hp(state: GameState, data: EnemyData, authored: SingleWaveData) -> int:
	var number := authored.wave_number if authored else 0
	var factor := authored.health_multiplier_for(data) if authored else 1.0
	var hp := state.balance_config.scaled_enemy_hp(
		data, number if number > 0 else state.current_wave, factor
	)
	return BattleTalents.scaled(hp, state.omens.value("enemy_hp_pct"))


## Marks a new enemy, whose max health is already set, with the threats and powers that
## follow it around.
static func on_spawn(state: GameState, enemy: SimEnemy) -> void:
	if state.omens.taken.is_empty():
		return
	var shield := enemy.max_hp * state.omens.value("shield_pct") / 1000
	enemy.shield_hp += shield
	enemy.max_shield_hp += shield
	enemy.leak_pct = state.omens.value("leak_pct")
	enemy.omen_hp_pct = state.omens.value("enemy_hp_pct")
	enemy.execute_pct = state.omens.value("execute_pct")
	enemy.slowed_damage_pct = state.omens.value("slowed_damage_pct")


## Bursts every enemy in `dead` and adds those the bursts kill, which burst in turn. Each
## enemy joins the list once and nothing spawns meanwhile, so the chain always ends.
static func burst(state: GameState, dead: Array[SimEnemy]) -> void:
	var pct := state.omens.value("death_burst_pct")
	if pct <= 0:
		return
	var next := 0
	while next < dead.size():
		var source := dead[next]
		next += 1
		var amount := source.max_hp * pct  # whole health times x1000 share is x1000 damage
		state.blast_triggered.emit(source.grid_pos, BURST_RADIUS)
		for other in Targeting.get_enemies_in_aoe(source.grid_pos, state.enemies, BURST_RADIUS):
			if other.is_dead():
				continue
			other.take_damage(amount)
			state.total_damage_dealt += amount
			if other.is_dead():
				other.talent_kill_seen = true  # No tower killed it
				dead.append(other)


## Counts a slain enemy toward rise_every. Returns true when it rises again, which leaves
## no body for a necromancer.
static func rise(state: GameState, enemy: SimEnemy) -> bool:
	var every := state.omens.value("rise_every")
	if every <= 0:
		return false
	if enemy.is_risen:
		return true
	if enemy.is_boss or enemy.id == "mini":
		return false
	state.omens.fallen += 1
	if state.omens.fallen % every != 0:
		return false
	var risen := state.spawn_enemy_at_position(enemy.id, enemy.grid_pos)
	risen.is_risen = true
	risen.hp = maxi(1, risen.max_hp * RISEN_HP / 100)
	risen.gold_value = 0
	return true


static func _raised(
	state: GameState, authored: SingleWaveData, flyers: int, ground: int
) -> SingleWaveData:
	var copy := authored.duplicate() as SingleWaveData
	var groups: Array[WaveSpawnData] = []
	for group in authored.spawns:
		var raised := group.duplicate() as WaveSpawnData
		var data := state.get_enemy_data(group.enemy_id)
		if data and not data.is_boss:
			var pct := flyers if data.special.get("flying", false) else ground
			raised.unpaid = (group.count * pct + 500) / 1000
			raised.count += raised.unpaid
		groups.append(raised)
	copy.spawns = groups
	var before := authored.get_total_enemy_count()
	copy.spawn_interval_ms = (
		authored.spawn_interval_ms * before / maxi(copy.get_total_enemy_count(), 1)
	)
	return copy

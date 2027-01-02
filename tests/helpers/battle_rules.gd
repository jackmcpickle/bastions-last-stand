class_name BattleRules
extends RefCounted

## Plays a campaign level with a random player and checks, after every tick and every
## purchase, rules that must hold in any battle. The player builds, upgrades, repairs, sells
## and takes omens and talents, also in the middle of a wave, so it reaches states no scripted
## strategy does. Everything follows from the level and the seed, so a failure can be
## replayed with BattleRules.play(level, seed).
##
## The checks keep their own books (what each structure cost, which enemies were killed or
## leaked) instead of asking the code under test.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
## A wave longer than this never ends: an enemy is stuck.
const MAX_WAVE_TICKS := 10000
## A random player rarely survives the first rounds. Half of the battles have a shrine this
## many times stronger, so that the last rounds are checked as well.
const STURDY_SHRINE := 50
## Gold given before every round, for more upgrades than a random player could afford.
const GIFTS: Array[int] = [0, 0, 200, 1000, 4000]
## Chance that the player does something in a tick of a wave.
const ACT_CHANCE := 0.04
## Chance that the player calls the next wave in a tick that allows it.
const CALL_CHANCE := 0.02
## Chance that the break runs, instead of the wave starting without its clock.
const BREAK_CHANCE := 0.5
const ACTIONS_BETWEEN_ROUNDS := 20

var state: GameState
var level: int
var battle_seed: int
## The first broken rule, or empty
var broken := ""
## Counts what happened, so a suite can tell that its battles covered enough.
var seen := {}

var _rng := RandomNumberGenerator.new()
var _tick := 0
var _gift := 0
var _given := 0  # Gold the player started with or was given
var _refunds := 0
var _paid := {}  # structure -> gold spent on building and upgrading it
var _spawned := 0
var _gone := {}  # enemy -> "killed" or "leaked"
var _wave_gold := 0
var _call_gold := 0  # Paid for early calls in this round
var _called_at := 0  # Kill gold of the round when it last called a wave
var _wave_shrine := 0  # Shrine health when the wave started
var _last_shrine := 0
var _last_damage := 0
var _trace := 0


## Plays one battle and returns it, with `broken` set when a rule was.
static func play(p_level: int, p_seed: int) -> BattleRules:
	var battle := BattleRules.new(p_level, p_seed)
	battle.run()
	return battle


func _init(p_level: int, p_seed: int) -> void:
	level = p_level
	battle_seed = p_seed
	_rng.seed = hash([p_level, p_seed])
	var talents: BattleTalents = null
	if _rng.randf() < 0.7:
		var side: String = TalentTable.SIDES[_rng.randi_range(0, 1)]
		talents = CampaignHarness.realistic_talents(side, _rng.randi_range(0, 30), level)
	state = CampaignHarness.new_state(level, p_seed, talents, CampaignHarness.RANDOM_OMENS)
	_gift = GIFTS[_rng.randi_range(0, GIFTS.size() - 1)]
	_given = state.gold
	if _rng.randf() < 0.5:
		state.shrine.max_hp *= STURDY_SHRINE
		state.shrine.hp = state.shrine.max_hp
	_last_shrine = state.shrine.hp
	# Methods, not lambdas: a lambda would keep the battle alive forever.
	state.enemy_spawned.connect(_on_enemy_spawned)
	state.enemy_killed.connect(_on_enemy_killed)
	state.enemy_reached_shrine.connect(_on_enemy_reached_shrine)


func run() -> void:
	var processor := TickProcessor.new(state)
	while state.current_wave < CAMPAIGN.ROUNDS:
		var number := state.current_wave + 1
		_prepare(number)
		if broken or not _play_wave(processor, number):
			return


## A number that depends on everything that happened, to compare two runs of a battle.
func trace() -> int:
	return _trace


func _prepare(number: int) -> void:
	var cards := state.omens.offer(state)
	if not cards.is_empty():
		var card: String = cards[_rng.randi_range(0, cards.size() - 1)]
		_require(not state.start_wave(number), "a wave started before the omen was chosen")
		_require(OmenEffects.take(state, card), "the offered omen %s was refused" % card)
		_require(not OmenEffects.take(state, card), "the omen %s was taken twice" % card)
		_count("omen")
	cards = state.draft.offer(state)
	if not cards.is_empty():
		var talent: String = _pick(cards)
		_require(not state.start_wave(number), "a wave started before the talent was chosen")
		_require(state.draft.take(state, talent), "the offered talent %s was refused" % talent)
		_require(not state.draft.take(state, talent), "the talent %s was learned twice" % talent)
		_count("talent")
	state.gold += _gift
	_given += _gift
	for i in ACTIONS_BETWEEN_ROUNDS:
		_act()
		check()


## Returns whether the battle goes on.
func _play_wave(processor: TickProcessor, number: int) -> bool:
	var earned_before := state.total_gold_earned
	var break_pay := (_wave_gold - _called_at) / 10
	_wave_gold = 0
	_call_gold = 0
	_called_at = 0
	_wave_shrine = state.shrine.hp
	var early := _rng.randf_range(0.0, 40.0)
	if number > 1 and _rng.randf() < BREAK_CHANCE:
		early = 0.0
		_sit_out_break(processor, number, break_pay)
	else:
		_require(state.start_wave(number, early), "wave %d did not start" % number)
	_require(not state.start_wave(number), "a wave started during a wave")
	for tick in MAX_WAVE_TICKS:
		if broken:
			return false
		_tick += 1
		if _rng.randf() < ACT_CHANCE:
			_act()
		if _rng.randf() < CALL_CHANCE:
			_call_early()
		var result := processor.process_tick()
		check()
		if result == TickProcessor.TickResult.GAME_OVER_LOSS:
			_require(state.shrine.hp == 0, "the battle was lost with the shrine standing")
			_count("lost")
			return false
		if result == TickProcessor.TickResult.WAVE_COMPLETE:
			var earned := state.total_gold_earned - earned_before - _call_gold
			_check_wave_income(earned, state.current_wave, early)
			_count("round")
			return not broken
	_require(false, "the wave never ended; still there: %s" % _describe_enemies())
	return false


## Lets the break run for a while, or to its end. The wave then starts by itself after exactly
## 20 seconds and pays nothing; sooner it pays `full` times the share of the break left.
func _sit_out_break(processor: TickProcessor, number: int, full: int) -> void:
	var ticks := RoundBreak.LENGTH_MS / TickProcessor.TICK_MS
	var wait := _rng.randi_range(0, ticks * 2)
	for tick in mini(wait, ticks):
		_require(not state.wave_in_progress, "the break ended after %d ticks" % tick)
		if _rng.randf() < ACT_CHANCE:
			_act()
		processor.process_tick()
		check()
	if wait < ticks:
		var gold := state.gold
		var pay := full * (ticks - wait) / ticks
		_require(RoundBreak.start_next(state), "wave %d did not start" % number)
		_require(state.gold == gold + pay, "a start paid %d, not %d" % [state.gold - gold, pay])
		_call_gold += pay
		_count("early start")
	else:
		_count("break")
	_require(state.wave_in_progress, "the break did not start a wave")
	_require(state.current_wave == number, "the break started another wave")


## The bonuses at the end of a wave: 25% for a perfect wave, 10% for every 5 seconds of an
## early start up to 50%, twice that in a Rush, and at most 50 interest.
func _check_wave_income(earned: int, number: int, early: float) -> void:
	var bonus := earned - _wave_gold
	var percent := mini(int(early / 5.0) * 10, 50)
	if state.wave_data.get_wave(number).is_rush:
		percent *= 2
	if state.shrine.hp == _wave_shrine:
		percent += 25
	var most := _wave_gold * percent / 100 + Economy.INTEREST_CAP
	_require(bonus >= 0 and bonus <= most, "a wave paid %d on top of %d" % [bonus, _wave_gold])


## A call pays a tenth of the gold killed since the last one, sends exactly the next wave
## and never skips a choice of omens.
func _call_early() -> void:
	var number := state.current_wave
	var gold := state.gold
	var waiting := not state.spawn_queue.is_empty()
	var choice_was_due := state.omens.due(state) or state.draft.due(state)
	if not EarlyCall.call_wave(state):
		_require(
			state.gold == gold and state.current_wave == number, "a refused call did something"
		)
		return
	var pay := (_wave_gold - _called_at) / 10
	_require(not waiting, "a wave was called before the last one had entered")
	_require(not choice_was_due, "a call skipped a choice")
	_require(state.gold == gold + pay, "a call paid %d, not %d" % [state.gold - gold, pay])
	_require(state.current_wave == number + 1, "a call did not send the next wave")
	_call_gold += pay
	_called_at = _wave_gold
	_count("call")


# --- The random player


func _act() -> void:
	match _rng.randi_range(0, 9):
		0, 1, 2, 3:
			_build()
		4, 5, 6:
			_upgrade()
		7:
			_repair()
		8:
			_sell()
		9:
			if not state.towers.is_empty():
				var tower: SimTower = _pick(state.towers)
				var priorities: Array = Targeting.Priority.values()
				tower.target_priority = _pick(priorities)


func _build() -> void:
	var keys: Array = state.tower_registry.keys()
	keys.append_array(["wall", "wall", "wall"])
	var key: String = _pick(keys)
	var tile := Vector2i(
		_rng.randi_range(-1, state.map_data.width), _rng.randi_range(-1, state.map_data.height)
	)
	var where := _rng.randf()
	if where < 0.25:  # In the way of wall breakers, where things get hurt
		tile = _pick(state.pathfinding.get_breaker_path(_pick(state.map_data.spawn_points)))
	# Otherwise mostly near the shrine, where defenses matter and roads get sealed.
	elif where < 0.6:
		tile = state.shrine.position + Vector2i(_rng.randi_range(-3, 3), _rng.randi_range(-3, 3))
	var allowed := Purchases.can_build(state, tile, key)
	var gold := state.gold
	var before := _snapshot()
	var built := Purchases.build(state, tile, key)
	_require((built != null) == allowed, "building %s disagreed with can_build" % key)
	var price := Purchases.price(state, key) if built else 0
	_require(state.gold == gold - price, "building %s for %d took %d" % _bill(key, price, gold))
	if built:
		_paid[built] = price
		_count(key)
	else:
		_require(_snapshot() == before, "refusing %s changed something" % key)


func _upgrade() -> void:
	var structure: RefCounted = _pick(state.towers + state.walls)
	if not structure or structure.data.upgrades.is_empty():
		return
	var upgrade: Resource = _pick(structure.data.upgrades)
	var gold := state.gold
	var tier: int = structure.tier
	var before := _snapshot()
	var done: bool
	if structure is SimTower:
		done = state.upgrade_tower(structure, upgrade.id)
	else:
		done = state.upgrade_wall(structure, upgrade.id)
	var price := gold - state.gold
	if not done:
		_require(_snapshot() == before, "refusing %s changed something" % upgrade.id)
		return
	_require(price > 0, "the upgrade to %s was free" % upgrade.id)
	_require(structure.tier == tier + 1, "the upgrade to %s skipped a tier" % upgrade.id)
	_paid[structure] = _paid.get(structure, 0) + price
	_count("tier %d" % structure.tier)


func _repair() -> void:
	var standing: Array = state.towers + state.walls
	var hurt := standing.filter(func(each: RefCounted) -> bool: return each.hp < each.max_hp)
	var structure: RefCounted = _pick(standing if hurt.is_empty() else hurt)
	if not structure:
		return
	var gold := state.gold
	var before := _snapshot()
	var done := Economy.repair(structure, state)
	var price := gold - state.gold
	if done:
		_require(price > 0, "a repair was free")
		_require(price <= structure.total_cost, "a repair cost more than the structure")
		_require(structure.hp == structure.max_hp, "a repair left damage")
		_count("repair")
	else:
		_require(_snapshot() == before, "refusing a repair changed something")


func _sell() -> void:
	var structure: RefCounted = _pick(state.towers + state.walls)
	if not structure:
		return
	var gold := state.gold
	var refund := state.sell(structure)
	_require(state.gold == gold + refund, "selling paid something else than the refund")
	# Mid-wave a cheap wall on its last legs may be worth less than one gold
	var least := 0 if state.wave_in_progress else 1
	_require(refund >= least and refund <= _paid[structure], "sold for %d" % refund)
	_require(state.sell(structure) == 0, "a structure was sold twice")
	_refunds += refund
	_paid.erase(structure)
	_count("sale mid-wave" if state.wave_in_progress else "sale")


func _pick(from: Array) -> Variant:
	return null if from.is_empty() else from[_rng.randi_range(0, from.size() - 1)]


## Everything a purchase could change, to compare before and after.
func _snapshot() -> Array:
	var all := [state.gold, state.total_gold_spent, state.shrine.hp, state.current_wave]
	for structure: RefCounted in state.towers + state.walls:
		all.append_array([structure.position, structure.tier, structure.branch, structure.hp])
		all.append_array([structure.max_hp, structure.total_cost, structure.build_phase_cost])
		all.append(structure.special.hash())
	for enemy in state.enemies:
		all.append_array([enemy.id, enemy.grid_pos, enemy.hp, enemy.shield_hp, enemy.path_index])
	return all


func _bill(key: String, price: int, gold: int) -> Array:
	return [key, price, gold - state.gold]


# --- The rules


func check() -> void:
	_check_gold()
	_check_shrine()
	_check_enemies()
	_check_structures()
	_trace = hash([_trace, _snapshot(), state.total_damage_dealt, _spawned])


func _check_gold() -> void:
	var expected := _given + state.total_gold_earned - state.total_gold_spent + _refunds
	_require(state.gold >= 0, "gold is %d" % state.gold)
	_require(state.gold == expected, "gold is %d instead of %d" % [state.gold, expected])


func _check_shrine() -> void:
	_require(state.shrine.hp >= 0, "the shrine has %d health" % state.shrine.hp)
	_require(state.shrine.hp <= _last_shrine, "the shrine healed")
	_require(state.total_damage_dealt >= _last_damage, "the damage total fell")
	_last_shrine = state.shrine.hp
	_last_damage = state.total_damage_dealt


func _check_enemies() -> void:
	var standing := state.enemies.size()
	_require(
		_spawned == standing + _gone.size(),
		"%d enemies came, %d stand and %d are gone" % [_spawned, standing, _gone.size()]
	)
	_require(
		state.enemies_killed + state.enemies_leaked == _gone.size(), "an enemy was counted twice"
	)
	for enemy in state.enemies:
		var fault := _enemy_fault(enemy)
		if fault:
			_require(false, "%s %s" % [enemy.id, fault])


func _enemy_fault(enemy: SimEnemy) -> String:
	var fault := ""
	var walks := not enemy.is_flying
	var board := Rect2(-1, -1, state.map_data.width + 1, state.map_data.height + 1)
	if _gone.has(enemy):
		fault = "was %s but still stands" % _gone[enemy]
	elif enemy.hp <= 0 or enemy.hp > enemy.max_hp:
		fault = "has %d of %d health" % [enemy.hp, enemy.max_hp]
	elif enemy.shield_hp < 0 or enemy.shield_hp > enemy.max_shield_hp:
		fault = "has a shield of %d of %d" % [enemy.shield_hp, enemy.max_shield_hp]
	elif enemy.slow_amount < 0 or enemy.slow_amount > 1000:
		fault = "is slowed by %d" % enemy.slow_amount
	elif not enemy.grid_pos.is_finite() or not board.has_point(enemy.grid_pos):
		fault = "left the board, at %s" % enemy.grid_pos
	elif not (enemy.path_progress >= 0.0 and enemy.path_progress <= 1.0001):
		fault = "has walked %f of its way" % enemy.path_progress
	elif not enemy.is_flying and not state.map_data.is_ground(enemy.get_current_tile()):
		fault = "walks on open air, at %s" % enemy.grid_pos
	elif walks and state.structure_at(enemy.get_current_tile()):
		fault = "stands inside a structure, at %s" % enemy.grid_pos
	elif walks and enemy.path.is_empty():
		fault = "has no way to the shrine, at %s" % enemy.grid_pos
	return fault


func _check_structures() -> void:
	var tiles := {}
	for structure: RefCounted in state.towers + state.walls:
		var name: String = structure.id if structure is SimTower else "wall"
		var tile: Vector2i = structure.position
		_require(not tiles.has(tile), "two structures share %s" % tile)
		tiles[tile] = true
		_require(state.map_data.can_build_tower(tile), "%s stands on closed ground" % name)
		_require(tile != state.shrine.position, "%s stands on the shrine" % name)
		_require(
			structure.hp > 0 and structure.hp <= structure.max_hp,
			"%s has %d of %d health" % [name, structure.hp, structure.max_hp]
		)
		_require(state.kit.allows(name), "the level does not offer %s" % name)
		_require(
			structure.tier == 1 or state.kit.allows_tier(structure.tier),
			"the level does not offer tier %d" % structure.tier
		)
		_require(
			structure.total_cost == _paid.get(structure),
			"%s is worth %d but cost %s" % [name, structure.total_cost, _paid.get(structure)]
		)
	var blocked := state.pathfinding.get_all_blocked().filter(state.map_data.is_ground)
	_require(
		blocked.size() == tiles.size() and tiles.has_all(blocked),
		"the path map and the structures disagree"
	)


func _on_enemy_spawned(_enemy: SimEnemy) -> void:
	_spawned += 1


func _on_enemy_killed(enemy: SimEnemy, gold: int) -> void:
	_leave(enemy, "killed")
	_require(enemy.is_dead(), "%s was killed with health left" % enemy.id)
	var bounty: int = state.talents.mods("team").get("bounty_pct", 0)
	var most := (enemy.gold_value * (1000 + bounty) + 999) / 1000
	_require(gold >= 0 and gold <= most, "%s paid %d gold" % [enemy.id, gold])
	_wave_gold += gold
	_count("kill")


func _on_enemy_reached_shrine(enemy: SimEnemy, damage: int) -> void:
	_leave(enemy, "leaked")
	_require(not enemy.is_dead(), "a dead %s hurt the shrine" % enemy.id)
	_require(damage > 0, "%s leaked without damage" % enemy.id)
	_count("leak")


func _leave(enemy: SimEnemy, how: String) -> void:
	_require(not _gone.has(enemy), "%s was %s after it was gone" % [enemy.id, how])
	_gone[enemy] = how


func _describe_enemies() -> String:
	var list: Array[String] = []
	for enemy in state.enemies.slice(0, 5):
		list.append("%s at %s" % [enemy.id, enemy.grid_pos])
	return ", ".join(list)


func _count(what: String) -> void:
	seen[what] = seen.get(what, 0) + 1


func _require(holds: bool, rule: String) -> void:
	if not holds and broken == "":
		broken = (
			"level %d, seed %d, round %d, tick %d: %s"
			% [level, battle_seed, state.current_wave, _tick, rule]
		)

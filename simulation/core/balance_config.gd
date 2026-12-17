class_name BalanceConfig
extends RefCounted

## Central balance configuration
## All tunable game parameters in one place for AI optimization

## Per-run scaling. Keep authored stats intact for previews and other runs.
var tower_damage_multiplier: float = 1.0
var enemy_hp_multiplier: float = 1.0
var wave_hp_scaling: bool = false

## ============================================
## ECONOMY
## ============================================
var starting_gold: int = 120
var wall_cost: int = 10
var sell_rate_percent: int = 90  # % of total cost returned when selling
var interest_unlocked: bool = false  # Meta unlock: +5% banked gold / wave

## ============================================
## ARCHER TOWER
## ============================================
var archer_cost: int = 80
var archer_damage: int = 15000  # x1000 fixed-point (15000 = 15 damage)
var archer_attack_speed_ms: int = 800  # milliseconds between attacks
var archer_range: int = 5  # tiles
var archer_upgrade_t2: int = 150
var archer_upgrade_t3: int = 300

## ============================================
## CANNON TOWER
## ============================================
var cannon_cost: int = 120
var cannon_damage: int = 25000
var cannon_attack_speed_ms: int = 1500
var cannon_range: int = 4
var cannon_aoe_radius: int = 1500
var cannon_upgrade_t2: int = 200
var cannon_upgrade_t3: int = 400

## ============================================
## FROST TOWER
## ============================================
var frost_cost: int = 100
var frost_damage: int = 8000
var frost_attack_speed_ms: int = 600
var frost_range: int = 4
var frost_slow: int = 400
var frost_slow_duration_ms: int = 2500
var frost_upgrade_t2: int = 180
var frost_upgrade_t3: int = 350

## ============================================
## LIGHTNING TOWER
## ============================================
var lightning_cost: int = 140
var lightning_damage: int = 12000
var lightning_attack_speed_ms: int = 1200
var lightning_range: int = 5
var lightning_chain_count: int = 4
var lightning_chain_range: float = 2.5
var lightning_upgrade_t2: int = 220
var lightning_upgrade_t3: int = 450

## ============================================
## FLAME TOWER
## ============================================
var flame_cost: int = 90
var flame_damage: int = 6000
var flame_attack_speed_ms: int = 400
var flame_range: int = 3
var flame_burn_dps: int = 10000
var flame_burn_duration_ms: int = 4000
var flame_upgrade_t2: int = 160
var flame_upgrade_t3: int = 320

## ============================================
## ENEMIES
## ============================================
# Grunt
var grunt_hp: int = 60
var grunt_speed: int = 1000  # x1000 tiles/sec (1000 = 1.0 tiles/sec)
var grunt_gold: int = 5

# Runner
var runner_hp: int = 40
var runner_speed: int = 2000  # x1000 tiles/sec (2000 = 2.0 tiles/sec)
var runner_gold: int = 8

# Tank
var tank_hp: int = 300
var tank_speed: int = 600
var tank_armor: int = 300
var tank_gold: int = 25

# Flyer
var flyer_hp: int = 45
var flyer_speed: int = 1200
var flyer_gold: int = 12

# Swarm
var swarm_hp: int = 15
var swarm_speed: int = 1300
var swarm_gold: int = 2

# Stealth
var stealth_hp: int = 50
var stealth_speed: int = 1400
var stealth_gold: int = 15

# Breaker
var breaker_hp: int = 180
var breaker_speed: int = 700
var breaker_armor: int = 200
var breaker_gold: int = 20
var breaker_wall_damage: int = 25

# Boss - Golem
var boss_golem_hp: int = 1500
var boss_golem_speed: int = 400
var boss_golem_armor: int = 400
var boss_golem_gold: int = 100
var boss_golem_regen: int = 5000

## ============================================
## SHRINE
## ============================================
var shrine_hp: int = 100
var enemy_shrine_damage: int = 1  # damage per enemy reaching shrine

## ============================================
## WAVES
## ============================================
var wave_spawn_interval_base_ms: int = 800  # base spawn interval
var wave_spawn_interval_rush_ms: int = 300  # rush wave spawn interval

# Wave enemy counts (waves 1-10)
var wave_1_grunts: int = 5
var wave_2_grunts: int = 8
var wave_3_grunts: int = 10
var wave_4_grunts: int = 12
var wave_5_grunts: int = 15
var wave_6_grunts: int = 12
var wave_6_runners: int = 3
var wave_7_grunts: int = 10
var wave_7_runners: int = 6
var wave_8_runners: int = 25  # Rush wave
var wave_9_grunts: int = 15
var wave_9_runners: int = 8
var wave_10_grunts: int = 18
var wave_10_runners: int = 10

## ============================================
## METHODS
## ============================================


func scaled_enemy_hp(data: EnemyData, wave_number: int, round_multiplier := 1.0) -> int:
	var factor := enemy_hp_multiplier * round_multiplier
	if wave_hp_scaling and wave_number > 0:
		if data.is_boss:
			factor *= wave_number / 10.0
		elif wave_number >= 21:
			factor *= 2.5
		elif wave_number >= 11:
			factor *= 1.5
	return maxi(1, roundi(data.hp * factor))


func to_dict() -> Dictionary:
	## Every setting declared in this script, by field name, in declaration order
	var settings := {}
	for name in _setting_names():
		settings[name] = get(name)
	return settings


func from_dict(d: Dictionary) -> void:
	## Sets every setting `d` names and leaves the rest. JSON loads whole numbers as
	## floats, so each value takes its setting's type.
	for name in _setting_names():
		if d.has(name):
			set(name, type_convert(d[name], typeof(get(name))))


func save_to_file(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_dict(), "  "))
	file.close()
	return OK


func load_from_file(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return FileAccess.get_open_error()
	var json_str := file.get_as_text()
	file.close()

	var json := JSON.new()
	var err := json.parse(json_str)
	if err != OK:
		return err

	from_dict(json.data)
	return OK


## Get parameter bounds for AI optimization
static func get_parameter_bounds() -> Dictionary:
	return {
		# Economy
		"starting_gold": {"min": 50, "max": 300, "step": 10},
		"wall_cost": {"min": 5, "max": 30, "step": 5},
		"sell_rate_percent": {"min": 50, "max": 100, "step": 5},
		# Archer
		"archer_cost": {"min": 40, "max": 150, "step": 10},
		"archer_damage": {"min": 5000, "max": 50000, "step": 1000},
		"archer_attack_speed_ms": {"min": 200, "max": 2000, "step": 100},
		"archer_range": {"min": 3, "max": 10, "step": 1},
		"archer_upgrade_t2": {"min": 80, "max": 300, "step": 10},
		"archer_upgrade_t3": {"min": 150, "max": 500, "step": 25},
		# Cannon
		"cannon_cost": {"min": 60, "max": 200, "step": 10},
		"cannon_damage": {"min": 15000, "max": 60000, "step": 1000},
		"cannon_attack_speed_ms": {"min": 800, "max": 3000, "step": 100},
		"cannon_range": {"min": 2, "max": 6, "step": 1},
		"cannon_aoe_radius": {"min": 500, "max": 3000, "step": 100},
		"cannon_upgrade_t2": {"min": 100, "max": 400, "step": 20},
		"cannon_upgrade_t3": {"min": 200, "max": 600, "step": 25},
		# Frost
		"frost_cost": {"min": 50, "max": 180, "step": 10},
		"frost_damage": {"min": 3000, "max": 20000, "step": 1000},
		"frost_attack_speed_ms": {"min": 300, "max": 1500, "step": 100},
		"frost_range": {"min": 2, "max": 7, "step": 1},
		"frost_slow": {"min": 100, "max": 700, "step": 50},
		"frost_slow_duration_ms": {"min": 1000, "max": 5000, "step": 250},
		"frost_upgrade_t2": {"min": 90, "max": 350, "step": 15},
		"frost_upgrade_t3": {"min": 175, "max": 550, "step": 25},
		# Lightning
		"lightning_cost": {"min": 80, "max": 250, "step": 10},
		"lightning_damage": {"min": 5000, "max": 30000, "step": 1000},
		"lightning_attack_speed_ms": {"min": 600, "max": 2500, "step": 100},
		"lightning_range": {"min": 3, "max": 8, "step": 1},
		"lightning_chain_count": {"min": 1, "max": 8, "step": 1},
		"lightning_chain_range": {"min": 1.0, "max": 5.0, "step": 0.5},
		"lightning_upgrade_t2": {"min": 110, "max": 400, "step": 20},
		"lightning_upgrade_t3": {"min": 225, "max": 650, "step": 25},
		# Flame
		"flame_cost": {"min": 50, "max": 160, "step": 10},
		"flame_damage": {"min": 2000, "max": 15000, "step": 1000},
		"flame_attack_speed_ms": {"min": 200, "max": 1000, "step": 50},
		"flame_range": {"min": 2, "max": 5, "step": 1},
		"flame_burn_dps": {"min": 3000, "max": 25000, "step": 1000},
		"flame_burn_duration_ms": {"min": 1000, "max": 8000, "step": 500},
		"flame_upgrade_t2": {"min": 80, "max": 320, "step": 20},
		"flame_upgrade_t3": {"min": 160, "max": 500, "step": 25},
		# Grunt
		"grunt_hp": {"min": 20, "max": 150, "step": 5},
		"grunt_speed": {"min": 500, "max": 2000, "step": 100},
		"grunt_gold": {"min": 2, "max": 15, "step": 1},
		# Runner
		"runner_hp": {"min": 15, "max": 100, "step": 5},
		"runner_speed": {"min": 1000, "max": 3000, "step": 100},
		"runner_gold": {"min": 3, "max": 20, "step": 1},
		# Tank
		"tank_hp": {"min": 150, "max": 600, "step": 25},
		"tank_speed": {"min": 300, "max": 1000, "step": 50},
		"tank_armor": {"min": 100, "max": 500, "step": 25},
		"tank_gold": {"min": 10, "max": 50, "step": 5},
		# Flyer
		"flyer_hp": {"min": 20, "max": 100, "step": 5},
		"flyer_speed": {"min": 800, "max": 2000, "step": 100},
		"flyer_gold": {"min": 5, "max": 25, "step": 1},
		# Swarm
		"swarm_hp": {"min": 5, "max": 40, "step": 5},
		"swarm_speed": {"min": 800, "max": 2000, "step": 100},
		"swarm_gold": {"min": 1, "max": 8, "step": 1},
		# Stealth
		"stealth_hp": {"min": 25, "max": 100, "step": 5},
		"stealth_speed": {"min": 1000, "max": 2200, "step": 100},
		"stealth_gold": {"min": 8, "max": 30, "step": 1},
		# Breaker
		"breaker_hp": {"min": 100, "max": 350, "step": 25},
		"breaker_speed": {"min": 400, "max": 1200, "step": 50},
		"breaker_armor": {"min": 100, "max": 400, "step": 25},
		"breaker_gold": {"min": 10, "max": 40, "step": 5},
		"breaker_wall_damage": {"min": 10, "max": 50, "step": 5},
		# Boss Golem
		"boss_golem_hp": {"min": 800, "max": 3000, "step": 100},
		"boss_golem_speed": {"min": 200, "max": 700, "step": 50},
		"boss_golem_armor": {"min": 200, "max": 600, "step": 50},
		"boss_golem_gold": {"min": 50, "max": 200, "step": 10},
		"boss_golem_regen": {"min": 2000, "max": 10000, "step": 500},
		# Shrine
		"shrine_hp": {"min": 50, "max": 200, "step": 10},
		"enemy_shrine_damage": {"min": 1, "max": 5, "step": 1},
		# Waves
		"wave_spawn_interval_base_ms": {"min": 400, "max": 1500, "step": 100},
		"wave_spawn_interval_rush_ms": {"min": 100, "max": 500, "step": 50},
	}


static func _setting_names() -> Array[String]:
	var names: Array[String] = []
	for property in (BalanceConfig as Script).get_script_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names.append(property.name)
	return names

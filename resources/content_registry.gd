class_name ContentRegistry
extends RefCounted

## The towers, wall and enemies that every battle and simulation registers.

const TOWERS: Array[String] = ["archer", "cannon", "frost", "lightning", "flame", "support"]
const ENEMIES: Array[String] = [
	"grunt",
	"runner",
	"tank",
	"flyer",
	"swarm",
	"stealth",
	"breaker",
	"siege_golem",
	"battering_ram",
	"healer",
	"shielded",
	"splitter",
	"regen",
	"mini",
	"boss_golem",
	"swarm_queen",
	"frost_wyrm",
	"phase_phantom",
	"necromancer",
	"iron_colossus"
]


static func towers() -> Array[TowerData]:
	var result: Array[TowerData] = []
	for id in TOWERS:
		result.append(load("res://resources/towers/%s_tower.tres" % id))
	return result


static func enemies() -> Array[EnemyData]:
	var result: Array[EnemyData] = []
	for id in ENEMIES:
		result.append(load("res://resources/enemies/%s.tres" % id))
	return result


static func wall() -> WallData:
	return load("res://resources/walls/basic_wall.tres")


static func register(state: GameState) -> void:
	for data in towers():
		state.register_tower_data(data)
	state.register_wall_data(wall())
	for data in enemies():
		state.register_enemy_data(data)

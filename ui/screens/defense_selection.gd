class_name DefenseSelection
extends RefCounted


static func create(target: RefCounted) -> PanelData:
	if target is SimTower:
		return Tower.new(target)
	if target is SimWall:
		return Wall.new(target)
	return null


static func stats(tower: SimTower) -> String:
	if tower.damage == 0:
		return "\nAura range  %d" % tower.range_tiles
	return "\nDirect DPS  %.1f     Range  %d" % [tower.get_dps(), tower.range_tiles]


@abstract class PanelData:
	@abstract func target() -> RefCounted

	func title() -> String:
		var structure := target()
		return "%s  •  Tier %d" % [structure.data.id.capitalize(), structure.tier]

	func sellable_tower(_state: GameState) -> SimTower:
		return null

	func tooltip(option: Resource, _state: GameState) -> String:
		return option.description

	@abstract func status() -> String

	@abstract func upgrade(state: GameState, id: String) -> bool


class Tower:
	extends PanelData
	var tower: SimTower

	func _init(value: SimTower) -> void:
		tower = value

	func target() -> RefCounted:
		return tower

	func status() -> String:
		return (
			"Range %d    Kills %d    DPS %.1f" % [tower.range_tiles, tower.kills, tower.get_dps()]
		)

	func upgrade(state: GameState, id: String) -> bool:
		return state.upgrade_tower(tower, id)

	func sellable_tower(state: GameState) -> SimTower:
		return null if state.wave_in_progress else tower

	func tooltip(option: Resource, state: GameState) -> String:
		var preview := SimTower.new()
		preview.initialize(tower.data, tower.position, state.balance_config.tower_damage_multiplier)
		preview.damage = tower.damage
		preview.range_tiles = tower.range_tiles
		preview.attack_speed_ms = tower.attack_speed_ms
		preview.apply_upgrade(option)
		return option.description + DefenseSelection.stats(preview)


class Wall:
	extends PanelData
	var wall: SimWall

	func _init(value: SimWall) -> void:
		wall = value

	func target() -> RefCounted:
		return wall

	func status() -> String:
		return "HP   %d / %d" % [wall.hp, wall.max_hp]

	func upgrade(state: GameState, id: String) -> bool:
		return state.upgrade_wall(wall, id)

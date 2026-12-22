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

	func can_sell(state: GameState) -> bool:
		return Purchases.can_sell(state)

	func sell(state: GameState) -> int:
		return state.sell(target())

	func sell_value(state: GameState) -> int:
		return Economy.get_sell_value(target(), state.balance_config.sell_rate_percent)

	func tooltip(option: Resource, _state: GameState) -> String:
		return option.description

	@abstract func status() -> String

	@abstract func upgrade(state: GameState, id: String) -> bool


class Tower:
	extends PanelData
	var _tower: SimTower

	func _init(value: SimTower) -> void:
		_tower = value

	func target() -> RefCounted:
		return _tower

	func status() -> String:
		return (
			"HP %d / %d    Kills %d    DPS %.1f"
			% [_tower.hp, _tower.max_hp, _tower.kills, _tower.get_dps()]
		)

	func upgrade(state: GameState, id: String) -> bool:
		return state.upgrade_tower(_tower, id)

	func tooltip(option: Resource, state: GameState) -> String:
		var preview := SimTower.new()
		preview.initialize(
			_tower.data,
			_tower.position,
			state.balance_config.tower_damage_multiplier,
			state.talents
		)
		preview.damage = _tower.damage
		preview.range_tiles = _tower.range_tiles
		preview.attack_speed_ms = _tower.attack_speed_ms
		preview.apply_upgrade(option)
		return option.description + DefenseSelection.stats(preview) + "     Full repair"


class Wall:
	extends PanelData
	var _wall: SimWall

	func _init(value: SimWall) -> void:
		_wall = value

	func target() -> RefCounted:
		return _wall

	func status() -> String:
		return "HP   %d / %d" % [_wall.hp, _wall.max_hp]

	func upgrade(state: GameState, id: String) -> bool:
		return state.upgrade_wall(_wall, id)

	func tooltip(option: Resource, _state: GameState) -> String:
		return option.description + "\nRestores full HP."

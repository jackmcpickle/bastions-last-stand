class_name BattleSnapshot
extends RefCounted

## A battle as plain data, taken at any moment, enemies in mid-stride included. Restored into
## a state set up for the same level, it goes on exactly as it would have.
##
## Every script variable of the battle's parts is copied by itself, so a new one is never
## forgotten. Only what points to another object is written out here, as an id or an index.
## Variables that still have their first value are left out, and a saved one that this version
## does not know, or knows as another type, is skipped.

## Raise it when old snapshots would be misread. They are then refused.
const FORMAT := 1
## Parts of GameState that hold a battle's numbers themselves
const PARTS: Array[String] = ["shrine", "talents", "omens", "draft"]
const LISTS: Array[String] = ["towers", "walls", "enemies", "ground_effects"]

static var _names := {}  # script path -> names of its variables
static var _blanks := {}  # script path -> an object nothing has happened to


static func take(state: GameState) -> Dictionary:
	var saved := {
		"format": FORMAT,
		"map": state.map_data.id,
		"state": _pack(state, LISTS),
		"rng": state.rng.remember(),
		"siege": state.pathfinding.remember_sieges(),
	}
	for part in PARTS:
		saved[part] = _pack(state.get(part))
	for structure: RefCounted in state.towers + state.walls:
		var row := _pack(structure)
		row.id = structure.data.id
		row.upgrades = structure._upgrades.map(func(data: Resource) -> String: return data.id)
		saved.get_or_add("towers" if structure is SimTower else "walls", []).append(row)
	for enemy in state.enemies:
		var row := _pack(enemy)
		row.id = enemy.id
		row.burned_by = state.towers.find(enemy.burn_source)
		saved.get_or_add("enemies", []).append(row)
	for effect: SimGroundEffect in state.ground_effects:
		saved.get_or_add("ground_effects", []).append(_pack(effect))
	return saved


## Puts a snapshot into `state`, which must be set up for the same level and untouched.
## Returns false, and changes nothing, when it does not fit this level or this version.
static func restore(state: GameState, saved: Dictionary) -> bool:
	if saved.get("format") != FORMAT or saved.get("map") != state.map_data.id:
		return false
	var lists := {"towers": [], "walls": [], "enemies": [], "ground_effects": []}
	for kind: String in lists:
		for row: Dictionary in saved.get(kind, []):
			var made := _make(state, kind, row, lists.towers)
			if not made:
				return false
			lists[kind].append(made)
	_unpack(state, saved.state)
	for part in PARTS:
		_unpack(state.get(part), saved[part])
	for kind: String in lists:
		state.get(kind).assign(lists[kind])
	for structure: RefCounted in state.towers + state.walls:
		state.pathfinding.set_blocked(structure.position, true)
	state.pathfinding.recall_sieges(saved.siege)
	state.rng.recall(saved.rng)
	return true


static func _make(state: GameState, kind: String, row: Dictionary, towers: Array) -> RefCounted:
	if kind == "ground_effects":
		return _unpack(SimGroundEffect.new(), row)
	if kind == "enemies":
		var enemy := SimEnemy.new()
		enemy.data = state.get_enemy_data(row.id)
		if not enemy.data:
			return null
		_unpack(enemy, row)
		enemy.burn_source = towers[row.burned_by] if row.burned_by >= 0 else null
		return enemy
	var structure: RefCounted = SimTower.new() if kind == "towers" else SimWall.new()
	structure.data = state.get_tower_data(row.id) if kind == "towers" else state.wall_data
	if not structure.data:
		return null
	for id: String in row.upgrades:
		var bought: Array = structure.data.upgrades.filter(
			func(data: Resource) -> bool: return data.id == id
		)
		if bought.is_empty():
			return null
		structure._upgrades.append(bought[0])
	_unpack(structure, row)
	return structure if state.map_data.is_ground(structure.position) else null


static func _pack(object: RefCounted, leave_out: Array[String] = []) -> Dictionary:
	var row := {}
	var blank := _blank(object)
	for name in _variables(object):
		var value: Variant = object.get(name)
		if name in leave_out or _holds_objects(value) or value == blank.get(name):
			continue
		row[name] = value.duplicate(true) if value is Array or value is Dictionary else value
	return row


static func _unpack(object: RefCounted, row: Dictionary) -> RefCounted:
	for name in _variables(object):
		var now: Variant = object.get(name)
		if _holds_objects(now):
			continue
		var value: Variant = row.get(name, _blank(object).get(name))
		if typeof(value) != typeof(now):
			continue
		if value is Array:
			now.clear()
			now.assign(value.duplicate(true))
		else:
			object.set(name, value.duplicate(true) if value is Dictionary else value)
	return object


## Objects and lists or tables of them are not plain data.
static func _holds_objects(value: Variant) -> bool:
	if value is Object:
		return true
	if value is Array:
		return value.is_typed() and value.get_typed_builtin() == TYPE_OBJECT
	return value is Dictionary and not value.is_empty() and value.values()[0] is Object


static func _variables(object: RefCounted) -> Array[String]:
	var path: String = object.get_script().resource_path
	if not _names.has(path):
		var names: Array[String] = []
		for property: Dictionary in object.get_script().get_script_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				names.append(property.name)
		_names[path] = names
	return _names[path]


static func _blank(object: RefCounted) -> RefCounted:
	var path: String = object.get_script().resource_path
	if not _blanks.has(path):
		_blanks[path] = object.get_script().new()
	return _blanks[path]

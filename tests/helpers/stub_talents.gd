class_name StubTalents
extends BattleTalents

## Talents with hand-written modifiers for one target, for stats and sizes the talent
## table does not ship. Every other target gets no modifiers.

var fixed := {}


func _init(target: String, target_mods: Dictionary, p_side := "light") -> void:
	side = p_side
	fixed[target] = target_mods


func mods(target: String) -> Dictionary:
	return fixed.get(target, {})

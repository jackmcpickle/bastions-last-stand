class_name AffinityText
extends RefCounted

## Plain words for how much Light and Dark affinity damage an enemy takes.
## A normal multiplier (1000) gets no line, so a neutral enemy adds nothing.


static func lines(light_taken: int, dark_taken: int) -> PackedStringArray:
	var result := PackedStringArray()
	for pair: Array in [["Light", light_taken], ["Dark", dark_taken]]:
		var line := _line(pair[0], pair[1])
		if line:
			result.append(line)
	return result


static func for_enemy(data: EnemyData) -> PackedStringArray:
	return lines(data.light_taken, data.dark_taken)


static func _line(kind: String, taken: int) -> String:
	## taken is x1000: 1300 reads "Weak to Light (+30%)", 800 "Resists Light (-20%)"
	if taken <= 0:
		return "Immune to %s" % kind
	var percent := (taken - 1000) / 10
	if percent > 0:
		return "Weak to %s (+%d%%)" % [kind, percent]
	if percent < 0:
		return "Resists %s (%d%%)" % [kind, percent]
	return ""

class_name OmenText
extends RefCounted

## Player-facing omen wording. Every number is read from OmenTable, so the text cannot
## drift from what an omen does in battle.

## stat -> [phrase, unit]. "{v}" is the amount. "pct" is a percent stored x1000, "times"
## the multiple a bonus stored x1000 makes and "count" a plain number.
const PHRASES := {
	"chain_add": ["Lightning chains to {v} more targets", "count"],
	"damage_pct": ["Towers deal {v}% more damage", "pct"],
	"death_burst_pct": ["The slain explode for {v}% of their health", "pct"],
	"haste_pct": ["Towers attack {v}% faster", "pct"],
	"execute_pct": ["Enemies at {v}% health or less die at once", "pct"],
	"slowed_damage_pct": ["Slowed enemies take {v}% more damage", "pct"],
	"flyer_count_pct": ["{v}% more flying enemies, closer together", "pct"],
	"ground_count_pct": ["{v}% more ground enemies, closer together", "pct"],
	"leak_pct": ["Leaks hurt the shrine {v} as much", "times"],
	"enemy_hp_pct": ["Enemies have {v}% more health", "pct"],
	"shield_pct": ["Enemies arrive with a shield worth {v}% of their health", "pct"],
	"rise_every": ["Every {v}th slain enemy rises again at half health", "count"],
}


static func title(id: String) -> String:
	return OmenTable.OMENS[id].name


static func power(id: String) -> String:
	return _describe(OmenTable.OMENS[id].power)


static func threat(id: String) -> String:
	return _describe(OmenTable.OMENS[id].threat)


static func _describe(stats: Dictionary) -> String:
	var parts: Array[String] = []
	for stat: String in stats:
		var amount := str(stats[stat])
		match PHRASES[stat][1]:
			"pct":
				amount = str(stats[stat] / 10)
			"times":
				amount = "twice" if stats[stat] == 1000 else "%d times" % (1 + stats[stat] / 1000)
		parts.append(PHRASES[stat][0].replace("{v}", amount))
	return ". ".join(parts)

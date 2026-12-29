class_name TalentText
extends RefCounted

## Player-facing talent wording. Every number is read from TalentTable through Talents,
## so the text cannot drift from what a rank does in battle.

const SIDE_NAMES := {"light": "Light", "dark": "Dark"}
## stat -> [phrase, unit]. "{v}" is the amount and "{side}" the side's damage kind.
## Units: "pct" is a signed percent stored x1000, "share" the same without a sign,
## "flat" a signed whole number and "milli" a signed number stored x1000.
const PHRASES := {
	"affinity_pct": ["{v} bonus {side} damage", "pct"],
	"damage_pct": ["{v} damage", "pct"],
	"hp_pct": ["{v} health", "pct"],
	"bounty_pct": ["{v} gold from kills", "pct"],
	"shrine_hp_pct": ["{v} shrine health", "pct"],
	"upgrade_cost_pct": ["{v} upgrade prices", "pct"],
	"high_health_damage_pct": ["{v} damage to enemies above 80% health", "pct"],
	"kill_haste_pct": ["{v} attack speed for a short time after a kill", "pct"],
	"ramp_haste_pct": ["{v} attack speed while it keeps firing", "pct"],
	"secondary_hit_damage_pct": ["{v} damage on splash and chain hits after the first", "pct"],
	"kill_charge_pct": ["{v} damage on the next hit after a kill", "pct"],
	"status_spread_pct": ["{v} of a dying enemy's slows and burns pass to a neighbour", "share"],
	"death_burst_pct": ["{v} of a killed enemy's max health hits enemies around it", "share"],
	"special_pct:slow_duration_ms": ["{v} slow duration", "pct"],
	"special_pct:tar_slow": ["{v} tar slow strength", "pct"],
	"special_pct:aura_damage_buff": ["{v} aura damage boost", "pct"],
	"special_pct:stun_on_hit_ms": ["{v} stun duration", "pct"],
	"special_pct:burn_dps": ["{v} burn damage", "pct"],
	"special_add:self_repair": ["{v} health repaired per second", "flat"],
	"special_add:armor_pen": ["{v} armor ignored", "pct"],
	"special_add:crit_chance": ["{v} critical hit chance", "pct"],
	"special_add:slow_damage_amp": ["{v} damage to slowed enemies", "pct"],
	"special_add:mark_damage_amp": ["{v} damage taken by marked enemies", "pct"],
	"special_add:stun_chance": ["{v} chance to stun", "pct"],
	"special_add:burn_dps": ["{v} burn damage per second", "milli"],
}


## What a talent does at `rank`, for example "Censer: +10% slow duration; Bulwarks: +5%
## tar slow strength". Defenses go by their side's short names, and those that get the
## same amount share a clause. Team rules name none. Returns "" for rank 0 and below or an
## unknown talent.
static func describe(talent_id: String, rank: int) -> String:
	if rank < 1 or not TalentTable.TALENTS.has(talent_id):
		return ""
	var side: String = SIDE_NAMES.get(Talents.side_of(talent_id), "")
	var clauses: Array[String] = []
	for effect: Dictionary in TalentTable.TALENTS[talent_id].effects:
		var entry: Array = PHRASES.get(effect.stat, ["{v} " + effect.stat, "pct"])
		var groups := _groups(talent_id, rank, effect)
		var first := true
		for value: int in groups:
			var amount := amount_text(value, entry[1])
			# Later groups of one effect repeat only the amount
			var said: String = amount
			if first:
				said = entry[0].replace("{v}", amount).replace("{side}", side)
			first = false
			var who := list_text(groups[value])
			clauses.append(said if who == "" else "%s: %s" % [who, said])
	return "; ".join(clauses)


## "+10%", "-2.5%", "4%" (share), "+3" (flat) or "+1.5" (milli).
static func amount_text(value: int, unit: String) -> String:
	var mark := "+" if value > 0 else "-"
	var size := absi(value)
	match unit:
		"flat":
			return mark + str(size)
		"milli":
			return mark + _decimal(size, 1000, 3)
		"share":
			return _decimal(size, 10, 1) + "%"
	return mark + _decimal(size, 10, 1) + "%"


## "Cannon", "Cannon and Coil" or "Ballista, Cannon and Coil".
static func list_text(names: Array) -> String:
	if names.size() < 2:
		return "".join(names)
	return "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]]


## "1 point" or "3 points".
static func points(count: int) -> String:
	return "%d point%s" % [count, "" if count == 1 else "s"]


## Why a talent's first rank is shut, or "" when it is open.
static func locked(talent_id: String, lock: TalentTree.Lock) -> String:
	match lock:
		TalentTree.Lock.PREVIOUS:
			return "Take %s first" % TalentTable.TALENTS[TalentTree.previous(talent_id)].name
		TalentTree.Lock.DEFENSE:
			var side := Talents.side_of(talent_id)
			var defense := DefenseSkin.short_title(TalentTree.defense(talent_id), side)
			return "Reach level %d to unlock %s" % [TalentTree.level_for(talent_id), defense]
	return ""


## The results line after a campaign win, or "" when no points were gained.
static func points_gained(count: int) -> String:
	if count <= 0:
		return ""
	return "+%d talent point%s" % [count, "" if count == 1 else "s"]


# value -> the display names of the targets that get it, in table order. The value comes
# from Talents.modifiers_for, the same sum a battle reads. "team" has no name.
static func _groups(talent_id: String, rank: int, effect: Dictionary) -> Dictionary:
	var groups := {}
	for target: String in effect.towers:
		var mods := Talents.modifiers_for(target, {talent_id: rank})
		var value: int = mods.get(effect.stat, 0)
		if value == 0:
			continue
		if not groups.has(value):
			groups[value] = []
		if target != "team":
			groups[value].append(DefenseSkin.short_title(target, Talents.side_of(talent_id)))
	return groups


static func _decimal(size: int, scale: int, digits: int) -> String:
	if size % scale == 0:
		return str(size / scale)
	return ("%d.%s" % [size / scale, str(size % scale).pad_zeros(digits)]).rstrip("0")

class_name TalentTable
extends RefCounted

## Talent data. The player picks one side for good, then spends points in its two schools.
##
## A talent is a team rule with a weight per tower in x1000 fixed point. A tower that is
## missing from the weights gets nothing. The value for a tower is
## per_rank * rank * weight / 1000, in integers. Percent stats are x1000 (100 = 10%).
## Targets are shipped tower ids, "wall" for walls and "team" for bounty, shrine and costs.
##
## BattleTalents carries a side and its ranks into a battle. Stats without a handler there
## are listed in STATS below and do nothing yet. How the caveats of the wired stats work:
## - Beam towers hit every tick and skip the damage roll, so on Arc Pylon and Disruptor an
##   added stun_chance, freeze_chance or crit_chance is left out. Added armor_pen applies.
## - mark_damage_amp is read only on Support towers with mark_enemies (the Tech Relay
##   branch), so Night Terrors adds it only there.
## - Support does not attack. Its affinity_pct goes to the towers inside its aura, on top
##   of their own.

const SIDES: Array[String] = ["light", "dark"]

# school -> side
const SCHOOLS: Dictionary = {
	"purity": "light",
	"righteousness": "light",
	"nightmare": "dark",
	"infernal": "dark",
}

# COSTS[rank - 1] is the talent point cost of buying that rank.
const COSTS: Array[int] = [1, 2, 3, 4, 5]

# The closed stat vocabulary. "special_pct:<key>" scales and "special_add:<key>" adds to a
# key that combat already reads from a tower's or wall's special dictionary. Plain names
# down to upgrade_cost_pct are read in battle; the ones after it have no handler yet.
const STATS: Array[String] = [
	"affinity_pct",  # extra damage of the side's affinity
	"damage_pct",  # extra damage of the tower's own type
	"hp_pct",  # max health of the tower or wall
	"bounty_pct",  # gold per kill
	"shrine_hp_pct",  # shrine max health
	"upgrade_cost_pct",  # tower and wall upgrade prices
	"high_health_damage_pct",  # extra damage to enemies above 80% health
	"kill_haste_pct",  # attack speed for a short time after a kill
	"ramp_haste_pct",  # attack speed gained while the tower keeps firing
	"secondary_hit_damage_pct",  # extra damage on splash and chain hits after the first
	"kill_charge_pct",  # extra damage on the next hit after a kill
	"status_spread_pct",  # share of a dying enemy's slows and burns passed to a neighbour
	"death_burst_pct",  # share of a killed enemy's max health dealt to those around it
	"special_pct:slow_duration_ms",
	"special_pct:tar_slow",
	"special_pct:aura_damage_buff",
	"special_pct:stun_on_hit_ms",
	"special_pct:burn_dps",
	"special_add:self_repair",
	"special_add:armor_pen",
	"special_add:crit_chance",
	"special_add:slow_damage_amp",
	"special_add:mark_damage_amp",
	"special_add:stun_chance",
	"special_add:burn_dps",
]

const TALENTS: Dictionary = {
	# Purity (light): hold the line.
	"purity_radiance":
	{
		"name": "Radiance",
		"school": "purity",
		"effects":
		[
			{
				"stat": "affinity_pct",
				"per_rank": 100,
				"towers":
				{
					"frost": 1000,
					"support": 1000,
					"archer": 500,
					"cannon": 500,
					"flame": 500,
					"lightning": 500,
				},
			},
		],
	},
	"purity_hallowed_stone":
	{
		"name": "Hallowed Stone",
		"school": "purity",
		"effects": [{"stat": "hp_pct", "per_rank": 100, "towers": {"wall": 1000}}],
	},
	"purity_lightwells_grace":
	{
		"name": "Lightwell's Grace",
		"school": "purity",
		"team_only": true,
		"effects": [{"stat": "shrine_hp_pct", "per_rank": 100, "towers": {"team": 1000}}],
	},
	"purity_clarity":
	{
		"name": "Clarity",
		"school": "purity",
		"effects":
		[
			{"stat": "special_pct:slow_duration_ms", "per_rank": 100, "towers": {"frost": 1000}},
			# Tar slows have no duration to extend, so the tar wall slows harder instead.
			{"stat": "special_pct:tar_slow", "per_rank": 100, "towers": {"wall": 500}},
		],
	},
	"purity_benediction":
	{
		"name": "Benediction",
		"school": "purity",
		"effects":
		[
			{"stat": "special_pct:aura_damage_buff", "per_rank": 100, "towers": {"support": 1000}},
			# Health per second. Shipped repair rates are 5 and 10, too small to scale.
			{"stat": "special_add:self_repair", "per_rank": 1, "towers": {"wall": 1000}},
		],
	},
	"purity_cleansing":
	{
		"name": "Cleansing",
		"school": "purity",
		"effects":
		[
			{
				"stat": "special_add:armor_pen",
				"per_rank": 100,
				"towers": {"archer": 1000, "lightning": 1000},
			},
		],
	},
	# Righteousness (light): smite.
	"righteousness_smite":
	{
		"name": "Smite",
		"school": "righteousness",
		"effects":
		[
			{
				"stat": "affinity_pct",
				"per_rank": 100,
				"towers":
				{"cannon": 1000, "lightning": 1000, "archer": 500, "flame": 500, "frost": 500},
			},
		],
	},
	"righteousness_judgment":
	{
		"name": "Judgment",
		"school": "righteousness",
		"effects":
		[
			{
				"stat": "high_health_damage_pct",
				"per_rank": 100,
				"towers": {"archer": 1000, "cannon": 1000},
			},
		],
	},
	"righteousness_zeal":
	{
		"name": "Zeal",
		"school": "righteousness",
		"effects":
		[{"stat": "kill_haste_pct", "per_rank": 100, "towers": {"archer": 1000, "flame": 1000}}],
	},
	"righteousness_conviction":
	{
		"name": "Conviction",
		"school": "righteousness",
		"effects":
		[
			{
				"stat": "special_add:crit_chance",
				"per_rank": 100,
				# Half weight: Marksman already crits half the time and must stay under 100%.
				"towers": {"archer": 500, "lightning": 1000},
			},
		],
	},
	"righteousness_verdict":
	{
		"name": "Verdict",
		"school": "righteousness",
		"effects":
		[
			{
				"stat": "secondary_hit_damage_pct",
				"per_rank": 100,
				"towers": {"cannon": 1000, "lightning": 1000},
			},
		],
	},
	"righteousness_tithe":
	{
		"name": "Tithe",
		"school": "righteousness",
		"team_only": true,
		"effects": [{"stat": "bounty_pct", "per_rank": 100, "towers": {"team": 1000}}],
	},
	# Nightmare (dark): fear and weaken.
	"nightmare_dread":
	{
		"name": "Dread",
		"school": "nightmare",
		"effects":
		[
			{
				"stat": "affinity_pct",
				"per_rank": 100,
				"towers":
				{
					"frost": 1000,
					"support": 1000,
					"archer": 500,
					"cannon": 500,
					"flame": 500,
					"lightning": 500,
				},
			},
		],
	},
	"nightmare_night_terrors":
	{
		"name": "Night Terrors",
		"school": "nightmare",
		"effects":
		[
			{"stat": "special_add:slow_damage_amp", "per_rank": 100, "towers": {"frost": 1000}},
			# A mark raises every tower's damage, so the support tower gets half.
			{"stat": "special_add:mark_damage_amp", "per_rank": 100, "towers": {"support": 500}},
		],
	},
	"nightmare_hex":
	{
		"name": "Hex",
		"school": "nightmare",
		"effects":
		[
			{
				"stat": "special_add:armor_pen",
				"per_rank": 100,
				"towers": {"archer": 1000, "cannon": 1000},
			},
		],
	},
	"nightmare_paralysis":
	{
		"name": "Paralysis",
		"school": "nightmare",
		"effects":
		[
			# Half the usual step: a chain rolls the stun on every enemy it hits.
			{"stat": "special_add:stun_chance", "per_rank": 50, "towers": {"lightning": 1000}},
			{"stat": "special_pct:stun_on_hit_ms", "per_rank": 100, "towers": {"wall": 1000}},
		],
	},
	"nightmare_haunting":
	{
		"name": "Haunting",
		"school": "nightmare",
		"effects":
		[{"stat": "status_spread_pct", "per_rank": 100, "towers": {"frost": 1000, "flame": 1000}}],
	},
	"nightmare_soul_siphon":
	{
		"name": "Soul Siphon",
		"school": "nightmare",
		"effects":
		[{"stat": "kill_charge_pct", "per_rank": 100, "towers": {"cannon": 1000, "archer": 1000}}],
	},
	# Infernal (dark): burn and sacrifice.
	"infernal_brand":
	{
		"name": "Brand",
		"school": "infernal",
		"effects":
		[
			{
				"stat": "affinity_pct",
				"per_rank": 100,
				"towers":
				{"flame": 1000, "cannon": 1000, "archer": 500, "frost": 500, "lightning": 500},
			},
		],
	},
	"infernal_conflagration":
	{
		"name": "Conflagration",
		"school": "infernal",
		"effects":
		[
			{"stat": "special_pct:burn_dps", "per_rank": 100, "towers": {"flame": 1000}},
			# Cannons have no burn to scale, so their shells ignite for 1 damage a second.
			{"stat": "special_add:burn_dps", "per_rank": 1000, "towers": {"cannon": 1000}},
		],
	},
	"infernal_cinders":
	{
		"name": "Cinders",
		"school": "infernal",
		"effects":
		[{"stat": "death_burst_pct", "per_rank": 40, "towers": {"cannon": 1000, "flame": 1000}}],
	},
	"infernal_furnace":
	{
		"name": "Furnace",
		"school": "infernal",
		"effects":
		[{"stat": "ramp_haste_pct", "per_rank": 100, "towers": {"flame": 1000, "archer": 1000}}],
	},
	"infernal_blood_price":
	{
		"name": "Blood Price",
		"school": "infernal",
		"effects":
		[
			{
				"stat": "damage_pct",
				"per_rank": 50,
				"towers":
				{"archer": 1000, "cannon": 1000, "flame": 1000, "frost": 1000, "lightning": 1000},
			},
			{"stat": "hp_pct", "per_rank": -100, "towers": {"wall": 1000}},
		],
	},
	"infernal_pact":
	{
		"name": "Pact",
		"school": "infernal",
		"team_only": true,
		"effects":
		[
			{"stat": "upgrade_cost_pct", "per_rank": -50, "towers": {"team": 1000}},
			{"stat": "shrine_hp_pct", "per_rank": -50, "towers": {"team": 1000}},
		],
	},
}

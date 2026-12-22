class_name OmenTable
extends RefCounted

## Omen data. After some rounds of a campaign level the player takes one omen: a power
## paired with a threat, both lasting until the attempt ends. BattleOmens carries the ones
## taken and OmenEffects applies them.
##
## Percent stats are x1000 (100 = 10%). Stats of two omens add up.
##
## Powers, read by towers and by enemies as they fall:
## - chain_add: more targets for every chain attack.
## - damage_pct: all tower damage, burns, shatters, blasts and ground fire included.
## - death_burst_pct: any slain enemy deals this share of its max health, less armor, to
##   enemies within 1.5 tiles. An enemy slain that way bursts too.
## - haste_pct: attack speed. A beam deals more a tick and a capacitor charges faster.
## - execute_pct: an enemy that a hit or burn leaves at or below this share of its max
##   health dies at once, bosses included.
## - slowed_damage_pct: extra damage an enemy takes from anything while it is slowed.
##
## Threats, read when a wave or an enemy spawns:
## - flyer_count_pct, ground_count_pct: more enemies of that kind in each group, rounded to
##   the nearest whole enemy. Bosses never come in greater numbers. The wave spawns faster
##   to match, so it takes as long to arrive as before. A Rush keeps its own fixed pace.
##   The extra enemies carry no gold, so a threat never turns into income.
## - leak_pct: shrine damage of a leak. Health from enemy_hp_pct does not add to it.
## - enemy_hp_pct: health of every enemy, bosses and reinforcements included.
## - shield_pct: a shield worth this share of max health, on top of any the enemy has.
## - rise_every: every Nth enemy slain rises once with half its health and pays no gold.
##   Bosses, split-off minis and enemies that already rose do not count.
##
## A threat may have two parts. A skilled player seldom leaks or lets a wave pile up, so
## the powers that raise all damage also cost some enemy_hp_pct; without it they are free.
## Glass Bastion pays nearly as much health as it gains damage: armor, breakpoints and the
## doubled leaks decide whether it pays off, and on levels 3 to 5 it usually does not.
##
## "needs" is a defense the level must offer, or the power would do nothing.
const OMENS := {
	"storm_pact":
	{
		"name": "Storm Pact",
		"power": {"chain_add": 2},
		"threat": {"flyer_count_pct": 300},
		"needs": "lightning",
	},
	"glass_bastion":
	{
		"name": "Glass Bastion",
		"power": {"damage_pct": 400},
		"threat": {"leak_pct": 1000, "enemy_hp_pct": 380},
	},
	"blood_moon":
	{
		"name": "Blood Moon",
		"power": {"death_burst_pct": 250},
		"threat": {"enemy_hp_pct": 250},
	},
	"war_drums":
	{
		"name": "War Drums",
		"power": {"haste_pct": 100},
		"threat": {"ground_count_pct": 200, "enemy_hp_pct": 50},
	},
	"reapers_toll":
	{
		"name": "Reaper's Toll",
		"power": {"execute_pct": 200},
		"threat": {"shield_pct": 200},
	},
	"black_frost":
	{
		"name": "Black Frost",
		"power": {"slowed_damage_pct": 250},
		"threat": {"rise_every": 10, "enemy_hp_pct": 50},
		"needs": "frost",
	},
}

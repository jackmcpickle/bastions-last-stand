class_name TalentTree
extends RefCounted

## The order talents open in. Each school is a path that starts at the castle and branches:
## a talent opens once the one before it has a rank and the campaign has reached the level
## that unlocks its defense. Both only matter for the first rank, so ranks bought before
## the paths existed keep working and can still be raised.

enum Lock { NONE, PREVIOUS, DEFENSE }

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")

## talent -> [the talent before it, the defense it waits for]. "" is neither. Siblings are
## in the order they are drawn.
const PATHS := {
	# Purity: keep the shrine standing, then slow and pierce, or build walls
	"purity_lightwells_grace": ["", ""],
	"purity_radiance": ["purity_lightwells_grace", "frost"],
	"purity_cleansing": ["purity_radiance", "archer"],
	"purity_clarity": ["purity_radiance", "frost"],
	"purity_hallowed_stone": ["purity_lightwells_grace", "wall"],
	"purity_benediction": ["purity_hallowed_stone", "support"],
	# Righteousness: hit harder with the big guns, or earn and speed up
	"righteousness_smite": ["", ""],
	"righteousness_judgment": ["righteousness_smite", "cannon"],
	"righteousness_verdict": ["righteousness_judgment", "cannon"],
	"righteousness_conviction": ["righteousness_judgment", "lightning"],
	"righteousness_tithe": ["righteousness_smite", ""],
	"righteousness_zeal": ["righteousness_tithe", "archer"],
	# Nightmare: break armor and stun, or make slows spread
	"nightmare_dread": ["", ""],
	"nightmare_hex": ["nightmare_dread", "cannon"],
	"nightmare_soul_siphon": ["nightmare_hex", "cannon"],
	"nightmare_paralysis": ["nightmare_hex", "lightning"],
	"nightmare_night_terrors": ["nightmare_dread", "frost"],
	"nightmare_haunting": ["nightmare_night_terrors", "flame"],
	# Infernal: power for a price, or burn everything
	"infernal_brand": ["", ""],
	"infernal_blood_price": ["infernal_brand", "archer"],
	"infernal_furnace": ["infernal_blood_price", "archer"],
	"infernal_pact": ["infernal_blood_price", ""],
	"infernal_conflagration": ["infernal_brand", "cannon"],
	"infernal_cinders": ["infernal_conflagration", "flame"],
}


## The talent that has to come first, or "" at the start of a path.
static func previous(talent_id: String) -> String:
	return PATHS[talent_id][0]


## The defense a talent waits for, or "".
static func defense(talent_id: String) -> String:
	return PATHS[talent_id][1]


## The campaign level, counted from 1, whose kit has the talent's defense.
static func level_for(talent_id: String) -> int:
	return CAMPAIGN.UNLOCKS.get(defense(talent_id), 1)


## The talents that follow `talent_id`, or the starts of every path for "".
static func following(talent_id: String) -> Array[String]:
	var next: Array[String] = []
	for id: String in PATHS:
		if previous(id) == talent_id:
			next.append(id)
	return next


## What keeps the first rank of a talent shut for a player with `ranks` who has reached
## campaign `level`.
static func lock(talent_id: String, ranks: Dictionary, level: int) -> Lock:
	if ranks.get(talent_id, 0) > 0:
		return Lock.NONE
	var before := previous(talent_id)
	if before != "" and ranks.get(before, 0) < 1:
		return Lock.PREVIOUS
	return Lock.DEFENSE if level < level_for(talent_id) else Lock.NONE

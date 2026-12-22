class_name DefenseSkin
extends RefCounted

## What each side calls its defenses and how it draws them. Every screen that names or
## shows a tower or wall asks here. The rules, ids and saves know nothing about it.
## What a defense does is the same on both sides, so that text lives in its resource
## (see FieldGuide).

## Quick play uses the saved side. Without one it uses this side, as the music does.
const FALLBACK := "light"
const CELL := 32
const FRAMES := 4
## The order of the rows on every sheet, the same as TOWERS in scripts/unit_art.py
const ROWS: Array[String] = ["archer", "cannon", "frost", "flame", "lightning", "support", "wall"]
## The upgrade sheets hold four frames of each of these, left to right.
const UPGRADE_BRANCHES: Array[String] = ["A", "B", "A1", "A2", "B1", "B2"]
## side -> defense id -> full name, the short name talents use, and a line of lore
const SKINS := {
	"light":
	{
		"archer":
		{
			"name": "Seraph Ballista",
			"short": "Ballista",
			"lore": "Its bow is a pair of brass wings that never tire.",
		},
		"cannon":
		{
			"name": "Judgment Cannon",
			"short": "Cannon",
			"lore": "Each verdict is read aloud, then delivered at speed.",
		},
		"frost":
		{
			"name": "Frost Censer",
			"short": "Censer",
			"lore": "It swings like any other censer, but breathes out winter.",
		},
		"flame":
		{
			"name": "Sunforge",
			"short": "Sunforge",
			"lore": "The smiths say it holds a spark of the first morning.",
		},
		"lightning":
		{
			"name": "Halo Coil",
			"short": "Coil",
			"lore": "The halo floats on its own. Do not put a hand through it.",
		},
		"support":
		{
			"name": "Choir Engine",
			"short": "Choir",
			"lore": "A steam organ that knows one hymn and plays it without rest.",
		},
		"wall":
		{
			"name": "Brass Bulwark",
			"short": "Bulwarks",
			"lore": "Ivory stone, brass straps and a blessing on every rivet.",
		},
	},
	"dark":
	{
		"archer":
		{
			"name": "Hex Crossbow",
			"short": "Crossbow",
			"lore": "Strung between two iron horns. The lens picks the target.",
		},
		"cannon":
		{
			"name": "Doom Mortar",
			"short": "Mortar",
			"lore": "Feed it iron, stand clear and let it chew.",
		},
		"frost":
		{
			"name": "Soul Condenser",
			"short": "Condenser",
			"lore": "One trapped soul, chilled until the pipes crack.",
		},
		"flame":
		{
			"name": "Hellfire Boiler",
			"short": "Boiler",
			"lore": "It has been lit once. Nobody has found a way to put it out.",
		},
		"lightning":
		{
			"name": "Void Dynamo",
			"short": "Dynamo",
			"lore": "A spiked wheel turning round a hole in the world.",
		},
		"support":
		{
			"name": "Dread Engine",
			"short": "Engine",
			"lore": "Its howl drives the other machines to work harder.",
		},
		"wall":
		{
			"name": "Blackiron Wall",
			"short": "Walls",
			"lore": "Riveted plate on a foot of runelight.",
		},
	},
}

## upgrade id -> its name on each side, in the order of the upgrade tree
const UPGRADES := {
	"archer_marksman": {"light": "Seraph's Eye", "dark": "Evil Eye"},
	"archer_rapid_fire": {"light": "Quick Wings", "dark": "Frenzy Crank"},
	"archer_sniper": {"light": "Last Rites", "dark": "Executioner"},
	"archer_hunter": {"light": "Swift Justice", "dark": "Bloodhound"},
	"archer_machine_bow": {"light": "Clockwork Volley", "dark": "Chain Repeater"},
	"archer_splinter_shot": {"light": "Dawn Piercer", "dark": "Impaler"},
	"cannon_mortar": {"light": "Cathedral Gun", "dark": "Grand Bombard"},
	"cannon_artillery": {"light": "Long Barrel", "dark": "Long Maw"},
	"cannon_siege": {"light": "Siegebreaker", "dark": "Wrecker's Doom"},
	"cannon_cluster": {"light": "Starburst Shell", "dark": "Bone Shrapnel"},
	"cannon_railgun": {"light": "Steam Lance", "dark": "Iron Skewer"},
	"cannon_howitzer": {"light": "Organ Gun", "dark": "Iron Rain"},
	"frost_blizzard": {"light": "Blizzard Veil", "dark": "Howling Cold"},
	"frost_ice_shard": {"light": "Glass Icicle", "dark": "Ice Fang"},
	"frost_permafrost": {"light": "Frozen Vigil", "dark": "Frozen Chains"},
	"frost_frostbite": {"light": "Bitter Frost", "dark": "Frostbite"},
	"frost_cryo_cannon": {"light": "Glacial Spear", "dark": "Black Icicle"},
	"frost_shatter": {"light": "Shattered Glass", "dark": "Soulshatter"},
	"flame_inferno": {"light": "Noonday Fire", "dark": "Inferno"},
	"flame_focused": {"light": "Focused Sun", "dark": "Searing Jet"},
	"flame_hellfire": {"light": "Blazing Ground", "dark": "Scorched Earth"},
	"flame_napalm": {"light": "Sacred Oil", "dark": "Clinging Pitch"},
	"flame_plasma": {"light": "Gilded Smelter", "dark": "Iron Melter"},
	"flame_dragon": {"light": "Solar Flare", "dark": "Dragon Breath"},
	"lightning_tesla": {"light": "Linked Halos", "dark": "Storm Chains"},
	"lightning_arc_pylon": {"light": "Arc Lantern", "dark": "Endless Arc"},
	"lightning_storm_spire": {"light": "Storm Spire", "dark": "Thunder Crown"},
	"lightning_overload": {"light": "Heaven's Bolt", "dark": "Overload"},
	"lightning_disruptor": {"light": "Silencing Light", "dark": "Hex of Silence"},
	"lightning_capacitor": {"light": "Thunder Jar", "dark": "Storm Cauldron"},
	"support_war_banner": {"light": "War Hymn", "dark": "War Howl"},
	"support_tech_relay": {"light": "Marking Bell", "dark": "Death Mark"},
	"support_command_post": {"light": "Grand Chorus", "dark": "Taskmaster"},
	"support_rally_point": {"light": "Mending Chorus", "dark": "Black Smithy"},
	"support_scanner": {"light": "All-Seeing Eye", "dark": "Thousand Eyes"},
	"support_emp_field": {"light": "Crushing Toll", "dark": "Wardbreaker"},
	"wall_reinforced": {"light": "Brass Bracing", "dark": "Riveted Plate"},
	"wall_reactive": {"light": "Stunning Chime", "dark": "Jolt Plates"},
	"wall_fortress": {"light": "Cathedral Wall", "dark": "Black Fortress"},
	"wall_thorned": {"light": "Mirrored Brass", "dark": "Spiked Wall"},
	"wall_shock": {"light": "Thunder Gate", "dark": "Shock Wall"},
	"wall_tar": {"light": "Sticky Amber", "dark": "Tar Wall"},
}


## The side whose skins to use: `side`, or the fallback for none or an unknown one.
static func resolve(side: String) -> String:
	return side if SKINS.has(side) else FALLBACK


## What the side calls a tower, the wall or an upgrade.
static func title(id: String, side: String) -> String:
	if UPGRADES.has(id):
		return UPGRADES[id][resolve(side)]
	return _entry(id, side).get("name", id.capitalize())


## A shorter name for lists of several defenses in one sentence.
static func short_title(id: String, side: String) -> String:
	return _entry(id, side).get("short", id.capitalize())


static func lore(id: String, side: String) -> String:
	return _entry(id, side).get("lore", "")


## One still frame, for buttons and pages.
static func texture(id: String, side: String) -> Texture2D:
	return load("res://assets/pixel/%s_%s.png" % [id, resolve(side)])


## Every defense's idle frames, one row each in ROWS order.
static func sheet(side: String) -> Texture2D:
	return load("res://assets/pixel/towers_%s.png" % resolve(side))


## Every defense's idle frames with each upgrade's changes, in the same rows.
static func upgrade_sheet(side: String) -> Texture2D:
	return load("res://assets/pixel/upgrades_%s.png" % resolve(side))


## Where a frame sits: on `sheet` for no branch, otherwise on `upgrade_sheet`.
static func region(row: int, branch: String, frame: int) -> Rect2:
	var block := maxi(0, UPGRADE_BRANCHES.find(branch))
	return Rect2((block * FRAMES + frame) * CELL, row * CELL, CELL, CELL)


## One still frame of a defense as an upgrade leaves it. No branch is the defense as built.
static func upgraded(id: String, branch: String, side: String) -> Texture2D:
	if branch not in UPGRADE_BRANCHES:
		return texture(id, side)
	var still := AtlasTexture.new()
	still.atlas = upgrade_sheet(side)
	still.region = region(ROWS.find(id), branch, 0)
	return still


static func _entry(id: String, side: String) -> Dictionary:
	return SKINS[resolve(side)].get(id, {})

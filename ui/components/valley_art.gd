class_name ValleyArt
extends RefCounted

## The pictures of each side's valley. ValleyBackdrop moves the layers; the battle uses
## the ground.

const MEADOW := preload("res://assets/pixel/meadow.png")
const SLATE := preload("res://assets/pixel/slate.png")
const BY_SIDE := {
	"light":
	{
		"sky": preload("res://assets/pixel/sky_light.png"),
		"clouds": preload("res://assets/pixel/clouds_light.png"),
		"island": preload("res://assets/pixel/island_light.png"),
		"land": preload("res://assets/pixel/land_light.png"),
		"grass": preload("res://assets/pixel/grass_light.png"),
		"logo": preload("res://assets/pixel/logo_light.png"),
		"ground": MEADOW,
		"mote": Color("fff3b0"),
		"water": Color("d8fff2"),
	},
	"dark":
	{
		"sky": preload("res://assets/pixel/sky_dark.png"),
		"clouds": preload("res://assets/pixel/clouds_dark.png"),
		"island": preload("res://assets/pixel/island_dark.png"),
		"land": preload("res://assets/pixel/land_dark.png"),
		"grass": preload("res://assets/pixel/grass_dark.png"),
		"logo": preload("res://assets/pixel/logo_dark.png"),
		"ground": SLATE,
		"mote": Color("ff9ad6"),
		"water": Color("8ea2ff"),
	},
}


## Every layer and tint for a side. No side, or an unknown one, gets the Light valley.
static func layers(side: String) -> Dictionary:
	return BY_SIDE.get(side, BY_SIDE.light)


static func logo(side: String) -> Texture2D:
	return layers(side).logo


static func ground(side: String) -> Texture2D:
	return layers(side).ground


## Load only the current stage. Quick play retains the side's original ground, and has a
## larger one for the map that fills the screen.
static func battlefield(stage: int, side: String, wide := false) -> Texture2D:
	if wide:
		return load("res://assets/pixel/%s_wide.png" % ("slate" if side == "dark" else "meadow"))
	if stage < 1 or stage > 10:
		return ground(side)
	return load("res://assets/pixel/terrain_%02d.png" % stage)

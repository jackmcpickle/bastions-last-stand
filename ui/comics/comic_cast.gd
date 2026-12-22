extends RefCounted

## The layers that show each character, for the comics to share. The first layer sets the
## panel's art size, so a character always stands before a background of the same size.

const WREN := [
	{"art": "bg_shafts", "depth": 0.4},
	{"art": "wren_halo", "frames": 4, "fps": 5.0},
	{"art": "wren_relief"},
	{"art": "wren_relief_blink", "blink": 3.7},
]
const WREN_DREAD := [
	{"art": "bg_dread"},
	{"art": "wren_dread"},
	{"art": "wren_dread_blink", "blink": 4.3},
]
const SABLE := [
	{"art": "bg_forge", "depth": 0.4},
	{"art": "sable_grim"},
	{"art": "sable_grim_heat", "frames": 4, "fps": 4.0},
	{"art": "sable_grim_blink", "blink": 4.1},
]
const SABLE_SHOCK := [
	{"art": "bg_dread"},
	{"art": "sable_shock"},
	{"art": "sable_shock_heat", "frames": 4, "fps": 5.0},
	{"art": "sable_shock_blink", "blink": 4.7},
]
const VESPER := [
	{"art": "bg_void", "depth": 0.4},
	{"art": "focus_lines", "frames": 3, "fit": true, "tint": Color("ffd9a0")},
	{"art": "vesper_halo", "frames": 2, "fps": 1.6},
	{"art": "vesper_close"},
	{"art": "vesper_heat", "frames": 4, "fps": 4.0},
	{"art": "vesper_blink", "blink": 4.9},
]
const VESPER_FAR := [
	{"art": "bg_ridge", "depth": 0.5},
	{"art": "vesper_stand"},
	{"art": "vesper_stand_heat", "frames": 4, "fps": 4.0},
]
## Beaten, with the furnace nearly out
const VESPER_COLD := [
	{"art": "bg_void", "depth": 0.4, "tint": Color("8f86c0")},
	{"art": "vesper_cold"},
]

## Where each character's voice comes from, in art pixels
const WREN_MOUTH := Vector2(134, 116)
const WREN_DREAD_MOUTH := Vector2(162, 148)
const SABLE_MOUTH := Vector2(133, 111)
const SABLE_SHOCK_MOUTH := Vector2(167, 131)
const VESPER_MOUTH := Vector2(132, 154)
const VESPER_FAR_MOUTH := Vector2(122, 54)

const CREAM := Color("efe2c4")
const LILAC := Color("cdbfe0")
const NIGHT := Color("0b0818")
const INK := Color("150f2b")
const EMBER := Color("ffb04a")
const SOUL := Color("b070ff")

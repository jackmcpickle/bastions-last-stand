class_name ValleyArt
extends RefCounted

const DAWN := preload("res://assets/pixel/valley.png")
const NIGHT := preload("res://assets/pixel/night.png")
const MEADOW := preload("res://assets/pixel/meadow.png")
const SLATE := preload("res://assets/pixel/slate.png")
const BY_SIDE := {
	"light": {"sky": DAWN, "ground": MEADOW},
	"dark": {"sky": NIGHT, "ground": SLATE},
}


static func sky(side: String) -> Texture2D:
	return BY_SIDE.get(side, BY_SIDE.light).sky


static func ground(side: String) -> Texture2D:
	return BY_SIDE.get(side, BY_SIDE.light).ground

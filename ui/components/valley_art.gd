class_name ValleyArt
extends RefCounted

const DAWN := preload("res://assets/pixel/valley.png")
const NIGHT := preload("res://assets/pixel/night.png")
const MEADOW := preload("res://assets/pixel/meadow.png")
const SLATE := preload("res://assets/pixel/slate.png")


static func sky(side: String) -> Texture2D:
	return NIGHT if side == "dark" else DAWN


static func ground(side: String) -> Texture2D:
	return SLATE if side == "dark" else MEADOW

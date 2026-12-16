class_name CastleArt
extends RefCounted

## The castle each side defends. Every screen that shows the castle asks here, so the
## choice is made in one place. Shrine health and rules do not depend on it.

const KEEP := preload("res://assets/pixel/keep.png")
const BY_SIDE := {
	"light": preload("res://assets/pixel/keep_light.png"),
	"dark": preload("res://assets/pixel/keep_dark.png"),
}


## The Light spire, the Dark castle, or the original keep for no side or an unknown one.
static func texture(side: String) -> Texture2D:
	return BY_SIDE.get(side, KEEP)

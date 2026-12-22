class_name ComicLibrary
extends RefCounted

## Every story comic, and when each one plays. A comic is a dictionary in its own script:
##
## - title, side and after: the level whose first win plays it on the way out
## - pages, each with a paper and edge colour, `action` for the side's battle music, and
##   panels in reading order
## - a panel's corners for each layout (`wide` is 1280 x 720, `tall` 760 x 1360), the side
##   it slides in `from`, a `focus` point and a `zoom` range, plus optional `impact` and
##   `sound`
## - its layers, back to front, by name in assets/comic. The first one sets the panel's
##   art size; `at`, `focus` and `mouth` count in its pixels. `depth` scales the zoom,
##   `after` delays a layer, `frames` plays a column of frames at
##   `fps`, `blink` shows a layer for a moment every so many seconds, `fit` stretches one
##   over the panel and `speed` streams it past, in widths a second.
## - its lines: `say`, `who`, `kind` (speech, shout, dread or caption), the bubble's centre
##   in each layout, how `broad` its text may run and the `mouth` its tail points to.
##   `voice` names the blip when it differs from the speaker.

const PLAYER_SCENE := "res://ui/comics/comic_player.tscn"
## By the id kept in the side's `story_seen`. Never rename an id once it has shipped.
const COMICS := {
	"comic_light_ch1_lv3": preload("res://ui/comics/hollow_warden.gd").COMIC,
}

## The comic the player opens next and the scene that follows it.
static var queued := ""
static var onward := ""


## The comic a first win of `level_id` earns, or "".
static func after_win(side: String, level_id: String) -> String:
	for id: String in COMICS:
		var comic: Dictionary = COMICS[id]
		if comic.side == side and comic.after == level_id:
			return "" if ProgressionManager.has_seen_story(id) else id
	return ""


## The active side's comics for the Story screen: those seen, and those whose level was
## already won, so a player who got there before the comics existed misses nothing.
static func unlocked() -> Array[String]:
	var ids: Array[String] = []
	for id: String in COMICS:
		var comic: Dictionary = COMICS[id]
		if comic.side != ProgressionManager.side():
			continue
		if (
			ProgressionManager.has_seen_story(id)
			or comic.after in ProgressionManager.completed_levels
		):
			ids.append(id)
	return ids


## The scene to open on the way to `destination`: the player when there is a comic `id`.
static func route(id: String, destination: String) -> String:
	if id == "":
		return destination
	queued = id
	onward = destination
	return PLAYER_SCENE

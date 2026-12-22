class_name ComicLibrary
extends RefCounted

## Each side's story, told in comics, and when each one plays. Both sides fight the same
## war and learn half of the truth each. A comic is a dictionary in its own script:
##
## - title and side
## - chapter: 0 for the opening, which plays before level 1, otherwise its campaign chapter
## - after: the level whose first win plays it on the way out, "" for the opening
## - pages, each with a paper and edge colour, `action` for the side's battle music, and
##   panels in reading order
## - a panel's `slot`, one of SLOTS, or its own corners for each layout (`wide` is
##   1280 x 720, `tall` 760 x 1360), the side it slides in `from` and a `zoom` range; a
##   `focus` point, plus optional `impact` and `sound`
## - its layers, back to front, by name in assets/comic. The first one sets the panel's
##   art size; `at`, `focus` and `mouth` count in its pixels. `depth` scales the zoom,
##   `after` delays a layer, `frames` plays a column of frames at
##   `fps`, `blink` shows a layer for a moment every so many seconds, `fit` stretches one
##   over the panel and `speed` streams it past, in widths a second.
## - its lines: `say`, `who`, `kind` (speech, shout, dread or caption), the bubble's centre
##   in each layout, how `broad` its text may run and the `mouth` its tail points to.
##   `voice` names the blip when it differs from the speaker.

const PLAYER_SCENE := "res://ui/comics/comic_player.tscn"
## In story order for each side, by the id kept in the side's `story_seen`. Never rename an
## id once it has shipped. The openings use the ids of the text intros they replaced.
const COMICS := {
	"intro_light": preload("res://ui/comics/last_light.gd").COMIC,
	"comic_light_ch1_lv3": preload("res://ui/comics/hollow_warden.gd").COMIC,
	"comic_light_ch2_lv4": preload("res://ui/comics/what_the_light_casts.gd").COMIC,
	"comic_light_ch3_lv3": preload("res://ui/comics/long_dawn.gd").COMIC,
	"intro_dark": preload("res://ui/comics/exiles.gd").COMIC,
	"comic_dark_ch1_lv3": preload("res://ui/comics/hand_that_signed.gd").COMIC,
	"comic_dark_ch2_lv4": preload("res://ui/comics/clean_fire.gd").COMIC,
	"comic_dark_ch3_lv3": preload("res://ui/comics/freely_given.gd").COMIC,
}
## Panel shapes for a page of three and a page of two
const SLOTS := {
	"three_a":
	{
		"wide": [Vector2(24, 20), Vector2(772, 20), Vector2(716, 344), Vector2(24, 368)],
		"tall": [Vector2(24, 24), Vector2(736, 24), Vector2(736, 396), Vector2(24, 422)],
		"from": Vector2.LEFT,
		"zoom": Vector2(1.0, 1.06),
	},
	"three_b":
	{
		"wide": [Vector2(790, 20), Vector2(1256, 20), Vector2(1256, 326), Vector2(734, 344)],
		"tall": [Vector2(24, 440), Vector2(736, 414), Vector2(736, 836), Vector2(24, 862)],
		"from": Vector2.RIGHT,
		"zoom": Vector2(1.0, 1.04),
	},
	"three_c":
	{
		"wide": [Vector2(24, 386), Vector2(1256, 344), Vector2(1256, 644), Vector2(24, 644)],
		"tall": [Vector2(24, 880), Vector2(736, 854), Vector2(736, 1262), Vector2(24, 1262)],
		"from": Vector2.LEFT,
		"zoom": Vector2(1.0, 1.06),
	},
	"two_a":
	{
		"wide": [Vector2(24, 20), Vector2(612, 20), Vector2(540, 644), Vector2(24, 644)],
		"tall": [Vector2(24, 24), Vector2(736, 24), Vector2(736, 560), Vector2(24, 600)],
		"from": Vector2.UP,
		"zoom": Vector2(1.0, 1.05),
	},
	"two_b":
	{
		"wide": [Vector2(630, 20), Vector2(1256, 20), Vector2(1256, 644), Vector2(558, 644)],
		"tall": [Vector2(24, 618), Vector2(736, 578), Vector2(736, 1262), Vector2(24, 1262)],
		"from": Vector2.RIGHT,
		"zoom": Vector2(1.0, 1.05),
	},
}

## The comics the player opens next, in order, and the scene that follows them.
static var queued: Array[String] = []
static var onward := ""


## The comic a first win of `level_id` earns, or "".
static func after_win(side: String, level_id: String) -> String:
	for id: String in COMICS:
		var comic: Dictionary = COMICS[id]
		if comic.side == side and comic.after == level_id:
			return "" if ProgressionManager.has_seen_story(id) else id
	return ""


## The opening, for the active side's first try at level 1, or "".
static func before_level(level: LevelData) -> String:
	if not level or level != ProgressionManager.campaign_levels()[0]:
		return ""
	if ProgressionManager.best_stars(level) > 0:
		return ""
	for id: String in COMICS:
		var comic: Dictionary = COMICS[id]
		if comic.side == ProgressionManager.side() and comic.chapter == 0:
			return "" if ProgressionManager.has_seen_story(id) else id
	return ""


## The active side's comics that can be watched, in story order: the opening, those seen,
## and those whose level was already won, so a player who got there before the comics
## existed misses nothing.
static func unlocked() -> Array[String]:
	var ids: Array[String] = []
	for id: String in COMICS:
		var comic: Dictionary = COMICS[id]
		if comic.side != ProgressionManager.side():
			continue
		if (
			comic.chapter == 0
			or ProgressionManager.has_seen_story(id)
			or comic.after in ProgressionManager.completed_levels
		):
			ids.append(id)
	return ids


## The unlocked comics of campaign chapter `number`, counted from 1. The first chapter
## starts with the opening.
static func chapter(number: int) -> Array[String]:
	return unlocked().filter(func(id: String) -> bool: return maxi(COMICS[id].chapter, 1) == number)


## The scene to open on the way to `destination`: the player when there is a comic `id`.
static func route(id: String, destination: String) -> String:
	return destination if id == "" else route_all([id], destination)


## The same for several comics in a row.
static func route_all(ids: Array[String], destination: String) -> String:
	if ids.is_empty():
		return destination
	queued = ids.duplicate()
	onward = destination
	return PLAYER_SCENE

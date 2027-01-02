class_name LessonMaps
extends RefCounted

## The two battlefields of Learn to play, drawn as text like CampaignMaps: "." is ground, a
## space is open air, "S" an enemy gate and "X" the shrine. Both are small enough to show whole
## on a phone held either way up, with room beside them for the lesson's words.
##
## scripts/pixel_art.py reads these rows to paint each ground, so run it after a change.

const LAYOUTS := {
	# One straight road, with room for towers on both sides of it
	"road":
	[
		" ............ ",
		"..............",
		"..............",
		"S..........X..",
		"..............",
		"..............",
		"..............",
		" ............ ",
	],
	# Two halves joined by a short bridge and a pass above it. One wall on the bridge sends
	# everyone who walks over the pass.
	"garden":
	[
		"  ..........  ",
		" ............ ",
		"......  ......",
		"......  ......",
		"S..........X..",
		"......  ......",
		".....    .....",
		" ...      ... ",
	],
}


static func create(id: String) -> MapData:
	return CampaignMaps.read(LAYOUTS[id], "lesson_" + id, "Lesson " + id)

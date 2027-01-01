class_name SaveSummary
extends RefCounted

## What a checked save code holds, worded for the player.


## "The Shadow Covenant  •  2 levels cleared  •  5 talent points", one line per side.
static func of(result: SaveImportResult) -> String:
	var lines: Array[String] = []
	for side in result.sides():
		var levels := result.levels_cleared(side)
		var points := result.talent_points(side)
		lines.append(
			(
				"%s  •  %d level%s cleared  •  %d talent point%s"
				% [
					FactionCard.SIDES[side].title,
					levels,
					"" if levels == 1 else "s",
					points,
					"" if points == 1 else "s"
				]
			)
		)
	return "\n".join(lines) if not lines.is_empty() else "No side chosen"

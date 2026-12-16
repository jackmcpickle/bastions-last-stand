class_name Affinity
extends RefCounted

## Light and Dark affinity damage: a share of a hit that ignores armor

const LIGHT := "light"
const DARK := "dark"


static func bonus(damage: int, source_pct: int, taken: int) -> int:
	## All values are x1000 fixed-point. Truncates after each step, no RNG.
	## source_pct: share of the hit dealt as affinity damage (100 = 10%)
	## taken: target multiplier (1000 neutral, 500 resist, 1500 weak, 0 immune)
	if damage <= 0 or source_pct <= 0 or taken <= 0:
		return 0
	return damage * source_pct / 1000 * taken / 1000

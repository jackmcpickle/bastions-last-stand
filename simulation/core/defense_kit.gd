class_name DefenseKit
extends RefCounted

## The defenses and upgrade tiers one battle allows. A new kit allows everything.

## While false, any defense id is allowed and `defenses` is only informative.
var limited := false
var defenses: Array[String] = []
var tier_three := true


func allows(id: String) -> bool:
	return not limited or id in defenses


func allows_tier(tier: int) -> bool:
	return tier < 3 or tier_three

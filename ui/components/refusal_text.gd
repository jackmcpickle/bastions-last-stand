class_name RefusalText
extends RefCounted

## The player-facing words for a Purchases.Refusal.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
## Why a defense cannot be sold (Purchases.can_sell)
const SELL_BETWEEN_WAVES := "Sell between waves"


static func of(refusal: Purchases.Refusal) -> String:
	match refusal.reason:
		Purchases.Reason.GOLD:
			return "Need %d more gold" % refusal.shortfall
		Purchases.Reason.OCCUPIED:
			return "Tile occupied"
		Purchases.Reason.BLOCKED:
			return "Can't build here"
		Purchases.Reason.TIER_LOCKED:
			return "Tier 3 opens on level %d" % CAMPAIGN.TIER_THREE_LEVEL
		Purchases.Reason.FULL_HP:
			return "Already at full HP"
	return ""

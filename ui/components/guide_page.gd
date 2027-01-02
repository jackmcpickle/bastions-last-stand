class_name GuidePage
extends Resource

## One page of rules in the codex's Guide. Every number is read from the rules themselves, so
## a page cannot drift from what happens in battle.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")

var id := ""
var title := ""
var subtitle := ""
var words := ""


static func all() -> Array[GuidePage]:
	var refund := "%d%%" % BalanceConfig.new().sell_rate_percent
	return [
		_page(
			"roads",
			"Roads and walls",
			"How enemies find their way",
			[
				"Gold arrows show the way walkers take from each gate to your castle.",
				"Build beside it, or bend it with walls so they stay under fire for longer.",
				(
					"Keep one way open. If every way is closed, they break through where your"
					+ " defenses are weakest. Red crosses show where."
				),
				"Flyers ignore the road and your walls.",
			]
		),
		_page(
			"wreckers",
			"The red trail",
			"Breakers, rams and siege golems",
			[
				(
					"Wreckers head straight for your castle, tile by tile. Red beads show their way"
					+ " before and during a wave that brings them."
				),
				(
					"They stop at every wall or tower on the trail and strike it until it falls. Walls"
					+ " and towers take the same damage."
				),
				"Nothing beside the trail is harmed, so keep towers next to it, not on it.",
				"A tougher wall on the trail holds them up while your towers fire.",
			]
		),
		_page(
			"selling",
			"Selling and repairs",
			"Changing your mind",
			[
				(
					(
						"Tap a defense and press Sell at any time, also during a wave. It pays %s of what"
						% refund
					)
					+ " you spent on it."
				),
				(
					"Something you bought since the last wave began pays back in full, until it has"
					+ " fired or been hit."
				),
				"During a wave a damaged defense pays only for the health it has left.",
				"Repair restores all health. So does every upgrade.",
			]
		),
		_page(
			"waves",
			"Waves",
			"When the next one comes",
			[
				(
					(
						"The first wave waits for you. After that the next one starts by itself %d seconds"
						% (RoundBreak.LENGTH_MS / 1000)
					)
					+ " after the last enemy is gone."
				),
				"Start it sooner, or call it while the last enemies still fight, for extra gold.",
				"A wave that never hurts the shrine pays a bonus.",
			]
		),
		_page(
			"leaving",
			"Leaving a battle",
			"It waits for you",
			[
				(
					"An unfinished battle is kept on this device, also when you switch apps or the game"
					+ " stops by accident. Each level and Endless play keeps one for each side."
				),
				"Open it again to continue where you were, or to start again and give it up.",
				"Once the shrine falls the battle is over for good.",
			]
		),
		_page(
			"omens",
			"Omens",
			"A power for a price",
			[
				"An omen pairs a power with a threat. Both last until the battle ends.",
				(
					"The campaign offers a choice after waves %s, from level %d on."
					% [_list(CAMPAIGN.OMEN_ROUNDS), CAMPAIGN.OMEN_FIRST_LEVEL]
				),
				(
					"Endless play offers one after waves %s of every %d, until you have all %d."
					% [_list(CAMPAIGN.ENDLESS_OMEN_ROUNDS), CAMPAIGN.ROUNDS, OmenTable.OMENS.size()]
				),
				"Tap an emblem by the level's name to read what it does.",
			]
		),
		_page(
			"talents",
			"Talents",
			"Two ways to learn",
			[
				(
					"In the campaign, beating your best result on a level earns points. Spend them"
					+ " under Talents. They count in every campaign battle."
				),
				(
					(
						"Endless play starts without them and teaches one every %d waves instead, at full"
						% CAMPAIGN.TALENT_EVERY
					)
					+ " strength, until you know all of your side's."
				),
				"Defenses that already stand, and your castle, learn it too.",
			]
		),
		_page(
			"endless",
			"Endless play",
			"How long can you hold?",
			[
				(
					(
						"There is no last wave. Enemies grow tougher and more numerous, and every %dth wave"
						% EndlessWaves.BOSS_EVERY
					)
					+ " brings a boss."
				),
				"A wave counts once its last enemy is gone. Your best is kept for both sides.",
				"Nothing here changes your campaign.",
			]
		),
	]


static func _page(
	p_id: String, p_title: String, p_subtitle: String, paragraphs: Array
) -> GuidePage:
	var page := GuidePage.new()
	page.id = p_id
	page.title = p_title
	page.subtitle = p_subtitle
	page.words = "\n\n".join(paragraphs)
	return page


static func _list(rounds: Array[int]) -> String:
	return TalentText.list_text(rounds.map(func(number: int) -> String: return str(number)))


func picture(side: String) -> Texture2D:
	var defenses := {"roads": "wall", "selling": "cannon", "talents": "archer"}
	var enemies := {"wreckers": "breaker", "waves": "grunt"}
	if defenses.has(id):
		return DefenseSkin.texture(defenses[id], side)
	if enemies.has(id):
		return load("res://assets/pixel/%s.png" % enemies[id])
	return OmenArt.texture("blood_moon") if id == "omens" else CastleArt.texture(side)

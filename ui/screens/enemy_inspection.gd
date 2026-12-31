class_name EnemyInspection
extends RefCounted

## Readable lines for the enemy panel in battle. The first four lines are fixed:
## name, health, armor and speed, then leak damage and bounty. Shield, affinities,
## traits and status effects follow when the enemy has them, then a hint while it is hidden.

const HIDDEN_HINT := "Hidden: a blast or a Support tower reveals it"


static func describe(enemy: SimEnemy, config: BalanceConfig, share := 1000) -> Array[String]:
	## `share` is the part of the bounty this wave pays (Economy.bounty_share)
	var title := enemy.data.display_name if enemy.data.display_name else enemy.id.capitalize()
	var lines: Array[String] = [
		title,
		"HP   %d / %d" % [maxi(enemy.hp, 0), enemy.max_hp],
		"Armor %d%%     Speed %.1f" % [enemy.armor / 10, enemy.speed / 1000.0],
		(
			"Leak damage %d     Bounty %s g"
			% [
				Combat.shrine_damage(enemy, config),
				String.num(enemy.gold_value * share / 1000.0, 1).trim_suffix(".0")
			]
		),
	]
	if enemy.max_shield_hp > 0:
		lines.append("Shield   %d / %d" % [enemy.shield_hp, enemy.max_shield_hp])
	lines.append_array(AffinityText.lines(enemy.light_taken, enemy.dark_taken))
	var traits := _traits(enemy)
	if not traits.is_empty():
		lines.append("  •  ".join(traits))
	var effects := _effects(enemy)
	if not effects.is_empty():
		lines.append("  •  ".join(effects))
	if not enemy.is_targetable():
		lines.append(HIDDEN_HINT)
	return lines


static func _traits(enemy: SimEnemy) -> PackedStringArray:
	var traits := PackedStringArray()
	if enemy.data.is_boss:
		traits.append("Boss")
	if enemy.is_flying:
		traits.append("Flying")
	if enemy.is_stealth:
		traits.append("Stealth")
	if enemy.is_wall_breaker:
		traits.append("Wall breaker")
	if enemy.heal_per_sec > 0:
		traits.append("Healer")
	if enemy.regen_per_sec > 0:
		traits.append("Regenerates")
	if enemy.data.special.has("splits_into"):
		traits.append("Splits")
	return traits


static func _effects(enemy: SimEnemy) -> PackedStringArray:
	var effects := PackedStringArray()
	if enemy.slow_duration_ms > 0:
		effects.append("Slowed")
	if enemy.burn_duration_ms > 0 or not enemy.burn_stacks.is_empty():
		effects.append("Burning")
	if enemy.is_stunned:
		effects.append("Stunned")
	if enemy.is_marked:
		effects.append("Marked")
	if enemy.is_disabled:
		effects.append("Disabled")
	if enemy.is_breaching:
		effects.append("Breaking through")
	return effects

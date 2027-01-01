# Winning setups: a guide

One example per campaign level of a build that won with 3 stars: no enemy reached the shrine. They show
what good play has in common. They are not the best builds or the only ones, and placements will change as
the game improves, so nothing tests them tile by tile.

## The habits they share

1. **Stay close.** Build beside the castle, where every road ends, on the tile that reaches the most road.
   Never build on a road or seal one.
2. **Mix.** Spread the gold evenly over the kinds of tower the level offers. One frost and one Support are
   enough, and Support comes early when stealth enemies are on the way.
3. **Core first.** Upgrade a few towers before adding more. While a level offers few kinds, build more
   towers first.
4. **Keep it standing.** Between waves rebuild what fell and repair what is worn.
5. **Walls are a choice.** A ring with a door works once the towers are worth it, and later towers can take
   the place of its walls. Levels 5, 7 and 9 were won without any.

## How the tests use them

`CampaignGuidePlayer` in `tests/helpers/` plays by these habits. It names no tiles and no upgrades: it reads
the map, roads, waves and kit, and takes the upgrade that `TowerBench` measures as strongest today.

- `test_campaign_guide_open.gd` and `test_campaign_guide_walled.gd` check that such players win every level,
  with the roads left open and with a wall ring.
- `test_campaign_guide_habits.gd` checks the habits themselves, such as roads that stay open.

A failure means that sensible play stopped winning a level. Look at the balance first. When good play itself
has changed, change the habits here and in the player.

## The examples

Played on the live 0.44.0 browser build on 1 January 2027 as the Shadow Covenant on Normal. This is a record
of that day and is not kept up to date.

| Level | Shrine | Kills | Towers | Walls | Omens | Photos |
|---|---|---|---|---|---|---|
| 1 First Steps | 20 / 20 | 145 | 8 | 7 | none offered | [setup](level_01_setup.png), [result](level_01_result.png) |
| 2 Speed Threat | 45 / 45 | 260 | 19 | 15 | none offered | [setup](level_02_setup.png), [result](level_02_result.png) |
| 3 Rush Defense | 60 / 60 | 436 | 9 | 25 | war drums, blood moon | [setup](level_03_setup.png), [result](level_03_result.png) |
| 4 Heavy Units | 130 / 130 | 486 | 10 | 25 | glass bastion, reapers toll | [setup](level_04_setup.png), [result](level_04_result.png) |
| 5 Mixed Army | 200 / 200 | 682 | 13 | 0 | glass bastion, black frost | [setup](level_05_setup.png), [result](level_05_result.png) |
| 6 Air Raid | 250 / 250 | 603 | 8 | 25 | blood moon, reapers toll | [setup](level_06_setup.png), [result](level_06_result.png) |
| 7 Swarm Onslaught | 350 / 350 | 1435 | 14 | 0 | war drums, storm pact | [setup](level_07_setup.png), [result](level_07_result.png) |
| 8 Shadow Strike | 400 / 400 | 767 | 11 | 25 | glass bastion, war drums | [setup](level_08_setup.png), [result](level_08_result.png) |
| 9 Siege | 500 / 500 | 909 | 12 | 0 | black frost, reapers toll | [setup](level_09_setup.png), [result](level_09_result.png) |
| 10 Boss Battle | 400 / 400 | 1000 | 13 | 25 | glass bastion, war drums | [setup](level_10_setup.png), [result](level_10_result.png) |

Levels 1 and 2 were replayed last, with the talents earned by level 10, so they are not what a new player has.
Towers and walls count tiles used over the whole battle. `level_NN.json` lists the talents, the omens taken
after rounds 3 and 6, and what was bought before each wave as `[what, x, y]`, where `what` is a defense id, an
upgrade id or `repair`. The setup photo was taken just before wave 10.

# Winning setups

One example per campaign level of a build that wins with 3 stars: no enemy reaches the shrine. They are
neither the best way to play nor the only one, and other builds win too. Use them as known good battles
to build tests on, not as a target for balance. `tests/integration/test_campaign_play_styles.gd` and the
`test_campaign_skill*.gd` suites check that different ways to play keep winning.

Each was played
on the live 0.44.0 browser build on 1 January 2027 as the Shadow Covenant on Normal. Kills and shrine
matched the simulation on every level.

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

Towers and walls count tiles used over the whole battle.

## Files

`level_NN.json` holds the talents, the omens taken after rounds 3 and 6, and `rounds`: what was bought
before each wave, in order, as `[what, x, y]`. `what` is a defense id, an upgrade id or `repair`.
Something enemies destroyed is bought again in a later round. The setup photo was taken just before wave 10.

`WinningSetup.replay()` in `tests/helpers/winning_setup.gd` plays a file again with the battle's fixed
combat seed. `tests/integration/test_winning_setups.gd` checks that every setup still wins untouched.

- Waves started on the timer, so no early start gold is counted.
- `expected` records the run as it was played. A balance change will move the kills and gold, so the tests
  do not check them. If a change breaks a setup on purpose, save any other build that wins.
- Levels 1 and 2 were played with a full set of talents.

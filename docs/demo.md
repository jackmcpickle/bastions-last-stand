# First playable pass

## Navigation

On a tall screen, the title, side choice, story, level list and battle use portrait layouts. The level list keeps a panel per chapter. In battle, wave, gold, shrine health and the **Settings** cog sit above the board with the next wave’s enemies under them, then warnings about that wave. The board fills the rest of the screen, and a line above the buttons says what to do next. Details of a selected defense lie over the half of the board it is not in. Tap **Add** for the two-column build list. Rotate to landscape for the bar along the top without restarting. Codex and save import still use their landscape layouts.

Touchscreens leave out the key hints and the **+** and **-** buttons, and the first round says to pinch instead. The last press decides, so a laptop with a touchscreen gets them back with a click ([touch_mode.gd](../ui/components/touch_mode.gd)).


The first launch opens the title. Tap anywhere or press any key to open the side picker, the only place a side is chosen. Hovering or focusing **The Radiant Order** (Light) or **The Shadow Covenant** (Dark) previews that side’s valley and calm theme; the arrow keys move between them. Tapping a side opens a confirmation with a few lines of its story. **Go back** or Escape returns to the two sides without saving; **Join** saves the side and opens **Choose a level**. Both sides build the same towers. Later launches open **Choose a level** directly, with the active side shown under the title. Once a side is saved, the title leads there too. **Switch side** on the level list reopens the picker, where each card shows that side’s levels cleared and stars. Each side keeps its own levels, stars, gold, talents and story; the codex and settings are shared. Tapping a side you have played switches to it at once and resumes where you left it; a side you have not played asks first and starts fresh. **Back to levels** or Escape returns without switching. **Title screen** on the level list, or Escape, returns to the title; on the side picker **Back to title** or Escape does the same without saving a side. Saves from before the side choice keep their progress and pick a side on the next launch. Open **Story** to read your side’s intro. It types out; a tap or key shows all of it and the next one continues, and **Skip** leaves at once. Open **Talents** to spend talent points and **Codex** beside **Sound** to browse discoveries. **Music** under **Sound** turns the music on or off. The Talents button shows how many points are unspent. The Talents screen is a map with your castle in the middle and one path for each of your side’s two schools, leading left and right, or up and down on a tall screen. Each path branches as you go. A talent opens once the one before it has a rank and the campaign has reached the level that unlocks its defense; until then its stop is dim or shows that level. Tap a stop to see what it does now and at the next rank, and to buy that rank. Ranks bought before the paths existed keep working and can still be raised ([talent_tree.gd](../simulation/core/talent_tree.gd) holds the paths). **Reset talents** refunds every point for 200 saved gold after a confirmation. **Back** or Escape returns to the level list. Tap or click any unlocked row to build. The first unfinished level is highlighted and focused for Enter. Unlocked rows show the best star rating across difficulties. The main route uses Normal. The older account, upgrade, results and difficulty screens are outside this flow. Sound is available on both screens.

## Save data

Open **Settings** under **Codex** on the level list. **Credits** in its header shows the game's version, the engine it is built with and the Godot Engine licence. Release builds show their version, such as 0.24.2, which the build works out from the changesets; local and editor runs say Development build. **Show save code** displays your progress as one line of text that starts with `BLS1:`. **Copy** puts it on the clipboard. On desktop **Save to file** writes it to a text file; in the browser **Download** saves the same file. To move progress, paste a code into the Import box or choose **Load from file** on desktop, then press **Import**. The game shows the code’s side, levels cleared and talent points and asks before replacing your progress. **Keep my progress** or Escape cancels. **Replace progress** copies the current save to `progression.save.before-import`, writes the imported progress and switches the theme and music to its side. Line breaks and spaces in a pasted code are ignored.

The code is base64 of a JSON envelope with `format` (`bastions-last-stand-save`), the save `version`, `exported_at_game_version`, a `checksum` (the first 16 hex digits of the SHA-256 of the data) and `data`, the same dictionary as the save file. The save file also carries `format` and `version`; the save version is 3. Extra keys such as the format marker and `best_wave` did not need a new version, because older builds ignore them. Codes from older save versions migrate on import. The game refuses a code that is not a save code, is damaged or edited, comes from a newer version, holds no progress or holds impossible progress such as an unknown side, a talent rank above 5, more talent points spent than earned or negative gold. A refused code changes nothing. The game version reads `dev` until the build sets `application/config/version`.

After a win, choose **Next level** or **Retry**. A win that beats the level’s best result shows the talent points it earned under the campaign gold. A defeat offers Retry. **Levels** returns to the selector. During a battle, **Quit game** in **Settings** does. Escape cancels an active selection first. Otherwise it opens or closes the pause menu during play. Leaving an attempt after building or starting a wave requires confirmation and freezes the battle while the dialog is open. Only completed levels persist.

**Endless play** (Quick play in the code) is a standalone siege with no last wave, on the largest map: a 32×18 field with six pits and enemy gates to the west, south and east. Every defense and tier is open from the start, and omens come up after waves 3 and 6, but talents never count. It does not change campaign progress. The battle ends when the shrine falls, and the result says how many waves you held. A wave counts once its last enemy is gone. Your best is saved after every wave, is shared by both sides, shows on the level list and travels in save codes.

The first ten waves are `QUICK` in campaign_balance.gd. [endless_waves.gd](../simulation/core/endless_waves.gd) works out every later one from the tenth: each wave adds 4% of the tenth wave’s numbers and 7% health on the wave before. Enemies follow each other faster as they grow in number, so a wave takes about as long to arrive, and each pays less, so a wave earns only slightly more. Every tenth wave brings the next of five bosses, and from wave 60 two of them. Wave 100 has about 690 enemies.

Every battle fills the screen, with its controls in a bar along the top and the next wave’s enemies under it. Levels 1 to 3 fit a landscape phone. Levels 4 to 10 have shapes of their own that run past its edges: a valley, a stair, an island, three arms, a causeway between chasms, two banks with a bridge, and a star. They open around the castle, and red arrows point to gates out of sight. Move around like a map: pinch with two fingers, turn the mouse wheel or use the **+** and **-** buttons to zoom from the whole map up to 2.5 times closer, and drag with one finger or the left mouse button. On a phone held upright the map lies between the heading and the panel of controls, and moves the same way. The view stops at the board’s edges. Tapping a tile and holding it for the wheel work at every distance. On a keyboard, + and - zoom, the arrow keys move and 0 shows the whole board.

![Level selection](levels.png)

## Learn to play

**Learn to play** on the level list opens three lessons of three waves each. All are open from the start, in any order, and a player who has cleared nothing sees the button in gold. They run without talents or omens and never change campaign progress. The lessons won are shared by both sides and travel in save codes as `lessons_done`.

| Lesson | Map | Defenses it teaches | Enemies it introduces |
|---|---|---|---|
| First towers | A straight road | Bolt, cannon and frost towers, upgrades | Grunt, Swarm, Runner |
| Walls and wreckers | A garden with a bridge, some towers standing | The wall, fire tower, repairs | Tank, Regenerator, Breaker, Battering Ram, Healer, Shielded, Splitter |
| Skies and shadows | The same garden, fortified | Lightning and support towers, tier 3 | Flyer, Shadow, Siege Golem, Stone Golem |

A note beside the board shows one card at a time, and gold corners mark the tiles it talks about. The next wave waits until the cards before it are done: **Next** or Space passes a card that is only there to read, and the others end when the player has built, upgraded or repaired what they ask for. Each round brings gold, and a player who has spent it all gets enough for the card, so nobody gets stuck. Waves never start by themselves and cannot be called early; the last card explains that the campaign differs. The other five bosses first appear in the campaign.

The cards, waves and standing defenses are data in [lesson_table.gd](../simulation/core/lesson_table.gd), which explains the format. [lesson_progress.gd](../simulation/systems/lesson_progress.gd) decides which card comes up, [lesson_coach.gd](../ui/components/lesson_coach.gd) shows it, and [lesson_maps.gd](../maps/lesson_maps.gd) draws the two maps. `LessonPlayer` in the tests does only what the cards say and must win every lesson with at least three quarters of the shrine. An idle player must lose.

## Omens

From campaign level 3, and in Quick play, clearing rounds 3 and 6 opens a choice of three omens over the board. Each pairs a power with a threat, and both last until the attempt ends. Tap or click a card, then **Accept**. With keys, the arrows or 1 to 3 choose and Enter or Space accepts. The next wave waits for the choice. Escape and **Settings** still open the pause menu, and **Levels** still asks before leaving. The omens in force show as emblems beside the level's name; tap or point at one to read it. Retry starts without omens and draws new cards. Levels 1 and 2 have none.

| Omen | Power | Threat | Offered |
|---|---|---|---|
| Storm Pact | Lightning chains to 2 more targets | 30% more flying enemies | Levels 4 to 7 and Quick play, while flyers are still to come |
| Glass Bastion | Towers deal 40% more damage | Leaks hurt the shrine twice as much and enemies have 38% more health | Level 3 onwards |
| Blood Moon | Slain enemies explode for 25% of their health | Enemies have 25% more health | Level 3 onwards |
| War Drums | Towers attack 10% faster | 20% more ground enemies and 5% more enemy health | Level 3 onwards |
| Reaper's Toll | Enemies at 20% health or less die at once | Enemies arrive with a shield worth 20% of their health | Level 3 onwards |
| Black Frost | Slowed enemies take 25% more damage | Every 10th enemy slain rises again at half health, and enemies have 5% more health | Level 3 onwards, where Frost is unlocked |

The numbers live in [omen_table.gd](../simulation/core/omen_table.gd), which explains each stat, and [omen_effects.gd](../simulation/systems/omen_effects.gd) applies them. Extra enemies spawn closer together, so a wave takes as long to arrive as before. They and risen enemies carry no gold. Cards come from a random stream of their own, so drawing them never changes a fight. The game seeds it anew for each attempt; tests and the balance tools pass a fixed seed. `BattleOmens.after_rounds` takes the rounds that offer a choice; the campaign's rounds and first level are `OMEN_ROUNDS` and `OMEN_FIRST_LEVEL` in [campaign_balance.gd](../simulation/core/campaign_balance.gd).

## Campaign tuning to review

- Each level has its own map, drawn as text in [campaign_maps.gd](../maps/campaign_maps.gd), from 18×9 to 30×18 tiles. All use seed 12345 and have ten rounds. Quick play’s map is there too, and its numbers are `QUICK` in campaign_balance.gd: 1,100 starting gold, 250 shrine HP and twelve kinds of enemy by wave 10, which the Swarm Queen leads. Tests that tap fixed tiles use a plain field from `tests/helpers/field_battle.gd`.
- Start campaign levels with 200 gold plus 255 for each preceding level. Each stage starts on an empty board. Stage-specific tower damage and shrine health live in [campaign_balance.gd](../simulation/core/campaign_balance.gd).
- Each level specifies its opening and final spawn intervals, enemy counts and HP multipliers. Intervals change evenly across the ten rounds. Counts and health follow a curve that climbs slowly and then steepest over rounds 8 to 10, so the last round is the hardest. Counts round down to introduce specialists gradually. A boss with a count from zero to one appears only in round ten. Each level’s own boss uses a fixed health multiplier. Every other enemy, including other bosses and spawned reinforcements, uses the current round’s. Each level’s map also sets its enemy gates: one on levels 1 and 2, two on levels 3 to 6 and three from level 7, each 9 to 18 steps from the shrine.
- Each level also sets the shrine and the base leak damage. A leaked grunt costs 4% to 6% of the shrine on levels 8 to 10. A leaked Iron Colossus costs more than half. Damage ranges from 1× to 4×. Wall breakers march from round 2 on levels 2 to 10 and only in the finale of level 1. A breaker deals 100 damage to a wall, enough to fell a basic one, but 10 to a tower, so it opens a maze without wrecking a defense that has no walls.
- Waves have about a quarter more enemies than the gold was first tuned for, and each kill pays 80% of its bounty (`BOUNTY_SHARE`), so rounds last longer for about the same gold. Level 1 pays all of it. On levels 4, 5, 9 and 10 and in Endless play the share falls over the rounds, because players used to reach the last ones with over a thousand gold and nothing to spend it on. Fractions carry over to later kills.
- Balance assumes a skilled player, and talents carry the later levels. `tests/helpers/campaign_montecarlo_cli.gd` plays many skilled players per level. Each follows the level's Planner build order with up to eight neighbouring steps swapped, and 30% of them spend each round's gold a round late. They repair towers that fall below half health and take a random omen at each offer. With `player=walls` the same players also wall a spiral around the shrine ([campaign_wall_builder.gd](../tests/helpers/campaign_wall_builder.gd)). Wins in 50 runs a level, with the talents earned on the way (2 points per earlier level) and without:

  | Level | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
  |---|---|---|---|---|---|---|---|---|---|---|
  | Talents | 96% | 100% | 86% | 80% | 84% | 90% | 92% | 90% | 84% | 66% |
  | Talents and walls | 78% | 56% | 100% | 66% | 78% | 94% | 100% | 100% | 66% | 96% |
  | No talents | 96% | 94% | 54% | 0% | 0% | 2% | 0% | 0% | 0% | 0% |
  | Walls, no talents | 78% | 56% | 90% | 4% | 0% | 44% | 42% | 0% | 0% | 2% |

  Both kinds of player hold the first ten waves of Endless play in 74% of 50 runs. `tests/helpers/campaign_harness_cli.gd` plays scripted strategies on five seeds. Archer spam wins levels 1 to 3 and loses level 4, and an empty board loses every level. `talents=chained` plays the levels in order with the talents each result earns, and `omens=each` compares the omens. Human difficulty still needs playtesting.
- For custom simulations, BalanceConfig accepts `tower_damage_multiplier`, `enemy_hp_multiplier` and `wave_hp_scaling`. Their defaults are 1, 1 and false. Campaign levels and Quick play set their own tower damage in campaign_balance.gd.

- Woodland (1–3), autumn hills (4–6), snowy highlands (7–9) and a volcanic courtyard (10) each have hand-laid paths and scattered vegetation. Trails and plants are decorative. Before each wave a dark trail with gold arrows marks the actual routes and every level keeps the same build rules. Quick play has a day meadow for the Radiant Order and a night one for the Shadow Covenant. Extra campaign enemies share silhouettes and use colour variants. Distinct silhouettes remain future art work.

## Playthrough

- On Mac use **Play Demo.command**. It finds the local engine in `.tools`, then Applications or PATH. The engine is excluded from version control.
- Tap an empty tile to open the build wheel, then tap a defense to build it. Tapping anywhere else closes the wheel. You can also press and hold the tile for 0.2 seconds, slide onto a defense and release. Release in the middle, outside the ring or on a greyed option to cancel; a greyed option says why. Hold a placed defense for its upgrades, repair and sale. A quick tap selects it and shows its range and details. On a tall screen you can also open **Add** below the board and drag a tower or wall onto the board. Tapping an enemy’s tile inspects the enemy first. You can also tap a defense first, then slide your finger across the board to aim. Lift on a green outline to build. A red outline or a drop outside the board costs nothing.
- Upgrading a wall or tower restores its full HP. During or between waves, hold a damaged wall or tower and release on **Repair**, tap **Repair** in its panel, or select it and press R, to restore all HP. A wall costs its original price plus every upgrade. A tower costs the share of that total that matches its missing health, so a tower at half health costs half. Repair costs do not increase the sell value.
- Build before or during waves. Each tower or wall takes one tile. Choose a defense in **Add** and hold Shift while clicking to place several. Holding Shift as you release on a wheel option or press a number key also keeps that defense armed. Release Shift to clear the tool. Ground enemies block their current tile. An invalid one lets you try again. Right-click, press Esc or click the same tool to cancel. Between waves, gold arrows on a dark trail show the way enemies will walk from each gate to the shrine. If your defenses seal every route, ground enemies break through the cheapest wall or tower: they walk up to it and attack it in melee. Red crosses show where. Sell towers and walls between waves from the wheel, the **Sell** button in the selection panel or S; the button shows the refund. Anything bought since the last wave started refunds in full.
- Click **Start wave** in the bar or press Space to start the first wave. Every later wave starts by itself 20 seconds after the last enemy of the one before is gone ([round_break.gd](../simulation/systems/round_break.gd)). The seconds are game time, so at 4× the break takes five. The button counts them down, and pressing it, Space or N starts the wave at once for up to 10% of the gold killed in the last one, less as the time runs out. The break holds while you choose an omen or have **Settings** open. During a wave, the same button and Space pause or resume play. Adjust or mute sound effects and music separately, hide enemy health bars or reduce combat motion without changing the simulation. Music starts at 60%. Preferences persist between sessions. Once every enemy of a wave has entered, **Call wave** or N sends the next one at once for 10% of the gold killed since the last call. The two waves count as one round for the no-damage bonus. You cannot call past a choice of omens. Before each wave, warnings under the roster count its stealth enemies, wall breakers and flyers and say what to do; a kind the level has not sent before is marked **NEW**. Choose 1×, 2×, 3× or 4× in settings. The saved speed applies on resume. Hold a tower or wall, or select it and tap an upgrade button in its panel or press Q or E, to choose an upgrade branch, including during combat. Each button shows its price. A greyed button says why: more gold needed, tier 3 not yet unlocked or max tier. Tower sales are available between waves. Retry resets the session.
- The settings menu lists the hotkeys:

  | Key | Action |
  |---|---|
  | Space | Start the next wave without waiting for the break to end, or pause and resume during a wave |
  | N | Start the next wave early, during the break or once every enemy of this one has entered |
  | Esc | Close the wheel, clear the selection or tool, then open or close settings |
  | 1 to 7 | Build the defense in that wheel position on the tile under the pointer, or pick it in an open build wheel. The order follows the level’s unlocked defenses: bolt, cannon, frost, fire, lightning and support towers, then the wall. |
  | Q, E | Buy the first or second upgrade of the selected defense |
  | S | Sell the selected defense between waves |
  | R | Repair the selected wall |
  | Shift | Keep the chosen defense armed to place several |
  | Right-click | Cancel the wheel, selection or tool |

  A hotkey does exactly what releasing on the same option does. It refuses with the same message when the option is unaffordable, locked or blocked.
- A tested Quick play opening surrounds the castle, where all three roads end: a flame tower above it, a Support tower below, then an archer, a second flame and a frost beside them, upgrading as gold allows. `QUICK_ORDER` in `tests/helpers/campaign_plans.gd` names the full order.

## Decisions to revisit

- The demo uses six available towers, fixed base stats and the first ten authored waves. Review the opening budget, siege readability, wall resale and whether to require a boss kill.
- Use Godot 4.8 and GUT 9.6.1 as the tested pair. Keep the Python balance assistant optional. Its locked packages were refreshed on Python 3.13. No live model calls are needed for the demo.
- Regenerate PNGs by running `scripts/scenery_art.py`, `scripts/pixel_art.py`, `scripts/unit_art.py`, `scripts/upgrade_art.py`, `scripts/death_art.py`, `scripts/comic_art.py` and `scripts/story_art.py` in that order with `uv run --project balance_ai --locked python`, sound effects with `uv run --project balance_ai --locked python scripts/chimes.py` and `scripts/comic_sounds.py`, and music with `uv run --project balance_ai --locked python scripts/music.py`. Assets are checked in so these tools are optional. `castles.png` holds four frames each of the neutral keep, the Radiant Order’s clockwork cathedral and the Shadow Covenant’s horned foundry. Quick play uses the saved side’s castle, and a battle without a side uses the Light one, like the towers. The neutral keep is only left on the level list of a save that has no side. [castle_art.gd](../ui/components/castle_art.gd) picks the castle for the battle board, hub and title screen.
- App and browser icons come from the same castles. After changing one, run `uv run --project balance_ai --locked python scripts/icons.py`. `scripts/build-game` also redraws them for every export. iPhones on iOS 18 or later and browser tabs show the Light castle in light mode and the Dark castle in dark mode. macOS, Windows and home screen bookmarks always use the Light castle.

## Names, skins and explanations

- Each side has its own name, lore and sprite for every tower and the wall, and its own name for every upgrade. Switching sides renames the codex too, whose discoveries both sides share. [defense_skin.gd](../ui/components/defense_skin.gd) is the only place that maps a defense id and a side to them. `towers_light.png` and `towers_dark.png` hold the idle frames in the same row order. Quick play uses the saved side, and saves without a side use Light. Stats, costs, rules and saved ids are the same on both sides.
- Every defense, upgrade and enemy says in plain words what it is, how it works and what it is good for or how to beat it. The words are the resource’s `description`. A number the rules also use is a placeholder, such as `{pierce}` or `{slow:pct}`, which [field_guide.gd](../ui/components/field_guide.gd) fills from the same resource. Lore stays separate and shows only in the codex.
- Each tile of the build list shows its name, price and a few words on what it does. Press and hold an option in the build wheel to read its full explanation, then slide off to cancel. A selected defense shows what each upgrade changes. Tapping an enemy during a wave explains it and how to counter it. The codex keeps all of it.
- Every upgrade also changes how its defense looks: gilding, colored glass and banners for Light, and teeth, chains, blood and tar for Dark. Tier 3 keeps the marks of the tier 2 upgrade it grew from, and the gold diamonds still count the tier. [upgrade_art.py](../scripts/upgrade_art.py) lists the marks by side, defense and branch and lays them over the art from `unit_art.py`, so run it after changing a tower. `upgrades_light.png` and `upgrades_dark.png` hold the same rows as the tower sheets, with four frames for each of A, B, A1, A2, B1 and B2. The upgrade wheel and the codex show the same art.
- Enemies are one army, the corruption: demons, fallen angels and war engines with the same yellow-green eyes. Art rules for all three are in [the art direction](../Bastion_Art_Direction.md).

## Living pixel art

Every screen stands in front of the same valley, painted as layers by `scripts/scenery_art.py`. Clouds drift, an island floats, grass bends, motes rise and a gust of wind passes now and then. The valley crossfades when the side changes. [valley_backdrop.gd](../ui/components/valley_backdrop.gd) keeps one clock for all screens, so the sky carries on between them.

- Everything moves by whole art pixels, 15 times a second for scenery. No sprite is rotated or smoothed.
- Towers, enemies, castles and gates have four to eight frames from `scripts/unit_art.py`. Common enemies and towers use a 32-pixel cell with 24-pixel art; bosses fill the cell. Enemies glide between simulation ticks. This only affects drawing.
- The board has grass that sways, cloud shadows and weather for each region: leaves, snow or embers. The grass keeps off paths, rocks and shrubs, which `scripts/pixel_art.py` marks with an alpha of 254.
- New defenses pop up in a ring of dust, kills throw coins, each wave shows its number, the shrine shakes when it is hit and stars land one by one after a win.
- **Reduced motion** stops all of this.
- Screens change at once. Buttons get a gold edge on hover and tap, and on focus when the player uses a keyboard or gamepad.

## Music

Each side has two looping themes. The calm theme plays on the title, side choice, story, hub, Talents and Codex screens, before the first wave and between waves. It keeps playing across menu screens. The action theme plays while a wave runs. Each switch crossfades over one second. Pausing keeps the current theme at 40% of the music volume, so volume changes can still be heard. Quick play uses the saved side’s themes; saves without a side use the Light themes.

- **Lightwell at Dawn** (Light calm): D major, 84 bpm. A bell melody over harp arpeggios, a choir pad and soft bass.
- **Banner of the Radiant Order** (Light action): C major with flat-six and flat-seven chords, 126 bpm. A brass-like march lead over offbeat stabs, march snare and timpani.
- **Lullaby of the Soul Crucible** (Dark calm): a slow waltz around E with a flat fifth, 60 bpm. A warped, out-of-tune music box over sliding ghost voices, a low murk, a slow heartbeat, wind and a cracked funeral bell.
- **Siege of the Shadow Covenant** (Dark action): D minor with a flat fifth in a lurching 5/4, 105 bpm. A low chant and a growling bass under sliding wails, string shrieks, dragging chains and the music box from the calm theme.

`scripts/music.py` holds the note data. It writes one MIDI file per theme, or only for the themes named as arguments, to `assets/music/src/` and renders each to a 16-bit mono 22,050 Hz WAV loop with a small synthesizer. Note tails and echoes wrap around the loop point.

## Story comics

Each side has its own story in four comics of five panels, and the two tell one war from opposite ends. The opening plays the first time you start level 1. One more part plays after the first win of each chapter’s last level (3, 7 and 10), on the way to the next level, the level list, the talents or a retry. A part never plays after a loss or on later wins.

| Part | Radiant Order | Shadow Covenant |
|---|---|---|
| Opening | **The Last Light**: Wren meets the new Warden | **The Exiles**: Sable and the Soul Crucible |
| Chapter 1 | **The Hollow Warden**: Vesper once kept this post | **The Hand That Signed**: Vesper signed the exile |
| Chapter 2 | **What the Light Casts**: the Covenant is under siege too | **Clean Fire**: the Crucible burns the Order’s shadow away |
| Chapter 3 | **The Long Dawn**: the corruption is what the Lightwell casts off | **Freely Given**: Vesper gives their soul to the fire |

A tap, click or key finishes the current panel and its text, and the next one continues. **Fast** shows every panel and its words at once, so each tap moves on. **Story** on the level list plays every part unlocked so far in order: **Next part** jumps ahead and **Skip all** leaves. Each chapter also has its own story button, which reads **New story** until it has been watched. Chapter 1’s starts with the opening. Players who cleared a chapter before its comic existed are not interrupted; it waits behind these buttons.

- To view one comic straight away, run `mise exec -- godot --path . res://ui/comics/comic_player.tscn`. Opened this way it does not mark the comic as seen.
- [comic_library.gd](../ui/comics/comic_library.gd) lists the comics and explains their format, and [comic_cast.gd](../ui/comics/comic_cast.gd) holds the layers that show each character. To add a comic, copy [exiles.gd](../ui/comics/exiles.gd), set its side, chapter, level, panels and lines, and give it an id in `COMICS`. The tests check that its bubbles fit both layouts and that its sounds exist.
- `scripts/comic_art.py` draws the first backgrounds, Wren, Vesper and the effects in `assets/comic/`, and `scripts/story_art.py` draws Sable and the backgrounds the full story added. Characters take a position, scale, tilt and mood, so a new pose is mostly a new call. Wren of the Radiant Order is a scarred, exhausted angel on brass and ivory wings (moods `relief` and `dread`). Sable of the Shadow Covenant is a ram-horned stoker behind a furnace mask lit by souls (moods `grim` and `shock`). Vesper is the Order’s fallen Warden, with horns, a furnace for a heart, one ruined clockwork wing and one demonic one. Vesper serves the corruption, so never add Shadow Covenant emblems. `scripts/comic_sounds.py` makes the sound effects and the voice blips. A new speaker needs a `voice_name.wav` there and can have a name colour in `TAGS` in [comic_bubble.gd](../ui/comics/comic_bubble.gd).
- **Reduced motion** shows panels in place, without the slides, zoom, flash, shake, blinks, turning gears, furnace flicker or moving lines. The text still types unless **Fast** is on. Pages marked `action` use the side's action music.

## Combat animation

[Watch the 10-second effects preview](combat-preview.mp4). The reel stages individual effects with the game's renderer so each attack and defeat can be seen clearly. It is silent and was recorded with the earlier sprites.

- Bolt towers loose a feathered bolt, cannon towers lob a smoking shell, fire towers emit a jet with rising embers, and frost towers break an ice lance into six shards. Lightning follows the ordered chain of targets. Support towers pulse and do no direct damage. Bolts, blasts, lightning and auras take the side’s colors: gold for Light, violet and furnace orange for Dark.
- A volley is a visual event independent of damage recipients. Area hits share a projectile. Cluster blasts, delayed barrage impacts, ground burns, beams and capacitor discharges also use combat events. Direct projectiles track the target during flight. Area blasts stay at the original impact position.
- Damage, rewards and pathfinding still use fixed simulation ticks. Visual flight lasts up to 260 ms at normal speed. Defeated sprites wait for the impact, then play 24 frames over 0.56 seconds or 0.94 seconds for bosses. A leak produces no defeat animation. Effects pause with the game and finish between waves. At 4× simulation speed the animation clock runs at 2× for readability.
- Rebuild the atlas after changing sprites with `uv run --project balance_ai --locked python scripts/death_art.py`. The order in COLORS matches ROWS in `visuals/effects/battle_effects.gd`. The stored atlas contains 20 rows of 24 square 72-pixel frames.

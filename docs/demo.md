# First playable pass

## Navigation

On a tall screen, the title, side choice, story, level list and battle use portrait layouts. In battle, wave, gold and shrine health sit above the board. Tap **Add** below it for the two-column build list. Rotate to landscape to restore the sidebar without restarting. Talents, Codex and save import still use their landscape layouts.


The first launch opens the title. Tap anywhere or press any key to open the side picker, the only place a side is chosen. Hovering or focusing **The Radiant Order** (Light) or **The Shadow Covenant** (Dark) previews that side’s valley and calm theme; the arrow keys move between them. Tapping a side opens a confirmation with a few lines of its story. **Go back** or Escape returns to the two sides without saving; **Join** saves the side and opens **Choose a level**. Both sides build the same towers. Later launches open **Choose a level** directly, with the active side shown under the title. Once a side is saved, the title leads there too. **Switch side** on the level list reopens the picker, where each card shows that side’s levels cleared and stars. Each side keeps its own levels, stars, gold, talents and story; the codex and settings are shared. Tapping a side you have played switches to it at once and resumes where you left it; a side you have not played asks first and starts fresh. **Back to levels** or Escape returns without switching. **Title screen** on the level list, or Escape, returns to the title; on the side picker **Back to title** or Escape does the same without saving a side. Saves from before the side choice keep their progress and pick a side on the next launch. Open **Story** to read your side’s intro. It types out; a tap or key shows all of it and the next one continues, and **Skip** leaves at once. Open **Talents** to spend talent points and **Codex** beside **Sound** to browse discoveries. **Music** under **Sound** turns the music on or off. The Talents button shows how many points are unspent. The Talents screen lists your side’s two schools with six talents each, what each does now and at the next rank, and the cost of that rank. **Reset talents** refunds every point for 200 saved gold after a confirmation. **Back** or Escape returns to the level list. Tap or click any unlocked row to build. The first unfinished level is highlighted and focused for Enter. Unlocked rows show the best star rating across difficulties. The main route uses Normal. The older account, upgrade, results and difficulty screens are outside this flow. Sound is available on both screens.

## Save data

Open **Settings** under **Codex** on the level list. **Credits** in its header shows the game's version, the engine it is built with and the Godot Engine licence. Release builds show their version, such as 0.24.2, which the build works out from the changesets; local and editor runs say Development build. **Show save code** displays your progress as one line of text that starts with `BLS1:`. **Copy** puts it on the clipboard. On desktop **Save to file** writes it to a text file; in the browser **Download** saves the same file. To move progress, paste a code into the Import box or choose **Load from file** on desktop, then press **Import**. The game shows the code’s side, levels cleared and talent points and asks before replacing your progress. **Keep my progress** or Escape cancels. **Replace progress** copies the current save to `progression.save.before-import`, writes the imported progress and switches the theme and music to its side. Line breaks and spaces in a pasted code are ignored.

The code is base64 of a JSON envelope with `format` (`bastions-last-stand-save`), the save `version`, `exported_at_game_version`, a `checksum` (the first 16 hex digits of the SHA-256 of the data) and `data`, the same dictionary as the save file. The save file also carries `format` and `version`; the save version stays 2 because the new marker does not change how older builds read it. Codes from older save versions migrate on import. The game refuses a code that is not a save code, is damaged or edited, comes from a newer version, holds no progress or holds impossible progress such as an unknown side, a talent rank above 5, more talent points spent than earned or negative gold. A refused code changes nothing. The game version reads `dev` until the build sets `application/config/version`.

After a win, choose **Next level** or **Retry**. A win that beats the level’s best result shows the talent points it earned under the campaign gold. A defeat offers Retry. **Levels** returns to the selector. Escape cancels an active selection first. Otherwise it opens or closes the pause menu during play. Leaving an attempt after building or starting a wave requires confirmation and freezes the battle while the dialog is open. Only completed levels persist.

**Quick play** starts the standalone ten-wave siege. It does not change campaign progress. The final wave ends when all enemies are resolved, even if the queen leaks, provided the shrine stands.

![Level selection](levels.png)

## Omens

From campaign level 3, clearing rounds 3 and 6 opens a choice of three omens over the board. Each pairs a power with a threat, and both last until the attempt ends. Tap or click a card, then **Accept**. With keys, the arrows or 1 to 3 choose and Enter or Space accepts. The next wave waits for the choice. Escape and **Settings** still open the pause menu, and **Levels** still asks before leaving. The omens in force show as emblems beside the level's name; tap or point at one to read it. Retry starts without omens and draws new cards. Levels 1 and 2 and Quick play have none.

| Omen | Power | Threat | Offered |
|---|---|---|---|
| Storm Pact | Lightning chains to 2 more targets | 30% more flying enemies | Levels 4 to 7, while flyers are still to come |
| Glass Bastion | Towers deal 40% more damage | Leaks hurt the shrine twice as much and enemies have 38% more health | Level 3 onwards |
| Blood Moon | Slain enemies explode for 25% of their health | Enemies have 25% more health | Level 3 onwards |
| War Drums | Towers attack 10% faster | 20% more ground enemies and 5% more enemy health | Level 3 onwards |
| Reaper's Toll | Enemies at 20% health or less die at once | Enemies arrive with a shield worth 20% of their health | Level 3 onwards |
| Black Frost | Slowed enemies take 25% more damage | Every 10th enemy slain rises again at half health, and enemies have 5% more health | Level 3 onwards, where Frost is unlocked |

The numbers live in [omen_table.gd](../simulation/core/omen_table.gd), which explains each stat, and [omen_effects.gd](../simulation/systems/omen_effects.gd) applies them. Extra enemies spawn closer together, so a wave takes as long to arrive as before. They and risen enemies carry no gold. Cards come from a random stream of their own, so drawing them never changes a fight. The game seeds it anew for each attempt; tests and the balance tools pass a fixed seed. `BattleOmens.after_rounds` takes the rounds that offer a choice; the campaign's rounds and first level are `OMEN_ROUNDS` and `OMEN_FIRST_LEVEL` in [campaign_balance.gd](../simulation/core/campaign_balance.gd).

## Campaign tuning to review

- All ten levels use the same 10×10 board and seed 12345. Each now has ten rounds. Quick play keeps its original ten waves with 200 starting gold and 100 shrine HP.
- Start campaign levels with 200 gold plus 255 for each preceding level. Each stage starts on an empty board. Stage-specific tower damage and shrine health live in [campaign_balance.gd](../simulation/core/campaign_balance.gd).
- Each level specifies its opening and final spawn intervals, enemy counts and HP multipliers. Intervals change evenly across the ten rounds. Counts and health follow a curve that climbs slowly and then steepest over rounds 8 to 10, so the last round is the hardest. Counts round down to introduce specialists gradually. A boss with a count from zero to one appears only in round ten. Each level’s own boss uses a fixed health multiplier. Every other enemy, including other bosses and spawned reinforcements, uses the current round’s. Each level also has its own enemy gates on the board edge: one on levels 1 and 2, two on levels 3 to 6 and three from level 7, on different sides each time and 6 to 8 tiles from the shrine.
- Each level also sets the shrine and the base leak damage. A leaked grunt costs 4% to 6% of the shrine on levels 8 to 10. A leaked Iron Colossus costs more than half. Damage ranges from 1× to 4×. Final-round breakers drop to 4, 5, 10 and 7 on levels 6, 8, 9 and 10, because breakers that wreck towers turned a narrow loss into a collapse.
- Balance assumes a skilled player, and talents carry the later levels. `tests/helpers/campaign_montecarlo_cli.gd` plays 100 skilled players per level. Each follows the level's Planner build order with up to eight neighbouring steps swapped, and 30% of them spend each round's gold a round late. They repair towers that fall below half health. With the talents earned on the way (2 points per earlier level), they win 80% to 100% of runs on each level. Without talents they win 100%, 69% and 10% of levels 1 to 3 and at most 3% of any later level. With `talents=chained`, each player plays the levels in order and earns the band its result gives; all 100 finish the campaign, winning 83% to 100% of levels at the first try. Each level's build order uses only the defenses and tiers that level unlocks: archers and walls on level 1, frost from 2, cannons from 3, lightning from 4, Support from 5, and flame and tier 3 from 6. `tests/helpers/campaign_harness_cli.gd` plays scripted strategies on five seeds. The Planner wins levels 1 and 2 without talents and every level with the talents it earns. Archer spam wins level 1 only. The engine regression suites check both runners, and an empty board loses every level. Human difficulty still needs playtesting.
- Those numbers are without omens (`omens=none`), and levels 1 and 2 offer none. By default the simulated players take a random card at each offer. With earned talents they then win 78% to 99% of runs on each level from 3 to 10. Without talents they win 27% of level 3, 12% of level 4, 16% of level 6, 10% of level 8 and at most 1% of any other. With `talents=chained` all 100 finish the campaign, winning 90% to 100% of levels at the first try. `omens=each` compares every omen on every level that offers them. Glass Bastion is the gamble: taken alone it costs 18 points on level 3, 7 on level 5 and 3 on level 4, stays within 4 points of no omen on levels 6 to 9 and gains 8 on level 10. War Drums gains 13 points on level 7 and 9 on level 3, but loses 7 on level 6 and 23 on level 10. Black Frost gains 14 on level 3 and loses 7 and 12 on levels 9 and 10. Blood Moon loses 13 on level 4 and gains 15 and 13 on levels 3 and 6.
- For custom simulations, BalanceConfig accepts `tower_damage_multiplier`, `enemy_hp_multiplier` and `wave_hp_scaling`. Their defaults are 1, 1 and false. The standalone ten-wave run keeps these defaults.

- Woodland (1–3), autumn hills (4–6), snowy highlands (7–9) and a volcanic courtyard (10) each have hand-laid paths and scattered vegetation. Trails and plants are decorative. Before each wave a dark trail with gold arrows marks the actual routes and every level keeps the same build rules. Quick play keeps the original faction board. Extra campaign enemies share silhouettes and use colour variants. Distinct silhouettes and per-level maps remain future art work.

## Playthrough

- On Mac use **Play Demo.command**. It finds the local engine in `.tools`, then Applications or PATH. The engine is excluded from version control.
- Tap an empty tile to open the build wheel, then tap a defense to build it. Tapping anywhere else closes the wheel. You can also press and hold the tile for 0.2 seconds, slide onto a defense and release. Release in the middle, outside the ring or on a greyed option to cancel; a greyed option says why. Hold a placed defense for its upgrades, repair and sale. A quick tap selects it and shows its range and details. You can also open **Add** in the sidebar and drag a tower or wall onto the board. Tapping an enemy’s tile inspects the enemy first. You can also tap a defense first, then slide your finger across the board to aim. Lift on a green outline to build. A red outline or a drop outside the board costs nothing.
- Upgrading a wall or tower restores its full HP. During or between waves, hold a damaged wall or tower and release on **Repair**, tap **Repair** in its panel, or select it and press R, to restore all HP. A wall costs its original price plus every upgrade. A tower costs the share of that total that matches its missing health, so a tower at half health costs half. Repair costs do not increase the sell value.
- Build before or during waves. Each tower or wall takes one tile. Choose a defense in **Add** and hold Shift while clicking to place several. Holding Shift as you release on a wheel option or press a number key also keeps that defense armed. Release Shift to clear the tool. Ground enemies block their current tile. An invalid one lets you try again. Right-click, press Esc or click the same tool to cancel. Between waves, gold arrows on a dark trail show the way enemies will walk from each gate to the shrine. If your defenses seal every route, ground enemies break through the cheapest wall or tower: they walk up to it and attack it in melee. Red crosses show where. Sell towers and walls between waves from the wheel, the **Sell** button in the selection panel or S; the button shows the refund. Anything bought since the last wave started refunds in full.
- Click **Start wave** in the sidebar or press Space to start. During a wave, the same button and Space pause or resume play. **Settings** also works between waves. Adjust or mute sound effects and music separately, hide enemy health bars or reduce combat motion without changing the simulation. Music starts at 60%. Preferences persist between sessions. Choose 1×, 2×, 3× or 4× in settings or cycle with Speed. The saved speed applies on resume. Hold a tower or wall, or select it and tap an upgrade button in its panel or press Q or E, to choose an upgrade branch, including during combat. Each button shows its price. A greyed button says why: more gold needed, tier 3 not yet unlocked or max tier. Tower sales are available between waves. Retry resets the session.
- The settings menu lists the hotkeys:

  | Key | Action |
  |---|---|
  | Space | Start the next wave, or pause and resume during one |
  | Esc | Close the wheel, clear the selection or tool, then open or close settings |
  | 1 to 7 | Build the defense in that wheel position on the tile under the pointer, or pick it in an open build wheel. The order follows the level’s unlocked defenses: bolt, cannon, frost, fire, lightning and support towers, then the wall. |
  | Q, E | Buy the first or second upgrade of the selected defense |
  | S | Sell the selected defense between waves |
  | R | Repair the selected wall |
  | Shift | Keep the chosen defense armed to place several |
  | Right-click | Cancel the wheel, selection or tool |

  A hotkey does exactly what releasing on the same option does. It refuses with the same message when the option is unaffordable, locked or blocked.
- A tested Quick play opening uses bolt towers (Seraph Ballista or Hex Crossbow) at column 3, row 3 and column 7, row 3, counting from one. Take the first affordable upgrade on each in order. Add a cannon at column 5, row 2 when 120 gold remains. Continue upgrading in placement order.

## Decisions to revisit

- The demo uses six available towers, fixed base stats and the first ten authored waves. Review the opening budget, siege readability, wall resale and whether to require a boss kill.
- Use Godot 4.8 and GUT 9.6.1 as the tested pair. Keep the Python balance assistant optional. Its locked packages were refreshed on Python 3.13. No live model calls are needed for the demo.
- Regenerate PNGs by running `scripts/scenery_art.py`, `scripts/pixel_art.py`, `scripts/unit_art.py`, `scripts/death_art.py`, `scripts/comic_art.py` and `scripts/story_art.py` in that order with `uv run --project balance_ai --locked python`, sound effects with `uv run --project balance_ai --locked python scripts/chimes.py` and `scripts/comic_sounds.py`, and music with `uv run --project balance_ai --locked python scripts/music.py`. Assets are checked in so these tools are optional. `castles.png` holds four frames each of the neutral keep, the Radiant Order’s clockwork cathedral and the Shadow Covenant’s horned foundry. Quick play uses the saved side’s castle, and a battle without a side uses the Light one, like the towers. The neutral keep is only left on the level list of a save that has no side. [castle_art.gd](../ui/components/castle_art.gd) picks the castle for the battle board, hub and title screen.
- App and browser icons come from the same castles. After changing one, run `uv run --project balance_ai --locked python scripts/icons.py`. `scripts/build-game` also redraws them for every export. iPhones on iOS 18 or later and browser tabs show the Light castle in light mode and the Dark castle in dark mode. macOS, Windows and home screen bookmarks always use the Light castle.

## Names, skins and explanations

- Each side has its own name, lore and sprite for every tower and the wall, and its own name for every upgrade. Switching sides renames the codex too, whose discoveries both sides share. [defense_skin.gd](../ui/components/defense_skin.gd) is the only place that maps a defense id and a side to them. `towers_light.png` and `towers_dark.png` hold the idle frames in the same row order. Quick play uses the saved side, and saves without a side use Light. Stats, costs, rules and saved ids are the same on both sides.
- Every defense, upgrade and enemy says in plain words what it is, how it works and what it is good for or how to beat it. The words are the resource’s `description`. A number the rules also use is a placeholder, such as `{pierce}` or `{slow:pct}`, which [field_guide.gd](../ui/components/field_guide.gd) fills from the same resource. Lore stays separate and shows only in the codex.
- Each tile of the build list shows its name, price and a few words on what it does. Press and hold an option in the build wheel to read its full explanation, then slide off to cancel. A selected defense shows what each upgrade changes. Tapping an enemy during a wave explains it and how to counter it. The codex keeps all of it.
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

`scripts/music.py` holds the note data. It writes one MIDI file per theme to `assets/music/src/` and renders each to a 16-bit mono 22,050 Hz WAV loop with a small synthesizer. Note tails and echoes wrap around the loop point.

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

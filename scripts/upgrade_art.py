"""Draw the small changes each upgrade makes to its tower or wall.

Run from repo root. Every upgrade is a short list of marks laid over the defense that
unit_art.py draws, before it is outlined: a new color here, a gem, a chain or a drip of
tar there. A tier 3 upgrade keeps the marks of the tier 2 upgrade it grew from.
"""

from collections.abc import Callable
from math import cos, sin, tau

from PIL import Image
from unit_art import (
    AURAS,
    BONE,
    BRASS,
    CELL,
    CREAM,
    FRAMES,
    GLASS,
    GOLD,
    HELL_FIRE,
    HOLY_FIRE,
    INK,
    IVORY,
    OUT,
    RED,
    RIM,
    SIDES,
    STEEL,
    TOWERS,
    VOID,
    Pen,
    dark,
    fire,
    gear,
    light,
    rgb,
)

Mark = Callable[[Pen, int], None]
Points = list[tuple[float, float]]
Box = tuple[int, int, int, int]

# One column block of four frames each, in the order of UPGRADE_BRANCHES in
# ui/components/defense_skin.gd.
BRANCHES = ("A", "B", "A1", "A2", "B1", "B2")
ALL: Box = (0, 0, 31, 31)
# Above the runelight along the foot of every Covenant defense, which never changes.
BODY: Box = (0, 0, 31, 22)
ICE, RIME, TAR, AMBER = "#8fdcff", "#e6faff", "#18121f", "#e08a1e"
SPARK, BLOOD, COPPER, JADE = "#fff27a", "#e0403c", "#c9743f", "#5fd08a"


def swap(old: str, new: str, box: Box = ALL) -> Mark:
    """Repaint one color of the defense, with its lit and shaded tones."""

    def draw(p: Pen, _: int) -> None:
        tones = {
            (*rgb(tone(old)), 255): (*rgb(tone(new)), 255)
            for tone in (str, dark, light)
        }
        for x in range(box[0], box[2] + 1):
            for y in range(box[1], box[3] + 1):
                pixel = p.im.getpixel((x, y))
                for before, after in tones.items():
                    if pixel == before:
                        p.im.putpixel((x, y), after)

    return draw


def dot(x: int, y: int, color: str, w: int = 1, h: int = 1) -> Mark:
    return lambda p, _: p.dot(x, y, color, w, h)


def dots(points: list[tuple[int, int]], color: str, w: int = 1, h: int = 1) -> Mark:
    def draw(p: Pen, _: int) -> None:
        for x, y in points:
            p.dot(x, y, color, w, h)

    return draw


def pulse(x: int, y: int, colors: list[str], w: int = 1, h: int = 1) -> Mark:
    """A light that steps through one color a frame."""
    return lambda p, i: p.dot(x, y, colors[i], w, h)


def line(points: Points, color: str, width: int = 1) -> Mark:
    return lambda p, _: p.line(points, color, width)


def poly(points: Points, color: str) -> Mark:
    return lambda p, _: p.poly(points, color)


def ball(x: float, y: float, r: float, color: str) -> Mark:
    return lambda p, _: p.ball(x, y, r, r, color)


def ring(box: Box, color: str) -> Mark:
    return lambda p, _: p.d.ellipse(box, outline=color)


def cog(x: float, y: float, r: float, color: str) -> Mark:
    return lambda p, i: gear(p, x, y, r, i / 4, color, 6)


def flame(x: int, y: int, w: int, h: int, tones: list[str]) -> Mark:
    return lambda p, i: fire(p, x, y, w, h, i, tones)


def shard(x: int, y: int, h: int, color: str, half: int = 1) -> Mark:
    """A spike on row `y`: up for a positive height, hanging down for a negative one."""

    def draw(p: Pen, _: int) -> None:
        p.poly([(x - half, y), (x + half, y), (x, y - h)], color)
        p.line([(x - half, y), (x, y - h)], light(color))

    return draw


def drips(tops: list[tuple[int, int, int]], color: str) -> Mark:
    """Runs of something thick: x, y and length, with a wet glint on each."""

    def draw(p: Pen, _: int) -> None:
        for x, y, h in tops:
            p.dot(x, y, color, 2, h)
            p.dot(x, y + h, color)
            p.dot(x, y + 1, light(color))

    return draw


def arc(paths: list[Points], color: str) -> Mark:
    """Lightning that takes another path every frame."""

    def draw(p: Pen, i: int) -> None:
        p.line(paths[i % len(paths)], color, 2)
        p.line(paths[i % len(paths)], "#ffffff")

    return draw


def chain(start: tuple[int, int], end: tuple[int, int], links: int, color: str) -> Mark:
    def draw(p: Pen, _: int) -> None:
        for k in range(links):
            x = start[0] + (end[0] - start[0]) * k // (links - 1)
            y = start[1] + (end[1] - start[1]) * k // (links - 1)
            p.dot(x, y, color if k % 2 else dark(color), 2, 2)

    return draw


def eye(x: int, y: int, color: str, pupil: str = INK) -> Mark:
    """A slit eye six pixels wide that looks about."""

    def draw(p: Pen, i: int) -> None:
        p.dot(x - 2, y - 1, color, 4, 4)
        p.dot(x - 3, y, color, 6, 2)
        p.dot(x - 1 + [0, 0, 1, 0][i], y - 1, pupil, 2, 4)

    return draw


def skull(x: int, y: int, color: str = BONE) -> Mark:
    def draw(p: Pen, _: int) -> None:
        p.dot(x - 2, y, color, 5, 4)
        p.dot(x - 1, y + 4, color, 3)
        p.dot(x - 1, y + 2, INK)
        p.dot(x + 1, y + 2, INK)

    return draw


def around(x: float, y: float, rx: float, ry: float, count: int, color: str) -> Mark:
    """Studs in a ring that turns with the machine."""

    def draw(p: Pen, i: int) -> None:
        for k in range(count):
            a = (k + i / 4) * tau / count
            p.dot(x + rx * cos(a), y + ry * sin(a), color, 2, 2)

    return draw


# defense -> branch -> marks. The Radiant Order gilds, glazes and hangs banners.
LIGHT: dict[str, dict[str, list[Mark]]] = {
    "archer": {
        # Seraph's Eye: a gold bolt head and an eye in the winch.
        "A": [
            swap(GLASS, GOLD, (11, 0, 20, 5)),
            swap("#e6faff", CREAM, (11, 0, 20, 5)),
            eye(16, 14, "#ffffff", "#2f7fc0"),
        ],
        # Quick Wings: blue flight feathers.
        "B": [swap("#d9cdb4", "#8cc6e6")],
        # Last Rites: a red bolt head and red stoles down the chapel.
        "A1": [
            swap(GOLD, BLOOD, (11, 0, 20, 5)),
            swap(CREAM, "#ffb0a0", (11, 0, 20, 5)),
            dots([(11, 20), (19, 20)], RED, 2, 6),
            dots([(11, 26), (19, 26)], GOLD, 2),
        ],
        # Swift Justice: gilded feathers and a small wing on each buttress.
        "A2": [
            swap("#d9cdb4", GOLD),
            poly([(8, 26), (2, 20), (3, 24), (6, 27)], IVORY),
            poly([(23, 26), (29, 20), (28, 24), (25, 27)], IVORY),
        ],
        # Clockwork Volley: two more bolts and the gears to load them.
        "B1": [
            dots([(11, 5), (20, 5)], BRASS, 1, 8),
            shard(11, 5, 3, GLASS),
            shard(20, 5, 3, GLASS),
            cog(8, 24, 3, GOLD),
            cog(23, 24, 3, GOLD),
        ],
        # Dawn Piercer: a burning bolt head, barbed all the way down.
        "B2": [
            swap(GLASS, "#ff8a3a", (11, 0, 20, 5)),
            swap("#e6faff", "#ffe0a0", (11, 0, 20, 5)),
            line([(12, 8), (15, 6), (16, 6), (19, 8)], "#ffc25a"),
            line([(12, 11), (15, 9), (16, 9), (19, 11)], "#ffc25a"),
            swap(GLASS, "#ffb35a", (13, 20, 18, 28)),
        ],
    },
    "cannon": {
        # Cathedral Gun: a gilded barrel.
        "A": [swap(IVORY, "#f0c868", (6, 0, 31, 19))],
        # Long Barrel: a barrel of blued steel.
        "B": [swap(IVORY, "#9dbbe0", (6, 0, 31, 19))],
        # Siegebreaker: a red muzzle and an iron ram on the carriage.
        "A1": [
            swap(GOLD, BLOOD, (20, 0, 31, 10)),
            dot(22, 22, "#6c7590", 8, 5),
            dot(22, 22, STEEL, 8),
            dots([(24, 24), (27, 24)], CREAM),
        ],
        # Starburst Shell: a star on the wheel and shells ready to go.
        "A2": [
            line([(8, 21), (16, 21)], "#ffffff"),
            line([(12, 17), (12, 25)], "#ffffff"),
            dot(11, 20, BLOOD, 3, 3),
            ball(21, 25, 2, BLOOD),
            ball(26, 25, 2, GLASS),
            ball(23, 21, 2, GOLD),
        ],
        # Steam Lance: a line of blue heat along the barrel.
        "B1": [
            line([(11, 16), (24, 6)], "#2f9fe0", 2),
            line([(11, 16), (24, 6)], "#dff8ff"),
            pulse(26, 3, ["#5cc0ea", "#a8e8ff", "#ffffff", "#a8e8ff"], 3, 3),
        ],
        # Organ Gun: a rank of small brass pipes behind the wheel.
        "B2": [
            dot(19, 17, INK, 10, 10),
            dots([(20, 18), (23, 18), (26, 18)], GOLD, 2, 9),
            dots([(20, 18), (23, 18), (26, 18)], CREAM, 2),
            dots([(21, 20), (24, 20), (27, 20)], dark(GOLD), 1, 7),
        ],
    },
    "frost": {
        # Blizzard Veil: snow on the arch and the shoulders.
        "A": [
            swap(GOLD, RIME, (3, 0, 28, 11)),
            dots([(1, 11), (26, 11)], "#ffffff", 5, 2),
        ],
        # Glass Icicle: long icicles inside the arch.
        "B": [
            swap(GOLD, "#cfe2f0", (3, 0, 28, 11)),
            swap(BRASS, "#7f9cc0", (3, 0, 28, 11)),
            shard(8, 10, -8, ICE),
            shard(23, 10, -8, ICE),
        ],
        # Frozen Vigil: the pillars freeze and crystals grow at their feet.
        "A1": [
            swap(IVORY, "#a9d6f2"),
            shard(7, 28, 7, ICE, 2),
            shard(24, 28, 7, ICE, 2),
            shard(10, 28, 4, RIME),
            shard(21, 28, 4, RIME),
        ],
        # Bitter Frost: a deep blue heart and thorns of ice.
        "A2": [
            swap(GLASS, "#4b57d8"),
            swap(BRASS, "#7a86d8", (8, 9, 23, 22)),
            shard(8, 26, 5, "#6a78ee"),
            shard(23, 26, 5, "#6a78ee"),
        ],
        # Glacial Spear: a great spear of ice through the censer.
        "B1": [
            shard(15, 21, -6, ICE, 3),
            shard(15, 5, 5, ICE, 3),
            swap(BRASS, "#6f9cc4", (8, 9, 23, 22)),
        ],
        # Shattered Glass: a cracked globe and flying splinters.
        "B2": [
            line([(12, 13), (15, 16), (14, 19)], INK),
            line([(15, 16), (19, 14)], INK),
            shard(10, 24, 4, "#ffffff"),
            shard(21, 25, 4, "#ffffff"),
            dots([(3, 15), (4, 20), (27, 14), (28, 21)], GLASS, 1, 3),
        ],
    },
    "flame": {
        # Noonday Fire: every ray burns white gold.
        "A": [
            swap("#f58a2e", "#fff0a0"),
            swap("#7a2a1c", "#c2481c"),
            swap(BRASS, "#ffe07a", (8, 16, 24, 20)),
        ],
        # Focused Sun: a blue lens round the fire.
        "B": [ring((9, 4, 22, 17), GLASS), dot(11, 6, "#ffffff", 2, 2)],
        # Blazing Ground: fire along the foot.
        "A1": [flame(7, 28, 7, 7, HOLY_FIRE), flame(24, 28, 7, 7, HOLY_FIRE)],
        # Sacred Oil: amber oil runs down the chapel.
        "A2": [
            dot(9, 18, AMBER, 14, 2),
            drips([(10, 20, 5), (13, 20, 1), (19, 20, 3), (21, 20, 6)], AMBER),
        ],
        # Gilded Smelter: a golden chapel with molten metal in the window.
        "B1": [
            swap(IVORY, "#f0c868"),
            swap(GLASS, "#ff8a3a", (13, 20, 18, 28)),
            dot(15, 26, "#fff0a0", 2, 4),
        ],
        # Solar Flare: red rays and a crown of fire.
        "B2": [
            swap("#f58a2e", BLOOD),
            flame(5, 7, 5, 6, HOLY_FIRE),
            flame(26, 7, 5, 6, HOLY_FIRE),
        ],
    },
    "lightning": {
        # Linked Halos: a second halo round the foot of the coil.
        "A": [ring((8, 15, 23, 20), dark(GOLD)), ring((8, 14, 23, 19), GOLD)],
        # Arc Lantern: a lit lamp at the tip and in the window.
        "B": [
            ball(15.5, 8, 3.4, "#ffd873"),
            dot(14, 6, "#ffffff", 2, 2),
            swap(GLASS, "#ffd24a", (13, 20, 18, 28)),
        ],
        # Storm Spire: blue halos and a steel spire through them.
        "A1": [swap(GOLD, "#6fc4f0", (3, 0, 28, 20)), shard(15, 9, 9, STEEL, 2)],
        # Heaven's Bolt: white-hot windings and a bolt on the chapel door.
        "A2": [
            swap("#d98b3a", SPARK),
            dot(13, 21, INK, 6, 7),
            dots([(16, 21), (15, 22), (16, 24), (15, 25), (14, 26)], SPARK, 2),
            dot(14, 23, SPARK, 4),
        ],
        # Silencing Light: a pale violet halo and windings.
        "B1": [
            swap(GOLD, "#b49cf0", (3, 0, 28, 10)),
            swap("#d98b3a", "#9a86d8"),
            swap("#ffd873", "#d9c8ff"),
        ],
        # Thunder Jar: a charged glass jar on each side.
        "B2": [
            dots([(3, 21), (24, 21)], "#7fd0f0", 5, 7),
            dots([(3, 20), (24, 20)], BRASS, 5, 2),
            pulse(5, 23, [SPARK, "#ffffff", SPARK, GOLD], 1, 4),
            pulse(26, 23, ["#ffffff", SPARK, GOLD, SPARK], 1, 4),
        ],
    },
    "support": {
        # War Hymn: red banners on the case.
        "A": [
            dots([(8, 21), (20, 21)], RED, 4, 5),
            dots([(8, 26), (11, 26), (20, 26), (23, 26)], RED),
            dots([(9, 22), (21, 22)], GOLD, 2, 2),
        ],
        # Marking Bell: a bell where the gear was.
        "B": [
            dot(11, 19, INK, 10, 9),
            poly([(12, 26), (13, 21), (15, 19), (16, 19), (18, 21), (19, 26)], GOLD),
            line([(13, 25), (14, 21)], CREAM),
            dot(15, 27, BLOOD, 2),
        ],
        # Grand Chorus: silvered pipes under a gold star.
        "A1": [
            swap("#e6c98a", "#dfe8f4"),
            dot(14, 5, "#ffffff", 5),
            dot(16, 3, "#ffffff", 1, 5),
            dot(16, 5, BLOOD),
        ],
        # Mending Chorus: green glass and a healer's cross.
        "A2": [
            swap(GLASS, JADE),
            swap("#e6c98a", "#a9d8a0"),
            dot(13, 22, "#ffffff", 6, 2),
            dot(15, 20, "#ffffff", 2, 6),
        ],
        # All-Seeing Eye: a great eye over the pipes.
        "B1": [
            poly([(9, 13), (13, 9), (18, 9), (22, 13), (18, 17), (13, 17)], INK),
            poly([(10, 13), (14, 10), (17, 10), (21, 13), (17, 16), (14, 16)], CREAM),
            dot(14, 11, GLASS, 4, 5),
            dot(15, 12, INK, 2, 3),
        ],
        # Crushing Toll: heavy iron bands and a dark bell.
        "B2": [
            swap(GOLD, "#7f8fd0", (11, 19, 20, 27)),
            dot(4, 14, "#59618a", 24, 2),
            dot(4, 14, STEEL, 24),
            swap("#e6c98a", "#b4b9dc"),
        ],
    },
    "wall": {
        # Brass Bracing: two upright straps.
        "A": [
            dots([(9, 12), (20, 12)], GOLD, 3, 18),
            dots([(11, 12), (22, 12)], dark(GOLD), 1, 18),
            dots([(10, 15), (10, 25), (21, 15), (21, 25)], CREAM),
        ],
        # Stunning Chime: gold bells between the battlements.
        "B": [
            dots([(9, 8), (19, 8)], GOLD, 4, 4),
            dots([(10, 7), (20, 7)], CREAM, 2),
            dots([(10, 12), (20, 12)], INK, 2),
            swap(GLASS, "#ffd24a", (12, 17, 19, 23)),
        ],
        # Cathedral Wall: gilded battlements and a rose window.
        "A1": [
            swap(IVORY, "#f0c868", (0, 0, 31, 11)),
            ball(15.5, 20, 5, GLASS),
            line([(11, 20), (20, 20)], CREAM),
            line([(15, 16), (15, 25)], CREAM),
            dot(14, 19, BLOOD, 3, 3),
        ],
        # Mirrored Brass: polished plates that throw blows back.
        "A2": [
            swap(IVORY, "#c4dcf0", (0, 12, 31, 31)),
            line([(3, 24), (8, 16)], "#ffffff", 2),
            line([(24, 24), (28, 17)], "#ffffff", 2),
            shard(6, 4, 3, STEEL),
            shard(16, 4, 3, STEEL),
            shard(26, 4, 3, STEEL),
        ],
        # Thunder Gate: lightning along the battlements.
        "B1": [
            swap(GLASS, SPARK),
            arc(
                [
                    [(6, 4), (11, 7), (15, 3), (21, 6), (26, 3)],
                    [(6, 3), (10, 5), (16, 5), (20, 3), (26, 5)],
                ],
                "#4fb4f0",
            ),
        ],
        # Sticky Amber: amber tips and slow golden drips.
        "B2": [
            swap(IVORY, AMBER, (0, 0, 31, 7)),
            swap(GOLD, AMBER, (0, 0, 31, 7)),
            dot(2, 12, AMBER, 28, 2),
            drips(
                [(3, 14, 5), (8, 14, 2), (13, 14, 1), (20, 14, 3), (27, 14, 7)], AMBER
            ),
        ],
    },
}

# The Shadow Covenant adds teeth, chains, blood and tar.
DARK: dict[str, dict[str, list[Mark]]] = {
    "archer": {
        # Evil Eye: the lens opens into a yellow eye.
        "A": [dot(13, 14, "#7a2030", 6, 5), eye(16, 15, "#ffd45c")],
        # Frenzy Crank: red-hot horns.
        "B": [swap(RIM, "#ff7a5c", (0, 0, 31, 17))],
        # Executioner: an axe head for a bolt.
        "A1": [
            dot(11, 1, INK, 10, 9),
            poly([(14, 4), (10, 1), (8, 5), (10, 9), (14, 6)], STEEL),
            poly([(17, 4), (21, 1), (23, 5), (21, 9), (17, 6)], STEEL),
            line([(10, 1), (8, 5), (10, 9)], "#ffffff"),
            line([(21, 1), (23, 5), (21, 9)], BLOOD),
            dot(15, 1, RED, 2, 12),
        ],
        # Bloodhound: bone horn tips and a row of fangs.
        "A2": [
            swap(RIM, BONE, (0, 0, 31, 17)),
            dot(11, 20, INK, 10, 3),
            dots([(11, 20), (14, 20), (17, 20), (20, 20)], BONE, 1, 2),
        ],
        # Chain Repeater: two more bolts and a feed chain.
        "B1": [
            dots([(11, 5), (20, 5)], RED, 1, 8),
            shard(11, 6, 4, VOID),
            shard(20, 6, 4, VOID),
            chain((6, 20), (24, 20), 10, GOLD),
        ],
        # Impaler: a barbed steel bolt and stakes on the slab.
        "B2": [
            swap(VOID, STEEL, (11, 0, 20, 9)),
            line([(12, 11), (15, 9), (16, 9), (19, 11)], STEEL),
            shard(3, 22, 6, STEEL),
            shard(28, 22, 6, STEEL),
        ],
    },
    "cannon": {
        # Grand Bombard: a copper rim.
        "A": [swap("#6d6385", COPPER, BODY)],
        # Long Maw: teeth round the mouth.
        "B": [
            shard(8, 8, -4, BONE),
            shard(13, 9, -4, BONE),
            shard(18, 9, -4, BONE),
            shard(23, 8, -4, BONE),
        ],
        # Wrecker's Doom: a black belt with a skull for a buckle.
        "A1": [
            swap(RED, "#2c2440", BODY),
            dot(12, 13, INK, 8, 7),
            skull(16, 14),
        ],
        # Bone Shrapnel: ribs down the sides.
        "A2": [
            swap(RIM, BONE, (0, 0, 31, 10)),
            line([(7, 12), (10, 14), (8, 20)], BONE),
            line([(24, 12), (21, 14), (23, 20)], BONE),
            line([(12, 12), (14, 14), (13, 20)], BONE),
            line([(19, 12), (17, 14), (18, 20)], BONE),
        ],
        # Iron Skewer: a steel spike standing in the mouth.
        "B1": [
            dot(15, 2, STEEL, 2, 6),
            shard(15, 3, 3, "#e6eefc", 2),
            swap(RED, "#4f6fae", BODY),
        ],
        # Iron Rain: a rack of spare bombs.
        "B2": [
            ball(7, 20, 2.4, "#6c6488"),
            ball(13, 20, 2.4, "#6c6488"),
            ball(19, 20, 2.4, "#6c6488"),
            ball(25, 20, 2.4, "#6c6488"),
            dots([(8, 17), (14, 17), (20, 17), (26, 17)], "#ffb03c", 1, 2),
        ],
    },
    "frost": {
        # Howling Cold: the soul screams and the pipe freezes over.
        "A": [
            swap(RED, "#5a9fd4", BODY),
            pulse(15, 14, ["#27386e"] * 4, 3, 3),
            dot(17, 4, "#f0fcff", 8, 2),
        ],
        # Ice Fang: two long fangs over the glass.
        "B": [shard(11, 7, -11, RIME), shard(21, 7, -11, RIME)],
        # Frozen Chains: the tank is chained shut.
        "A1": [
            chain((8, 8), (22, 8), 8, STEEL),
            chain((8, 18), (22, 18), 8, STEEL),
            dot(14, 17, INK, 5, 5),
            dot(15, 18, GOLD, 3, 3),
        ],
        # Frostbite: red eyes and a jaw of ice.
        "A2": [
            swap("#27386e", "#5c1838", (10, 7, 21, 21)),
            shard(11, 21, 5, "#ffffff"),
            shard(14, 21, 4, "#ffffff"),
            shard(18, 21, 4, "#ffffff"),
            shard(21, 21, 5, "#ffffff"),
        ],
        # Black Icicle: the ice turns black.
        "B1": [
            swap(RIME, "#35205e"),
            swap("#f0fcff", "#5b3a92"),
            shard(16, 4, 4, VOID, 2),
        ],
        # Soulshatter: violet glass, cracked across.
        "B2": [
            swap("#3d6fb8", "#7a45c0"),
            line([(22, 8), (19, 9), (20, 13), (22, 15)], "#ffffff"),
            line([(8, 21), (10, 18), (9, 15), (11, 12)], "#ffffff"),
            shard(4, 22, 5, "#c58bff"),
            shard(28, 22, 4, "#c58bff"),
        ],
    },
    "flame": {
        # Inferno: the whole boiler glows.
        "A": [swap(RED, "#e0602a", BODY), swap("#ffc27a", "#fff0a0", BODY)],
        # Searing Jet: a blue flame from the stack.
        "B": [
            swap(HELL_FIRE[0], "#2a5fd8", (15, 0, 31, 9)),
            swap(HELL_FIRE[1], "#4fb4f0", (15, 0, 31, 9)),
            swap(HELL_FIRE[2], "#e6faff", (15, 0, 31, 9)),
        ],
        # Scorched Earth: fire on the slab.
        "A1": [flame(4, 23, 7, 8, HELL_FIRE), flame(27, 23, 7, 7, HELL_FIRE)],
        # Clinging Pitch: black pitch runs down the boiler.
        "A2": [
            line([(7, 10), (10, 9), (18, 9), (21, 11)], TAR, 3),
            drips([(4, 11, 7), (8, 11, 2), (12, 11, 2), (17, 11, 1), (22, 11, 8)], TAR),
        ],
        # Iron Melter: steel plate round a white-hot firebox.
        "B1": [
            swap(RED, "#7d8aa8", BODY),
            swap("#ff7a2a", "#ffe9a0", (8, 15, 20, 20)),
            swap("#ff9c3c", "#fff6d0", (8, 15, 20, 20)),
            swap("#ffc95c", "#ffffff", (8, 15, 20, 20)),
        ],
        # Dragon Breath: eyes, horns and teeth.
        "B2": [
            dots([(9, 11), (17, 11)], "#ffd45c", 3, 2),
            dots([(10, 11), (18, 11)], INK, 1, 2),
            line([(12, 9), (12, 6), (10, 4)], BONE, 2),
            line([(17, 9), (17, 6), (19, 4)], BONE, 2),
            dots([(9, 15), (12, 15), (15, 15), (18, 15)], BONE, 2, 2),
            dots([(10, 19), (13, 19), (16, 19)], BONE, 2, 2),
        ],
    },
    "lightning": {
        # Storm Chains: brass links round the wheel.
        "A": [around(15, 11.5, 7.4, 6.6, 8, GOLD)],
        # Endless Arc: a cold blue heart.
        "B": [swap(VOID, "#2fb4e8", (7, 4, 24, 20))],
        # Thunder Crown: gilded spikes.
        "A1": [swap(RIM, "#f2c04a", (0, 0, 31, 21))],
        # Overload: a red heart about to burst.
        "A2": [
            swap(VOID, "#ff3f56", (7, 4, 24, 20)),
            swap("#1b0f33", "#5a1030", (7, 4, 24, 20)),
        ],
        # Hex of Silence: a seal of iron across the heart.
        "B1": [
            line([(10, 7), (21, 17)], INK, 4),
            line([(21, 7), (10, 17)], INK, 4),
            line([(10, 7), (21, 17)], "#e25cc0", 2),
            line([(21, 7), (10, 17)], "#e25cc0", 2),
        ],
        # Storm Cauldron: a copper bowl that holds the charge.
        "B2": [
            poly([(5, 15), (26, 15), (22, 22), (9, 22)], COPPER),
            line([(5, 15), (26, 15)], light(COPPER)),
            pulse(9, 18, [SPARK, "#ffffff", SPARK, GOLD], 14, 1),
        ],
    },
    "support": {
        # War Howl: blood-red trumpets.
        "A": [swap(COPPER, "#b8323c"), swap("#f0b070", "#ff8a7a")],
        # Death Mark: a skull on the throat.
        "B": [dot(12, 8, INK, 8, 7), skull(16, 9)],
        # Taskmaster: gold rims and a gold cap.
        "A1": [
            swap("#ff8a7a", "#ffd45c"),
            swap("#6d6385", GOLD, (9, 0, 22, 7)),
            swap(RIM, CREAM, (9, 0, 22, 7)),
        ],
        # Black Smithy: black trumpets with an anvil between them.
        "A2": [
            swap("#b8323c", "#3a3348"),
            swap("#ff8a7a", "#8d8494"),
            dot(10, 15, INK, 12, 7),
            dot(11, 16, STEEL, 10, 2),
            dot(14, 18, "#6c7590", 4, 2),
            dot(12, 20, STEEL, 8, 1),
            pulse(18, 14, ["#ffb03c", "#ffe08a", "#ff7a2a", "#ffb03c"], 2, 2),
        ],
        # Thousand Eyes: an eye in each trumpet.
        "B1": [eye(6, 10, "#ffe45c"), eye(25, 10, "#ffe45c")],
        # Wardbreaker: cold steel trumpets that crackle.
        "B2": [
            swap(COPPER, "#5a78b4"),
            swap("#f0b070", "#a8d4f4"),
            arc(
                [
                    [(6, 9), (9, 6), (12, 9)],
                    [(25, 9), (22, 6), (19, 9)],
                    [(6, 13), (9, 15), (12, 12)],
                    [(25, 13), (22, 15), (19, 12)],
                ],
                "#6fdcff",
            ),
        ],
    },
    "wall": {
        # Riveted Plate: steel over the red.
        "A": [
            swap(RED, "#8794b4"),
            dots([(6, 20), (9, 20), (14, 20), (17, 20), (21, 20), (24, 20)], INK),
        ],
        # Jolt Plates: copper plates with yellow warning marks.
        "B": [
            swap(RED, "#b8693a"),
            line([(6, 21), (9, 16)], SPARK),
            line([(14, 21), (17, 16)], SPARK),
            line([(21, 21), (24, 16)], SPARK),
        ],
        # Black Fortress: battlements of black stone, edged in gold.
        "A1": [
            dots([(1, 5), (7, 5), (20, 5), (26, 5)], "#2c2440", 5, 6),
            dots([(1, 5), (7, 5), (20, 5), (26, 5)], GOLD, 5),
            swap("#6d6385", "#2c2440", (0, 11, 31, 14)),
            swap("#8794b4", "#4c5674"),
        ],
        # Spiked Wall: bloody tips and spikes through the plate.
        "A2": [
            dots([(4, 4), (9, 4), (22, 4), (27, 4)], BLOOD, 1, 4),
            dot(15, 2, BLOOD, 2, 4),
            shard(8, 23, 7, "#e6eefc", 2),
            shard(16, 23, 7, "#e6eefc", 2),
            shard(24, 23, 7, "#e6eefc", 2),
        ],
        # Shock Wall: lightning from spike to spike.
        "B1": [
            arc(
                [
                    [(4, 5), (9, 8), (15, 3), (22, 7), (27, 5)],
                    [(4, 7), (9, 4), (15, 6), (22, 4), (27, 7)],
                ],
                "#6fdcff",
            ),
            swap("#ffc27a", "#6fdcff"),
        ],
        # Tar Wall: black tips and tar down the plate.
        "B2": [
            swap(RIM, TAR, (0, 0, 31, 10)),
            swap("#8d80ad", TAR, (0, 0, 31, 10)),
            swap("#e0d4f6", "#5a5068", (0, 0, 31, 10)),
            dot(1, 11, TAR, 30, 3),
            drips([(2, 14, 6), (7, 14, 3), (13, 14, 7), (20, 14, 2), (26, 14, 5)], TAR),
        ],
    },
}
MARKS = {"light": LIGHT, "dark": DARK}


def marks(side: str, key: str, branch: str) -> list[Mark]:
    """What an upgrade adds, after what the upgrade below it added."""
    own = MARKS[side][key]
    return own[branch] if len(branch) == 1 else own[branch[0]] + own[branch]


def sheet(side: str) -> Image.Image:
    """One row per defense in TOWERS order, and four frames per upgrade across."""
    atlas = Image.new("RGBA", (CELL * FRAMES * len(BRANCHES), CELL * len(TOWERS)))
    for row, (key, pair) in enumerate(TOWERS.items()):
        for block, branch in enumerate(BRANCHES):
            for i in range(FRAMES):
                pen = Pen(CELL)
                pair[SIDES.index(side)](pen, i)
                for mark in marks(side, key, branch):
                    mark(pen, i)
                x = (block * FRAMES + i) * CELL
                atlas.paste(pen.outlined(AURAS[side]), (x, row * CELL))
    return atlas


if __name__ == "__main__":
    for name in SIDES:
        sheet(name).save(f"{OUT}upgrades_{name}.png")

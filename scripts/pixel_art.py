"""Paint the battlefields: ten campaign grounds, quick play's two and the lessons' two.

Run from repo root. Grounds take their size and shape from the rows in maps/campaign_maps.gd
and maps/lesson_maps.gd. Open air is left transparent.

A ground pixel the wind should leave alone (a road, a rock or a shrub) is saved one step
short of opaque. Nobody can see that, and the game plants its moving grass elsewhere.
"""

import itertools
import re
from math import sin
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

OUT = "assets/pixel/"
SIDE, TILE = 340, 34
STILL = 254

# Ground, shade, sunlit patches, trail rim, trail, foliage shade, leaf, tip, bloom.
BIOMES = [
    (
        "#4d8f58",
        "#3d7d55",
        "#68a65a",
        "#6d6a48",
        "#c09c66",
        "#1f5148",
        "#3f8f52",
        "#a3d062",
        "#ffc4d8",
    ),
    (
        "#a9744a",
        "#935f48",
        "#c08d52",
        "#7a4c40",
        "#dcb076",
        "#5e2f3c",
        "#c4532f",
        "#f7a03e",
        "#ffe08a",
    ),
    (
        "#a5c3d6",
        "#8cadc8",
        "#c3dce6",
        "#6f8cae",
        "#8a9db8",
        "#23485c",
        "#357076",
        "#79b3a8",
        "#f7ffff",
    ),
    (
        "#5a4a5e",
        "#46394f",
        "#6e5663",
        "#33283d",
        "#8a6c6c",
        "#2c2338",
        "#8c3f43",
        "#de6a3f",
        "#ffc35a",
    ),
]
NIGHT = (
    "#3d4a78",
    "#333d68",
    "#4b5a8c",
    "#2a2f55",
    "#6a6a98",
    "#1f2148",
    "#4a4390",
    "#7e74d0",
    "#ff9ad6",
)

# Old paths, drawn for a 340 px square and stretched to each map,
# independent of the live invasion routes.
TRAILS = [
    [(-12, 74), (74, 105), (116, 156), (202, 196), (275, 184), (352, 223)],
    [(90, 352), (116, 271), (91, 210), (132, 117), (214, 77), (352, 86)],
    [(-12, 233), (96, 186), (126, 92), (212, 62), (269, 131), (247, 236), (352, 293)],
    [(-12, 138), (104, 73), (198, 109), (224, 188), (182, 262), (196, 352)],
    [(352, 81), (257, 92), (190, 151), (97, 145), (45, 212), (109, 278), (352, 245)],
    [(48, 352), (74, 242), (141, 203), (251, 188), (288, 117), (207, 52), (-12, 79)],
    [(-12, 275), (109, 240), (163, 144), (244, 101), (352, 131)],
    [(263, 352), (207, 261), (250, 171), (191, 87), (102, 79), (-12, 144)],
    [(-12, 100), (75, 68), (130, 126), (101, 219), (201, 270), (261, 211), (352, 193)],
    [(69, 69), (271, 69), (271, 271), (69, 271), (69, 69)],
]


def layouts() -> list[list[str]]:
    """The campaign maps' rows of text, by level."""
    source = Path("maps/campaign_maps.gd").read_text(encoding="utf-8")
    blocks = source.split("\n\t[")[1:]
    return [re.findall(r'^\t\t"([.SX ]+)",$', block, re.M) for block in blocks]


def quick_layout() -> list[str]:
    """Quick play's rows of text, which stand one tab in."""
    source = Path("maps/campaign_maps.gd").read_text(encoding="utf-8")
    return re.findall(r'^\t"([.SX ]+)",$', source, re.M)


def lesson_layouts() -> dict[str, list[str]]:
    """The Learn to play maps' rows of text, by map id."""
    source = Path("maps/lesson_maps.gd").read_text(encoding="utf-8")
    blocks = re.findall(r'^\t"(\w+)":\n\t\[\n(.*?)^\t\],$', source, re.M | re.S)
    return {
        name: re.findall(r'^\t\t"([.SX ]+)",$', rows, re.M) for name, rows in blocks
    }


def cut_air(board: Image.Image, rows: list[str]) -> None:
    for (j, row), i in itertools.product(enumerate(rows), range(len(rows[0]))):
        if row[i] == " ":
            box = (i * TILE, j * TILE, (i + 1) * TILE, (j + 1) * TILE)
            board.paste((0, 0, 0, 0), box)


def ink(color: str) -> tuple[int, int, int, int]:
    red, green, blue = bytes.fromhex(color[1:7])
    return red, green, blue, STILL


def shrub(
    d: ImageDraw.ImageDraw, x: int, y: int, colors: tuple[str, ...], pine: bool
) -> None:
    shade, leaf, tip, bloom = [ink(color) for color in colors[5:]]
    line = ink("#1a1c38")
    d.ellipse((x - 10, y - 2, x + 11, y + 4), ink(colors[1]))
    if pine:
        for pad, fill in [(1, line), (0, shade)]:
            for i in range(3):
                w = 9 - i * 2 + pad
                bottom = y - 5 * i + pad
                d.polygon(
                    [(x - w, bottom), (x, bottom - 11 - pad), (x + w, bottom)], fill
                )
        for i in range(3):
            w = 9 - i * 2
            bottom = y - 5 * i
            d.polygon([(x - w + 1, bottom - 1), (x, bottom - 10), (x, bottom)], leaf)
            d.line([(x - w + 1, bottom - 2), (x - 1, bottom - 9)], bloom, 2)
        d.polygon([(x - 3, y - 15), (x, y - 21), (x + 2, y - 15)], bloom)
        return
    lumps = [(-6, -4, 5), (5, -4, 6), (-1, -9, 6)]
    for dx, dy, r in lumps:
        d.circle((x + dx, y + dy), r + 1, line)
    for dx, dy, r in lumps:
        d.circle((x + dx, y + dy), r, shade)
    for dx, dy, r in lumps:
        d.circle((x + dx - 1, y + dy - 1), r - 1, leaf)
        d.ellipse((x + dx - r + 1, y + dy - r + 1, x + dx, y + dy - 1), tip)
    for dx, dy in [(-7, -5), (2, -11), (6, -4), (-2, -5)]:
        d.rectangle((x + dx, y + dy, x + dx + 1, y + dy + 1), bloom)


def rock(d: ImageDraw.ImageDraw, x: int, y: int) -> None:
    d.ellipse((x - 5, y - 4, x + 5, y + 3), ink("#26294a"))
    d.ellipse((x - 4, y - 3, x + 4, y + 1), ink("#8b8ea8"))
    d.ellipse((x - 3, y - 3, x + 1, y - 1), ink("#c9cad8"))


def meadow(
    rng: Random, colors: tuple[str, ...], size: tuple[int, int] = (SIDE, SIDE)
) -> Image.Image:
    """Soft patches of light and shade with small strokes of ground cover."""
    ground, shade, bright = colors[:3]
    wide, high = size
    spread = 100 * wide * high // SIDE**2  # Percent of a standard board
    board = Image.new("RGBA", size, ground)
    d = ImageDraw.Draw(board)
    for tone, count in [(shade, 24 * spread // 100), (bright, 24 * spread // 100)]:
        for _ in range(count):
            x, y = rng.randrange(wide), rng.randrange(high)
            for _ in range(7):
                a, b = x + rng.randrange(-24, 25), y + rng.randrange(-12, 13)
                r = rng.randrange(6, 15)
                d.ellipse((a - r, b - r * 0.55, a + r, b + r * 0.55), tone)
    for _ in range(420 * spread // 100):
        x, y = rng.randrange(wide), rng.randrange(high)
        here = board.getpixel((x, y))
        up = bright if here == (*ink(shade)[:3], 255) else shade
        d.line([(x - 2, y - 1), (x - 1, y), (x, y - 2)], up)
        d.point((x + 1, y), up)
    return board


def trail(
    d: ImageDraw.ImageDraw,
    rng: Random,
    level: int,
    colors: tuple[str, ...],
    size: tuple[int, int],
) -> None:
    """A worn road with a shaded bank, a lit crown and scattered cobbles."""
    points = [(x * size[0] / SIDE, y * size[1] / SIDE) for x, y in TRAILS[level - 1]]
    rim, road = ink(colors[3]), ink(colors[4])
    pale = (*tuple(min(255, c + 26) for c in road[:3]), STILL)
    deep = (*tuple(int(c * 0.82) for c in road[:3]), STILL)
    walk = []
    for (x, y), (a, b) in itertools.pairwise(points):
        count = max(1, int(((a - x) ** 2 + (b - y) ** 2) ** 0.5 / 3))
        for i in range(count):
            t = i / count
            wave = 2.4 * sin((len(walk)) / 5.0)
            walk.append((x + (a - x) * t, y + (b - y) * t + wave))
    for radius, drop, tone in [(14, 1, rim), (12, 1, deep), (11, -1, road)]:
        for i, (x, y) in enumerate(walk):
            r = radius + sin(i * 1.7) * 0.9
            d.ellipse((x - r, y - r + drop, x + r, y + r + drop), tone)
    for _ in range(300 * size[0] // SIDE):
        x, y = rng.choice(walk)
        a, b = round(x) + rng.randrange(-9, 9), round(y) + rng.randrange(-8, 8)
        w = rng.randrange(2, 6)
        d.rectangle((a, b, a + w, b + 2), deep)
        d.line((a, b, a + w - 1, b), pale)


def grid(board: Image.Image) -> None:
    """Mown squares: every other tile a touch darker, with a tick at each corner."""
    veil = Image.new("RGBA", board.size)
    d = ImageDraw.Draw(veil)
    for i in range(board.width // TILE):
        for j in range(board.height // TILE):
            x, y = i * TILE, j * TILE
            if (i + j) % 2:
                d.rectangle((x, y, x + 33, y + 33), "#14143c17")
            d.line((x, y, x + 33, y), "#14143c30")
            d.line((x, y, x, y + 33), "#14143c30")
            for a, b, c, e in [
                (x, y, x + 4, y),
                (x, y, x, y + 4),
                (x + 30, y, x + 33, y),
                (x, y + 30, x, y + 33),
            ]:
                d.line((a, b, c, e), "#fff6d670")
    alpha = board.getchannel("A")
    board.alpha_composite(veil)
    board.putalpha(alpha)


def campaign_ground(level: int, rows: list[str]) -> None:
    size = wide, high = len(rows[0]) * TILE, len(rows) * TILE
    rng = Random(1080 + level)
    colors = BIOMES[(level - 1) // 3]
    board = meadow(rng, colors, size)
    d = ImageDraw.Draw(board)
    if level == 10:
        for _ in range(34 * wide * high // SIDE**2):
            x, y = rng.randrange(wide), rng.randrange(high)
            crack = [(x, y)]
            for _ in range(rng.randrange(2, 5)):
                x, y = x + rng.randrange(-13, 14), y + rng.randrange(-3, 11)
                crack.append((x, y))
            d.line(crack, ink("#a3322f"), 3)
            d.line(crack, ink("#ffb347"), 1)
    trail(d, rng, level, colors, size)
    clear = board.copy()
    # Group plants along tile edges, leaving the center for units and route dots.
    for j in range(len(rows)):
        for i in range(len(rows[0])):
            x, y = TILE * i, TILE * j
            chance = rng.random()
            a = x + rng.choice([11, 23])
            b = y + (30 if level >= 7 else rng.choice([18, 30]))
            pixel = clear.getpixel((a, b - 6))
            assert isinstance(pixel, tuple)
            if pixel[3] == STILL:
                continue
            if chance < 0.23:
                shrub(d, a, b, colors, 7 <= level <= 9)
            stone = clear.getpixel((x + 13, y + 11))
            assert isinstance(stone, tuple)
            if 0.23 <= chance < 0.36 and stone[3] != STILL:
                rock(d, x + 9, y + 9)
                rock(d, x + 17, y + 13)
    grid(board)
    cut_air(board, rows)
    board.save(OUT + f"terrain_{level:02d}.png")


def quick_ground(
    name: str, seed: int, colors: tuple[str, ...], rows: list[str]
) -> None:
    """A ground without a road, for quick play and the lessons. Shrubs grow along its edges
    and round its pits."""
    rng = Random(seed)
    wide, high = len(rows[0]), len(rows)
    board = meadow(rng, colors, (wide * TILE, high * TILE))
    d = ImageDraw.Draw(board)
    for j, i in itertools.product(range(high), range(wide)):
        near = [
            rows[b][a] if 0 <= a < wide and 0 <= b < high else " "
            for a, b in [(i - 1, j), (i + 1, j), (i, j - 1), (i, j + 1)]
        ]
        if rng.random() < 0.1:
            rock(d, i * TILE + 8, j * TILE + 9)
        elif rng.random() < (0.34 if " " in near else 0.08):
            shrub(d, i * TILE + rng.choice([11, 23]), j * TILE + 30, colors, False)
    grid(board)
    cut_air(board, rows)
    board.save(OUT + name + ".png")


def tufts() -> None:
    """Wind-blown ground cover: two rows a biome, night last, bending across."""
    im = Image.new("RGBA", (12 * 5, 10 * 10))
    d = ImageDraw.Draw(im)
    for biome, colors in enumerate([*BIOMES, NIGHT]):
        for kind in range(2):
            for lean in range(-2, 3):
                left, base = (lean + 2) * 12, (biome * 2 + kind) * 10 + 9
                for dx, h in [(-3, 5), (0, 8 - kind), (2, 6)]:
                    for step in range(h):
                        t = step / h
                        x = left + 6 + round(dx * (0.6 + t * 0.5) + lean * 1.2 * t * t)
                        tone = colors[7] if t > 0.6 else colors[6 if step else 5]
                        d.point((x, base - step), tone)
                if kind:
                    x = left + 6 + round(lean * 1.2)
                    d.line((x - 1, base - 7, x + 1, base - 7), colors[8])
                    d.line((x, base - 8, x, base - 6), colors[8])
    im.save(OUT + "tufts.png")


if __name__ == "__main__":
    for stage, layout in enumerate(layouts(), 1):
        campaign_ground(stage, layout)
    quick_ground("meadow", 52, BIOMES[0], quick_layout())
    quick_ground("slate", 52, NIGHT, quick_layout())
    lessons = lesson_layouts()
    quick_ground("terrain_lesson_road", 61, BIOMES[0], lessons["road"])
    quick_ground("terrain_lesson_garden", 62, BIOMES[1], lessons["garden"])
    tufts()

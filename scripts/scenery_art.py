"""Paint each side's valley as layers the game can move. Run from repo root.

The sky, clouds, floating islands, land and grass are separate pictures, so clouds can
drift, islands can bob and grass can bend while every pixel stays on one grid.
"""

from math import cos, pi, sin
from random import Random

from PIL import Image, ImageDraw

OUT = "assets/pixel/"
WIDTH, HEIGHT = 320, 180
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
RGB = tuple[int, int, int]

# Sky bands from zenith to horizon, then the colours of each far-to-near ridge.
SIDES = {
    "light": {
        "sky": ["#2c5f92", "#3f7fa8", "#5ba3b8", "#8cc6c0", "#c5ddb4", "#f7e3a4"],
        "clouds": ["#7fb0bf", "#c4dccd", "#f3efd2", "#fffdf0"],
        "ridges": ["#8fbdb3", "#6ba39f", "#478785", "#2f6a63", "#1f4f45"],
        "rims": ["#c9dfb9", "#a5cba0", "#7db37b", "#74a95a", "#6b9c45"],
        "rock": ["#4a4a63", "#6d6a7c", "#96908f", "#c4b89f"],
        "turf": ["#2f7a56", "#55a35a", "#a4d06a"],
        "leaf": ["#1c4a40", "#2f7350", "#5fa356", "#b9d96c"],
        "blade": ["#143a35", "#1f5646", "#3d7f4b", "#8dbb52"],
    },
    "dark": {
        "sky": ["#0c0d2e", "#171546", "#2a1e62", "#46297a", "#70367f", "#a44b84"],
        "clouds": ["#2b2257", "#443172", "#6d4590", "#a566a6"],
        "ridges": ["#5b3575", "#432a67", "#2f2155", "#1e1941", "#12122e"],
        "rims": ["#9a5794", "#6f4490", "#51387f", "#3d3170", "#32305f"],
        "rock": ["#1d1a3c", "#302a57", "#4b3f78", "#7560a0"],
        "turf": ["#1c3a55", "#27587a", "#3f8f9f"],
        "leaf": ["#0f1030", "#1b1c47", "#2f2d68", "#5b4a96"],
        "blade": ["#0a0b22", "#151737", "#272757", "#4d4a8c"],
    },
}
# The sun or moon with its halo, and the light in the old ruins.
LIGHTS = {
    "light": {"glow": "#fff3c0", "disc": "#fffbe2", "rune": "#7ef7dc"},
    "dark": {"glow": "#c9b0ff", "disc": "#f2e8ff", "rune": "#ff78c8"},
}


def rgb(color: str) -> RGB:
    red, green, blue = bytes.fromhex(color[1:7])
    return red, green, blue


def layer(width: int = WIDTH, height: int = HEIGHT) -> Image.Image:
    return Image.new("RGBA", (width, height))


def sky(side: str) -> None:
    """Dithered bands, stars, the sun or moon and, at night, an aurora."""
    colors = SIDES[side]
    bands = [rgb(color) for color in colors["sky"]]
    im = Image.new("RGB", (WIDTH, HEIGHT))
    for y in range(HEIGHT):
        t = min(y / 122, 0.999) * (len(bands) - 1)
        for x in range(WIDTH):
            # Blend only near each band's edge, so most of the sky stays flat.
            over = ((t % 1) - 0.3) * 40 > BAYER[y % 4][x % 4] + 0.5
            im.putpixel((x, y), bands[min(int(t) + over, len(bands) - 1)])
    d = ImageDraw.Draw(im, "RGBA")
    rng = Random(43)
    for _ in range(170 if side == "dark" else 26):
        x, y = rng.randrange(WIDTH), rng.randrange(78 if side == "dark" else 34)
        d.point((x, y), f"#ffffff{rng.choice(['55', '88', 'dd'])}")
    if side == "dark":
        for x in range(WIDTH):
            top = 34 + 13 * sin(x / 31) + 6 * sin(x / 13 + 2)
            for y in range(int(top), int(top) + 34):
                fade = 1 - (y - top) / 34
                if fade * 9 > BAYER[y % 4][x % 4] and (x // 2 + y // 9) % 3:
                    d.point((x, y), "#5de0c83c" if fade > 0.5 else "#8a6cf03c")
    cx, cy = 160, 52
    for radius, alpha in [(62, "12"), (48, "1c"), (37, "2c")]:
        d.circle((cx, cy), radius, LIGHTS[side]["glow"] + alpha)
    d.circle((cx, cy), 25, LIGHTS[side]["disc"])
    if side == "dark":
        for x, y, r in [(150, 45, 5), (168, 58, 7), (155, 64, 3), (171, 42, 3)]:
            d.circle((x, y), r, "#d3c2f2")
            d.arc((x - r, y - r, x + r, y + r), 140, 320, "#b7a1e2")
    else:
        d.arc((cx - 31, cy - 31, cx + 31, cy + 31), 0, 360, "#fff8d0a0")
    im.save(OUT + f"sky_{side}.png")


def puff(
    im: Image.Image, x: int, y: int, scale: float, tones: list[str], rng: Random
) -> None:
    """One flat-bottomed cumulus, lit from above, that wraps at the picture's edges."""
    lumps = []
    for i in range(9):
        t = i / 8
        r = scale * (0.35 + sin(t * pi) * rng.uniform(0.5, 1.0))
        lumps.append((x + (t - 0.5) * scale * 6.4, y - r * 0.72, r))
    for tone, dx, dy, shrink in [
        (0, 0, 0, 1.0),
        (1, -0.5, -1.2, 0.93),
        (2, -1.0, -2.6, 0.78),
        (3, -1.6, -3.8, 0.5),
    ]:
        mask = layer(WIDTH, im.height)
        d = ImageDraw.Draw(mask)
        for a, b, r in lumps:
            for wrap in (-WIDTH, 0, WIDTH):
                d.circle((a + dx + wrap, b + dy), r * shrink, tones[tone])
        d.rectangle((0, y + 1, WIDTH, im.height), (0, 0, 0, 0))
        im.alpha_composite(mask)
    d = ImageDraw.Draw(im)
    for _ in range(3):
        a = x + rng.randrange(-round(scale * 3), round(scale * 3) + 1)
        w = round(scale * rng.uniform(1.0, 2.6))
        d.line((a - w, y + 1, a + w, y + 1), tones[0])


def clouds(side: str) -> None:
    """Two seamless strips stacked in one picture: far clouds above, near clouds below."""
    rng = Random(77)
    tones = SIDES[side]["clouds"]
    sheet = layer(WIDTH, 160)
    far, near = layer(WIDTH, 80), layer(WIDTH, 80)
    for x, y, scale in [(30, 58, 4.5), (112, 66, 5.5), (196, 52, 4), (268, 63, 6)]:
        puff(far, x, y, scale, [*tones[:3], tones[2]], rng)
    for x, y, scale in [(66, 62, 10), (228, 70, 12.5)]:
        puff(near, x, y, scale, tones, rng)
    sheet.paste(far, (0, 0))
    sheet.paste(near, (0, 80))
    sheet.save(OUT + f"clouds_{side}.png")


def island(side: str) -> None:
    """A floating ruin: a grassy top with a rune gate over a hanging cone of rock."""
    colors = SIDES[side]
    rock, turf = colors["rock"], colors["turf"]
    rng = Random(5)
    im = layer(88, 72)
    d = ImageDraw.Draw(im)
    for x in range(6, 82):
        t = (x - 44) / 38
        depth = (1 - t * t) * 34 + 5 * sin(x * 0.9) + 3 * sin(x * 0.37 + 1)
        for y in range(31, 31 + max(2, int(depth))):
            low = (y - 31) / max(depth, 1)
            tone = 2 if x < 34 else 1
            if low > 0.62 or x > 60:
                tone = 0 if x > 48 else 1
            if (x + (y // 5) * 3) % 13 == 0:
                tone = max(0, tone - 1)
            if low < 0.12:
                tone = 0
            d.point((x, y), rock[tone])
    for x in range(4, 84):
        lift = round(2.2 * sin((x - 4) / 80 * pi) + sin(x * 0.4))
        d.line((x, 30 - lift, x, 32 + (x * 7) % 4), turf[0])
        d.line((x, 29 - lift, x, 31 - lift), turf[1])
        d.point((x, 28 - lift), turf[2])
    # The gate, its lintel broken on the right, with a rune lit in the keystone.
    for x, top in [(32, 11), (50, 14)]:
        d.rectangle((x, top, x + 5, 27), rock[2])
        d.line((x, top, x, 27), rock[3])
        d.line((x + 5, top, x + 5, 27), rock[0])
        for y in range(top + 4, 27, 5):
            d.line((x, y, x + 5, y), rock[1])
    d.rectangle((29, 8, 54, 12), rock[2])
    d.line((29, 8, 54, 8), rock[3])
    d.line((29, 12, 54, 12), rock[0])
    d.rectangle((52, 8, 55, 9), (0, 0, 0, 0))
    d.rectangle((40, 6, 46, 13), rock[1])
    d.rectangle((42, 8, 44, 11), LIGHTS[side]["rune"])
    for x, r in [(16, 6), (68, 7), (74, 5)]:
        d.rectangle((x, 21, x + 1, 28), rock[0])
        d.circle((x, 18), r, colors["leaf"][1])
        d.circle((x - 1, 16), r - 1, colors["leaf"][2])
        d.circle((x - 2, 14), r - 3, colors["leaf"][3])
    for _ in range(9):
        x = rng.randrange(14, 74)
        d.line((x, 34, x, 34 + rng.randrange(4, 13)), turf[0])
    im.save(OUT + f"island_{side}.png")


def tree(d: ImageDraw.ImageDraw, x: int, y: int, h: int, tones: list[str]) -> None:
    """A round, wind-leaning broadleaf for the day."""
    d.line([(x, y), (x + 1, y - h // 2)], tones[0], 2)
    r = max(3, h // 3)
    for dx, dy, shrink in [(-r, 0, 0.8), (r - 1, -1, 0.85), (0, -r, 1.0)]:
        a, b, s = x + dx, y - h // 2 + dy, r * shrink
        d.circle((a, b), s, tones[0])
        d.circle((a - 1, b - 1), s - 1, tones[1])
        d.circle((a - 1, b - 2), max(1, s - 3), tones[2])


def spire(d: ImageDraw.ImageDraw, x: int, y: int, h: int, tones: list[str]) -> None:
    """A narrow layered pine for the night."""
    for i in range(4):
        top = y - h + i * h // 5
        w = 1 + (i + 1) * h // 11
        d.polygon([(x, top), (x - w, top + h // 3), (x + w, top + h // 3)], tones[0])
        d.line([(x - 1, top + 2), (x - w + 1, top + h // 3 - 1)], tones[1])


def castle(d: ImageDraw.ImageDraw, x: int, y: int, wall: str, glow: str) -> None:
    for dx, h, w in [(-15, 17, 3), (-7, 27, 3), (2, 36, 4), (11, 23, 3), (18, 14, 2)]:
        d.rectangle((x + dx - w, y - h, x + dx + w, y), wall)
        d.polygon(
            [
                (x + dx - w - 1, y - h),
                (x + dx, y - h - 10),
                (x + dx + w + 1, y - h),
            ],
            wall,
        )
        for j in range(4, h - 3, 7):
            d.line((x + dx, y - h + j, x + dx, y - h + j + 1), glow)
    d.rectangle((x - 19, y - 8, x + 21, y), wall)


def land(side: str) -> None:
    """Hills from misty to near, with a far castle, trees and lit ruins."""
    colors = SIDES[side]
    rng = Random(61)
    im = layer()
    d = ImageDraw.Draw(im)
    for i, (fill, rim) in enumerate(zip(colors["ridges"], colors["rims"], strict=True)):
        heights = []
        for x in range(WIDTH):
            far = abs(x - 160) / 160
            base = [99, 112, 125, 141, 160][i] - far * [22, 17, 13, 12, 9][i]
            wave = sin(x / (19 + i * 9) + i * 2.3) * (4 + i * 0.6)
            crag = abs(((x + i * 37) % 46) - 23) * 0.55 if i < 2 else 0
            heights.append(round(base + wave + crag + sin(x / 7.0 + i) * 1.2))
        if i == 2:
            castle(d, 262, heights[262] + 4, colors["ridges"][1], LIGHTS[side]["glow"])
            castle(d, 50, heights[50] + 5, colors["ridges"][1], LIGHTS[side]["glow"])
        for x, y in enumerate(heights):
            d.line((x, y, x, HEIGHT), fill)
            d.point((x, y), rim)
            if i >= 2 and (x * 7 + i) % 5 < 3:
                d.point((x, y + 1), rim)
            if y + 4 < HEIGHT and BAYER[y % 4][x % 4] < 5:
                d.point((x, y + 3), rim)
        if i < 2:
            continue
        x = rng.randrange(4)
        while x < WIDTH:
            near_middle = abs(x - 160) < 58
            h = rng.randrange(8 + i * 3, 13 + i * 5) - (6 if near_middle else 0)
            if rng.random() < (0.3 if near_middle else 0.45 + i * 0.07):
                tones = [fill, rim, rim] if i < 4 else colors["leaf"]
                shape = tree if side == "light" else spire
                shape(d, x, heights[x] + 3, h, tones)
            x += rng.randrange(7, 19)
    # Mist pools between the ridges, thinned with the same dither as the sky.
    for x in range(WIDTH):
        for y in range(104, 134):
            deep = 2.5 * (1 - abs(y - 119) / 15) + 1.5 * sin(x / 21)
            if BAYER[y % 4][x % 4] < deep:
                pixel = im.getpixel((x, y))
                assert isinstance(pixel, tuple)
                red, green, blue, alpha = pixel
                if alpha:
                    r, g, b = rgb(colors["rims"][0])
                    mixed = ((red + r) // 2, (green + g) // 2, (blue + b) // 2, 255)
                    im.putpixel((x, y), mixed)
    im.save(OUT + f"land_{side}.png")


def grass(side: str) -> None:
    """Blades for the wind: 3 kinds down, bending from -3 to 3 across."""
    colors = SIDES[side]["blade"]
    im = layer(7 * 16, 3 * 20)
    d = ImageDraw.Draw(im)
    for kind in range(3):
        for lean in range(-3, 4):
            left, base = (lean + 3) * 16, kind * 20 + 19
            for blade, (dx, h, spread) in enumerate(
                [(-4, 8, -1.5), (3, 9, 1.5), (-1, 13, -0.4), (1, 16 - kind * 2, 0.5)]
            ):
                for step in range(h):
                    t = step / h
                    x = 8 + dx * 0.5 + spread * t * 1.6 + lean * 1.5 * t * t
                    tone = colors[min(3, 1 + blade // 2 + (t > 0.72))]
                    px = max(0, min(15, round(x)))
                    d.point((left + px, base - step), tone)
                    if t < 0.35:
                        d.point((left + min(15, px + 1), base - step), colors[1])
            if kind == 1:
                tip = 8 + 1.2 + lean * 1.5
                x = left + max(1, min(14, round(tip)))
                bloom = "#fff4d8" if side == "light" else "#ff8fd0"
                d.line((x - 1, base - 13, x + 1, base - 13), bloom)
                d.line((x, base - 14, x, base - 12), bloom)
                d.point((x, base - 13), "#ffc84f" if side == "light" else "#fff0ff")
    im.save(OUT + f"grass_{side}.png")


# Letter shapes for the title, seven rows tall with a chiselled foot on each stem.
LETTERS = {
    "B": "#####. .##..# .##..# .####. .##..# .##..# #####.",
    "A": "..##.. .####. ##..## ##..## ###### ##..## ##..##",
    "S": ".####. ##..## ##.... .####. ....## ##..## .####.",
    "T": "###### #.##.# ..##.. ..##.. ..##.. ..##.. .####.",
    "I": "#### .##. .##. .##. .##. .##. ####",
    "O": ".####. ##..## ##..## ##..## ##..## ##..## .####.",
    "N": "##..## ###.## ###### ##.### ##..## ##..## ##..##",
    "L": "###... .##... .##... .##... .##..# .##..# ######",
    "D": "#####. .##.## .##..# .##..# .##..# .##.## #####.",
    "'": "## ## .# #. .. .. ..",
}


def word(text: str) -> Image.Image:
    glyphs = [LETTERS[c].split() for c in text]
    width = sum(len(glyph[0]) + 1 for glyph in glyphs) - 1
    im = Image.new("1", (width, 7))
    x = 0
    for glyph in glyphs:
        for y, row in enumerate(glyph):
            for i, cell in enumerate(row):
                if cell == "#":
                    im.putpixel((x + i, y), 1)
        x += len(glyph[0]) + 1
    return im


def logo(side: str) -> None:
    """The title in cut gold or moonlit silver, with a rune line under it."""
    ramps = {
        "light": ["#fffbe0", "#ffeaa0", "#ffd05e", "#f2a83c", "#c97a2c"],
        "dark": ["#ffffff", "#ecdcff", "#d0aefb", "#a77be0", "#7a55bd"],
    }
    ramp, ink = ramps[side], "#1a1838"
    im = layer(190, 66)
    d = ImageDraw.Draw(im)
    for text, scale, top in [("BASTION'S", 3, 6), ("LAST STAND", 2, 36)]:
        parts = [word(part) for part in text.split(" ")]
        width = sum(part.width for part in parts) + 4 * (len(parts) - 1)
        x = (190 - width * scale) // 2
        for part in parts:
            big = part.resize((part.width * scale, 7 * scale), Image.Resampling.NEAREST)
            face = {
                (i, j)
                for i in range(big.width)
                for j in range(big.height)
                if big.getpixel((i, j))
            }
            for i, j in face:
                for a in range(-2, 3):
                    for b in range(-2, 5):
                        if abs(a) + abs(b) < 4 or (b > 2 and abs(a) < 2):
                            d.point((x + i + a, top + j + b), ink)
            for i, j in face:
                t = j / big.height * 3.6
                tone = int(t) + ((t % 1) * 16 > BAYER[j % 4][i % 4] + 1)
                if (i, j - 1) not in face:
                    tone = 0
                elif (i, j + 1) not in face:
                    tone = 4
                d.point((x + i, top + j), ramp[min(tone, 4)])
            x += big.width + 4 * scale
    rune = LIGHTS[side]["rune"]
    for reach in (-1, 1):
        d.line((95 + reach * 10, 60, 95 + reach * 62, 60), ink, 3)
        d.line((95 + reach * 10, 60, 95 + reach * 60, 60), ramp[2])
        d.rectangle((94 + reach * 66, 59, 95 + reach * 66, 60), ramp[2])
    d.polygon([(95, 54), (101, 60), (95, 65), (89, 60)], ink)
    d.polygon([(95, 56), (99, 60), (95, 63), (91, 60)], rune)
    d.point((94, 59), "#ffffff")
    im.save(OUT + f"logo_{side}.png")


def swirl() -> None:
    """A gust of wind that draws itself, curls and fades: eight frames, one per row."""
    points = []
    for i in range(46):
        points.append((2 + i, 17 + 2.4 * sin(i / 9)))
    for i in range(30):
        angle = pi / 2 - i / 29 * pi * 1.75
        r = 7.5 - i * 0.13
        points.append((48 + r * cos(angle), 10.8 + r * sin(angle)))
    im = layer(64, 24 * 8)
    for frame in range(8):
        head = (frame + 1.5) / 6 * len(points)
        for i, (x, y) in enumerate(points):
            behind = head - i
            if not 0 <= behind < 44:
                continue
            alpha = int(190 * (1 - behind / 44))
            im.putpixel((round(x), round(y) + frame * 24), (255, 255, 255, alpha))
    im.save(OUT + "gust.png")


for faction in SIDES:
    sky(faction)
    clouds(faction)
    island(faction)
    land(faction)
    grass(faction)
    logo(faction)
swirl()

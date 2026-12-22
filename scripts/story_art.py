"""Draw the story art that both sides' chapters add to comic_art.py. Run from repo root.

Sable speaks for the Shadow Covenant as Wren does for the Radiant Order. The backgrounds
show the same war from each side: the Lightwell and the Soul Crucible, the road into exile,
what lies under the Well, and the morning after.
"""

from collections.abc import Sequence
from random import Random

from comic_art import (
    BAYER,
    BRASS,
    HEAT,
    INK,
    IRON,
    TARNISH,
    Pen,
    Point,
    Tones,
    boiler,
    canvas,
    cast,
    cathedral,
    change,
    ellipse,
    field,
    flatten,
    gear,
    glow,
    gradient,
    pose,
    rivets,
    smoke,
    spline,
    stack,
    strand,
    tower_engine,
    vesper,
)
from PIL import Image, ImageDraw, ImageFilter

DUSKY: Tones = ("#33204a", "#7b5c92", "#c9a4d2")
RAVEN: Tones = ("#0f0a1e", "#2c2148", "#6d58a4")
SOUL = [
    ("#4a2396", "#9a55f5", "#e9ccff"),
    ("#5a2db0", "#b070ff", "#f6e6ff"),
    ("#6c3bcc", "#c892ff", "#ffffff"),
]

# Sable, stoker of the Shadow Covenant: ram's horns, a furnace mask and tired eyes.


def ram_horn(p: Pen, side: int) -> None:
    """A heavy horn that curls down past the jaw, capped in brass."""
    curve: list[Point] = [
        (side * 20, -46),
        (side * 48, -68),
        (side * 80, -56),
        (side * 86, -20),
        (side * 66, 2),
        (side * 50, -12),
    ]
    body = canvas(*p.im.size)
    pen = Pen(body, p.x, p.y, p.scale)
    pen.turn = p.turn
    shape = pen.stroke(curve, IRON[1], (27, 21, 2))
    p.im.paste((21, 15, 43, 255), (0, 0), shape.filter(ImageFilter.MaxFilter(3)))
    p.paint(shape, "#3d2f4e")
    p.rim(shape, IRON[0], 0, -4)
    p.rim(shape, "#a996c4", 1, 2)
    for x, y in spline(curve, False)[6:46:5]:
        p.stroke(
            [(x - side * 5, y - 9), (x, y), (x + side * 3, y + 9)],
            INK,
            (0.8, 1.7, 0.8),
            shape,
        )
    cast(p, p.oval(side * 51, -9, 6, 6, BRASS[1]), BRASS, (-1, -1))


def stoker_eye(p: Pen, side: int, shock: bool, shut: bool, skin: Image.Image) -> None:
    out = float(side)
    x = side * 15.5
    lid = [
        (x - out * 10, 4.5),
        (x - out * 4, -4 if shock else -0.5),
        (x + out * 6, -7.5 if shock else -4),
        (x + out * 13, -4),
        (x + out * 6, 5.5),
        (x - out * 3, 6.5),
    ]
    if shut:
        p.form(
            [(x - 12, -8), (x + 12, -8), (x + 12, 7), (x - 12, 7)],
            DUSKY[1] if side < 0 else DUSKY[0],
            smooth=False,
            clip=skin,
        )
        p.stroke([lid[0], (x, 5), lid[3]], INK, (1.2, 2.8, 0.8))
    else:
        white = p.form(lid, "#170c26", smooth=False, clip=skin)
        size = 4.3 if shock else 5.2
        iris = p.oval(x + out, 0, size, size + 0.6, SOUL[0][0], white)
        p.oval(x + out, 0.4, size * 0.76, size * 0.8, SOUL[0][1], iris)
        p.oval(x + out, 0.4, size * 0.4, size * 0.5, SOUL[2][2], iris)
        p.stroke([lid[0], lid[1], lid[2], (x + out * 16, -7)], INK, (1.4, 3.6, 0.6))
    # Soot and sleepless nights.
    p.stroke(
        [(x - out * 9, 9), (x, 11), (x + out * 10, 8)], DUSKY[0], (0.4, 1.7, 0.4), skin
    )
    rise = -7 if shock else 0
    p.stroke(
        [
            (x - out * 11, -5 + rise * 1.4),
            (x + out * 1, -11 + rise),
            (x + out * 17, -14 + rise * 0.4),
        ],
        RAVEN[0],
        (5, 4.8, 0.8),
    )


def furnace_mask(p: Pen, heat: Tones) -> None:
    """Riveted iron over nose and mouth. The souls' light shows through the grille."""
    mask = p.mask(
        [
            (-31, 13),
            (-12, 13),
            (0, 5),
            (12, 13),
            (31, 13),
            (28, 42),
            (13, 62),
            (-13, 62),
            (-28, 42),
        ],
        smooth=False,
    )
    cast(p, mask, ("#120c1e", "#463a58", "#a996c4"), (-1, -1))
    p.form([(2, 0), (40, 0), (40, 70), (3, 70)], "#2b2239", smooth=False, clip=mask)
    p.stroke([(0, 6), (0, 22)], INK, (1.4, 1.8, 1.4), mask)
    rivets(p, [(-25, 19), (-17, 18), (17, 18), (25, 19), (-21, 46), (21, 46)], BRASS)
    for side in (-1, 1):
        hose = [(side * 24, 40), (side * 44, 54), (side * 46, 84), (side * 34, 108)]
        p.stroke(hose, INK, (13, 13, 12))
        p.stroke(hose, TARNISH[1], (9, 9, 8))
        for x, y in spline(hose, False)[3:29:4]:
            p.stroke([(x - 5, y - 1), (x + 5, y + 1)], TARNISH[0], (1.5, 1.5, 1.5))
        gear(p, side * 27, 40, 8, 8, BRASS, bore=0.45)
    boiler(p, 0, 38, 14.5, heat)


def stoker_armor(p: Pen, heat: Tones) -> None:
    """A smith's leather apron over black plate, and a chain with a soul lamp."""
    chest = p.mask(
        [(-60, 78), (-20, 70), (0, 78), (20, 70), (60, 78), (76, 220), (-76, 220)],
        smooth=False,
    )
    cast(p, chest, IRON, (-1, -1))
    apron = p.form(
        [(-34, 86), (34, 86), (44, 220), (-44, 220)],
        "#5b3040",
        smooth=False,
        clip=chest,
    )
    p.rim(apron, "#a8626a", -1, -1)
    p.form(
        [(8, 80), (60, 80), (60, 220), (12, 220)], "#3a1d30", smooth=False, clip=apron
    )
    for side in (-1, 1):
        p.stroke([(side * 30, 88), (side * 44, 66)], TARNISH[1], (6, 6, 6))
        for lift in (26, 13, 0):
            plate = [
                (side * 34, 76 + lift),
                (side * 60, 57 + lift),
                (side * 94, 68 + lift),
                (side * 113, 102 + lift),
                (side * 74, 99 + lift),
                (side * 40, 101 + lift),
            ]
            cast(p, p.mask(plate, smooth=False), IRON, (-1, -1))
            p.stroke([plate[5], plate[4], plate[3]], "#8a5cd8", (1.2, 1.6, 1.2))
            rivets(p, [(side * 56, 88 + lift), (side * 78, 90 + lift)], BRASS)
        for x, tip in ((62, (68, 26)), (86, (102, 38))):
            spike = [
                (side * (x - 8), 62),
                (side * tip[0], tip[1]),
                (side * (x + 9), 66),
            ]
            cast(p, p.mask(spike, smooth=False), IRON, (-1, -1))
    boiler(p, 0, 124, 15, heat)


def sable(p: Pen, mood: str, shut: bool = False, heat: int = 0) -> None:
    """Mood is "grim" or "shock"."""
    shock = mood == "shock"
    glowing = SOUL[heat]
    for points, width in (
        ([(-12, -52), (-40, -16), (-46, 40), (-62, 104)], 19),
        ([(12, -52), (40, -16), (46, 40), (58, 100)], 19),
    ):
        strand(p, points, width, RAVEN)
    neck = p.form(
        [(-16, 38), (16, 38), (22, 90), (-22, 90)], DUSKY[0], smooth=False, ink=1
    )
    p.rim(neck, DUSKY[1], 2, 0)
    stoker_armor(p, glowing)
    face = [(-32, -34), (-34, -4), (-31, 20), (-20, 44), (-8, 58), (8, 58), (20, 44)]
    skin = p.form(
        [*face, (31, 20), (34, -4), (32, -34), (0, -56)], DUSKY[1], smooth=False, ink=1
    )
    shade = [
        (3, -60),
        (2, -14),
        (5, -4),
        (-2, 8),
        (0, 20),
        (0, 64),
        (50, 64),
        (50, -60),
    ]
    p.form(shade, DUSKY[0], smooth=False, clip=skin)
    p.form(
        [(-40, -60), (40, -60), (36, -22), (0, -15), (-36, -22)],
        DUSKY[0],
        smooth=False,
        clip=skin,
    )
    p.rim(skin, DUSKY[2], 1, 0)
    p.form([(-24, 9), (-11, 12), (-20, 15)], DUSKY[2], smooth=False, clip=skin)
    p.form([(-1, -8), (-1, 6), (-5, 7)], DUSKY[2], smooth=False, clip=skin)
    for side in (-1, 1):
        stoker_eye(p, side, shock, shut, skin)
    # The Order's brand, burned over when the exiles took their own mark.
    p.stroke([(20, 9), (26, 12), (23, 17)], "#c04a5a", (0.8, 1.8, 0.6), skin)
    furnace_mask(p, glowing)
    # Goggles pushed up into the hair.
    cap = [
        (-36, -14),
        (-38, -46),
        (-20, -66),
        (0, -71),
        (20, -66),
        (38, -46),
        (36, -14),
    ]
    p.form(
        [*cap, (27, -26), (13, -24), (0, -31), (-13, -24), (-27, -26)],
        RAVEN[0],
        smooth=False,
        ink=1,
    )
    for points, width in (
        ([(2, -68), (-20, -54), (-33, -24), (-35, 14)], 13),
        ([(-2, -68), (20, -54), (34, -24), (35, 14)], 13),
        ([(4, -66), (-6, -46), (-22, -32), (-26, -14)], 8),
        ([(-2, -66), (10, -46), (20, -34), (22, -16)], 8),
        ([(0, -64), (0, -44), (-6, -26)], 6),
    ):
        strand(p, points, width, RAVEN)
    p.stroke([(-36, -36), (0, -44), (36, -36)], INK, (9, 9, 9))
    p.stroke([(-36, -36), (0, -44), (36, -36)], "#5b3040", (6, 6, 6))
    for side in (-1, 1):
        x = side * 14.0
        gear(p, x, -43, 12.5, 12, BRASS, bore=0.7)
        glass = p.oval(x, -43, 8.8, 8.8, glowing[0])
        p.form(
            [(x - 9, -42), (x + 9, -46), (x + 9, -30), (x - 9, -30)],
            "#23123f",
            smooth=False,
            clip=glass,
        )
        p.stroke(
            [(x - 5, -47), (x - 1, -50), (x + 3, -50)],
            "#ffffff",
            (0.6, 1.5, 0.4),
            glass,
        )
    for side in (-1, 1):
        ram_horn(p, side)


def stoker(
    size: tuple[int, int], draw: Sequence[float], mood: str, shut: bool, heat: int = 0
) -> Image.Image:
    im = canvas(*size)
    sable(Pen(im, *draw), mood, shut, heat)
    if mood == "shock":
        alpha = im.getchannel("A")
        im = Image.blend(im, flatten(im, "#2a4a9a"), 0.14)
        im.putalpha(alpha)
    return im


# Backgrounds.


def slab(im: Image.Image, corners: Sequence[tuple[int, int]], tone: str) -> None:
    """A large flat shape, one span a row, in whole-number arithmetic. Pillow's own
    polygons round long slanted edges differently from one processor to another."""
    d = ImageDraw.Draw(im)
    sides = list(zip(corners, [*corners[1:], corners[0]], strict=True))
    for y in range(im.height):
        cuts = []
        for start, end in sides:
            (x0, y0), (x1, y1) = sorted((start, end), key=lambda spot: spot[1])
            if y0 <= y <= y1:
                run = y1 - y0
                cuts += (
                    [(2 * ((y - y0) * (x1 - x0) + x0 * run) + run) // (2 * run)]
                    if run
                    else [x0, x1]
                )
        if cuts:
            d.line((min(cuts), y, max(cuts), y), tone)


def beam(im: Image.Image, x: int, foot: int, half: int, tones: Sequence[str]) -> None:
    """A dithered shaft of light from the top edge down to `foot`, widest tone first."""
    for k, tone in enumerate(tones):
        wide = half * (len(tones) - k) // len(tones)
        color = tuple(bytes.fromhex(tone[1:]))
        for y in range(max(foot, 0)):
            for a in range(max(x - wide, 0), min(x + wide + 1, im.width)):
                edge = 1 - abs(a - x) / (wide + 1)
                if edge * 22 > BAYER[y % 4][a % 4]:
                    im.putpixel((a, y), (*color, 255))


def flame(
    im: Image.Image, x: int, y: int, wide: int, tall: int, tones: Sequence[str]
) -> None:
    """Nested tongues of fire standing on `y`."""
    p = Pen(im, x, y)
    for k, tone in enumerate(tones):
        w, h = wide * (1 - k * 0.27), tall * (1 - k * 0.24)
        p.form(
            [
                (-w, 0),
                (-w * 0.92, -h * 0.42),
                (-w * 0.55, -h * 0.3),
                (-w * 0.42, -h * 0.78),
                (-w * 0.12, -h * 0.5),
                (w * 0.1, -h),
                (w * 0.34, -h * 0.52),
                (w * 0.62, -h * 0.72),
                (w * 0.7, -h * 0.3),
                (w * 0.96, -h * 0.4),
                (w, 0),
            ],
            tone,
            smooth=False,
        )


SOUL_FIRE = ["#4a2396", "#9a55f5", "#d6a8ff", "#ffffff"]


def well() -> Image.Image:
    """The Lightwell in its nave, with one small keeper before it."""
    im = canvas(256, 150)
    gradient(im, ["#3a2348", "#7c4756", "#cf8a55", "#ffd98a"], 0, 150)
    d = ImageDraw.Draw(im)
    p = Pen(im, 0, 0)
    dim: Tones = ("#5a3348", "#8d5852", "#e2a868")
    gear(p, 128, 40, 52, 24, dim, bore=0.8)
    gear(p, 128, 40, 32, 16, dim, bore=0.76)
    beam(im, 128, 112, 27, ["#ffc76a", "#ffe6a0", "#fffbe0"])
    # Pillars march away on both sides under pointed arches.
    for depth, tone, lit in ((0, "#6d4656", "#b9805e"), (1, "#4a2d4a", "#a06a5c")):
        for side in (-1, 1):
            x = 128 + side * (58 + depth * 42)
            half = 6 + depth * 5
            d.rectangle((x - half, 0, x + half, 130 + depth * 10), tone)
            edge = x - side * half
            d.line((edge, 0, edge, 130 + depth * 10), lit, 2)
            for y in (30, 74, 118):
                d.rectangle((x - half - 2, y, x + half + 2, y + 4), "#c08a4a")
                d.line((x - half - 2, y, x + half + 2, y), "#ffd68a")
    d.rectangle((0, 126, 256, 150), "#4a2d44")
    for y, tone in ((126, "#ffcf7a"), (133, "#7a4a4e"), (142, "#7a4a4e")):
        d.line((0, y, 256, y), tone)
    ellipse(im, 128, 122, 46, 12, "#5a3322")
    ellipse(im, 128, 119, 44, 11, "#e6c48a")
    ellipse(im, 128, 118, 36, 8, "#b87a34")
    ellipse(im, 128, 118, 33, 7, "#ffe9a8")
    ellipse(im, 128, 118, 22, 4, "#ffffff")
    d.rectangle((82, 120, 174, 132), "#c9b192")
    d.rectangle((130, 120, 174, 132), "#8f7378")
    for x in range(86, 174, 11):
        d.rectangle((x, 122, x + 5, 130), "#7a5a62")
        d.rectangle((x, 122, x + 2, 130), "#63cbe8")
    # The keeper, from behind.
    figure(im, 72, 143, 0.62, "#24183a", "#ffd98a", False)
    rng = Random(5)
    for _ in range(50):
        x, y = rng.randrange(80, 176), rng.randrange(112)
        d.point((x, y), rng.choice(["#ffffff", "#ffe9a8"]))
    return im


def figure(
    im: Image.Image, x: float, y: float, size: float, tone: str, edge: str, horns: bool
) -> None:
    """Someone in a long hooded coat, seen small."""
    p = Pen(im, x, y, size)
    coat = [(-6, -44), (6, -44), (11, -26), (14, 0), (5, -3), (-3, 0), (-14, -1)]
    body = p.form([*coat, (-10, -26)], tone, smooth=False)
    head = p.form(
        [(-6, -44), (-7, -54), (0, -60), (7, -54), (6, -44)], tone, smooth=False
    )
    p.rim(body, edge, -1, 0)
    p.rim(head, edge, -1, 1)
    if horns:
        for side in (-1, 1):
            p.stroke(
                [(side * 4, -56), (side * 11, -60), (side * 12, -69)], tone, (4, 3, 0)
            )


def exile() -> Image.Image:
    """A line of exiles walks out into the ash, away from the light."""
    im = canvas(256, 150)
    rng = Random(11)
    gradient(im, ["#141230", "#2c2350", "#54406e", "#8c6680", "#c99a86"], 0, 112)
    d = ImageDraw.Draw(im)
    cathedral(im, 42, 80)
    field(im, 92, ["#332a50", "#5a4a70", "#b79aa8"], rng)
    for x, y, s in ((92, 103, 0.44), (108, 104, 0.4), (122, 106, 0.48)):
        figure(im, x, y, s, "#33284e", "#a58aa8", True)
    field(im, 112, ["#231b3e", "#3d3158", "#8c7690"], rng)
    for x, y, s in ((138, 122, 0.72), (164, 124, 0.62), (184, 126, 0.8)):
        figure(im, x, y, s, "#1b1430", "#8c7690", True)
    field(im, 134, ["#0e0a1c", "#1a132e", "#4b3b62"], rng)
    figure(im, 222, 146, 1.3, "#0e0a1c", "#c892ff", True)
    # The first of them carries a lamp with a soul in it.
    d.line((236, 104, 246, 98), "#0e0a1c", 2)
    d.line((246, 98, 246, 106), "#6d58a4")
    glow(im, 246, 113, 17, "#6c3bcc")
    ellipse(im, 246, 112, 4, 5, "#9a55f5")
    ellipse(im, 246, 113, 2, 3, "#ffffff")
    for _ in range(150):
        x, y = rng.randrange(256), rng.randrange(150)
        d.point((x, y), rng.choice(["#d8c4d4", "#8c7690", "#d8c4d4"]))
    return im


def foundry(im: Image.Image, x: int, y: int, scale: float = 1.0) -> None:
    """The Covenant's bastion: horned iron stacks round a bowl of violet fire."""
    p = Pen(im, x, y, scale)
    iron: Tones = ("#0c0816", "#2a2140", "#8a74b8")
    for side in (-1, 1):
        for reach, tall, half in ((62, 52, 9), (40, 78, 10)):
            stackpipe = [
                (side * reach - half, 16),
                (side * reach - half * 0.7, -tall),
                (side * reach + half * 0.7, -tall),
                (side * reach + half, 16),
            ]
            cast(p, p.mask(stackpipe, smooth=False), iron, (-1, -1))
            for hook in (-1, 1):
                p.stroke(
                    [
                        (side * reach + hook * half * 0.6, -tall),
                        (side * reach + hook * half * 1.5, -tall - 7),
                        (side * reach + hook * half * 1.2, -tall - 17),
                    ],
                    "#4a3c68",
                    (5, 4, 0),
                )
            for row in range(2):
                low = -tall + 12 + row * 17
                p.form(
                    [
                        (side * reach - 3, low),
                        (side * reach + 3, low),
                        (side * reach + 3, low + 8),
                        (side * reach - 3, low + 8),
                    ],
                    "#c23a4a" if row else "#ff8a4a",
                    smooth=False,
                )
    flame(im, x, round(y - 34 * scale), round(26 * scale), round(66 * scale), SOUL_FIRE)
    bowl = [(-38, -42), (38, -42), (31, -18), (17, -6), (-17, -6), (-31, -18)]
    cast(p, p.mask(bowl, smooth=False), iron, (-1, -1))
    p.stroke([(-38, -41), (0, -39), (38, -41)], "#d6a8ff", (2, 2, 2))
    for side in (-1, 1):
        p.stroke(
            [(side * 36, -40), (side * 52, -46), (side * 54, -62)], "#5d4a84", (8, 6, 0)
        )
    wall = [(-80, -8), (80, -8), (86, 18), (-86, 18)]
    cast(p, p.mask(wall, smooth=False), iron, (-1, -1))
    for i in range(-72, 76, 12):
        p.form([(i, -8), (i + 3, -17), (i + 6, -8)], "#5d4a84", smooth=False)
        p.form([(i, 3), (i + 7, 3), (i + 7, 6), (i, 6)], "#a35cff", smooth=False)


def crucible() -> Image.Image:
    """The Soul Crucible at night, in the wastes."""
    im = canvas(256, 150)
    rng = Random(23)
    gradient(im, ["#07060f", "#140f2a", "#2a1a4c", "#4c2a70", "#7a3f86"], 0, 118)
    d = ImageDraw.Draw(im)
    for _ in range(46):
        d.point(
            (rng.randrange(256), rng.randrange(60)), rng.choice(["#8a74b8", "#fff"])
        )
    glow(im, 128, 58, 66, "#4a2a84")
    glow(im, 128, 62, 42, "#6c3bcc")
    for x, y in ((66, 34), (190, 34)):
        smoke(im, x, y, 34, rng)
    field(im, 104, ["#170f2a", "#2a1c42", "#7a5a9a"], rng)
    foundry(im, 128, 112)
    field(im, 130, ["#07050e", "#120c20", "#54407a"], rng)
    for x, s in ((36, 0.5), (52, 0.44), (206, 0.5), (224, 0.42)):
        figure(im, x, 141, s, "#07050e", "#9a55f5", True)
    return im


def forge() -> Image.Image:
    """Behind Sable: violet light through the Crucible's works."""
    im = canvas(264, 166)
    gradient(im, ["#0d0918", "#1e1436", "#38215c", "#5a3288", "#8a4fb0"], 0, 180)
    d = ImageDraw.Draw(im)
    for left, wide, tone in (
        (-20, 22, "#4a2a74"),
        (60, 34, "#56308a"),
        (150, 16, "#4a2a74"),
    ):
        slab(
            im,
            [
                (left + 90, 0),
                (left + 90 + wide // 2, 0),
                (left + wide * 2, 176),
                (left, 176),
            ],
            tone,
        )
    p = Pen(im, 0, 0)
    dim: Tones = ("#150e26", "#2b1c48", "#7a4fae")
    gear(p, 40, 44, 38, 14, dim, bore=0.7)
    gear(p, 226, 30, 26, 10, dim, bore=0.5)
    for x, top in ((248, 74), (222, 104), (14, 112), (34, 132)):
        d.rectangle((x - 6, top, x + 6, 176), dim[1])
        d.line((x - 6, top, x - 6, 176), dim[2])
        for side in (-1, 1):
            p.stroke([(x + side * 5, top), (x + side * 10, top - 7)], dim[1], (4, 3, 1))
    # Chains hang from the roof.
    for x, long in ((86, 40), (182, 58)):
        for y in range(0, long, 5):
            ellipse(im, x + (y // 5) % 2, y, 1, 2, dim[2])
    rng = Random(31)
    for _ in range(60):
        x, y = rng.randrange(264), rng.randrange(166)
        d.line((x, y, x + rng.randrange(2), y), rng.choice(["#e9ccff", "#9a55f5"]))
    return im


def under() -> Image.Image:
    """Below the Lightwell the light runs out, and what it casts off runs down."""
    im = canvas(256, 210)
    rng = Random(41)
    gradient(im, ["#7a4a44", "#4c2c42", "#2a1834", "#150c20", "#07050e"], 0, 200)
    d = ImageDraw.Draw(im)
    beam(im, 128, 74, 30, ["#ffc76a", "#ffe6a0", "#fffbe0"])
    # The shaft's brick lip, then rock.
    for side in (-1, 1):
        x = 128 + side * 32
        rock = [(x, 0), (x, 62), (x + side * 14, 78), (x + side * 34, 98)]
        rock += [(x + side * 60, 150), (x + side * 110, 210), (x + side * 130, 0)]
        slab(im, rock, "#241628")
        lit = "#c98a5a" if side < 0 else "#8a5a52"
        for step in (0, side):  # Two thin lines, as wide ones are polygons too
            d.line([(a + step, b) for a, b in rock[:6]], lit)
        for y in range(6, 60, 9):
            d.line((x, y, x + side * 12, y), "#7a5048")
        for _ in range(40):
            a, b = x + side * rng.randrange(18, 96), rng.randrange(6, 120)
            d.line((a, b, a + rng.randrange(2, 8), b), "#38243a")
    ellipse(im, 128, 74, 30, 7, "#ffe9a8")
    ellipse(im, 128, 76, 24, 5, "#140a20")
    # Thick streams of shadow, lit gold where they start.
    for i in range(11):
        x = 106 + i * 4.4 + rng.uniform(-1, 1)
        drift = (x - 128) * rng.uniform(1.4, 3.2)
        tail = rng.randrange(150, 206)
        p = Pen(im, 0, 0)
        path = [(x, 76.0), (x + drift * 0.2, 112.0), (x + drift, float(tail))]
        p.stroke(path, "#0a0614", (6, 9, 3))
        p.stroke([(x - 1, 77), (x - 1 + drift * 0.08, 92)], "#c98a5a", (1, 1, 0.3))
        p.stroke(
            [(x + drift * 0.2 - 2, 112), (x + drift - 2, tail - 6)],
            "#4a2a6a",
            (1, 1, 0.4),
        )
    ellipse(im, 128, 214, 150, 32, "#0a0614")
    for row, spread, count in ((178, 64, 7), (190, 92, 9), (201, 116, 11)):
        for i in range(count):
            x = round(128 - spread + 2 * spread * i / (count - 1)) + rng.randrange(
                -4, 5
            )
            y = row + rng.randrange(-3, 4)
            for side in (-1, 1):
                d.line((x + side * 2, y, x + side * 4, y - 1), "#d4f25c")
    return im


def beacons() -> Image.Image:
    """Dawn over the valley between the two bastions, and both still burning."""
    im = canvas(256, 210)
    rng = Random(53)
    sky = ["#241a52", "#4a2f78", "#8a4a86", "#d9787a", "#ffb37a", "#ffe6a8"]
    gradient(im, sky, 0, 150)
    d = ImageDraw.Draw(im)
    ellipse(im, 128, 140, 34, 34, "#ffd98a")
    ellipse(im, 128, 140, 28, 28, "#fff6d0")
    for x, y, w in ((60, 40, 80), (190, 56, 96), (112, 78, 70), (210, 88, 50)):
        for row, share in ((0, 0.7), (1, 1.0), (2, 0.85), (3, 0.5)):
            half = w * share / 2
            tone = "#6a3f86" if row < 3 else "#ffb09a"
            d.line((x - half, y + row, x + half, y + row), tone)
    field(im, 134, ["#5a3a78", "#8a5688", "#ffc79a"], rng)
    beam(im, 206, 88, 9, ["#7a45c8", "#c892ff", "#ffffff"])
    foundry(im, 206, 138, 0.46)
    cathedral(im, 46, 132)
    field(im, 150, ["#3a2a5e", "#5f3f74", "#d98a86"], rng)
    # What is left of the corruption's engines.
    tower_engine(im, 118, 166, 26, "#3a2450")
    field(im, 168, ["#241a42", "#3c2856", "#a8627c"], rng)
    for x, y, lean in ((70, 176, -9), (150, 180, 7), (186, 174, -5), (98, 188, 6)):
        d.line((x, y, x + lean, y - 17), "#1a1230", 2)
        d.polygon(
            [(x + lean, y - 17), (x + lean + 9, y - 13), (x + lean + 1, y - 9)],
            "#7a3048",
        )
    field(im, 192, ["#100a20", "#1c1332", "#5f3f74"], rng)
    return im


def soul_fire() -> Image.Image:
    """Inside the Crucible, for the one who walks in."""
    im = canvas(256, 256)
    gradient(im, ["#1a0f38", "#38207a", "#6c3bcc", "#a868f8", "#f0d8ff"], 0, 256)
    for x, y, wide, tall, tones in (
        (30, 262, 56, 220, ["#4a2396", "#7a45d8", "#b070ff"]),
        (226, 262, 56, 236, ["#4a2396", "#7a45d8", "#b070ff"]),
        (128, 262, 86, 250, ["#7a45d8", "#b070ff", "#e0b8ff"]),
        (76, 262, 34, 130, ["#ffb04a", "#ffe08a", "#fffbe0"]),
        (182, 262, 34, 118, ["#ffb04a", "#ffe08a", "#fffbe0"]),
    ):
        flame(im, x, y, wide, tall, tones)
    d = ImageDraw.Draw(im)
    rng = Random(61)
    for _ in range(80):
        x, y = rng.randrange(256), rng.randrange(200)
        size = rng.choice([0, 1, 1, 2])
        d.rectangle((x, y, x + size, y + size), rng.choice(["#ffffff", "#ffe08a"]))
    return im


if __name__ == "__main__":
    pose("bg_well", well())
    pose("bg_exile", exile())
    pose("bg_crucible", crucible())
    pose("bg_forge", forge())
    pose("bg_under", under())
    pose("bg_beacons", beacons())
    pose("bg_soul_fire", soul_fire())
    for mood, size, draw in (
        ("grim", (264, 166), (132, 84, 0.72, -3)),
        ("shock", (330, 156), (166, 66, 1.7, -2)),
    ):
        awake = stoker(size, draw, mood, False)
        pose("sable_" + mood, awake)
        pose(f"sable_{mood}_blink", change(awake, stoker(size, draw, mood, True)))
        hotter = [
            change(awake, stoker(size, draw, mood, False, h)) for h in (0, 1, 2, 1)
        ]
        stack(f"sable_{mood}_heat", hotter)
    cold = canvas(256, 256)
    vesper(Pen(cold, 128, 106, 0.95), True, len(HEAT) - 1)
    pose("vesper_cold", cold)

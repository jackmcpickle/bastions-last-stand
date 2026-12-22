"""Draw the story comics: backgrounds, character poses and effects. Run from repo root.

One art pixel is about three screen pixels. Characters are drawn from curves around an
origin between the eyes, so one drawing gives a bust, a close-up or a new expression:
place a Pen, pick a scale, a tilt and a mood. Shapes have hard edges and flat tones, so
the result stays pixel art at every scale.
"""

import itertools
from collections.abc import Sequence
from math import cos, hypot, pi, radians, sin
from random import Random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = "assets/comic/"
INK = "#150f2b"
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
RGB = tuple[int, int, int]
Point = tuple[float, float]


def rgb(color: str) -> RGB:
    red, green, blue = bytes.fromhex(color[1:7])
    return red, green, blue


def spline(points: Sequence[Point], closed: bool, steps: int = 10) -> list[Point]:
    """A Catmull-Rom curve through every point."""
    count = len(points)
    made: list[Point] = []
    for i in range(count if closed else count - 1):
        if closed:
            a, b, c, d = (points[(i + k) % count] for k in (-1, 0, 1, 2))
        else:
            a, b = points[max(i - 1, 0)], points[i]
            c, d = points[i + 1], points[min(i + 2, count - 1)]
        for step in range(steps):
            t = step / steps
            made.append(
                (
                    _catmull(a[0], b[0], c[0], d[0], t),
                    _catmull(a[1], b[1], c[1], d[1], t),
                )
            )
    if not closed:
        made.append(points[-1])
    return made


def _catmull(a: float, b: float, c: float, d: float, t: float) -> float:
    return 0.5 * (
        2 * b
        + (c - a) * t
        + (2 * a - 5 * b + 4 * c - d) * t * t
        + (3 * b - a - 3 * c + d) * t * t * t
    )


def shifted(mask: Image.Image, dx: int, dy: int) -> Image.Image:
    moved = Image.new("L", mask.size)
    moved.paste(mask, (dx, dy))
    return moved


class Pen:
    """Inks curves onto a picture. Units are art pixels times `scale`, turned by `tilt`."""

    def __init__(
        self, im: Image.Image, x: float, y: float, scale: float = 1.0, tilt: float = 0.0
    ) -> None:
        self.im = im
        self.x, self.y, self.scale = x, y, scale
        self.turn = radians(tilt)

    def at(self, point: Point) -> Point:
        a, b = point[0] * self.scale, point[1] * self.scale
        return (
            self.x + a * cos(self.turn) - b * sin(self.turn),
            self.y + a * sin(self.turn) + b * cos(self.turn),
        )

    def mask(
        self,
        points: Sequence[Point],
        smooth: bool = True,
        clip: Image.Image | None = None,
    ) -> Image.Image:
        made = Image.new("L", self.im.size)
        path = spline(points, True) if smooth else list(points)
        spots = [(round(x), round(y)) for x, y in map(self.at, path)]
        ImageDraw.Draw(made).polygon(spots, 255)
        return ImageChops.multiply(made, clip) if clip else made

    def paint(self, mask: Image.Image, color: str) -> Image.Image:
        self.im.paste((*rgb(color), 255), (0, 0), mask)
        return mask

    def form(
        self,
        points: Sequence[Point],
        color: str,
        *,
        smooth: bool = True,
        clip: Image.Image | None = None,
        ink: int = 0,
    ) -> Image.Image:
        """A flat shape, with an ink line around it when `ink` is its width."""
        mask = self.mask(points, smooth, clip)
        for _ in range(ink):
            self.im.paste(
                (*rgb(INK), 255), (0, 0), mask.filter(ImageFilter.MaxFilter(3))
            )
        if ink > 1:
            self.im.paste(
                (*rgb(INK), 255), (0, 0), mask.filter(ImageFilter.MaxFilter(5))
            )
        return self.paint(mask, color)

    def oval(
        self,
        x: float,
        y: float,
        rx: float,
        ry: float,
        color: str,
        clip: Image.Image | None = None,
    ) -> Image.Image:
        ring = [
            (x + rx * cos(i * pi / 12), y + ry * sin(i * pi / 12)) for i in range(24)
        ]
        return self.form(ring, color, smooth=False, clip=clip)

    def stroke(
        self,
        points: Sequence[Point],
        color: str,
        widths: tuple[float, float, float],
        clip: Image.Image | None = None,
    ) -> Image.Image:
        """A brush line whose width runs from the first value through the middle to the
        last, as a pressed pen does. Hair locks are wide strokes that end in a point."""
        path = spline(points, False)
        left, right = [], []
        for i, (x, y) in enumerate(path):
            t = i / (len(path) - 1)
            start, middle, end = widths
            half = (
                start + (middle - start) * sin(t * pi)
                if t < 0.5
                else end + (middle - end) * sin(t * pi)
            ) / 2
            a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
            along = hypot(b[0] - a[0], b[1] - a[1]) or 1.0
            nx, ny = (a[1] - b[1]) / along * half, (b[0] - a[0]) / along * half
            left.append((x + nx, y + ny))
            right.append((x - nx, y - ny))
        made = self.mask(left + right[::-1], False)
        # A thin brush still leaves a one-pixel line.
        spots = [(round(x), round(y)) for x, y in map(self.at, path)]
        ImageDraw.Draw(made).line(spots, 255, 1)
        if clip:
            made = ImageChops.multiply(made, clip)
        return self.paint(made, color)

    def rim(
        self,
        mask: Image.Image,
        color: str,
        dx: int,
        dy: int,
        clip: Image.Image | None = None,
    ) -> None:
        """Light along the edges that face away from (dx, dy)."""
        edge = ImageChops.subtract(mask, shifted(mask, dx, dy))
        self.paint(ImageChops.multiply(edge, clip) if clip else edge, color)


def canvas(width: int, height: int) -> Image.Image:
    return Image.new("RGBA", (width, height))


def gradient(im: Image.Image, colors: list[str], top: int, bottom: int) -> None:
    """Dithered bands from `top` to `bottom`."""
    tones = [rgb(color) for color in colors]
    for y in range(im.height):
        t = min(max((y - top) / (bottom - top), 0), 0.999) * (len(tones) - 1)
        for x in range(im.width):
            over = ((t % 1) - 0.25) * 32 > BAYER[y % 4][x % 4] + 0.5
            tone = tones[min(int(t) + over, len(tones) - 1)]
            im.putpixel((x, y), (*tone, 255))


def glow(im: Image.Image, x: float, y: float, radius: float, color: str) -> None:
    """Dithered light that thins out from a point."""
    for b in range(max(0, int(y - radius)), min(im.height, int(y + radius) + 1)):
        for a in range(max(0, int(x - radius)), min(im.width, int(x + radius) + 1)):
            near = 1 - hypot(a - x, b - y) / radius
            if near * 15 > BAYER[b % 4][a % 4] + 0.5:
                im.putpixel((a, b), (*rgb(color), 255))


def flatten(im: Image.Image, color: str) -> Image.Image:
    """The picture's outline filled with one colour."""
    made = Image.new("RGBA", im.size)
    made.paste((*rgb(color), 255), (0, 0), im.getchannel("A"))
    return made


def ellipse(
    im: Image.Image, x: float, y: float, rx: float, ry: float, color: str
) -> None:
    ImageDraw.Draw(im).ellipse(
        (round(x - rx), round(y - ry), round(x + rx), round(y + ry)), color
    )


EMBER = "#ff7a3a"

# Machinery both sides are built from.

BRASS = ("#5a3322", "#b87a34", "#ffd68a")
IVORY = ("#76677f", "#cfc2b4", "#fff6df")
IRON = ("#0c0816", "#251a33", "#5d4a68")
TARNISH = ("#2c1a1e", "#6d4530", "#c98a4a")
Tones = tuple[str, str, str]


def merged(masks: Sequence[Image.Image]) -> Image.Image:
    made = masks[0]
    for mask in masks[1:]:
        made = ImageChops.lighter(made, mask)
    return made


def cast(p: Pen, mask: Image.Image, tones: Tones, lit: tuple[int, int]) -> None:
    """Ink, fill and light a metal part. `lit` points to the light."""
    p.im.paste((*rgb(INK), 255), (0, 0), mask.filter(ImageFilter.MaxFilter(3)))
    p.paint(mask, tones[1])
    dx, dy = lit
    p.rim(mask, tones[0], 2 * dx, 2 * dy)
    p.rim(mask, tones[2], -dx, -dy)


def gear(
    p: Pen,
    x: float,
    y: float,
    radius: float,
    teeth: int,
    tones: Tones,
    *,
    turn: float = 0.0,
    bore: float = 0.72,
    gap: tuple[float, float] = (0, 0),
    lit: tuple[int, int] = (-1, -1),
) -> None:
    """A toothed ring. `gap` is a missing arc in degrees and `turn` counts in teeth."""
    parts = []
    pitch = 360 / teeth

    def spot(angle: float, reach: float) -> Point:
        a = radians(angle)
        return x + cos(a) * radius * reach, y + sin(a) * radius * reach

    for i in range(teeth):
        a = (i + turn) * pitch % 360
        if gap[0] < a < gap[1]:
            continue
        wide = pitch * 0.27
        tooth = [spot(a - wide, 0.95), spot(a - wide * 0.7, 1.19)]
        tooth += [spot(a + wide * 0.7, 1.19), spot(a + wide, 0.95)]
        parts.append(p.mask(tooth, smooth=False))
    start, end = gap[1], gap[0] + 360
    arc = [start + (end - start) * i / 72 for i in range(73)]
    ring = [spot(a, 1) for a in arc] + [spot(a, bore) for a in reversed(arc)]
    parts.append(p.mask(ring, smooth=False))
    cast(p, merged(parts), tones, lit)
    groove = (1 + bore) / 2
    line = [spot(a, groove + 0.03) for a in arc]
    line += [spot(a, groove - 0.03) for a in reversed(arc)]
    p.form(line, tones[0], smooth=False)


def rivets(p: Pen, points: Sequence[Point], tones: Tones, size: float = 1.6) -> None:
    for x, y in points:
        p.oval(x, y, size, size, tones[0])
        p.oval(x - 0.5, y - 0.5, size * 0.5, size * 0.5, tones[2])


def blade(
    p: Pen, x: float, y: float, angle: float, long: float, wide: float, tones: Tones
) -> None:
    """A feather cut from plate: straight, ridged and pointed, with a brass socket."""
    a = radians(angle)

    def spot(along: float, off: float) -> Point:
        return (
            x + cos(a) * along - sin(a) * off,
            y + sin(a) * along + cos(a) * off,
        )

    half = wide / 2
    edge = [spot(0, -half * 0.6), spot(long * 0.3, -half), spot(long * 0.8, -half)]
    edge += [spot(long, half * 0.7), spot(long * 0.72, half), spot(0, half * 0.6)]
    mask = p.form(edge, tones[1], smooth=False, ink=1)
    low = [
        spot(0, 0),
        spot(long, half * 0.7),
        spot(long * 0.7, half * 2),
        spot(0, half * 2),
    ]
    p.form(low, tones[0], smooth=False, clip=mask)
    p.stroke(
        [spot(long * 0.28, -half * 0.7), spot(long * 0.78, -half * 0.7)],
        tones[2],
        (1, 1, 1),
        mask,
    )
    socket = [spot(-2, -half * 0.7), spot(long * 0.17, -half), spot(long * 0.17, half)]
    p.form([*socket, spot(-2, half * 0.7)], BRASS[1], smooth=False, ink=1)


def strand(p: Pen, points: Sequence[Point], width: float, tones: Tones) -> None:
    """A flat, sharp-ended lock of hair with one lit edge."""
    body = canvas(*p.im.size)
    pen = Pen(body, p.x, p.y, p.scale)
    pen.turn = p.turn
    shape = pen.stroke(points, tones[1], (width, width * 0.8, 0))
    p.im.paste((*rgb(INK), 255), (0, 0), shape.filter(ImageFilter.MaxFilter(3)))
    p.paint(shape, tones[1])
    off = max(1, round(width * p.scale * 0.35))
    p.paint(ImageChops.subtract(shape, shifted(shape, -off, 0)), tones[0])
    if width * p.scale > 5:
        p.rim(shape, tones[2], 1, 1)


def clock_wing(
    p: Pen,
    side: int,
    blades: Sequence[tuple[float, ...]],
    tones: Tones,
    joints: Sequence[Point] = ((34, 84), (78, 26), (116, -52)),
) -> None:
    """The Order's flying machine: a brass arm on two gears that fans steel feathers.
    Each blade is (share along the arm, angle, length, width)."""
    root, elbow, wrist = ((side * x, y) for x, y in joints)
    for share, angle, long, wide in blades:
        x = elbow[0] + (wrist[0] - elbow[0]) * share
        y = elbow[1] + (wrist[1] - elbow[1]) * share
        blade(p, x, y, angle if side > 0 else 180 - angle, long, wide, tones)
    metal = BRASS if tones is IVORY else TARNISH
    for a, b, wide in ((root, elbow, 13), (elbow, wrist, 10)):
        cast(p, _bar(p, a, b, wide), metal, (-1, -1))
        middle = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        p.stroke([a, middle, b], metal[0], (2, 2, 2))
    for (x, y), size in ((elbow, 13), (wrist, 9)):
        gear(p, x, y, size, 9, metal, bore=0.45)
        p.oval(x, y, size * 0.3, size * 0.3, metal[2])


def _bar(p: Pen, a: Point, b: Point, wide: float) -> Image.Image:
    along = hypot(b[0] - a[0], b[1] - a[1])
    nx, ny = (a[1] - b[1]) / along * wide / 2, (b[0] - a[0]) / along * wide / 2
    corners = [(a[0] + nx, a[1] + ny), (b[0] + nx * 0.7, b[1] + ny * 0.7)]
    corners += [(b[0] - nx * 0.7, b[1] - ny * 0.7), (a[0] - nx, a[1] - ny)]
    return p.mask(corners, smooth=False)


# Wren, scout of the Radiant Order: a worn-out angel who flies on brass and steel.

RUST = ("#2a0f1c", "#7c2f22", "#d9793c")
TAN = ("#74384a", "#c98863", "#f7cd98")
GLASS = ("#0c2b4a", "#2f86b8", "#bdf0ff")


def scout_lens(p: Pen, x: float, y: float, dread: bool) -> None:
    """A brass monocular strapped over one eye. In dread it shows what the scout sees."""
    gear(p, x, y, 13.5, 12, BRASS, bore=0.7)
    glass = p.oval(x, y, 9.6, 9.6, GLASS[0])
    if dread:
        p.oval(x, y, 9.6, 9.6, "#5a1430", glass)
        p.oval(x, y + 1, 7.6, 7.6, "#e0533a", glass)
        p.oval(x, y + 1, 5.6, 5.6, "#ffc266", glass)
        # The horned shape on the ridge, wings and all.
        for side in (-1, 1):
            wing = [(x, y + 2), (x + side * 3.4, y - 1.2), (x + side * 5.4, y - 5)]
            wing += [
                (x + side * 7.4, y - 1),
                (x + side * 6, y + 0.6),
                (x + side * 5.4, y + 4),
            ]
            p.form([*wing, (x + side * 3.4, y + 2.6)], "#14081c", smooth=False)
            curl = [
                (x + side * 0.8, y - 2.6),
                (x + side * 2.4, y - 3.6),
                (x + side * 2.2, y - 6),
            ]
            p.stroke(curl, "#14081c", (1, 0.9, 0.4))
        p.oval(x, y - 1.8, 1.2, 1.6, "#14081c")
        coat = [(x - 1.8, y), (x + 1.8, y), (x + 3, y + 7), (x - 3, y + 7)]
        p.form(coat, "#14081c", smooth=False, clip=glass)
        p.form(
            [(x - 10, y + 6.4), (x + 10, y + 5.6), (x + 10, y + 12), (x - 10, y + 12)],
            "#2c0d1e",
            smooth=False,
            clip=glass,
        )
    else:
        p.form(
            [(x - 12, y + 2), (x + 12, y - 3), (x + 12, y + 14), (x - 12, y + 14)],
            GLASS[1],
            smooth=False,
            clip=glass,
        )
        p.form(
            [(x - 7, y + 3), (x + 3, y - 9), (x + 6, y - 9), (x - 4, y + 5)],
            GLASS[2],
            smooth=False,
            clip=glass,
        )
    p.stroke(
        [(x - 6, y - 6), (x - 2, y - 8.4), (x + 2, y - 8.4)],
        "#ffffff",
        (0.6, 1.4, 0.4),
        glass,
    )
    rivets(
        p,
        [(x + 11.4 * cos(a), y + 11.4 * sin(a)) for a in (0.4, 1.9, 3.5, 5.1)],
        BRASS,
        1.2,
    )


def scout_eye(p: Pen, dread: bool, shut: bool, skin: Image.Image) -> None:
    """The bare eye: narrow and hard, or stretched wide around a tiny pupil."""
    if shut:
        p.form(
            [(-28, -6), (-4, -7), (-3, 6), (-27, 8)], TAN[1], smooth=False, clip=skin
        )
        p.stroke([(-27, 2), (-16, 5), (-4, 3)], INK, (1.4, 2.8, 1))
        return
    if dread:
        lid = [(-27, 2), (-22, -5.5), (-13, -7.5), (-5, 0), (-9, 6), (-19, 7)]
        size, gaze = 3.1, -14.5
    else:
        # The lid has nearly given up; the outer corner sags.
        lid = [(-27, 5), (-21, 0), (-11, -1.4), (-4, 2.6), (-10, 6.4), (-20, 7.4)]
        size, gaze = 4.4, -14
    white = p.form(lid, "#e9dccb", smooth=False, clip=skin)
    p.form(
        [(-30, -9), (0, -9), (0, -1.5), (-30, -2.6)],
        "#a08a98",
        smooth=False,
        clip=white,
    )
    iris = p.oval(gaze, 0, size, size + 0.8, "#1c4c6e", white)
    p.oval(gaze, 1.2, size * 0.75, size * 0.7, "#5fb4d6", iris)
    p.oval(gaze, 0, size * 0.42, size * 0.5, "#08101f", iris)
    p.oval(gaze - 1.4, -1.6, 0.9, 0.9, "#ffffff", white)
    p.stroke([lid[0], lid[1], lid[2], lid[3]], INK, (1.4, 3.4 if dread else 2.4, 1.4))
    if dread:
        p.stroke([lid[0], (-31, -1.6)], INK, (1.6, 1.4, 0.3))
    p.stroke([lid[5], lid[4]], "#5a2839", (0.6, 1.3, 0.4))
    # Nights without sleep.
    p.stroke([(-25, 9.5), (-16, 11.5), (-7, 9)], TAN[0], (0.4, 1.5, 0.4), skin)
    if not dread:
        p.stroke(
            [(-26, -2), (-18, -7), (-8, -7), (-3, -3)], TAN[0], (0.6, 2, 0.6), skin
        )
        p.stroke([(-23, 13), (-15, 15), (-8, 13)], TAN[0], (0.4, 1.8, 0.4), skin)
        p.stroke([(-19, 6), (-11, 5.4)], "#d8f4ff", (0.6, 1, 0.4), skin)


def scout_face(p: Pen, dread: bool, shut: bool) -> None:
    face = [(-32, -34), (-34, -4), (-31, 20), (-20, 42), (-4, 56), (9, 57), (21, 45)]
    skin = p.form(
        [*face, (31, 22), (33, -2), (30, -34), (0, -56)], TAN[1], smooth=False, ink=1
    )
    # A hard edge of shadow down the nose; the cheek under it is hollow.
    shade = [(9, -60), (8, -12), (5, -4), (11, 15), (4, 19), (3, 25), (11, 30), (8, 43)]
    p.form([*shade, (13, 60), (50, 60), (50, -60)], TAN[0], smooth=False, clip=skin)
    p.form(
        [(-36, 14), (-24, 22), (-17, 42), (-8, 58), (-40, 58)],
        TAN[0],
        smooth=False,
        clip=skin,
    )
    p.form(
        [
            (-40, -60),
            (40, -60),
            (36, -20),
            (2, -12 if dread else -26),
            (-34, -20 if dread else -28),
        ],
        TAN[0],
        smooth=False,
        clip=skin,
    )
    p.rim(skin, TAN[2], 1, 0)
    p.form(
        [(-23, 12), (-10, 13), (-14, 19), (-22, 18)], TAN[2], smooth=False, clip=skin
    )
    p.form([(3, -4), (7, 11), (4, 13), (1, 0)], TAN[2], smooth=False, clip=skin)
    p.stroke([(-1, 17), (4, 20), (10, 17)], INK, (0.8, 1.6, 0.8), skin)
    scout_eye(p, dread, shut, skin)
    if dread:
        p.stroke([(-31, -11), (-18, -18), (-4, -14)], RUST[0], (1.4, 4.4, 2.4))
        p.stroke([(-3, -17), (-1, -10)], TAN[0], (0.6, 1.8, 0.4))
        p.stroke([(2, -18), (3, -11)], INK, (0.4, 1.4, 0.4), skin)
        lips = [(-10, 35), (-1, 32), (9, 33), (11, 37), (5, 41), (-6, 42)]
        mouth = p.form(lips, "#2c0d1e", smooth=False, clip=skin)
        p.form(
            [(-8, 33), (9, 32), (8, 35.4), (-6, 36.4)],
            "#d8cabb",
            smooth=False,
            clip=mouth,
        )
        p.stroke([(-12, 37), (-1, 32), (12, 36)], INK, (0.8, 1.8, 0.8))
        p.stroke([(-5, 47), (5, 46)], TAN[0], (0.4, 1.4, 0.4))
        p.stroke([(-29, 6), (-30, 14), (-28, 18)], "#a9dcf0", (0.6, 2.2, 1.8), skin)
    else:
        # The brow has let go of the fight: up at the middle, down at the end.
        p.stroke([(-33, -5), (-20, -12), (-5, -19)], RUST[0], (1.4, 5, 4))
        p.stroke([(-1, -19), (1, -11)], TAN[0], (0.6, 2, 0.6), skin)
        p.stroke([(-18, -20), (-6, -25), (4, -22)], TAN[0], (0.4, 1.6, 0.4), skin)
        # A ragged breath: the jaw hangs, and one corner has begun to smile.
        lips = [
            (-9, 34),
            (-3, 31.4),
            (4, 32),
            (11, 30),
            (10, 37),
            (5, 43),
            (-3, 43.5),
            (-8, 39),
        ]
        mouth = p.form(lips, "#2c0d1e", smooth=False, clip=skin)
        teeth = [(-5, 31), (9, 30), (7, 33.6), (-3, 34.4)]
        p.form(teeth, "#cbbcae", smooth=False, clip=mouth)
        p.stroke(
            [(-10, 35), (-3, 31), (4, 31.8), (12, 29.4), (15, 27)], INK, (1, 1.8, 0.5)
        )
        p.stroke([(-7, 41), (1, 45), (8, 41)], "#8c4450", (0.8, 2.2, 0.8), skin)
        p.stroke([(-12, 18), (-18, 25), (-18, 33)], TAN[0], (0.4, 2, 0.4), skin)
        # Sweat has cut clean lines through the soot.
        for soot in ([(-33, 6), (-26, 18), (-25, 30)], [(-8, 46), (2, 53), (12, 50)]):
            p.stroke(soot, "#5e3340", (3, 6, 2), skin)
        for x, y, long in ((-31, -16, 8), (-30, 14, 9), (-14, 45, 5)):
            p.stroke([(x, y), (x + 0.6, y + long)], "#a9dcf0", (0.6, 1.4, 2.2), skin)
            p.oval(x + 0.4, y + long, 0.8, 0.8, "#ffffff", skin)
    # An old scar that runs under the lens, and soot nobody has wiped off.
    p.stroke([(-27, 15), (-17, 24), (-11, 34)], "#8f4048", (1, 2.2, 0.6), skin)
    p.stroke([(-26, 14), (-17, 22.6), (-12, 31)], "#ffdcb4", (0.3, 0.8, 0.3), skin)
    for a, b in (((-30, 26), (-23, 32)), ((-28, 31), (-22, 36)), ((-9, -26), (2, -22))):
        p.stroke([a, b], "#4a2434", (0.6, 2.2, 0.6), skin)


def scout_armor(p: Pen) -> None:
    """Ivory plate with brass edges, gouged by claws, over a torn blue scarf."""
    for x, y, bend in ((-60, 74, 22), (-52, 86, 34)):
        rag = [(-10, 66), (x + 20, y - 10), (x - 30, y - bend), (x - 58, y - bend + 10)]
        p.form(
            [
                *rag,
                (x - 40, y - bend + 14),
                (x - 46, y - bend + 24),
                (x + 10, y + 14),
                (0, 88),
            ],
            "#1f4f7a",
            smooth=False,
            ink=1,
        )
    p.stroke([(-20, 76), (-60, 66), (-96, 62)], "#4fa0cc", (3, 5, 0))
    neck = p.form(
        [(-15, 38), (18, 36), (22, 76), (-20, 76)], TAN[1], smooth=False, ink=1
    )
    p.form(
        [(-22, 40), (0, 56), (4, 80), (30, 80), (30, 30), (-10, 36)],
        TAN[0],
        smooth=False,
        clip=neck,
    )
    chest = p.mask(
        [(-58, 76), (-20, 70), (2, 82), (24, 70), (62, 76), (72, 200), (-72, 200)],
        smooth=False,
    )
    cast(p, chest, IVORY, (-1, -1))
    p.form(
        [(6, 60), (90, 60), (90, 200), (14, 200)], IVORY[0], smooth=False, clip=chest
    )
    collar = p.mask(
        [
            (-26, 58),
            (-16, 68),
            (2, 78),
            (20, 68),
            (30, 56),
            (35, 72),
            (2, 94),
            (-32, 74),
        ],
        smooth=False,
    )
    cast(p, collar, BRASS, (-1, -1))
    rivets(p, [(-24, 71), (-12, 78), (15, 78), (27, 70)], BRASS)
    for side in (-1, 1):
        for lift, reach in ((20, -8), (10, -3), (0, 3)):
            plate = [
                (side * 36, 70 + lift),
                (side * 60, 60 + lift),
                (side * (84 + reach), 72 + lift),
            ]
            plate += [
                (side * (96 + reach), 98 + lift),
                (side * 66, 92 + lift),
                (side * 40, 92 + lift),
            ]
            cast(
                p,
                p.mask(plate, smooth=False),
                IVORY if side < 0 else ("#4c4560", "#8f8794", "#efe0c6"),
                (-1, -1),
            )
            p.stroke([plate[5], plate[4], plate[3]], BRASS[1], (2.4, 2.4, 2.4))
    for x in (-74, -66, -58):
        p.stroke([(x, 68), (x + 9, 84), (x + 10, 96)], "#3b2f48", (0.6, 2.4, 0.4))


def wren(p: Pen, mood: str, shut: bool = False) -> None:
    """Mood is "relief" or "dread"."""
    # Raised wings: long flight feathers under a short row of coverts.
    fan = [
        (1.0, -84, 54, 13),
        (0.98, -64, 72, 14),
        (0.9, -46, 82, 15),
        (0.76, -30, 86, 15),
    ]
    fan += [
        (0.6, -14, 84, 15),
        (0.42, 2, 80, 15),
        (0.24, 18, 72, 14),
        (0.06, 34, 62, 13),
    ]
    fan += [(0.95, -52, 30, 12), (0.76, -36, 32, 12), (0.56, -20, 32, 12)]
    fan += [(0.36, -4, 32, 12), (0.16, 14, 30, 12)]
    for side in (-1, 1):
        clock_wing(p, side, fan, IVORY, ((34, 84), (76, 34), (106, -44)))
    scout_armor(p)
    skull = [
        (-36, -20),
        (-40, -48),
        (-20, -68),
        (12, -70),
        (36, -52),
        (38, -14),
        (30, 14),
    ]
    p.form([*skull, (-32, 14)], RUST[0], smooth=False, ink=1)
    dread = mood == "dread"
    scout_face(p, dread, shut)
    # A leather strap holds the lens; the hair is hacked short and swept back.
    strap = [(-34, -24), (-6, -20), (18, -10)]
    if not dread:
        strap = [(-35, -33), (-6, -31), (20, -10)]
    p.stroke(strap, INK, (7, 7, 7))
    p.stroke(strap, "#6a3c2c", (4.6, 4.6, 4.6))
    p.stroke([(18, -6), (34, -8)], INK, (8, 8, 8))
    p.stroke([(18, -6), (34, -8)], "#6a3c2c", (5, 5, 5))
    lift = 0 if dread else 9.5
    rivets(p, [(-26, -23 - lift), (-14, -21.4 - lift), (-2, -19 - lift)], BRASS)
    crop = [
        (-35, -8),
        (-40, -40),
        (-24, -64),
        (8, -70),
        (34, -54),
        (39, -12),
        (33, -16),
    ]
    crop += [
        (28, -32),
        (17, -27),
        (12, -36),
        (2, -28),
        (-5, -37),
        (-15, -28),
        (-22, -34),
        (-30, -22),
    ]
    p.form(crop, RUST[0], smooth=False, ink=1)
    for points, width in (
        ([(28, -30), (38, -48), (34, -66)], 13),
        ([(20, -34), (28, -60), (12, -84)], 15),
        ([(8, -36), (8, -68), (-20, -94)], 17),
        ([(-4, -36), (-14, -68), (-52, -92)], 17),
        ([(-14, -34), (-32, -62), (-82, -74)], 17),
        ([(-24, -28), (-46, -46), (-92, -48)], 15),
        ([(-30, -20), (-50, -26), (-76, -20)], 11),
        ([(14, -36), (0, -62), (-34, -78)], 9),
        ([(-10, -32), (-34, -50), (-66, -56)], 8),
        ([(32, -26), (40, -4), (36, 20)], 8),
        ([(-32, -26), (-41, -2), (-37, 24)], 9),
        ([(-2, -44), (-10, -32), (-24, -22), (-27, -8)], 6),
        ([(6, -44), (4, -30), (10, -16)], 6),
    ):
        if not dread and points[0] in ((-2, -44), (6, -44)):
            continue  # Nothing hides that brow
        strand(p, points, width, RUST)
    scout_lens(p, 18, 0, dread)


# Vesper, the Hollow Warden: once the Order's highest angel, now a furnace in its armour.

ASHEN = ("#38243e", "#94838f", "#ecd0b2")
LANK = ("#2c2440", "#7f7a92", "#d6d0dc")
HIDE = ("#1e0918", "#561528", "#a02c34")
SOOTED = ("#3a3040", "#8c7f7c", "#e0cdb0")
HEAT = [
    ("#a8321f", "#ff7a2c", "#ffc255"),
    ("#c23d20", "#ff9438", "#ffe08a"),
    ("#dd5026", "#ffb04a", "#fff6c4"),
    # The furnace nearly out, for the end of the story.
    ("#35182a", "#74404a", "#b98a78"),
]


def demon_wing(p: Pen) -> None:
    """The wing that grew back wrong: iron fingers and scorched hide."""
    root, elbow, claw = (36, 86), (86, 16), (104, -84)
    tips = [(176, -60), (182, 10), (166, 74), (120, 112)]
    hide = [
        root,
        elbow,
        claw,
        (136, -58),
        tips[0],
        (150, -12),
        tips[1],
        (146, 42),
        tips[2],
    ]
    skin = p.form([*hide, (120, 82), tips[3], (76, 104)], HIDE[1], smooth=False, ink=1)
    p.form(
        [root, elbow, (112, 20), (128, 60), (112, 112), (60, 110)],
        HIDE[0],
        smooth=False,
        clip=skin,
    )
    p.rim(skin, HIDE[2], -2, -2)
    for tip in tips:
        middle = ((elbow[0] + tip[0]) / 2 + 3, (elbow[1] + tip[1]) / 2 - 8)
        p.stroke([elbow, middle, tip], INK, (8, 6, 1))
        p.stroke([elbow, middle, tip], IRON[1], (5, 3.6, 0.6))
        p.stroke(
            [(elbow[0], elbow[1] - 1), (middle[0], middle[1] - 1)], EMBER, (0.6, 1, 0.4)
        )
    for x, y, r in ((134, 24, 5), (128, -26, 4), (124, 74, 4)):
        p.form(
            [(x - r, y), (x, y - r * 1.5), (x + r, y - 1), (x + 2, y + r)],
            "#0b0820",
            smooth=False,
        )
    for a, b, wide in ((root, elbow, 15), (elbow, claw, 11)):
        cast(p, _bar(p, a, b, wide), IRON, (1, -1))
    p.form(
        [(98, -76), (92, -104), (108, -92), (111, -78)], IRON[1], smooth=False, ink=1
    )
    gear(p, elbow[0], elbow[1], 12, 8, IRON, bore=0.4, lit=(1, -1))


def horn(p: Pen, side: int) -> None:
    curve = [(side * 21, -42), (side * 50, -52), (side * 74, -74), (side * 72, -108)]
    body = canvas(*p.im.size)
    pen = Pen(body, p.x, p.y, p.scale)
    pen.turn = p.turn
    shape = pen.stroke(curve, IRON[1], (25, 19, 0))
    p.im.paste((*rgb(INK), 255), (0, 0), shape.filter(ImageFilter.MaxFilter(3)))
    p.paint(shape, IRON[1])
    p.rim(shape, IRON[0], 0, -4)
    for i, (x, y) in enumerate(spline(curve, False)[4:27:3]):
        reach = 11 - i * 0.9
        p.stroke(
            [(x - side * 3, y - reach), (x + side * 1, y), (x - side * 1, y + reach)],
            INK,
            (0.8, 1.8, 0.8),
            shape,
        )
    p.rim(shape, EMBER if side > 0 else "#7566b0", -side, 1)
    # A brass collar from the days when these were a crown's fittings.
    band = p.mask(
        [(side * 28, -58), (side * 36, -60), (side * 38, -34), (side * 29, -34)],
        smooth=False,
    )
    cast(p, ImageChops.multiply(band, shape), TARNISH, (side, -1))


def warden_armor(p: Pen, heat: Tones) -> None:
    """Half the Order's ivory plate survives. The rest is riveted iron around a boiler."""
    chest = p.mask(
        [(-64, 80), (-22, 70), (0, 80), (22, 70), (64, 80), (78, 220), (-78, 220)],
        smooth=False,
    )
    cast(p, chest, SOOTED, (-1, -1))
    p.form(
        [(0, 60), (100, 60), (100, 220), (-6, 220), (4, 150), (-8, 120), (6, 96)],
        IRON[1],
        smooth=False,
        clip=chest,
    )
    p.stroke([(0, 72), (6, 96), (-8, 120), (4, 150)], INK, (2, 3, 2), chest)
    # The Order's sun was filed off the plate, but its outline shows.
    gear(p, -40, 134, 17, 12, SOOTED, bore=0.66)
    for a, b in (
        ((-58, 120), (-24, 150)),
        ((-52, 114), (-18, 142)),
        ((-62, 128), (-32, 156)),
    ):
        p.stroke([a, b], INK, (0.6, 2.4, 0.6), chest)
    for low in (120, 138, 156):
        rib = [(8, low), (40, low - 6), (74, low + 2)]
        p.stroke(rib, INK, (7, 9, 7), chest)
        p.stroke(rib, IRON[2], (1, 2, 1), chest)
    p.stroke([(18, 108), (28, 130), (20, 170)], TARNISH[1], (6, 6, 6), chest)
    p.stroke([(16, 108), (26, 130), (18, 170)], TARNISH[2], (1.4, 1.4, 1.4), chest)
    rivets(
        p, [(-14, 126), (-14, 142), (48, 124), (62, 126), (48, 143), (62, 145)], TARNISH
    )
    for points in (
        [(-34, 84), (-26, 108), (-38, 130)],
        [(-26, 108), (-14, 114)],
        [(-52, 88), (-46, 106)],
    ):
        p.stroke(points, INK, (0.6, 2.2, 0.4), chest)
    # Ivory pauldron on one shoulder, spiked iron on the other.
    for lift in (26, 13, 0):
        plate = [
            (-34, 78 + lift),
            (-62, 60 + lift),
            (-94, 70 + lift),
            (-112, 102 + lift),
        ]
        mask = p.mask([*plate, (-74, 98 + lift), (-40, 100 + lift)], smooth=False)
        cast(p, mask, SOOTED, (-1, -1))
        p.stroke(
            [(-40, 98 + lift), (-74, 96 + lift), (-110, 101 + lift)],
            TARNISH[2],
            (2, 2.4, 2),
        )
    p.stroke([(-88, 74), (-76, 88), (-82, 104)], INK, (1, 3, 0.6))
    for lift in (28, 14, 0):
        plate = [(34, 78 + lift), (58, 56 + lift), (92, 64 + lift), (116, 100 + lift)]
        cast(
            p,
            p.mask([*plate, (76, 100 + lift), (40, 102 + lift)], smooth=False),
            IRON,
            (1, -1),
        )
        rivets(p, [(54, 90 + lift), (74, 92 + lift), (94, 94 + lift)], TARNISH)
    for x, y, tip in ((52, 62, (54, 28)), (72, 60, (84, 26)), (92, 68, (116, 42))):
        cast(p, p.mask([(x - 8, y), tip, (x + 9, y + 2)], smooth=False), IRON, (1, -1))
    # Pipes feed the throat from the boiler.
    for side in (-1, 1):
        pipe = [(side * 14, 92), (side * 30, 84), (side * 33, 62), (side * 24, 44)]
        p.stroke(pipe, INK, (10, 10, 9))
        p.stroke(pipe, TARNISH[1], (7, 7, 6))
        p.stroke([(x - 1, y - 1) for x, y in pipe], TARNISH[2], (1.4, 1.4, 1.4))
        for x, y in (pipe[1], pipe[2]):
            p.oval(x, y, 5.5, 5.5, INK)
            p.oval(x, y, 4, 4, TARNISH[1])
    boiler(p, 0, 94, 20, heat)


def boiler(p: Pen, x: float, y: float, r: float, heat: Tones) -> None:
    """A furnace door where the heart was."""
    gear(p, x, y, r, 14, IRON, bore=0.74, lit=(1, -1))
    fire = p.oval(x, y, r * 0.72, r * 0.72, heat[0])
    p.oval(x, y + 2, r * 0.56, r * 0.52, heat[1], fire)
    p.oval(x, y + 4, r * 0.36, r * 0.3, heat[2], fire)
    for i in range(-2, 3):
        p.stroke(
            [(x + i * r * 0.27, y - r), (x + i * r * 0.27, y + r)], INK, (2, 2, 2), fire
        )
    rivets(
        p,
        [
            (x + r * 0.87 * cos(a), y + r * 0.87 * sin(a))
            for a in (0.5, 1.6, 2.7, 3.9, 5.4)
        ],
        TARNISH,
    )


def fallen_eye(p: Pen, side: int, shut: bool, heat: Tones, skin: Image.Image) -> None:
    """One eye is still the Warden's own. The other is a hole into the furnace."""
    x, out = side * 15.5, float(side)
    lid = [
        (x - out * 10, 5),
        (x - out * 3, -2),
        (x + out * 7, -4),
        (x + out * 12, -2.5),
    ]
    lid += [(x + out * 5, 4), (x - out * 3, 6)]
    if shut and side < 0:
        p.form(
            [(x - 13, -5), (x + 11, -5), (x + 11, 7), (x - 13, 6)],
            ASHEN[0],
            smooth=False,
            clip=skin,
        )
        p.stroke([lid[0], (x, 5), lid[3]], INK, (1.2, 2.8, 0.6))
    elif side < 0:
        white = p.form(lid, "#8b8fa8", smooth=False, clip=skin)
        iris = p.oval(x + 1, 0.6, 4.4, 5, "#4a87ae", white)
        p.oval(x + 1, 1.6, 3, 3, "#bfeaff", iris)
        p.oval(x + 1, 0.6, 1.5, 2, "#0b1626", iris)
    else:
        white = p.form(lid, "#1c0812", smooth=False, clip=skin)
        iris = p.oval(x - 0.5, 0.6, 5, 5.4, heat[0], white)
        p.oval(x - 0.5, 1, 3.6, 4, heat[1], iris)
        p.oval(x - 0.5, 1, 1.8, 2.4, heat[2], iris)
    p.stroke([lid[0], lid[1], lid[2], (x + out * 15, -6)], INK, (1.6, 4, 0.5))
    p.stroke(
        [(x - out * 9, 9), (x, 10.5), (x + out * 9, 7)],
        ASHEN[0] if side > 0 else INK,
        (0.4, 1.6, 0.4),
        skin,
    )
    p.stroke(
        [(x - out * 11, -4), (x + out * 1, -11), (x + out * 16, -16)],
        LANK[0],
        (5, 4.6, 0.8),
    )


def vesper(p: Pen, shut: bool = False, heat: int = 0) -> None:
    """The commander, face on. `heat` is how high the furnace burns, from 0 to 2."""
    fire = HEAT[heat]
    ruined = [
        (1.0, -96, 40, 12),
        (0.76, -48, 84, 13),
        (0.44, 4, 62, 13),
        (0.08, 52, 66, 12),
    ]
    clock_wing(p, -1, ruined, SOOTED)
    p.stroke([(-104, -20), (-122, 6), (-118, 30)], TARNISH[1], (2, 2, 1))
    demon_wing(p)
    for points, width in (
        ([(-10, -50), (-34, -20), (-40, 40), (-54, 112)], 17),
        ([(10, -50), (34, -20), (40, 40), (50, 104)], 17),
    ):
        strand(p, points, width, LANK)
    neck = p.form(
        [(-15, 38), (15, 38), (22, 90), (-22, 90)], ASHEN[1], smooth=False, ink=1
    )
    p.form(
        [(-24, 38), (20, 38), (8, 60), (2, 92), (-26, 92)],
        ASHEN[0],
        smooth=False,
        clip=neck,
    )
    for points in ([(14, 50), (9, 62), (13, 72), (8, 84)], [(9, 62), (2, 68)]):
        crack(p, points, fire, neck)
    warden_armor(p, fire)
    face = [(-31, -34), (-32, -2), (-29, 22), (-18, 45), (-6, 60), (6, 60), (18, 45)]
    skin = p.form(
        [*face, (29, 22), (32, -2), (31, -34), (0, -56)], ASHEN[1], smooth=False, ink=1
    )
    shadow = [
        (-44, -60),
        (3, -60),
        (2, -14),
        (-3, -4),
        (4, 15),
        (6, 21),
        (-3, 25),
        (0, 38),
    ]
    p.form([*shadow, (4, 64), (-44, 64)], ASHEN[0], smooth=False, clip=skin)
    # Sunken cheeks.
    p.form(
        [(36, 8), (22, 19), (14, 38), (17, 52), (40, 40)],
        "#5c4358",
        smooth=False,
        clip=skin,
    )
    p.form([(9, 11), (21, 9), (18, 16), (10, 18)], ASHEN[2], smooth=False, clip=skin)
    p.form([(3, -8), (6, 9), (3, 13), (0, 2)], ASHEN[2], smooth=False, clip=skin)
    p.rim(skin, "#7566b0", 1, 0)
    p.rim(skin, ASHEN[2], -1, 0)
    for points in (
        [(28, 6), (20, 13), (23, 22), (14, 29), (17, 40), (10, 50), (12, 58)],
        [(23, 22), (31, 27)],
        [(14, 29), (6, 28)],
        [(17, 40), (24, 42)],
        [(12, -40), (17, -28), (12, -18), (17, -9)],
    ):
        crack(p, points, fire, skin)
    for side in (-1, 1):
        fallen_eye(p, side, shut, fire, skin)
    p.stroke([(-6, 18), (0, 22), (7, 18)], INK, (0.6, 1.8, 0.6), skin)
    # A soot track where tears used to run, and a mouth that has given up on both.
    p.stroke([(-17, 8), (-18, 22), (-15, 40)], INK, (1.8, 1.6, 0.4), skin)
    p.stroke([(-13, 38), (-5, 35.5), (4, 35.5), (13, 36)], INK, (0.8, 2.6, 1))
    p.form(
        [(3, 35.6), (12, 35), (10, 38), (4, 37.6)], "#e6d4c2", smooth=False, clip=skin
    )
    p.stroke([(-6, 43), (6, 43)], "#5c4358", (0.4, 1.8, 0.4))
    cap = [
        (-34, -14),
        (-35, -44),
        (-18, -62),
        (0, -66),
        (18, -62),
        (35, -44),
        (34, -14),
    ]
    p.form([*cap, (25, -30), (0, -48), (-25, -30)], LANK[0], smooth=False, ink=1)
    for points, width in (
        ([(0, -62), (-20, -50), (-32, -20), (-31, 24), (-42, 84)], 11),
        ([(0, -62), (20, -50), (33, -20), (32, 20), (40, 78)], 11),
        ([(-2, -60), (-14, -42), (-23, -18), (-25, 14), (-29, 48)], 6),
        ([(2, -60), (14, -42), (25, -22), (27, 2)], 5),
        ([(-1, -58), (-4, -40), (-9, -22), (-6, -4)], 5),
    ):
        strand(p, points, width, LANK)
    for side in (-1, 1):
        horn(p, side)


def crack(p: Pen, points: Sequence[Point], heat: Tones, clip: Image.Image) -> None:
    for start, end in itertools.pairwise(points):
        p.stroke([start, end], "#2a0a16", (4, 4, 4), clip)
    for tone, wide in ((heat[1], 2.2), (heat[2], 0.8)):
        for start, end in itertools.pairwise(points):
            p.stroke([start, end], tone, (wide, wide, wide), clip)


SHADE = "#0d0716"


def vesper_stand(heat: int = 0) -> Image.Image:
    """The commander against the sun: horns, one skeletal wing, one whole and wrong."""
    im = canvas(256, 210)
    p = Pen(im, 128, 46)
    fire = HEAT[heat]
    gear(p, 0, -2, 21, 14, (SHADE, "#33141f", "#8a3a2c"), bore=0.76, gap=(285, 340))
    # Bare struts where feathers were, and the few that still hang on.
    for a, b in (((-8, 24), (-40, -8)), ((-40, -8), (-74, -32))):
        p.paint(_bar(p, a, b, 5), SHADE)
    for x, y, tip, wide in (
        (-74, -32, (-92, -40), 3),
        (-70, -29, (-98, -8), 7),
        (-60, -22, (-84, 18), 2),
        (-52, -16, (-76, 44), 7),
        (-42, -8, (-56, 34), 2),
        (-34, -2, (-50, 62), 7),
        (-22, 10, (-32, 52), 2),
    ):
        p.stroke(
            [(x, y), ((x + tip[0]) / 2, (y + tip[1]) / 2), tip],
            SHADE,
            (wide, wide, 0.5),
        )
    for x, y, r in ((-40, -8, 6), (-74, -32, 4.5)):
        gear(p, x, y, r, 8, (SHADE, SHADE, "#8a3a2c"), bore=0.3)
    wing = [(8, 24), (38, -10), (52, -48), (62, -34), (96, -34), (84, -12), (104, 14)]
    wing += [(84, 26), (88, 56), (66, 52), (54, 84), (38, 58), (10, 62)]
    hide = p.form(wing, "#2c0a1a", smooth=False)
    for tip in ((96, -34), (104, 14), (88, 56), (54, 84)):
        p.stroke([(38, -10), tip], SHADE, (4, 3, 1), hide)
    p.stroke([(8, 24), (38, -10), (52, -48)], SHADE, (6, 7, 1))
    p.rim(hide, "#ff6a3c", 0, 1)
    # A long torn coat over plated legs.
    p.form([(-15, 78), (-4, 78), (-7, 134), (-20, 134)], SHADE, smooth=False)
    p.form([(4, 78), (15, 78), (20, 134), (7, 134)], SHADE, smooth=False)
    coat = [
        (-15, 20),
        (15, 20),
        (11, 48),
        (20, 84),
        (34, 112),
        (22, 108),
        (20, 124),
        (9, 98),
    ]
    coat += [
        (0, 84),
        (-9, 100),
        (-18, 126),
        (-22, 108),
        (-36, 114),
        (-21, 84),
        (-11, 48),
    ]
    body = p.form(coat, "#170a1e", smooth=False)
    p.rim(body, "#a03a30", -1, 0)
    for side in (-1, 1):
        plate = [
            (side * 5, 18),
            (side * 18, 11),
            (side * 32, 16),
            (side * 34, 34),
            (side * 13, 32),
        ]
        p.rim(p.form(plate, SHADE, smooth=False), "#ff8a4a", 0, 1)
        arm = [(side * 26, 28), (side * 33, 48), (side * 25, 66)]
        p.stroke(arm, SHADE, (10, 11, 7))
        for finger in (-5, -1, 3):
            hand = [
                (side * 25 + finger, 64),
                (side * 24 + finger * 1.4, 71),
                (side * 21 + finger, 77),
            ]
            p.stroke(hand, SHADE, (4, 3, 0))
        p.stroke(
            [(side * 5, -9), (side * 13, -14), (side * 19, -22), (side * 17, -34)],
            SHADE,
            (6, 6, 0),
        )
    for x, tip in ((22, (24, -2)), (30, (39, 4))):
        p.form([(x - 4, 16), tip, (x + 4, 18)], SHADE, smooth=False)
    p.form(
        [(-7, -10), (7, -10), (7, 4), (2, 12), (-2, 12), (-7, 4)], SHADE, smooth=False
    )
    p.form([(-14, 4), (14, 4), (16, 22), (-16, 22)], SHADE, smooth=False)
    for x in (-1, 1):
        p.stroke([(x * 6, -8), (x * 9, 8), (x * 11, 26)], SHADE, (4, 4, 0))
    # A greatsword as tall as its bearer, and the fire inside.
    p.form([(25, 70), (31, 70), (32, 128), (28, 138), (24, 128)], SHADE, smooth=False)
    p.stroke([(31, 72), (32, 128)], "#ff8a4a", (1, 1, 1))
    p.form([(15, 65), (41, 65), (38, 71), (18, 71)], SHADE, smooth=False)
    p.form([(26, 52), (30, 52), (30, 66), (26, 66)], SHADE, smooth=False)
    d = ImageDraw.Draw(im)
    d.line((124, 47, 125, 48), "#9fd8f0")
    d.line((131, 48, 133, 47), fire[2])
    p.oval(0, 34, 6, 6, fire[0])
    p.oval(0, 35, 4, 3.6, fire[1])
    p.oval(0, 36, 2, 1.8, fire[2])
    for x in (-3, 0, 3):
        p.stroke([(x, 28), (x, 41)], SHADE, (1, 1, 1))
    return im


# Backgrounds.


def field(im: Image.Image, base: int, tones: list[str], rng: Random) -> list[int]:
    """Rolling ground lit along its crest."""
    d = ImageDraw.Draw(im)
    tops = []
    for x in range(im.width):
        y = round(base + 5 * sin(x / 37 + base) + 2 * sin(x / 11 + base * 2))
        tops.append(y)
        d.line((x, y, x, im.height), tones[1])
        d.point((x, y), tones[2])
        if (x * 7 + base) % 5 < 3:
            d.point((x, y + 1), tones[2])
        for step in range(3, im.height - y):
            if BAYER[(y + step) % 4][x % 4] < step * 0.7 - 3:
                d.point((x, y + step), tones[0])
    for _ in range(im.width // 5):
        x = rng.randrange(im.width)
        d.line((x, tops[x] - rng.randrange(2, 5), x, tops[x]), tones[1])
    return tops


def smoke(im: Image.Image, x: int, y: int, tall: int, rng: Random) -> None:
    """A lumpy column that leans left, lit from the sun's side, and thins as it climbs."""
    puffs = []
    for i in range(tall // 2):
        t = i / (tall // 2)
        puffs.append(
            (
                x - 34 * t * t + 2.5 * sin(i / 2.2) + rng.uniform(-2, 2) * t,
                y - i * 2,
                1.5 + 7 * t + rng.uniform(-1.5, 2.5) * t,
                t,
            )
        )
    for tone, dx, dy, shrink in (("#3a2456", 0, 0, 1.0), ("#7d416c", -1.5, -1, 0.6)):
        layer = canvas(*im.size)
        for a, b, r, t in puffs:
            blob = canvas(*im.size)
            ellipse(blob, a + dx * r / 4, b + dy * r / 4, r * shrink, r * shrink, tone)
            box = blob.getbbox()
            for v in range(box[1], box[3]) if box else ():
                for u in range(box[0], box[2]) if box else ():
                    pixel = blob.getpixel((u, v))
                    assert isinstance(pixel, tuple)
                    if pixel[3] and (1 - t) * 26 > BAYER[v % 4][u % 4]:
                        layer.putpixel((u, v), pixel)
        im.alpha_composite(layer)


def demon(
    im: Image.Image, x: float, y: float, scale: float, step: int, arm: str
) -> None:
    """A beaten soldier heading left. An axe comes with upright horns and a boiler, a spear
    with ram's horns and a round shield, and a standard with a limp and a broken horn."""
    p = Pen(im, x, y, scale)
    body, plate, edge = "#180a1c", "#6b2630", "#ffa65c"
    legs = [
        (((0, -26), (-13, -20), (-10, -4)), ((3, -26), (12, -14), (25, -12))),
        (((0, -26), (-9, -14), (-17, -2)), ((3, -26), (7, -13), (20, -7))),
        (((0, -26), (-10, -15), (-8, 0)), ((3, -26), (9, -13), (15, 0))),
    ][step]
    for leg in legs:
        p.stroke(leg, body, (8, 6, 3.4))
        knee, foot = leg[1], leg[2]
        p.oval(knee[0], knee[1], 3.2, 3.2, plate)
        claw = [
            (foot[0] + 3, foot[1] - 3),
            (foot[0] + 2, foot[1] + 2),
            (foot[0] - 8, foot[1] + 2),
        ]
        p.form(claw, body, smooth=False)
    if arm == "spear":
        p.stroke([(-30, -28), (0, -36), (34, -45)], body, (2, 2, 2))
        p.form([(-28, -33), (-46, -23), (-27, -25)], plate, smooth=False)
        p.stroke([(-44, -24), (-29, -32)], edge, (0.8, 0.8, 0.8))
    elif arm == "axe":
        p.stroke([(14, -30), (20, -52), (26, -76)], body, (2.2, 2.2, 2.2))
        p.form([(22, -74), (8, -80), (9, -58), (21, -63)], plate, smooth=False)
        p.form([(28, -74), (36, -68), (25, -62)], plate, smooth=False)
        p.stroke([(9, -78), (10, -60)], edge, (0.8, 0.8, 0.8))
    elif arm == "standard":
        # The pole has become a crutch; the banner drags what is left of it.
        p.stroke([(-23, 0), (-20, -40), (-16, -84)], body, (2.4, 2.4, 2.4))
        rag = [
            (-17, -82),
            (12, -78),
            (4, -70),
            (14, -62),
            (0, -64),
            (-3, -52),
            (-18, -58),
        ]
        p.rim(p.form(rag, plate, smooth=False), edge, 1, 1)
        p.form(
            [(2, -54), (16, -40), (22, -12), (13, -18), (8, -8), (2, -22)],
            body,
            smooth=False,
        )
    if arm == "axe":
        p.form([(5, -52), (17, -48), (16, -28), (5, -27)], body, smooth=False)
        p.stroke([(13, -48), (16, -60)], body, (3.6, 3.6, 3.6))
        p.form([(8, -44), (13, -42), (13, -34), (8, -34)], "#ffb347", smooth=False)
        p.stroke([(7, -39), (14, -38)], body, (1.2, 1.2, 1.2))
    torso = p.form(
        [(-12, -49), (6, -53), (10, -42), (5, -24), (-4, -24), (-9, -36)],
        plate,
        smooth=False,
    )
    p.form([(0, -56), (14, -56), (12, -20), (-2, -20)], body, smooth=False, clip=torso)
    p.rim(torso, edge, 1, 1)
    # Skirt plates and a long arm.
    p.form([(-5, -28), (6, -28), (12, -17), (2, -20), (-7, -16)], body, smooth=False)
    p.stroke([(-6, -46), (-17, -37), (-26, -40)], body, (6.4, 5, 3.4))
    p.form([(-12, -53), (0, -55), (1, -46), (-11, -44)], plate, smooth=False)
    p.stroke([(-12, -52), (0, -54)], edge, (1, 1, 1))
    helm = [
        (-21, -54),
        (-19, -62),
        (-12, -66),
        (-4, -62),
        (-4, -52),
        (-12, -48),
        (-18, -49),
    ]
    head = p.form(helm, plate, smooth=False)
    p.form([(-10, -68), (0, -68), (0, -46), (-8, -46)], body, smooth=False, clip=head)
    p.rim(head, edge, 1, 1)
    p.stroke([(-21, -56.5), (-14, -56)], "#fff0a0", (1.2, 1.8, 0.6))
    if arm == "spear":
        cast(p, p.oval(10, -38, 11, 13, plate), (body, plate, edge), (-1, -1))
        p.oval(10, -38, 3, 3.6, body)
        p.stroke([(-10, -64), (2, -70), (7, -60), (-1, -53), (-5, -57)], INK, (8, 6, 1))
        p.stroke(
            [(-10, -64), (2, -70), (7, -60), (-1, -53), (-5, -57)], "#b89a80", (5, 4, 0)
        )
        return
    horns = [[(-15, -63), (-25, -68), (-27, -80)], [(-7, -63), (3, -68), (2, -80)]]
    if arm == "standard":
        horns[1] = [(-7, -63), (0, -66), (3, -68)]
    for curl in horns:
        p.stroke(curl, body, (5, 3.6, 0))


def war_engine(im: Image.Image, x: float, y: float, scale: float) -> None:
    """A siege ram that walks: a boiler on clawed iron legs behind a horned furnace skull."""
    p = Pen(im, x, y, scale)
    iron: Tones = ("#0f0716", "#3a1c2a", "#ff9a52")
    far: Tones = ("#0f0716", "#1f0f1c", "#6b2a30")
    bone: Tones = ("#6b4a48", "#cdb391", "#fff0c8")
    for legs, tones in (
        ([((-2, -30), (-14, -20), (-8, -1)), ((34, -32), (46, -22), (42, -1))], far),
        ([((8, -30), (-4, -14), (4, 2)), ((26, -30), (36, -14), (30, 2))], iron),
    ):
        for hip, knee, foot in legs:
            cast(p, _bar(p, hip, knee, 12), tones, (-1, -1))
            cast(p, _bar(p, knee, foot, 9), tones, (-1, -1))
            gear(p, *knee, 5.5, 7, tones, bore=0.4)
            claw = [(foot[0] + 6, foot[1] - 5), (foot[0] + 7, foot[1] + 2)]
            claw += [(foot[0] - 11, foot[1] + 2), (foot[0] - 5, foot[1] - 5)]
            cast(p, p.mask(claw, smooth=False), tones, (-1, -1))
    for a, b, wide in (((18, -56), (22, -82), 9), ((31, -54), (37, -73), 8)):
        cast(p, _bar(p, a, b, wide), iron, (-1, -1))
        cast(p, _bar(p, (b[0] - 5, b[1]), (b[0] + 5, b[1] + 1), 5), iron, (-1, -1))
    for spike in (-4, 6, 44):
        lean = 5 if spike < 40 else 14
        tip = [
            (spike - 4, -52),
            (spike + lean, -70 if spike < 40 else -60),
            (spike + 5, -48),
        ]
        cast(p, p.mask(tip, smooth=False), iron, (-1, -1))
    drum = [
        (-10, -52),
        (2, -60),
        (36, -58),
        (47, -48),
        (48, -34),
        (38, -25),
        (0, -24),
        (-10, -32),
    ]
    cast(p, p.mask(drum, smooth=False), iron, (-1, -1))
    for band in (4, 20, 36):
        p.stroke([(band, -59), (band + 3, -42), (band, -25)], TARNISH[1], (3, 3, 3))
        rivets(p, [(band + 1, -53), (band + 2, -34)], TARNISH, 1.5)
    # The skull hangs low and its throat is the firebox.
    skull = [
        (-8, -58),
        (-26, -62),
        (-42, -50),
        (-54, -32),
        (-50, -20),
        (-34, -14),
        (-14, -20),
    ]
    cast(p, p.mask([*skull, (-4, -36)], smooth=False), iron, (-1, -1))
    maw = [(-53, -31), (-27, -38), (-19, -31), (-21, -19), (-35, -14), (-51, -20)]
    fire = p.form(maw, "#d8431f", smooth=False, ink=1)
    p.form(
        [(-51, -25), (-20, -28), (-22, -18), (-48, -17)],
        "#ff8a2c",
        smooth=False,
        clip=fire,
    )
    p.form(
        [(-47, -20), (-22, -22), (-24, -14), (-42, -14)],
        "#ffe08a",
        smooth=False,
        clip=fire,
    )
    # Iron bars, set like teeth, hold the fire in.
    for bar in (-48, -41.5, -35, -28.5, -22):
        p.stroke(
            [(bar, -40), (bar + 1.5, -26), (bar + 1, -12)], iron[0], (3.4, 2.6, 3.4)
        )
    p.stroke([(-57, -30), (-40, -36), (-25, -41)], iron[1], (4, 5, 4))
    p.stroke([(-57, -31), (-40, -37.4), (-25, -42.4)], iron[2], (0.8, 1, 0.8))
    p.stroke([(-43, -43.4), (-32, -47)], "#ffe88a", (1, 2.4, 1))
    p.stroke([(-47, -46), (-36, -50), (-27, -51)], iron[0], (2, 4, 2))
    # Tusks jut from the jaw.
    for x1, tall in ((-52, 13), (-36, 11)):
        tusk = [(x1 + 3, -14), (x1 - 5, -17), (x1 - 7, -17 - tall)]
        p.stroke(tusk, INK, (7, 5.4, 1))
        p.stroke(tusk, bone[1], (4.4, 3.4, 0))
    # One great ram's horn curls round the jaw; the far one only shows its tip.
    p.stroke([(-26, -60), (-38, -74), (-54, -72)], INK, (11, 8, 1))
    p.stroke([(-26, -60), (-38, -74), (-54, -72)], bone[0], (8, 5.4, 0))
    curl = [
        (-16, -58),
        (-10, -74),
        (8, -72),
        (12, -52),
        (0, -36),
        (-16, -36),
        (-22, -44),
    ]
    p.stroke(curl, INK, (17, 14, 2))
    shape = p.stroke(curl, bone[1], (14, 11, 0))
    p.rim(shape, bone[0], -2, -2)
    p.rim(shape, bone[2], 1, 1)
    for x1, y1 in spline(curl, False)[6:50:6]:
        p.stroke([(x1 - 3, y1 - 5), (x1 + 2, y1 + 5)], bone[0], (1, 1.4, 1), shape)
    # Chains it has torn loose.
    for x1, long in ((-30, 9), (44, 14)):
        for link in range(0, long, 4):
            p.oval(x1 + link * 0.4, -13 + link, 1.6, 2, TARNISH[2])


def steam(im: Image.Image, x: float, y: float, tall: int, rng: Random) -> None:
    """Clean white exhaust from the Order's engines."""
    for i in range(tall // 3):
        t = i / (tall / 3)
        r = 1.5 + 4 * t + rng.uniform(-0.5, 1) * t
        a, b = x - 16 * t * t + 2 * sin(i / 1.7), y - i * 3
        for v in range(int(b - r), int(b + r) + 1):
            for u in range(int(a - r), int(a + r) + 1):
                if not (0 <= u < im.width and 0 <= v < im.height):
                    continue
                if hypot(u - a, v - b) <= r and (1 - t) * 20 > BAYER[v % 4][u % 4]:
                    tone = "#fff0d2" if u < a else "#c79aa4"
                    im.putpixel((u, v), (*rgb(tone), 255))


def cathedral(im: Image.Image, x: int, y: int) -> None:
    """The bastion: a clockwork cathedral with the Lightwell burning in its spire."""
    d = ImageDraw.Draw(im)
    for spread, tone in ((9, "#f7a56b"), (6, "#ffd79a"), (3, "#fffbe0")):
        for row in range(y - 72):
            half = spread * (0.5 + row / (y - 72) * 0.5)
            if tone == "#fffbe0" or (row + spread) % 2:
                d.line((x - half, row, x + half, row), tone)
    wall, shade, brass, glass = "#ecd9bf", "#7f6384", "#d99a45", "#63cbe8"
    p = Pen(im, x, y)
    # Flying buttresses step down from the nave.
    for side in (-1, 1):
        for reach, top in ((40, 26), (29, 38)):
            tone = wall if side < 0 else shade
            d.rectangle(
                [
                    *sorted((x + side * reach, x + side * (reach + 5)))[0:1],
                    y - top,
                    *sorted((x + side * reach, x + side * (reach + 5)))[1:],
                    y + 14,
                ],
                tone,
            )
            d.line(
                (x + side * (reach + 2), y - top, x + side * 14, y - top - 13), tone, 2
            )
            spike = x + side * (reach + 2)
            d.polygon(
                [(spike - 4, y - top), (spike, y - top - 14), (spike + 4, y - top)],
                brass,
            )
    for dx, tall, half in ((-17, 42, 5), (17, 42, 5), (0, 50, 8)):
        left, right = x + dx - half, x + dx + half
        d.rectangle((left, y - tall, right, y + 14), wall)
        d.rectangle((x + dx + 1, y - tall, right, y + 14), shade)
        for i in range(left, right, 4):
            d.rectangle(
                (i, y - tall - 2, i + 1, y - tall), wall if i < x + dx else shade
            )
        peak = y - tall - half * 3
        d.polygon(
            [(left - 1, y - tall), (x + dx, peak), (right + 1, y - tall)], "#8a4a34"
        )
        d.polygon([(left - 1, y - tall), (x + dx, peak), (x + dx, y - tall)], brass)
        d.line((x + dx, peak - 5, x + dx, peak), brass)
        d.rectangle((x + dx - 1, y - tall + 5, x + dx + 1, y - tall + 13), "#24375e")
        d.rectangle((x + dx - 1, y - tall + 5, x + dx, y - tall + 12), glass)
    d.rectangle((x - 24, y - 24, x + 24, y + 14), shade)
    d.rectangle((x - 24, y - 24, x + 4, y + 14), wall)
    d.line((x - 25, y - 24, x + 25, y - 24), brass, 2)
    # The great clock is also the rose window.
    gear(p, 0, -30, 13, 16, BRASS, bore=0.78)
    p.oval(0, -30, 9.6, 9.6, "#1f3f6e")
    for i in range(8):
        a = i * pi / 4
        p.oval(6 * cos(a), -30 + 6 * sin(a), 2, 2, glass if i % 2 else "#ffe29a")
    p.stroke([(0, -30), (0, -38)], "#fffbe0", (1, 1, 1))
    p.stroke([(0, -30), (5, -27)], "#fffbe0", (1, 1, 1))
    for i in (-17, 17):
        d.rectangle((x + i - 2, y - 14, x + i + 2, y + 2), "#24375e")
        d.rectangle((x + i - 1, y - 13, x + i, y + 2), glass)
    d.polygon(
        [(x - 6, y + 14), (x - 6, y - 4), (x, y - 11), (x + 6, y - 4), (x + 6, y + 14)],
        "#24183a",
    )
    d.polygon(
        [(x - 3, y + 14), (x - 3, y - 2), (x, y - 7), (x + 3, y - 2), (x + 3, y + 14)],
        "#ffe9a8",
    )


def dusk() -> Image.Image:
    """The field after the third assault: demons in retreat below a clockwork cathedral."""
    im = canvas(256, 150)
    rng = Random(3)
    sky = ["#1c1740", "#46285f", "#93405f", "#d9634c", "#f7a552", "#ffd98a"]
    gradient(im, sky, 0, 96)
    ellipse(im, 74, 84, 27, 27, "#ffcf7a")
    ellipse(im, 74, 84, 23, 23, "#fff3c4")
    d = ImageDraw.Draw(im)
    for x, y, w in [
        (24, 40, 40),
        (120, 30, 54),
        (92, 52, 34),
        (210, 44, 44),
        (30, 64, 26),
    ]:
        for row, share in ((0, 1.0), (1, 0.8), (2, 0.9), (3, 0.5)):
            half = w * share / 2
            tone = "#ff9e68" if row == 3 else "#6a3268"
            d.line((x - half + row * 2, y + row, x + half - row, y + row), tone)
    field(im, 92, ["#4a2a62", "#6a3868", "#f0a262"], rng)
    cathedral(im, 184, 84)
    for x, y, tall in ((139, 58, 44), (229, 58, 38)):
        steam(im, x, y, tall, rng)
    field(im, 103, ["#3a2154", "#542d5e", "#d9785a"], rng)
    field(im, 124, ["#120a22", "#231234", "#a8505a"], rng)
    smoke(im, 74, 58, 44, rng)
    war_engine(im, 56, 126, 0.86)
    for x, y, scale, step, arm in (
        (126, 126, 0.66, 1, "axe"),
        (162, 128, 0.74, 0, "spear"),
        (201, 127, 0.7, 2, "standard"),
    ):
        demon(im, x, y, scale, step, arm)
    # A torn banner of the Order still flies.
    d.line((236, 140, 236, 76), "#150f2b", 2)
    d.polygon([(236, 77), (208, 81), (216, 88), (207, 95), (236, 99)], "#2f7fa6")
    d.polygon([(236, 90), (212, 91), (207, 95), (236, 99)], "#1c4f7c")
    gear(Pen(im, 223, 88), 0, 0, 5, 8, BRASS, bore=0.5)
    return im


def shafts() -> Image.Image:
    """Hard light through battle smoke, with the bastion's engines in silhouette."""
    im = canvas(264, 166)
    gradient(im, ["#1c1230", "#3c1c3a", "#7c3040", "#c85c3c", "#f0a04c"], 0, 176)
    d = ImageDraw.Draw(im)
    for left, wide, tone in (
        (-30, 26, "#a8483e"),
        (30, 14, "#c2603e"),
        (78, 34, "#a8483e"),
        (150, 18, "#c2603e"),
    ):
        d.polygon(
            [
                (left + 90, 0),
                (left + 90 + wide // 2, 0),
                (left + wide * 2, 176),
                (left, 176),
            ],
            tone,
        )
    p = Pen(im, 0, 0)
    dim: Tones = ("#35162e", "#4d2036", "#a24a3c")
    gear(p, 214, 40, 40, 16, dim, bore=0.7)
    for i in range(3):
        a = i * pi / 3 + 0.2
        ends = [
            (214 - 30 * cos(a), 40 - 30 * sin(a)),
            (214 + 30 * cos(a), 40 + 30 * sin(a)),
        ]
        p.stroke(ends, dim[1], (5, 5, 5))
    gear(p, 40, 30, 22, 10, dim, bore=0.5)
    for x, top in ((250, 92), (230, 112), (8, 118), (24, 134)):
        d.rectangle((x - 5, top, x + 5, 176), dim[1])
        d.polygon([(x - 7, top), (x, top - 24), (x + 7, top)], dim[1])
        d.line((x - 5, top, x - 5, 176), dim[2])
    rng = Random(8)
    for _ in range(60):
        x, y = rng.randrange(264), rng.randrange(166)
        d.line(
            (x, y, x + rng.randrange(3), y),
            rng.choice(["#ffd98a", "#c2603e", "#2a1838"]),
        )
    return im


def dread() -> Image.Image:
    """The colour drains out: a cold field behind a frightened face."""
    im = canvas(330, 156)
    gradient(im, ["#090b24", "#152048", "#24466c", "#152048", "#090b24"], 0, 156)
    return im


def horde(
    im: Image.Image, base: int, size: int, tone: str, rng: Random, gap: int
) -> None:
    """A rank of horned soldiers, parted in the middle, with only their eyes lit."""
    d = ImageDraw.Draw(im)
    middle = im.width // 2
    x = -4
    while x < im.width + 6:
        s = size + rng.randrange(-1, 2)
        away = abs(x - middle)
        if away > gap:
            y = base - round((away - gap) * 0.10) + rng.randrange(-2, 3)
            h = max(2, round(s * 0.62))
            d.polygon(
                [
                    (x - h, y - h),
                    (x, y - s),
                    (x + h, y - h),
                    (x + h, y + 2),
                    (x, y + s),
                    (x - h, y + 2),
                ],
                tone,
            )
            d.polygon(
                [
                    (x - s * 2, im.height),
                    (x - s * 2, y + s),
                    (x, y + s // 2),
                    (x + s * 2, y + s),
                    (x + s * 2, im.height),
                ],
                tone,
            )
            for side in (-1, 1):
                # Horns sweep out, then hook back in.
                horned = [
                    (x + side * h, y - h),
                    (x + side * s * 1.7, y - s),
                    (x + side * s * 1.9, y - s * 1.9),
                ]
                pen = Pen(im, 0, 0)
                pen.stroke(
                    [*horned, (x + side * s * 1.2, y - s * 2.6)],
                    tone,
                    (s * 0.5, s * 0.42, 0),
                )
                eye = x + side * max(1, h // 3)
                d.line((eye, y, eye + side * (s // 6), y - s // 6), "#ff9a3c")
            if rng.random() < 0.35:
                top = y - s * 4 - rng.randrange(6)
                d.line((x + s, y, x + s + 2, top), tone)
                d.polygon(
                    [(x + s - 1, top), (x + s + 2, top - 7), (x + s + 5, top)], tone
                )
        x += s * 3 + rng.randrange(1, 5)


def tower_engine(im: Image.Image, x: int, y: int, tall: int, tone: str) -> None:
    """A walking furnace as high as a wall, seen through the smoke."""
    d = ImageDraw.Draw(im)
    d.polygon([(x - 14, y), (x - 11, y - tall), (x + 11, y - tall), (x + 14, y)], tone)
    for i in range(-11, 12, 6):
        d.polygon(
            [(x + i, y - tall), (x + i + 2, y - tall - 7), (x + i + 4, y - tall)], tone
        )
    for dx, up in ((-6, 16), (6, 22)):
        d.rectangle((x + dx - 2, y - tall - up, x + dx + 2, y - tall), tone)
    for row, wide in ((y - tall + 9, 6), (y - tall + 24, 4)):
        d.rectangle((x - wide, row, x + wide, row + 5), "#ff8f45")
        for bar in range(x - wide + 2, x + wide, 3):
            d.line((bar, row, bar, row + 5), tone)


def ridge() -> Image.Image:
    """The army makes room under a sun the colour of a wound."""
    im = canvas(256, 210)
    rng = Random(19)
    sky = ["#0e0720", "#260d33", "#541438", "#962438", "#d64a34", "#ff8f45"]
    gradient(im, sky, 0, 172)
    for radius, tone in (
        (77, "#d64a34"),
        (73, "#ff8f45"),
        (66, "#ffc266"),
        (56, "#ffe7a0"),
    ):
        ellipse(im, 128, 96, radius, radius, tone)
    d = ImageDraw.Draw(im)
    for x, y, w in [
        (70, 60, 96),
        (196, 74, 90),
        (110, 138, 120),
        (30, 100, 70),
        (226, 116, 70),
    ]:
        for row, share in ((0, 0.7), (1, 1.0), (2, 0.85), (3, 0.5)):
            half = w * share / 2
            d.line(
                (x - half, y + row, x + half, y + row),
                "#7a1f3e" if row < 3 else "#c23f3c",
            )
    for x, tall in ((26, 70), (230, 78)):
        smoke(im, x - 6, 172 - tall - 14, 60, rng)
        tower_engine(im, x, 174, tall, "#3a1028")
    field(im, 168, ["#2a0b26", "#42122f", "#962438"], rng)
    horde(im, 166, 4, "#4a142f", rng, 34)
    horde(im, 180, 6, "#290a24", rng, 46)
    field(im, 188, ["#160720", "#220a26", "#4a142f"], rng)
    d.polygon(
        [(72, 210), (100, 180), (118, 174), (142, 174), (160, 181), (188, 210)],
        "#160720",
    )
    d.line((100, 180, 118, 174, 142, 174, 160, 181), "#ff6a3c")
    horde(im, 200, 9, "#0f0518", rng, 62)
    return im


def void() -> Image.Image:
    """Furnace light on smoke and dead gears, for the commander's close-up."""
    im = canvas(256, 256)
    gradient(im, ["#08060f", "#150b20", "#2c1028", "#4c142a", "#7a2428"], 0, 256)
    p = Pen(im, 0, 0)
    dim: Tones = ("#12081a", "#211026", "#4c1a2c")
    gear(p, 28, 52, 46, 16, dim, bore=0.72)
    gear(p, 236, 188, 44, 14, dim, bore=0.7)
    for radius, tone in ((116, "#4c142a"), (92, "#8f2a30"), (66, "#cf5230")):
        glow(im, 128, 96, radius, tone)
    d = ImageDraw.Draw(im)
    rng = Random(27)
    for _ in range(70):
        x, y = rng.randrange(256), rng.randrange(256)
        size = rng.choice([0, 0, 1, 1, 2])
        d.rectangle(
            (x, y, x + size, y + size), rng.choice(["#ffb04a", "#ff7a3a", "#ffe88a"])
        )
    return im


# Effects, each a column of frames drawn in white so a scene can tint them.

FRAMES = 3


def wedge(im: Image.Image, corners: Sequence[tuple[int, int]]) -> None:
    """A thin white triangle in whole-number arithmetic, so every machine draws the same one."""
    sides = list(zip(corners, [*corners[1:], corners[0]], strict=True))
    for down in (False, True):  # Rows, then columns, so a flat wedge has no gaps
        along, across = (im.width, im.height) if down else (im.height, im.width)
        for line in range(along):
            cuts = []
            for start, end in sides:
                (u0, v0), (u1, v1) = (start, end) if down else (start[::-1], end[::-1])
                if u0 > u1:
                    u0, v0, u1, v1 = u1, v1, u0, v0
                if u0 < u1 and u0 <= line <= u1:
                    run = u1 - u0
                    cuts.append(
                        (2 * ((line - u0) * (v1 - v0) + v0 * run) + run) // (2 * run)
                    )
            if cuts:
                for spot in range(max(min(cuts), 0), min(max(cuts), across - 1) + 1):
                    im.putpixel(
                        (line, spot) if down else (spot, line), (255, 255, 255, 255)
                    )


def focus_lines() -> None:
    """Lines that rush in on a face from every edge."""
    w, h = 256, 192
    im = canvas(w, h * FRAMES)
    for frame in range(FRAMES):
        rng = Random(50 + frame)
        part = canvas(w, h)
        for i in range(86):
            a = (i + rng.random() * 0.9) / 86 * 2 * pi
            near = rng.uniform(0.78, 1.12)
            tip = (w / 2 + cos(a) * w * 0.44 * near, h / 2 + sin(a) * h * 0.46 * near)
            wide = rng.uniform(0.004, 0.018)
            edge = [
                (w / 2 + cos(a + s) * 220, h / 2 + sin(a + s) * 220)
                for s in (-wide, wide)
            ]
            wedge(part, [(round(x), round(y)) for x, y in [tip, *edge]])
        im.paste(part, (0, h * frame))
    im.save(OUT + "focus_lines.png")


def speed_lines() -> None:
    """Level streaks above and below that leave the middle clear and repeat sideways."""
    w, h = 320, 100
    im = canvas(w, h * FRAMES)
    for frame in range(FRAMES):
        rng = Random(70 + frame)
        part = canvas(w, h)
        d = ImageDraw.Draw(part)
        for _ in range(38):
            y = min(round(abs(rng.gauss(0, 1)) * 13), h // 3)
            y = y + 1 if rng.random() < 0.5 else h - 3 - y
            x, long = rng.randrange(w), rng.randrange(50, 200)
            for wrap in (0, -w):
                d.line((x + wrap, y, x + wrap + long, y), "#ffffff")
                if long > 120:
                    thick = (
                        x + wrap + long // 5,
                        y + 1,
                        x + wrap + long * 4 // 5,
                        y + 1,
                    )
                    d.line(thick, "#ffffff")
        im.paste(part, (0, h * frame))
    im.save(OUT + "speed_lines.png")


GLYPHS = {
    "D": "####. ##.## ##.## ##.## ##.## ##.## ####.",
    "O": ".###. ##.## ##.## ##.## ##.## ##.## .###.",
    "M": "##...## ###.### ####### ##.#.## ##...## ##...## ##...##",
}


def sound_word(name: str, text: str, tones: tuple[str, str], grow: float) -> None:
    """Hand-cut lettering for a sound, leaning and growing as it gets louder."""
    im = canvas(200, 84)
    x = 8.0
    for i, letter in enumerate(text):
        size = 3.4 + grow * i
        rows = GLYPHS[letter].split()
        foot = 72 - i * 2
        cells = []
        for r, row in enumerate(rows):
            for c, cell in enumerate(row):
                if cell != "#":
                    continue
                left = x + c * size + (6 - r) * size * 0.28
                top = foot - (7 - r) * size
                cells.append(
                    [
                        (left, top),
                        (left + size, top),
                        (left + size * 0.72, top + size),
                        (left - size * 0.28, top + size),
                    ]
                )
        p = Pen(im, 0, 0)
        for color, dx, dy, ink in ((INK, 3, 3, 2), (tones[0], 0, 0, 2)):
            for cell in cells:
                p.form(
                    [(a + dx, b + dy) for a, b in cell], color, smooth=False, ink=ink
                )
        for cell in cells:
            p.form(cell, tones[0], smooth=False)
        for cell in cells:
            if cell[0][1] < foot - 3.6 * size:
                p.form(cell, tones[1], smooth=False)
        x += (len(rows[0]) + 0.7) * size
    box = im.getbbox()
    assert box
    im.crop(box).save(OUT + name + ".png")


def pose(name: str, im: Image.Image) -> None:
    im.save(OUT + name + ".png")


def stack(name: str, frames: Sequence[Image.Image]) -> None:
    """Save frames in one column."""
    width, height = frames[0].size
    im = canvas(width, height * len(frames))
    for i, frame in enumerate(frames):
        im.paste(frame, (0, height * i))
    im.save(OUT + name + ".png")


def change(before: Image.Image, after: Image.Image) -> Image.Image:
    """Only the pixels of `after` that differ, to lay over `before`."""
    made = canvas(*before.size)
    differs = ImageChops.difference(before.convert("RGB"), after.convert("RGB"))
    red, green, blue = differs.split()
    mask = merged([red, green, blue]).point(lambda value: 255 if value else 0)
    made.paste(after, (0, 0), mask)
    return made


def scout(
    size: tuple[int, int], draw: Sequence[float], mood: str, shut: bool
) -> Image.Image:
    """Wren at (x, y, scale, tilt) from `draw`. Dread is lit cold."""
    im = canvas(*size)
    wren(Pen(im, *draw), mood, shut)
    if mood == "dread":
        alpha = im.getchannel("A")
        im = Image.blend(im, flatten(im, "#2a4a9a"), 0.16)
        im.putalpha(alpha)
    return im


def commander(shut: bool = False, heat: int = 0) -> Image.Image:
    im = canvas(256, 256)
    vesper(Pen(im, 128, 106, 0.95), shut, heat)
    return im


if __name__ == "__main__":
    pose("bg_dusk", dusk())
    pose("bg_shafts", shafts())
    pose("bg_dread", dread())
    pose("bg_ridge", ridge())
    pose("bg_void", void())
    for mood, size, draw in (
        ("relief", (264, 166), (132, 88, 0.72, 4)),
        ("dread", (330, 156), (158, 72, 2.1, 3)),
    ):
        awake = scout(size, draw, mood, False)
        pose("wren_" + mood, awake)
        pose(f"wren_{mood}_blink", change(awake, scout(size, draw, mood, True)))
    turning = []
    for i in range(4):
        ring = canvas(264, 166)
        gear(Pen(ring, 134, 72, 0.72, 4), 0, 0, 60, 20, BRASS, turn=i / 4, bore=0.84)
        turning.append(ring)
    stack("wren_halo", turning)
    close = commander()
    pose("vesper_close", close)
    pose("vesper_blink", change(close, commander(True)))
    hotter = [change(close, commander(False, heat)) for heat in (0, 1, 2, 1)]
    stack("vesper_heat", hotter)
    # The halo has jammed: it strains forward a little and slips back.
    jammed = []
    for turn in (0.0, 0.12):
        ring = canvas(256, 256)
        gear(
            Pen(ring, 128, 88, 0.95),
            0,
            0,
            86,
            18,
            TARNISH,
            turn=turn,
            bore=0.82,
            gap=(292, 336),
        )
        for angle, away, r in ((302, 1.12, 6), (318, 0.98, 5), (328, 1.24, 4)):
            a = radians(angle)
            gear(
                Pen(ring, 128, 88, 0.95),
                cos(a) * 86 * away,
                sin(a) * 86 * away,
                r,
                5,
                TARNISH,
                bore=0.2,
            )
        jammed.append(ring)
    stack("vesper_halo", jammed)
    stand = vesper_stand()
    pose("vesper_stand", stand)
    stack(
        "vesper_stand_heat",
        [change(stand, vesper_stand(heat)) for heat in (0, 1, 2, 1)],
    )
    focus_lines()
    speed_lines()
    sound_word("sfx_doom", "DOOM", ("#ff5a3a", "#ffc266"), 0.7)

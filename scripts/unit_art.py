"""Draw every defense, enemy and castle, with their idle and walk cycles.

Run from repo root. One art pixel is two screen pixels in battle, the same as the ground.
Each unit is drawn from shaded shapes, then outlined, for each of its four frames. The
first frame is also saved alone for menus and the death animations.
"""

from collections.abc import Callable
from math import atan2, cos, pi, sin, tau

from PIL import Image, ImageDraw

OUT = "assets/pixel/"
INK = "#1a1636"
FRAMES = 4
CELL = 32
RGB = tuple[int, int, int]

STONE, GOLD, WOOD, STEEL = "#8d8ca6", "#f2b84a", "#94603f", "#9aa9c4"
BONE, CREAM, EYE = "#e8dcc0", "#fff4d6", "#ffe45c"


def rgb(color: str) -> RGB:
    red, green, blue = bytes.fromhex(color[1:7])
    return red, green, blue


def mix(color: str, other: str, share: float) -> str:
    pairs = zip(rgb(color), rgb(other), strict=True)
    return "#" + "".join(f"{round(a + (b - a) * share):02x}" for a, b in pairs)


def dark(color: str) -> str:
    return mix(color, "#241a52", 0.45)


def light(color: str) -> str:
    return mix(color, "#fff6c8", 0.45)


class Pen:
    """A small canvas whose shapes are lit from the upper left."""

    def __init__(self, side: int) -> None:
        self.im = Image.new("RGBA", (side, side))
        self.d = ImageDraw.Draw(self.im)

    def ball(self, x: float, y: float, rx: float, ry: float, color: str) -> None:
        self.d.ellipse((x - rx, y - ry, x + rx, y + ry), dark(color))
        if min(rx, ry) >= 1.5:
            self.d.ellipse((x - rx, y - ry, x + rx - 1, y + ry - 1.3), color)
        if min(rx, ry) >= 2.5:
            self.d.ellipse(
                (x - rx + 1, y - ry + 0.6, x + rx * 0.1, y - ry * 0.15), light(color)
            )

    def box(self, x: int, y: int, w: int, h: int, color: str) -> None:
        self.d.rectangle((x, y, x + w - 1, y + h - 1), color)
        self.d.line((x + w - 1, y, x + w - 1, y + h - 1), dark(color))
        if h > 2:
            self.d.line((x, y + h - 1, x + w - 1, y + h - 1), dark(color))
        self.d.line((x, y, x + w - 2, y), light(color))

    def line(
        self, points: list[tuple[float, float]], color: str, width: int = 1
    ) -> None:
        self.d.line([(round(x), round(y)) for x, y in points], color, width)

    def poly(self, points: list[tuple[float, float]], color: str) -> None:
        self.d.polygon([(round(x), round(y)) for x, y in points], color)

    def dot(self, x: float, y: float, color: str, w: int = 1, h: int = 1) -> None:
        x, y = round(x), round(y)
        self.d.rectangle((x, y, x + w - 1, y + h - 1), color)

    def eyes(self, x: int, y: int, gap: int, color: str = EYE) -> None:
        """Two bright eyes with a dark brow, two pixels tall."""
        for at in (x - gap, x + gap):
            self.dot(at, y - 1, INK)
            self.dot(at, y, color, 1, 2)

    def spark(self, x: float, y: float, color: str) -> None:
        self.dot(x - 1, y, color, 3)
        self.dot(x, y - 1, color, 1, 3)
        self.dot(x, y, "#ffffff")

    def outlined(self) -> Image.Image:
        """Ink every clear pixel that touches the art. Glows (part clear) get no ink."""
        source = self.im.copy()
        side = source.width

        def solid(x: int, y: int) -> bool:
            if not (0 <= x < side and 0 <= y < side):
                return False
            pixel = source.getpixel((x, y))
            assert isinstance(pixel, tuple)
            return pixel[3] > 200

        for x in range(side):
            for y in range(side):
                around = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
                if not solid(x, y) and any(solid(a, b) for a, b in around):
                    self.im.putpixel((x, y), (*rgb(INK), 255))
        return self.im


Drawing = Callable[[Pen, int], None]


# Defenses: 32 x 32, standing on the canvas's bottom edge.


def base(p: Pen, stone: str = STONE, trim: str = GOLD) -> None:
    """The round stone keep every tower stands on."""
    p.box(5, 25, 22, 5, stone)
    p.box(7, 16, 18, 10, stone)
    for x, y, w in [(8, 19, 4), (15, 18, 5), (11, 22, 5), (19, 22, 4)]:
        p.d.line((x, y, x + w, y), dark(stone))
    p.box(6, 14, 20, 3, light(stone))
    p.d.line((6, 27, 25, 27), dark(stone))
    p.box(14, 21, 4, 5, INK)
    p.dot(14, 20, trim, 4)
    p.d.line((20, 16, 24, 24), mix(stone, INK, 0.3))


def flag(p: Pen, x: int, y: int, i: int, color: str, w: int = 6, h: int = 4) -> None:
    """Cloth that ripples to the right of a pole."""
    for step in range(w):
        dip = round(sin(i * pi / 2 - step * 1.1) * 0.9 * min(1, step / 2))
        tone = color if step % 3 else light(color)
        p.d.line((x + step, y + dip, x + step, y + dip + h - 1), tone)


def archer(p: Pen, i: int) -> None:
    base(p)
    p.box(9, 11, 14, 5, WOOD)
    p.box(14, 12, 4, 3, INK)
    p.dot(15, 13, EYE, 2)
    p.poly([(5, 11), (16, 3), (27, 11)], "#c9444f")
    p.poly([(5, 11), (16, 3), (13, 11)], "#ee7a5c")
    p.line([(16, 4), (22, 11)], "#8c2c4c")
    p.line([(10, 8), (9, 11)], "#c9444f")
    p.d.line((5, 11, 26, 11), "#7a2645")
    p.d.line((16, 1, 16, 3), GOLD)
    flag(p, 17, 1, i, GOLD, 5, 2)


def cannon(p: Pen, i: int) -> None:
    base(p, "#7b7f99")
    p.ball(13, 11, 7, 6, "#4c5878")
    p.line([(14, 10), (25, 4)], "#2f3654", 7)
    p.line([(13, 8), (24, 2)], "#4c5878", 4)
    p.line([(13, 6), (22, 1)], "#7f8fb3")
    p.line([(23, 1), (27, 8)], GOLD, 2)
    p.ball(12, 12, 2.5, 2.5, GOLD)
    # The fuse smoulders between shots.
    p.line([(7, 7), (6, 4)], WOOD)
    p.dot(6 - i % 2, 3 - (i == 2), "#ff7a3c" if i % 2 else EYE)
    p.dot(4 + i % 3, 1, "#c8bfd4b0" if i > 1 else "#ffd98a")


def frost(p: Pen, i: int) -> None:
    base(p, "#8399bb", "#8ef0ff")
    lift = [0, 1, 1, 0][i]
    for x, h, w in [(9, 6, 2), (23, 7, 2)]:
        p.poly([(x - w, 14), (x, 14 - h), (x + w, 14)], "#4fb4dd")
        p.line([(x - 1, 13), (x, 14 - h)], "#c9fbff")
    y = 7 - lift
    p.poly([(16, y - 7), (21, y), (16, y + 6), (11, y)], "#4fb4dd")
    p.poly([(16, y - 7), (16, y + 6), (11, y)], "#8ee7f7")
    p.poly([(16, y - 6), (17, y - 1), (14, y)], "#f0ffff")
    p.line([(16, y + 5), (20, y)], "#3480b8")
    p.dot(26 - i, 4 + i, "#e6ffff")
    p.dot(5 + i, 10 - i * 2, "#a5f1ff")


def flame(p: Pen, i: int) -> None:
    base(p, "#8b7f92", "#ff8a3d")
    p.box(8, 11, 16, 4, GOLD)
    p.box(10, 14, 12, 2, dark(GOLD))
    lean = [0, 1, 0, -1][i]
    tall = [0, 1, 2, 1][i]
    p.poly(
        [
            (9, 10),
            (10, 5),
            (12, 7),
            (15 + lean, 0 - tall + 2),
            (19, 5),
            (21, 3 + tall),
            (23, 10),
        ],
        "#e8432f",
    )
    p.poly([(11, 10), (13, 6), (16 + lean, 4 - tall), (19, 8), (21, 10)], "#ff8a3d")
    p.poly([(13, 10), (16 + lean, 6), (18, 10)], "#ffe27a")
    p.dot(15, 9, "#fffbe0", 2)
    p.dot(8 + i * 4, 4 - i % 2 * 2, "#ffb25c")


def lightning(p: Pen, i: int) -> None:
    base(p, "#857fae", "#c99bff")
    p.box(14, 9, 4, 6, GOLD)
    for y in (13, 10):
        p.d.line((12, y, 19, y), dark(GOLD))
    for x in (8, 23):
        p.box(x, 9, 2, 6, "#6b5a9c")
        p.dot(x, 7, "#e7c6ff", 2, 2)
    p.ball(16, 4.5, 4 + i % 2 * 0.6, 4 + i % 2 * 0.6, "#a478f0")
    p.dot(14, 2, "#ffffff", 2, 2)
    for x, y in [[(9, 6), (11, 5)], [(23, 6), (20, 4)], [], [(10, 7), (22, 5)]][i]:
        p.dot(x, y, "#fff7b0", 2)
        p.dot(x + 1, y - 1, "#fff7b0")


def support(p: Pen, i: int) -> None:
    base(p, "#8f97a8", "#6ff0cf")
    p.box(9, 12, 14, 3, WOOD)
    p.d.rectangle((9, 0, 10, 13), GOLD)
    p.dot(8, 0, EYE, 4, 2)
    for step in range(14):
        dip = round(sin(i * pi / 2 - step * 0.55) * min(1.3, step / 5))
        x = 11 + step
        low = 10 if step < 11 else 13 - (step - 10) * 2
        tone = "#35b39a" if (step + i * 3) % 7 else "#6fe0bd"
        p.d.line((x, 2 + dip, x, max(3, low) + dip), tone)
        p.dot(x, 2 + dip, "#a8ffe2")
    p.dot(15, 5, CREAM, 5, 2)
    p.dot(17, 3, CREAM, 1, 6)


def wall(p: Pen, i: int) -> None:
    for x in (3, 12, 21):
        p.box(x, 7, 8, 6, "#a6a2b8")
    p.box(3, 12, 26, 17, STONE)
    for row, y in enumerate((16, 21, 26)):
        p.d.line((3, y, 28, y), dark(STONE))
        for x in range(6 + row % 2 * 4, 28, 8):
            p.d.line((x, y - 4, x, y), dark(STONE))
            p.dot(x + 1, y - 4, light(STONE), 2)
    for x, y in [(4, 27), (6, 28), (25, 27), (24, 28), (27, 25), (4, 13)]:
        p.dot(x, y, "#6da05a", 2)
    p.dot(15, 18, ["#58c9b4", "#6fe8cc", "#a8ffe8", "#6fe8cc"][i], 2, 4)
    p.dot(14, 19, ["#58c9b4", "#6fe8cc", "#a8ffe8", "#6fe8cc"][i], 4, 2)


# Enemies: 24 x 24, or 32 x 32 for bosses. The body bobs on frames 1 and 3.


def step(i: int) -> tuple[int, int, int]:
    """The body's bob and how far the left and right feet are lifted."""
    return [0, 1, 0, 1][i], [0, 2, 0, 0][i], [0, 0, 0, 2][i]


def feet(p: Pen, i: int, color: str, gap: int = 3, y: int = 20) -> None:
    _, left, right = step(i)
    p.box(12 - gap - 2, y - left, 4, 3, color)
    p.box(12 + gap - 1, y - right, 4, 3, color)


def horn(p: Pen, x: int, y: int, reach: int, color: str = BONE) -> None:
    p.line([(x, y), (x + reach, y - 2), (x + reach, y - 4)], color)
    p.dot(x, y, dark(color))


def grunt(p: Pen, i: int) -> None:
    """A horned raider with a club over one shoulder."""
    bob, _, _ = step(i)
    y = bob
    feet(p, i, "#6d3350")
    p.line([(19, 17 + y), (21, 9 + y)], WOOD, 2)
    p.ball(21, 7 + y, 2, 3, WOOD)
    p.ball(12, 16 + y, 5.5, 4.5, "#d9534f")
    p.box(8, 17 + y, 9, 2, WOOD)
    p.dot(12, 17 + y, EYE)
    p.ball(12, 9 + y, 6.5, 5, "#d9534f")
    horn(p, 7, 5 + y, -2)
    horn(p, 17, 5 + y, 2)
    p.eyes(12, 8 + y, 3)
    p.d.line((9, 12 + y, 15, 12 + y), INK)
    p.dot(9, 11 + y, CREAM)
    p.dot(15, 11 + y, CREAM)


def runner(p: Pen, i: int) -> None:
    """A long-eared fox beast at full stretch, seen from the side."""
    reach = [3, 0, -3, 0][i]
    y = [0, -1, 0, 1][i]
    for x, sign in [(7, 1), (15, -1)]:
        p.line([(x, 15 + y), (x - reach * sign, 21)], "#a03a3c", 2)
        p.line([(x + 2, 15 + y), (x + 2 + reach * sign, 21)], "#6d2a44", 2)
    p.line([(5, 13 + y), (1, 9 + y + i % 2)], "#ef7b45", 3)
    p.dot(1, 8 + y + i % 2, CREAM, 2, 2)
    p.ball(11, 14 + y, 7, 3.5, "#ef7b45")
    p.ball(17, 10 + y, 4, 3.6, "#ef7b45")
    p.poly([(14, 8 + y), (11, 2 + y), (17, 6 + y)], "#ef7b45")
    p.poly([(17, 7 + y), (16, 1 + y), (20, 6 + y)], "#ffae6b")
    p.dot(20, 11 + y, CREAM, 3, 2)
    p.dot(22, 10 + y, INK)
    p.dot(18, 9 + y, EYE, 2)


def tank(p: Pen, i: int) -> None:
    """Plate from crown to toe behind a great pavise of shoulders."""
    bob, _, _ = step(i)
    y = bob
    feet(p, i, "#5c6684", 4, 20)
    p.box(5, 11 + y, 14, 9, STEEL)
    p.d.line((12, 12 + y, 12, 19 + y), dark(STEEL))
    p.box(5, 17 + y, 14, 2, GOLD)
    p.ball(4.5, 12 + y, 3.5, 3.5, "#7485a8")
    p.ball(19.5, 12 + y, 3.5, 3.5, "#7485a8")
    p.box(7, 3 + y, 10, 9, "#b4c2da")
    p.dot(8, 7 + y, INK, 8, 2)
    p.dot(9, 7 + y, "#ff6f61", 2)
    p.dot(13, 7 + y, "#ff6f61", 2)
    p.line([(12, 3 + y), (12, 0 + y)], "#d9534f", 2)
    p.dot(10, 1 + y, "#d9534f", 2)


def flyer(p: Pen, i: int) -> None:
    """A moth of the high sky. Its wings beat through the whole cycle."""
    up = [5, 1, -4, 1][i]
    y = [1, 0, -1, 0][i]
    for s in (-1, 1):
        p.poly(
            [
                (12 + s * 2, 11 + y),
                (12 + s * 7, 9 - up + y),
                (12 + s * 11, 8 - up + y),
                (12 + s * 9, 13 + y - up // 3),
                (12 + s * 4, 15 + y),
            ],
            "#6fb9ef",
        )
        p.line([(12 + s * 3, 11 + y), (12 + s * 9, 9 - up + y)], "#d5f6ff")
        p.dot(12 + s * 7 - (s < 0), 11 + y - up // 2, "#fff0a8", 2, 2)
        p.line([(12 + s, 6 + y), (12 + s * 3, 3 + y)], "#3f6fb8")
    p.ball(12, 14 + y, 2.5, 5, "#4b86cf")
    p.d.line((10, 15 + y, 14, 15 + y), CREAM)
    p.d.line((11, 17 + y, 13, 17 + y), CREAM)
    p.ball(12, 8 + y, 3.4, 3, "#8fd4ff")
    p.eyes(12, 8 + y, 2, INK)


def swarm(p: Pen, i: int) -> None:
    """A skittering beetle, small enough to come in dozens."""
    for k, x in enumerate((7, 11, 15)):
        lift = (i + k) % 2
        p.line([(x, 17), (x - 3 + lift, 20)], "#5b2c48")
        p.line([(x + 2, 17), (x + 4 - lift, 20)], "#5b2c48")
    p.ball(12, 15, 5.5, 4, "#e58a3a")
    p.line([(12, 11), (12, 18)], dark("#e58a3a"))
    p.dot(9, 14, CREAM, 2, 2)
    p.dot(14, 14, CREAM, 2, 2)
    p.ball(12, 10.5, 3, 2.2, "#8a3b4f")
    p.eyes(12, 10, 1)
    p.line([(10, 8), (8, 6 + i % 2)], "#5b2c48")
    p.line([(14, 8), (16, 7 - i % 2)], "#5b2c48")


def stealth(p: Pen, i: int) -> None:
    """A cloak with nothing in it but eyes. The hem trails like smoke."""
    y = [0, -1, 0, 1][i]
    color = "#7257b5"
    p.poly([(12, 1 + y), (18, 7 + y), (20, 18), (4, 18), (6, 7 + y)], color)
    p.poly([(12, 1 + y), (8, 7 + y), (5, 18), (10, 18)], light(color))
    for k in range(5):
        x = 4 + k * 3 + round(sin(i * pi / 2 + k))
        p.line([(x + 1, 18), (x + 1, 20 + (k + i) % 3)], color, 2)
    p.ball(12, 8 + y, 4, 4, "#1d1538")
    p.d.ellipse((8, 4 + y, 16, 12 + y), "#1d1538")
    p.dot(9, 7 + y, "#9df6ff", 2)
    p.dot(13, 7 + y, "#9df6ff", 2)
    p.line([(18, 13 + y), (22, 9 + y)], "#dfe9ff")


def breaker(p: Pen, i: int) -> None:
    """A brute whose maul is bigger than its head."""
    bob, _, _ = step(i)
    y = bob
    feet(p, i, "#7a3a34", 3, 20)
    p.line([(18, 18 + y), (20, 5 + y)], WOOD, 2)
    p.box(16, 1 + y, 8, 6, "#5d678a")
    p.dot(16, 3 + y, GOLD, 8)
    p.ball(11, 14 + y, 6.5, 5.5, "#f08335")
    p.line([(7, 11 + y), (15, 18 + y)], "#6d3350", 2)
    p.ball(10, 7 + y, 4.5, 3.8, "#f08335")
    p.dot(6, 3 + y, "#5d678a", 9, 3)
    p.dot(7, 3 + y, light("#5d678a"), 5)
    p.eyes(10, 8 + y, 2)
    p.dot(8, 10 + y, CREAM)
    p.dot(12, 10 + y, CREAM)
    p.ball(18, 14 + y, 2, 2, "#f08335")


def siege_golem(p: Pen, i: int) -> None:
    """Stacked river boulders with moss in the joints."""
    bob, left, right = step(i)
    y, rock = bob, "#a5795a"
    p.box(5, 19 - left, 5, 4, dark(rock))
    p.box(14, 19 - right, 5, 4, dark(rock))
    p.ball(12, 13 + y, 7.5, 5.5, rock)
    p.ball(3.5, 14 + y + left / 2, 2.8, 4, rock)
    p.ball(20.5, 14 + y + right / 2, 2.8, 4, rock)
    p.ball(12, 5 + y, 5, 3.8, rock)
    p.d.line((8, 2 + y, 15, 2 + y), "#7db35b")
    p.dot(7, 9 + y, "#7db35b", 4, 2)
    p.dot(16, 10 + y, "#5b8f4f", 3)
    p.dot(9, 5 + y, "#63f2d0", 2, 2)
    p.dot(13, 5 + y, "#63f2d0", 2, 2)
    p.line([(10, 13 + y), (13, 15 + y), (12, 17 + y)], "#63f2d0")


def battering_ram(p: Pen, i: int) -> None:
    """A log on wheels with an iron ram's head."""
    y = i % 2
    p.poly([(2, 10 + y), (9, 3 + y), (16, 10 + y)], "#a3483f")
    p.line([(2, 10 + y), (9, 3 + y)], "#e07a55")
    p.box(2, 11 + y, 16, 5, WOOD)
    p.d.line((3, 13 + y, 16, 13 + y), dark(WOOD))
    p.ball(19.5, 13 + y, 3.4, 3.4, STEEL)
    p.line([(18, 9 + y), (21, 8 + y), (23, 10 + y)], GOLD)
    p.dot(20, 12 + y, "#ff6f61", 2)
    for x in (6, 14):
        p.ball(x, 19, 3.4, 3.4, "#7b5a4a")
        turn = i * pi / 8
        for k in range(2):
            a = turn + k * pi / 2
            reach = (2.2 * cos(a), 2.2 * sin(a))
            p.line([(x - reach[0], 19 - reach[1]), (x + reach[0], 19 + reach[1])], BONE)
        p.dot(x, 19, GOLD)


def healer(p: Pen, i: int) -> None:
    """A leaf-robed herbalist whose staff glows as it steps."""
    bob, _, _ = step(i)
    y, robe = bob, "#3fae78"
    p.poly([(8, 11 + y), (15, 11 + y), (18, 22), (5, 22)], robe)
    p.poly([(8, 11 + y), (11, 11 + y), (9, 22), (5, 22)], light(robe))
    p.d.line((5, 21, 18, 21), GOLD)
    p.dot(11, 14 + y, CREAM, 2, 6)
    p.dot(9, 16 + y, CREAM, 6, 2)
    p.ball(11.5, 7 + y, 4.5, 4, BONE)
    p.poly([(5, 6 + y), (12, 0 + y), (18, 6 + y)], robe)
    p.line([(6, 5 + y), (12, 0 + y)], light(robe))
    p.eyes(12, 8 + y, 2, INK)
    p.line([(20, 21), (20, 6 + y)], WOOD)
    p.spark(20, 4 + y, ["#8dffc0", "#b9ffd9", "#f2ffe9", "#b9ffd9"][i])


def shielded(p: Pen, i: int) -> None:
    """A squire hiding behind a ward as tall as itself."""
    bob, _, _ = step(i)
    y, blue = bob, "#4f79e0"
    feet(p, i, "#36407c")
    p.box(8, 11 + y, 9, 9, "#6c7bb0")
    p.ball(13, 7 + y, 5, 4.5, STEEL)
    p.dot(11, 7 + y, INK, 7, 2)
    p.dot(15, 7 + y, EYE)
    p.dot(12, 7 + y, EYE)
    p.line([(13, 2 + y), (17, 0 + y)], "#d9534f", 2)
    p.poly([(1, 9 + y), (12, 9 + y), (12, 16 + y), (6, 22), (1, 16 + y)], blue)
    p.poly([(2, 10 + y), (6, 10 + y), (6, 20 + y), (2, 16 + y)], light(blue))
    p.d.line((1, 9 + y, 12, 9 + y), GOLD)
    p.dot(6, 11 + y, CREAM, 1, 8)
    p.dot(4, 13 + y, CREAM, 5)


def slime(p: Pen, i: int, color: str, w: float = 8.5) -> int:
    """A jelly body that squashes as it hops. Returns the eye height."""
    squash = [0, 1.5, 0, -1.5][i]
    top = 7 + squash
    p.ball(12, (top + 21) / 2, w + squash * 0.5, (21 - top) / 2, color)
    p.dot(7, top + 3, "#ffffff", 2, 2)
    p.dot(6, top + 6, "#ffffff")
    return round(top + 6)


def splitter(p: Pen, i: int) -> None:
    """Two cores share one jelly, and a seam shows where it will part."""
    y = slime(p, i, "#a4d64c")
    p.ball(8.5, y + 3, 2, 2, "#5f8f2f")
    p.ball(15.5, y + 3, 2, 2, "#5f8f2f")
    for k in range(4):
        p.dot(12, y - 3 + k * 3, dark("#a4d64c"), 1, 2)
    p.eyes(8, y, 1, INK)
    p.eyes(16, y, 1, INK)


def regen(p: Pen, i: int) -> None:
    """A walking bulb whose sprout never stops growing back."""
    bob, _, _ = step(i)
    y = bob
    feet(p, i, "#7a5a48")
    p.ball(12, 14 + y, 7, 6.5, "#3fb8b0")
    p.dot(6, 17 + y, "#2b8590", 12)
    p.line([(12, 8 + y), (12, 3 + y)], "#3f8f4a", 2)
    sway = [0, 1, 0, -1][i]
    p.poly([(12, 4 + y), (4 + sway, 1 + y), (8, 7 + y)], "#8fdc62")
    p.poly([(13, 4 + y), (20 + sway, 0 + y), (17, 6 + y)], "#6cc25a")
    p.dot(12 + sway, 1 + y, "#ff9ec4", 2, 2)
    p.eyes(12, 13 + y, 3, CREAM)
    p.d.arc((9, 13 + y, 15, 18 + y), 20, 160, INK)


def mini(p: Pen, i: int) -> None:
    """Half a splitter, twice as cross."""
    squash = [0, 1, 0, -1][i]
    p.ball(12, 17 + squash / 2, 4.8 + squash * 0.4, 4 - squash * 0.6, "#ffb04a")
    p.dot(9, 14 + squash, "#ffffff", 2)
    p.eyes(12, 17, 2, INK)


def boss_golem(p: Pen, i: int) -> None:
    """A gilded idol that woke up angry."""
    bob, left, right = step(i)
    y, gold = bob, "#e2a53c"
    p.box(8, 25 - left, 6, 6, dark(gold))
    p.box(18, 25 - right, 6, 6, dark(gold))
    p.box(8, 12 + y, 16, 13, gold)
    p.d.line((9, 21 + y, 22, 21 + y), dark(gold))
    p.ball(4.5, 17 + y + left / 2, 3.8, 6, gold)
    p.ball(27.5, 17 + y + right / 2, 3.8, 6, gold)
    p.box(2, 21 + y, 6, 5, STONE)
    p.box(25, 21 + y, 6, 5, STONE)
    p.box(9, 3 + y, 14, 9, light(gold))
    p.poly([(9, 3 + y), (12, 0 + y), (14, 3 + y)], "#d9534f")
    p.poly([(18, 3 + y), (20, 0 + y), (23, 3 + y)], "#d9534f")
    p.dot(11, 6 + y, INK, 10, 3)
    p.dot(12, 7 + y, "#ff5a47", 3)
    p.dot(17, 7 + y, "#ff5a47", 3)
    core = ["#ff7a4f", "#ffa35c", "#fff1a8", "#ffa35c"][i]
    p.poly([(16, 13 + y), (19, 16 + y), (16, 20 + y), (13, 16 + y)], core)


def swarm_queen(p: Pen, i: int) -> None:
    """The crowned wasp every beetle answers to."""
    beat = [4, 0, -3, 0][i]
    y = [0, -1, 0, 1][i]
    for s in (-1, 1):
        wing: list[tuple[float, float]] = [
            (16 + s * 4, 13 + y),
            (16 + s * 12, 6 - beat + y),
            (16 + s * 15, 10 - beat // 2 + y),
            (16 + s * 10, 17 + y),
        ]
        p.poly(wing, "#a9ecff")
        p.line([wing[0], wing[1]], "#ffffff")
        p.line([wing[0], wing[2]], "#6cb8dd")
        p.line([(16 + s * 5, 18 + y), (16 + s * 9, 22 + y)], "#6b2c4c")
    p.ball(16, 21 + y, 6, 8, "#f2b233")
    for k in range(3):
        p.d.line((11, 18 + k * 4 + y, 21, 18 + k * 4 + y), "#6b2c4c")
        p.d.line((12, 19 + k * 4 + y, 20, 19 + k * 4 + y), "#6b2c4c")
    p.poly([(14, 28 + y), (16, 31), (18, 28 + y)], BONE)
    p.ball(16, 12 + y, 5, 3.6, "#c84a58")
    p.ball(16, 8 + y, 5, 4, "#f2b233")
    p.poly(
        [
            (11, 4 + y),
            (11, 0 + y),
            (14, 3 + y),
            (16, 0 + y),
            (18, 3 + y),
            (21, 0 + y),
            (21, 4 + y),
        ],
        EYE,
    )
    p.dot(16, 3 + y, "#ff5f7a")
    p.dot(13, 7 + y, "#6b2c4c", 2, 3)
    p.dot(18, 7 + y, "#6b2c4c", 2, 3)
    p.dot(13, 7 + y, CREAM)
    p.dot(18, 7 + y, CREAM)


def frost_wyrm(p: Pen, i: int) -> None:
    """An ice serpent that rears over its own coils."""
    ice = "#58b9e8"
    sway = [0, 1, 0, -1][i]
    p.ball(16, 26, 11, 4.5, dark(ice))
    p.ball(15, 23, 9, 4, ice)
    spine = [
        (20 + sway * 0.4, 21),
        (22 + sway * 0.6, 17),
        (19 + sway * 0.8, 13),
        (15 + sway, 10),
    ]
    for k, (x, y) in enumerate(spine):
        p.ball(x, y, 4.6 - k * 0.3, 3.8, ice)
        p.poly([(x + 2, y - 3), (x + 7, y - 4), (x + 4, y + 1)], "#dffbff")
    for x in (8, 12, 16):
        p.dot(x, 24, "#dffbff", 2)
    hx = 11 + sway
    p.ball(hx, 8, 6, 4.4, ice)
    p.ball(hx - 5, 10, 3.4, 2.4, light(ice))
    p.poly([(hx + 2, 5), (hx + 9, 0), (hx + 6, 6)], "#dffbff")
    p.poly([(hx - 1, 4), (hx + 3, 0), (hx + 3, 5)], "#ffffff")
    p.dot(hx - 3, 7, "#fff27a", 2, 2)
    p.dot(hx - 2, 7, INK)
    p.dot(hx - 6, 12, "#ffffff", 1, 2)
    p.dot(hx - 3, 12, "#ffffff", 1, 2)
    p.dot(4 + i * 2, 17 - i, "#e8ffff")


def phase_phantom(p: Pen, i: int) -> None:
    """A mask and two hands, held together by violet smoke."""
    y = [0, -1, 0, 1][i]
    smoke = "#8a55cf"
    p.poly([(16, 3 + y), (25, 11 + y), (24, 23), (16, 28), (8, 23), (7, 11 + y)], smoke)
    p.poly([(16, 3 + y), (10, 12 + y), (12, 25), (8, 22), (7, 11 + y)], light(smoke))
    for k in range(4):
        x = 9 + k * 4 + round(1.5 * sin(i * pi / 2 + k * 1.4))
        p.poly([(x, 23), (x + 4, 23), (x + 1, 28 + (k + i) % 4)], smoke)
    p.ball(16, 11 + y, 6, 6.5, CREAM)
    p.poly([(11, 9 + y), (15, 11 + y), (12, 13 + y)], "#3b1d63")
    p.poly([(21, 9 + y), (17, 11 + y), (20, 13 + y)], "#3b1d63")
    p.dot(13, 11 + y, "#ff72d2")
    p.dot(19, 11 + y, "#ff72d2")
    p.line([(16, 5 + y), (16, 8 + y)], "#ff72d2")
    p.dot(14, 16 + y, "#3b1d63", 5)
    for s in (-1, 1):
        hx, hy = 16 + s * 12, 18 + round(2 * sin(i * pi / 2 + s))
        p.ball(hx, hy, 2.5, 2.5, "#c99bff")
        p.dot(hx - 2 + (s < 0) * 3, hy - 4, "#c99bff", 1, 2)


def necromancer(p: Pen, i: int) -> None:
    """A skull in a mouldering hood, with a lantern of borrowed souls."""
    y = [0, 1, 0, 1][i]
    robe = "#3f6b5a"
    p.poly([(16, 0 + y), (23, 9 + y), (26, 30), (5, 30), (9, 9 + y)], robe)
    p.poly([(16, 0 + y), (10, 9 + y), (6, 30), (12, 30), (13, 12 + y)], light(robe))
    for x in range(6, 26, 4):
        p.dot(x, 29 + (x // 4 + i) % 2, dark(robe), 2, 2)
    p.d.ellipse((10, 5 + y, 22, 16 + y), "#16122e")
    p.ball(16, 10 + y, 4.4, 4, BONE)
    p.box(14, 13 + y, 5, 3, BONE)
    p.dot(13, 9 + y, INK, 2, 3)
    p.dot(17, 9 + y, INK, 2, 3)
    p.dot(13, 10 + y, "#8dff9a")
    p.dot(18, 10 + y, "#8dff9a")
    p.dot(15, 15 + y, INK, 1, 2)
    p.dot(17, 15 + y, INK, 1, 2)
    p.line([(28, 30), (28, 4 + y)], WOOD, 2)
    p.line([(28, 4 + y), (24, 3 + y)], WOOD)
    glow = ["#5fe07a", "#8dff9a", "#e5ffd0", "#8dff9a"][i]
    p.ball(24, 7 + y, 2.6, 3, "#5fe07a")
    p.dot(24, 6 + y, glow, 1, 3)
    p.dot(11, 21 + y, GOLD, 10)


def iron_colossus(p: Pen, i: int) -> None:
    """A walking furnace of riveted steel."""
    bob, left, right = step(i)
    y, iron = bob, "#8494b2"
    p.box(7, 24 - left, 7, 7, "#55618a")
    p.box(18, 24 - right, 7, 7, "#55618a")
    p.box(7, 11 + y, 18, 13, iron)
    p.ball(4.5, 13 + y, 4, 4.5, "#a9b8d2")
    p.ball(27.5, 13 + y, 4, 4.5, "#a9b8d2")
    p.box(2, 17 + y + left // 2, 5, 9, "#66749c")
    p.box(25, 17 + y + right // 2, 5, 9, "#66749c")
    p.box(11, 2 + y, 11, 9, "#a9b8d2")
    p.box(13, 0 + y, 7, 3, GOLD)
    p.dot(12, 5 + y, INK, 9, 3)
    p.dot(13, 6 + y, "#ffd45c", 7)
    fire = ["#ff7a3c", "#ff9c45", "#ffd873", "#ff9c45"][i]
    p.dot(11, 14 + y, INK, 10, 7)
    p.dot(12, 15 + y, fire, 8, 5)
    for x in (13, 16, 18):
        p.dot(x, 14 + y, INK, 1, 7)
    for x, z in [(8, 12), (23, 12), (8, 22), (23, 22)]:
        p.dot(x, z + y, EYE)


# Castles: 40 x 40, filling the canvas's width and standing on its bottom edge.


def turret(p: Pen, x: int, y: int, w: int, wall: str, roof: str, lit: str) -> None:
    p.box(x, y, w, 38 - y, wall)
    p.poly([(x - 1, y), (x + w // 2, y - 8), (x + w, y)], roof)
    p.line([(x - 1, y), (x + w // 2, y - 8)], light(roof))
    p.box(x - 1, y, w + 2, 2, light(wall))
    p.dot(x + w // 2 - 1, y + 5, lit, 2, 4)


def curtain(p: Pen, wall: str, door: str, glow: str) -> None:
    """The front wall with battlements and a lit gate."""
    # Mirrored, and inside columns 1 to 38 so the outline fits on both edges.
    for x in (1, 7, 13, 23, 29, 35):
        p.box(x, 25, 4, 3, light(wall))
    p.box(1, 27, 38, 12, wall)
    for row, y in enumerate((30, 34)):
        for x in range(3 + row * 4, 37, 8):
            p.d.line((x, y, min(x + 4, 37), y), dark(wall))
    p.d.pieslice((14, 25, 25, 38), 180, 360, INK)
    p.dot(14, 31, INK, 12, 8)
    p.d.pieslice((16, 28, 23, 38), 180, 360, door)
    p.dot(16, 33, door, 8, 6)
    p.dot(18, 35, glow, 4, 4)


def keep(p: Pen, i: int) -> None:
    """The unclaimed keep of quick play."""
    wall, roof = "#a3a0b8", "#c9444f"
    turret(p, 3, 18, 7, wall, roof, EYE)
    turret(p, 30, 18, 7, wall, roof, EYE)
    turret(p, 14, 12, 12, "#b3afc6", roof, EYE)
    curtain(p, wall, "#8a5538", ["#ffb84d", "#ffc766", "#ffdf8c", "#ffc766"][i])
    p.d.line((19, 1, 19, 4), GOLD)
    flag(p, 20, 2, i, "#ffd462", 7, 3)


def keep_light(p: Pen, i: int) -> None:
    """The Radiant Order's white spire. Its halo breathes over the Lightwell."""
    wall, roof = "#efe3cb", "#f0b344"
    turret(p, 3, 19, 7, wall, roof, "#4fd6d2")
    turret(p, 30, 19, 7, wall, roof, "#4fd6d2")
    p.box(13, 13, 14, 16, wall)
    p.box(15, 9, 10, 6, light(wall))
    p.poly([(14, 9), (20, 2), (26, 9)], roof)
    p.line([(14, 9), (20, 2)], light(roof))
    p.dot(19, 15, "#4fd6d2", 3, 8)
    p.dot(18, 17, "#4fd6d2", 5, 4)
    p.dot(19, 16, "#d5fff2", 1, 5)
    curtain(p, wall, "#3a9fae", ["#7ff0e0", "#a9fff0", "#ecfffa", "#a9fff0"][i])
    halo = [GOLD, "#ffd97a", "#fff3b8", "#ffd97a"][i]
    p.d.arc((12, 1, 28, 7), 0, 360, halo)


def keep_dark(p: Pen, i: int) -> None:
    """The Shadow Covenant's crooked castle under its crescent."""
    wall, roof = "#6b5594", "#b0406f"
    turret(p, 3, 16, 7, wall, roof, "#ff6fa5")
    turret(p, 30, 20, 7, wall, roof, "#ff6fa5")
    turret(p, 14, 13, 12, "#7a62a6", "#8a3568", "#ff6fa5")
    curtain(p, wall, "#8d2b62", ["#ff5f9b", "#ff86b4", "#ffd0e2", "#ff86b4"][i])
    moon = ["#ffd98a", "#ffe6a8", "#fff6d8", "#ffe6a8"][i]
    p.d.ellipse((16, 0, 23, 6), moon)
    p.d.ellipse((19, 0, 25, 5), (0, 0, 0, 0))
    for x, y in [(4, 12), (31, 16)]:
        p.d.line((x + 2, y - 4, x + 2, y - 5), "#ff86b4")


TOWERS: dict[str, Drawing] = {
    "archer": archer,
    "cannon": cannon,
    "frost": frost,
    "flame": flame,
    "lightning": lightning,
    "support": support,
    "wall": wall,
}
# The same order as the rows of deaths.png.
ENEMIES: dict[str, Drawing] = {
    "grunt": grunt,
    "runner": runner,
    "tank": tank,
    "flyer": flyer,
    "swarm": swarm,
    "stealth": stealth,
    "breaker": breaker,
    "siege_golem": siege_golem,
    "battering_ram": battering_ram,
    "healer": healer,
    "shielded": shielded,
    "splitter": splitter,
    "regen": regen,
    "mini": mini,
    "boss_golem": boss_golem,
    "swarm_queen": swarm_queen,
    "frost_wyrm": frost_wyrm,
    "phase_phantom": phase_phantom,
    "necromancer": necromancer,
    "iron_colossus": iron_colossus,
}
BOSSES = {
    "boss_golem",
    "swarm_queen",
    "frost_wyrm",
    "phase_phantom",
    "necromancer",
    "iron_colossus",
}
CASTLES: dict[str, Drawing] = {
    "keep": keep,
    "keep_light": keep_light,
    "keep_dark": keep_dark,
}


def sheet(
    name: str, units: dict[str, Drawing], cell: int, side: Callable[[str], int]
) -> None:
    """One row per unit and one column per frame, plus each first frame on its own."""
    atlas = Image.new("RGBA", (cell * FRAMES, cell * len(units)))
    for row, (key, draw) in enumerate(units.items()):
        for i in range(FRAMES):
            pen = Pen(side(key))
            draw(pen, i)
            frame = pen.outlined()
            gap = (cell - frame.width) // 2
            atlas.paste(frame, (i * cell + gap, row * cell + gap))
            if i == 0:
                frame.save(OUT + key + ".png")
    atlas.save(OUT + name + ".png")


def portal() -> None:
    """The rift enemies step out of: a violet whirl that never repeats a ring."""
    side = 34
    im = Image.new("RGBA", (side * 8, side))
    tones = ["#2a0f33", "#5a1840", "#96264f", "#d8475c", "#ff9a6b"]
    for frame in range(8):
        for x in range(side):
            for y in range(side):
                u, v = x - side / 2 + 0.5, (y - side / 2 + 0.5) * 1.12
                r = (u * u + v * v) ** 0.5
                angle = atan2(v, u) % tau / tau * 3
                edge = 14.2 + sin(angle * tau + frame * pi / 4) * 1.1
                if r > edge:
                    continue
                band = (angle + r / 5.2 - frame / 8) % 1
                tone = (
                    4 if band < 0.12 else 3 if band < 0.3 else 2 if band < 0.55 else 1
                )
                if r < 4.5:
                    tone = 0
                if r > edge - 1.6:
                    tone = 0
                color = (*rgb(tones[tone]), 255)
                im.putpixel((frame * side + x, y), color)
    im.save(OUT + "portal.png")


if __name__ == "__main__":
    sheet("towers", TOWERS, CELL, lambda _: CELL)
    sheet("enemies", ENEMIES, CELL, lambda key: CELL if key in BOSSES else 24)
    sheet("castles", CASTLES, 40, lambda _: 40)
    portal()

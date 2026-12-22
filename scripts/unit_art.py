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

GOLD, WOOD, STEEL = "#f2b84a", "#7d5038", "#9aa9c4"
BONE, CREAM, EYE = "#e8dcc0", "#fff4d6", "#ffe45c"
# The Radiant Order, the Shadow Covenant and the corruption that attacks them both.
IVORY, BRASS, GLASS = "#efe6d2", "#c08a3a", "#5cc0ea"
IRON, RED, VOID = "#51496a", "#a82f38", "#a35cff"
# The lit edge of all Covenant iron, and the runelight along its foot.
RIM, RUNE = "#b7a6dc", ["#a35cff", "#c58bff", "#efd6ff", "#c58bff"]
# The light each side's defenses and castle stand in. Enemies have none.
AURAS = {"light": "#ffe08a", "dark": "#a86bff"}
RUST, ROT, SLAG = "#8f4f35", "#d4f25c", "#544d4a"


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

    def outlined(self, aura: str = "") -> Image.Image:
        """Ink every clear pixel that touches the art. Glows (part clear) get no ink.

        An aura is one more pixel of soft light outside the ink.
        """
        self._edge((*rgb(INK), 255))
        if aura:
            self._edge((*rgb(aura), 190))
        return self.im

    def _edge(self, ink: tuple[int, int, int, int]) -> None:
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
                    self.im.putpixel((x, y), ink)


Drawing = Callable[[Pen, int], None]


# Machinery and wings that several units share.


def gear(
    p: Pen, x: float, y: float, r: float, turn: float, color: str, teeth: int = 8
) -> None:
    """A cog. `turn` counts teeth, so whole numbers look the same."""
    for k in range(teeth):
        a = (k + turn) * tau / teeth
        p.dot(x + r * cos(a) - 0.5, y + r * sin(a) - 0.5, color, 2, 2)
    p.ball(x, y, r - 0.6, r - 0.6, color)


def steam(p: Pen, x: int, y: int, i: int, color: str) -> None:
    """A puff that climbs, spreads and thins over the four frames. It gets no outline."""
    size = [2, 3, 3, 2][i]
    p.dot(x + [0, 0, 1, 2][i], y - i * 2, color + ["c0", "a8", "80", "50"][i], size, 2)


def fire(p: Pen, x: int, y: int, w: int, h: int, i: int, tones: list[str]) -> None:
    """Three nested tongues, widest first, standing on row `y`."""
    lean = [0, 1, 0, -1][i]
    grow = [0, 1, 2, 1][i]
    for k, tone in enumerate(tones):
        half, tall = w / 2 - k * w / 6, (h + grow) * (1 - k * 0.3)
        p.poly(
            [
                (x - half, y),
                (x - half * 0.9, y - tall * 0.5),
                (x - half * 0.3, y - tall * 0.45),
                (x + lean, y - tall),
                (x + half * 0.5, y - tall * 0.5),
                (x + half, y - tall * 0.65),
                (x + half * 0.9, y),
            ],
            tone,
        )


def spikes(p: Pen, xs: list[int], y: int, h: int, color: str) -> None:
    for x in xs:
        p.poly([(x - 1, y), (x, y - h), (x + 1, y)], color)
        p.dot(x - 1, y - 1, light(color), 1, 2)


# Defenses: 32 x 32, standing on the canvas's bottom edge. The Radiant Order builds tall,
# pointed and symmetrical in ivory and brass. The Shadow Covenant builds squat, horned and
# spiked in black iron. Both run on steam.

HOLY_FIRE = ["#f0a63a", "#ffd873", "#fffbe0"]
HELL_FIRE = ["#c22a2a", "#ff7a2a", "#ffd45c"]


def plinth(p: Pen) -> None:
    """An ivory chapel with a lancet window, buttresses and a brass cornice."""
    p.box(6, 27, 20, 3, IVORY)
    p.poly([(6, 27), (10, 20), (10, 27)], dark(IVORY))
    p.poly([(25, 27), (21, 20), (21, 27)], dark(IVORY))
    p.box(10, 19, 12, 9, IVORY)
    p.box(9, 18, 14, 2, BRASS)
    p.dot(15, 21, INK, 2)
    p.dot(14, 22, INK, 4, 6)
    p.dot(15, 22, GLASS, 2, 5)
    p.dot(15, 22, "#d8f6ff", 1, 2)


def pedestal(p: Pen, i: int, top: int = 21) -> None:
    """Every Covenant defense stands on this: a wide slab of black iron with a band of
    violet runelight along its foot. No enemy has either."""
    p.box(5, top, 22, 24 - top, IRON)
    p.d.line((5, top, 25, top), RIM)
    p.box(1, 23, 30, 7, IRON)
    p.d.line((1, 23, 29, 23), RIM)
    p.d.line((1, 23, 1, 29), RIM)
    runelight(p, 2, 25, 28, i)


def runelight(p: Pen, x: int, y: int, w: int, i: int) -> None:
    """A lit violet channel with a brighter pulse running along it."""
    p.dot(x, y, INK, w, 4)
    p.dot(x + 1, y + 1, RUNE[i], w - 2, 2)
    for at in range(x + 2, x + w - 2, 5):
        p.dot(at + i, y + 1, "#ffffff", 1, 2)


def archer_light(p: Pen, i: int) -> None:
    """A ballista whose bow is a pair of wings."""
    plinth(p)
    flex = [0, 0, 1, 1][i]
    for s in (-1, 1):
        for k, (x, y) in enumerate([(14, 4), (14, 9), (12, 13), (9, 16)]):
            tone = [IVORY, "#d9cdb4", IVORY, "#d9cdb4"][k]
            y += flex if k < 2 else 0
            p.poly(
                [(16 + s * 3, 11 + k), (16 + s * x, y), (16 + s * (x - 3), y + 4)], tone
            )
        p.line([(16 + s * 3, 10), (16 + s * 10, 7), (16 + s * 14, 3 + flex)], GOLD, 2)
    p.line([(2, 4 + flex), (16, 15), (30, 4 + flex)], "#dff5ff")
    p.d.rectangle((15, 4, 16, 17), BRASS)
    p.d.line((15, 4, 15, 17), light(GOLD))
    p.poly([(12, 5), (15, 0), (16, 0), (19, 5)], GLASS)
    p.poly([(12, 5), (15, 0), (15, 5)], "#e6faff")
    gear(p, 16, 15, 4, i / 4, GOLD)
    p.dot(15, 14, INK, 2, 2)


def archer_dark(p: Pen, i: int) -> None:
    """A crossbow strung between two iron horns, aimed by a hexed lens."""
    pedestal(p, i, 19)
    for s in (-1, 1):
        limb: list[tuple[float, float]] = [
            (15.5 + s * 2, 18),
            (15.5 + s * 9, 17),
            (15.5 + s * 13, 11),
            (15.5 + s * 12, 3),
            (15.5 + s * 9, 9),
            (15.5 + s * 6, 12),
            (15.5 + s * 2, 12),
        ]
        p.poly(limb, IRON)
        p.line([limb[6], limb[5], limb[4], limb[3]], RIM)
        for x, y in [(10, 12), (7, 15)]:
            p.dot(15.5 + s * x - 0.5, y, RED, 2, 2)
    pull = [0, 0, 1, 1][i]
    p.line([(4, 4), (16, 10 + pull), (27, 4)], "#e2b8ff")
    p.d.rectangle((15, 4 + pull, 16, 13), RED)
    p.poly([(12, 7 + pull), (15, 1 + pull), (16, 1 + pull), (19, 7 + pull)], VOID)
    p.poly([(12, 7 + pull), (15, 1 + pull), (15, 5 + pull)], "#e2b8ff")
    p.ball(15.5, 16, 4.6, 4.4, "#8d8494")
    p.d.ellipse((12, 13, 19, 19), INK)
    p.d.ellipse((13, 14, 18, 18), RUNE[i])
    p.dot(14, 15, "#ffffff", 2)


def cannon_light(p: Pen, i: int) -> None:
    """A long ivory gun banded in brass, on a cog carriage."""
    p.box(4, 27, 24, 3, IVORY)
    p.poly([(7, 27), (13, 15), (21, 27)], BRASS)
    p.poly([(7, 27), (13, 15), (14, 27)], light(BRASS))
    p.line([(10, 18), (25, 6)], dark(IVORY), 9)
    p.line([(9, 17), (24, 5)], IVORY, 7)
    p.line([(8, 14), (21, 3)], "#fffdf2", 2)
    for x, y in [(12, 15), (18, 10)]:
        p.line([(x - 3, y - 4), (x + 3, y + 4)], GOLD, 2)
    p.line([(21, 0), (29, 9)], GOLD, 3)
    p.line([(24, 1), (29, 7)], INK, 2)
    p.dot(26, 3, GLASS, 2, 2)
    gear(p, 12, 21, 6, i / 4, GOLD)
    p.ball(12, 21, 2.4, 2.4, IVORY)
    p.dot(11, 20, INK, 2, 2)
    gear(p, 23, 24, 3, -i / 4, BRASS, 6)
    steam(p, 3, 11, i, "#ffffff")
    p.dot(4, 13, BRASS, 3, 3)


def cannon_dark(p: Pen, i: int) -> None:
    """A squat mortar like a spiked cauldron. It fires straight up."""
    pedestal(p, i)
    p.poly([(4, 9), (27, 9), (25, 23), (6, 23)], IRON)
    p.poly([(4, 9), (10, 9), (11, 23), (6, 23)], light(IRON))
    p.poly([(23, 9), (27, 9), (25, 23), (21, 23)], dark(IRON))
    spikes(p, [4, 27], 8, 5, RIM)
    p.box(2, 7, 28, 4, "#6d6385")
    p.d.line((2, 7, 28, 7), RIM)
    p.d.ellipse((6, 4, 25, 10), INK)
    p.d.ellipse((8, 5, 23, 9), ["#d9432a", "#ff7a2a", "#ffb03c", "#ff7a2a"][i])
    p.d.ellipse((12, 6, 19, 8), "#ffe08a")
    p.box(4, 15, 24, 4, RED)
    for x in range(6, 27, 4):
        p.dot(x, 16, "#ffc27a", 1, 2)
    p.dot(12 + i * 2, 3 - i, "#ffb03c")
    p.dot(20 - i, 2 + i % 2, "#ff7a2a")


def frost_light(p: Pen, i: int) -> None:
    """A censer swinging in a pointed arch. It pours cold instead of smoke."""
    p.box(2, 27, 28, 3, IVORY)
    for s in (-1, 1):
        side = 15.5 + s * 12
        p.box(round(side - 1.5), 12, 4, 15, IVORY)
        p.line([(side, 12), (15.5 + s * 9, 6), (15.5, 2)], BRASS, 3)
        p.line([(side, 11), (15.5 + s * 9, 5), (15.5, 1)], GOLD)
        p.dot(side - 1, 17, BRASS, 3, 2)
    p.dot(15, 0, GOLD, 2, 3)
    sway = [-1, 0, 1, 0][i]
    x = 15.5 + sway
    p.line([(15, 3), (x, 8)], "#dff5ff")
    p.poly([(x - 4, 12), (x, 7), (x + 4, 12)], GOLD)
    p.ball(x, 16, 6, 5.5, BRASS)
    p.ball(x, 16, 4.4, 4, GLASS)
    p.line([(x - 3, 16), (x + 3, 16)], "#ffffff")
    p.line([(x, 13), (x, 19)], "#ffffff")
    p.line([(x - 2, 14), (x + 2, 18)], "#d8f6ff")
    p.line([(x + 2, 14), (x - 2, 18)], "#d8f6ff")
    p.poly([(x - 2, 21), (x + 2, 21), (x, 25)], "#c9fbff")
    for k in range(5):
        p.dot(6 + (k * 5 + i * 2) % 19, 23 + (k + i) % 4, "#dff8ffb0", 3)


def frost_dark(p: Pen, i: int) -> None:
    """A still that freezes a trapped soul. Rime and icicles crust the iron."""
    pedestal(p, i, 22)
    p.box(8, 6, 16, 16, "#27386e")
    p.box(10, 6, 12, 16, "#3d6fb8")
    p.d.line((10, 7, 10, 21), "#c9f4ff")
    lift = [0, 1, 2, 1][i]
    y = 14 - lift
    p.ball(16, y, 3.6, 3.6, "#d8f8ff")
    p.poly([(12, y), (20, y), (18, y + 7), (16, y + 4), (14, y + 7)], "#d8f8ff")
    p.dot(14, y - 1, "#27386e", 1, 2)
    p.dot(17, y - 1, "#27386e", 1, 2)
    p.box(6, 4, 20, 3, IRON)
    p.d.line((6, 4, 24, 4), RIM)
    spikes(p, [8, 16, 24], 4, 3, RIM)
    p.dot(7, 4, "#f0fcff", 9, 2)
    for x, h in [(6, 7), (9, 4), (12, 2), (23, 5)]:
        p.poly([(x, 6), (x + 2, 6), (x + 1, 6 + h)], "#e6faff")
    p.line([(25, 6), (28, 8), (28, 20), (25, 22)], RED, 3)
    p.line([(27, 9), (27, 19)], light(RED))
    p.dot(26, 13, RIM, 4, 2)
    p.dot(3, 9 + i * 3, "#dff8ffb0", 2, 2)


def lightning_light(p: Pen, i: int) -> None:
    """A slim wound column. Lightning jumps between its tip and a floating halo."""
    plinth(p)
    p.box(14, 8, 4, 11, IVORY)
    for y in (10, 13, 16):
        p.box(11, y, 10, 2, "#d98b3a")
    p.ball(15.5, 7, 2.6, 2.6, "#bfeeff")
    rise = [0, 1, 1, 0][i]
    p.d.ellipse((5, 1 + rise, 26, 8 + rise), outline=dark(GOLD), width=2)
    p.d.ellipse((5, rise, 26, 7 + rise), outline=GOLD, width=1)
    for k in range(4):
        a = (k + i / 4) * tau / 4
        p.dot(15.5 + 10.5 * cos(a), 4 + rise + 3.5 * sin(a), "#fffbe0", 2, 2)
    bolts: list[list[tuple[float, float]]] = [
        [(6, 6), (9, 10), (6, 12), (9, 17)],
        [(25, 6), (22, 9), (25, 12), (22, 17)],
        [(7, 7), (5, 11), (9, 13), (7, 18)],
        [(24, 7), (26, 11), (22, 13), (24, 18)],
    ]
    p.line(bolts[i], "#fff27a", 2)
    p.line(bolts[i], "#ffffff")


def lightning_dark(p: Pen, i: int) -> None:
    """A spiked flywheel turning round a hole in the world."""
    pedestal(p, i, 22)
    p.poly([(6, 23), (10, 13), (13, 23)], IRON)
    p.poly([(25, 23), (21, 13), (18, 23)], IRON)
    for k in range(8):
        a = (k + i / 4) * tau / 8
        tip = (15.5 + 13 * cos(a), 12 + 10.6 * sin(a))
        left = (15.5 + 8 * cos(a - 0.34), 12 + 8 * sin(a - 0.34))
        right = (15.5 + 8 * cos(a + 0.34), 12 + 8 * sin(a + 0.34))
        p.poly([left, tip, right], RIM)
    p.d.ellipse((7, 4, 24, 20), "#6d6385")
    p.d.arc((7, 4, 24, 20), 150, 290, "#e0d4f6")
    p.d.ellipse((9, 6, 22, 18), "#1b0f33")
    swell = [3.4, 4, 4.6, 4][i]
    p.ball(15.5, 12, swell, swell, VOID)
    p.dot(15, 11, "#ffffff", 2, 2)
    arcs: list[list[tuple[float, float]]] = [
        [(15, 12), (11, 9), (10, 11), (7, 7)],
        [(16, 12), (19, 15), (21, 13), (24, 17)],
        [(16, 12), (18, 8), (21, 9), (23, 4)],
        [(15, 12), (13, 16), (10, 15), (8, 19)],
    ]
    p.line(arcs[i], "#ffffff")


def flame_light(p: Pen, i: int) -> None:
    """A forge shaped like the sun. The rays turn and the heart burns white."""
    plinth(p)
    p.box(12, 16, 8, 3, BRASS)
    for k in range(12):
        a = (k + i / 2) * tau / 12
        reach = 11.5 if (k + i // 2) % 2 else 9.5
        p.poly(
            [
                (15.5 + 6 * cos(a - 0.25), 10.5 + 6 * sin(a - 0.25)),
                (15.5 + reach * cos(a), 10.5 + min(reach, 10) * sin(a)),
                (15.5 + 6 * cos(a + 0.25), 10.5 + 6 * sin(a + 0.25)),
            ],
            GOLD if k % 2 else "#f58a2e",
        )
    p.d.ellipse((8, 3, 23, 18), GOLD)
    p.d.ellipse((9, 4, 22, 17), "#7a2a1c")
    fire(p, 15, 16, 12, 10, i, ["#f0702a", "#ffc23c", "#fffbe0"])


def flame_dark(p: Pen, i: int) -> None:
    """A fat riveted boiler with a barred firebox and a stack that burns like a torch."""
    pedestal(p, i, 22)
    fire(p, 23, 8, 11, 7, i, HELL_FIRE)
    p.box(20, 8, 6, 9, "#6d6385")
    p.box(19, 7, 8, 3, RIM)
    p.box(6, 5, 4, 8, "#6d6385")
    p.box(5, 4, 6, 2, RIM)
    p.ball(14.5, 16, 11.5, 7.5, RED)
    p.d.arc((4, 9, 25, 23), 190, 300, light(RED))
    p.d.line((6, 11, 22, 11), INK)
    for x in (8, 14, 20):
        p.dot(x, 12, "#ffc27a")
    p.box(7, 14, 15, 8, IRON)
    p.d.line((7, 14, 20, 14), RIM)
    p.dot(8, 15, INK, 13, 6)
    p.dot(9, 16, ["#ff7a2a", "#ff9c3c", "#ffc95c", "#ff9c3c"][i], 11, 4)
    p.dot(11 + i % 2, 18, "#ffe9a0", 7, 2)
    for x in (11, 14, 17):
        p.d.line((x, 15, x, 20), INK)
    p.dot(28, 3 + i, "#ffb03c")


def support_light(p: Pen, i: int) -> None:
    """A steam organ. Its pipes breathe out in turn."""
    for k, h in enumerate([9, 13, 17, 20, 17, 13, 9]):
        x = 4 + k * 3 + (k > 3) + (k > 2)
        w = 4 if k == 3 else 3
        p.box(x, 22 - h, w, h, GOLD if k % 2 else "#e6c98a")
        p.dot(x + 1, 22 - h, INK, w - 2 or 1, 1)
        p.dot(x + 1, 18, INK, w - 2 or 1, 2)
        if k % 4 == i:
            p.dot(x, 19 - h - (k == 3), "#ffffffb8", w, 2)
    p.box(3, 20, 26, 7, IVORY)
    p.box(2, 27, 28, 3, IVORY)
    p.box(3, 20, 26, 2, BRASS)
    for x in range(6, 27, 2):
        p.dot(x, 28, INK if x % 4 else BRASS)
    for x in (7, 24):
        p.dot(x - 1, 23, GLASS, 3, 3)
        p.dot(x - 1, 23, "#d8f6ff")
    gear(p, 15.5, 23, 3.6, i / 4, GOLD)
    p.dot(15, 22, GLASS, 2, 2)


def support_dark(p: Pen, i: int) -> None:
    """An iron throat between two great trumpets. It drives the other machines."""
    pedestal(p, i, 21)
    for s in (-1, 1):
        x = 15.5
        p.line([(x + s * 5, 20), (x + s * 9, 18), (x + s * 9.5, 14)], "#c9743f", 4)
        p.ball(x + s * 9, 11, 5.5, 6.5, "#c9743f")
        p.d.ellipse((x + s * 9 - 4, 6, x + s * 9 + 4, 16), "#f0b070")
        p.d.ellipse((x + s * 9 - 3, 7, x + s * 9 + 3, 15), "#2a1030")
        swell = [0, 1, 1, 0][i]
        heat = ["#ff7a2a", "#ffb03c", "#ffe9a0", "#ffb03c"][i]
        p.ball(x + s * 9, 11, 1 + swell, 1.6 + swell, heat)
    p.box(11, 7, 10, 14, IRON)
    p.d.line((11, 7, 11, 20), RIM)
    p.poly([(10, 7), (15, 1), (16, 1), (21, 7)], "#6d6385")
    p.line([(10, 7), (15, 1)], RIM)
    for y in (10, 13, 16):
        p.dot(13, y, INK, 6, 2)
        p.dot(13, y, RUNE[(i + y) % 4], 6)


def wall_light(p: Pen, i: int) -> None:
    """Ivory blocks strapped in brass under pointed battlements."""
    for x in (2, 12, 22):
        p.poly([(x, 13), (x, 8), (x + 4, 3), (x + 7, 8), (x + 7, 13)], IVORY)
        p.line([(x, 8), (x + 4, 3), (x + 7, 8)], GOLD)
    p.box(2, 12, 28, 18, IVORY)
    for y, shift in ((17, 0), (22, 4), (26, 0)):
        p.d.line((3, y, 28, y), "#b9ab95")
        for x in range(6 + shift, 28, 8):
            p.d.line((x, y - 4, x, y), "#b9ab95")
    p.box(2, 12, 28, 2, BRASS)
    p.box(2, 27, 28, 3, BRASS)
    for x in (6, 24):
        p.dot(x, 16, GLASS, 2, 7)
        p.dot(x, 16, "#d8f6ff", 1, 3)
    gear(p, 15.5, 20, 5, i / 4, GOLD)
    p.ball(15.5, 20, 2, 2, GLASS)


def wall_dark(p: Pen, i: int) -> None:
    """Riveted black plate under a row of spikes, on the same lit foot as the towers."""
    spikes(p, [4, 9, 22, 27], 11, 7, RIM)
    p.poly([(12, 12), (15, 2), (16, 2), (19, 12)], "#8d80ad")
    p.line([(13, 11), (15, 3)], "#e0d4f6")
    p.box(1, 11, 30, 19, IRON)
    p.box(1, 11, 30, 3, "#6d6385")
    p.d.line((1, 11, 29, 11), RIM)
    p.d.line((1, 11, 1, 29), RIM)
    p.box(4, 15, 24, 8, RED)
    for x in (4, 12, 19, 27):
        p.d.line((x, 14, x, 24), INK)
    for x in (2, 8, 16, 23, 29):
        p.dot(x, 12, "#efe6ff")
        p.dot(x, 18, "#ffc27a")
    runelight(p, 2, 25, 28, i)


# The corruption: demons, fallen angels and rusted war engines, all with the same sick
# yellow-green light behind the eyes. 24 x 24, or 32 x 32 for bosses. The body bobs on
# frames 1 and 3. Everyone faces right except the wyrm.


def step(i: int) -> tuple[int, int, int]:
    """The body's bob and how far the left and right feet are lifted."""
    return [0, 1, 0, 1][i], [0, 2, 0, 0][i], [0, 0, 0, 2][i]


def feet(p: Pen, i: int, color: str, gap: int = 3, y: int = 20) -> None:
    _, left, right = step(i)
    p.box(12 - gap - 2, y - left, 4, 3, color)
    p.box(12 + gap - 1, y - right, 4, 3, color)


def horn(p: Pen, x: int, y: int, reach: int, rise: int = 4, color: str = BONE) -> None:
    p.line([(x, y), (x + reach, y - rise // 2), (x + reach, y - rise)], color)
    p.dot(x, y, dark(color))


def glare(p: Pen, x: int, y: int, gap: int) -> None:
    """Slanted eyes under a heavy brow."""
    for s in (-1, 1):
        at = x + s * gap
        p.dot(at - (s > 0), y - 1, INK, 2)
        p.dot(at + (s < 0) - (s > 0), y, ROT)
        p.dot(at, y, ROT)


def grunt(p: Pen, i: int) -> None:
    """A horned foot soldier, hunched under scrap armor, with a cleaver."""
    y, _, _ = step(i)
    hide = "#a8433c"
    feet(p, i, "#4a2a3a")
    p.line([(19, 18 + y), (20, 9 + y)], WOOD, 2)
    p.poly([(18, 10 + y), (18, 3 + y), (23, 1 + y), (23, 9 + y)], STEEL)
    p.line([(22, 2 + y), (22, 9 + y)], "#e6eefc")
    p.ball(11.5, 16 + y, 6.5, 4.5, hide)
    p.box(7, 16 + y, 10, 4, RUST)
    p.dot(9, 17 + y, dark(RUST), 1, 3)
    p.dot(13, 17 + y, dark(RUST), 1, 3)
    p.ball(5, 13 + y, 3.4, 3, RUST)
    p.dot(4, 9 + y, STEEL, 1, 2)
    p.ball(12, 10 + y, 5, 4, hide)
    p.dot(8, 5 + y, "#5d5a6c", 9, 3)
    p.dot(8, 5 + y, "#8f8ca0", 6)
    horn(p, 7, 7 + y, -3, 6)
    horn(p, 16, 5 + y, 1, 4)
    glare(p, 12, 9 + y, 2)
    p.dot(9, 12 + y, INK, 6)
    p.dot(9, 12 + y, BONE)
    p.dot(12, 12 + y, BONE)


def runner(p: Pen, i: int) -> None:
    """A starved hound at full stretch, with a piston in its haunch."""
    reach = [3, 0, -3, 0][i]
    y = [0, -1, 0, 1][i]
    hide = "#a3533a"
    for x, sign in [(6, 1), (15, -1)]:
        p.line([(x, 14 + y), (x - reach * sign, 21)], "#6d2f33", 2)
        p.line([(x + 2, 14 + y), (x + 2 + reach * sign, 21)], "#45233a", 2)
    p.line([(4, 12 + y), (0, 8 + y + i % 2)], hide, 2)
    p.ball(6, 13 + y, 3.6, 3.6, hide)
    p.ball(14, 12.5 + y, 4.4, 3.6, hide)
    p.box(5, 11 + y, 10, 3, hide)
    for x in (9, 11, 13):
        p.dot(x, 12 + y, BONE, 1, 3)
    p.dot(5, 12 + y, STEEL, 3, 2)
    for x in (4, 8, 12):
        p.poly([(x, 10 + y), (x - 1, 6 + y), (x + 2, 10 + y)], "#45233a")
    p.ball(18, 9 + y, 3.6, 2.8, hide)
    p.poly([(18, 7 + y), (23, 9 + y), (23, 11 + y), (17, 12 + y)], hide)
    p.dot(20, 11 + y, BONE, 3)
    p.poly([(18, 7 + y), (15, 6 + y), (12, 2 + y), (16, 4 + y)], BONE)
    p.dot(19, 8 + y, ROT, 2)


def tank(p: Pen, i: int) -> None:
    """A tall knight of bright steel. Its bull-horned helm is a furnace with a grille for
    a jaw, so the fire is in its face and not in its chest like the colossus."""
    y, _, _ = step(i)
    plate = "#7f97bd"
    feet(p, i, "#36425c", 3, 20)
    p.poly([(7, 13 + y), (16, 13 + y), (18, 20 + y), (5, 20 + y)], plate)
    p.poly([(7, 13 + y), (9, 13 + y), (9, 20 + y), (5, 20 + y)], light(plate))
    p.poly([(15, 13 + y), (16, 13 + y), (18, 20 + y), (15, 20 + y)], dark(plate))
    p.d.line((5, 18 + y, 18, 18 + y), "#dfeaff")
    for s in (-1, 1):
        p.ball(11.5 + s * 6.5, 14.5 + y, 2.4, 2.6, light(plate) if s < 0 else plate)
        p.poly(
            [
                (11.5 + s * 4, 6 + y),
                (11.5 + s * 8, 6 + y),
                (11.5 + s * 10.5, 2 + y),
                (11.5 + s * 10, 0 + y),
                (11.5 + s * 7, 3 + y),
                (11.5 + s * 4, 3 + y),
            ],
            "#4a4250",
        )
        p.dot(11.5 + s * 10 - 0.5, 0 + y, BONE, 1, 2)
    p.poly(
        [
            (7, 2 + y),
            (16, 2 + y),
            (17, 10 + y),
            (14, 16 + y),
            (9, 16 + y),
            (6, 10 + y),
        ],
        INK,
    )
    p.poly(
        [(8, 1 + y), (15, 1 + y), (16, 9 + y), (14, 15 + y), (9, 15 + y), (7, 9 + y)],
        plate,
    )
    p.poly([(8, 1 + y), (10, 1 + y), (9, 11 + y), (7, 9 + y)], "#dfeaff")
    p.poly(
        [(8, 5 + y), (15, 5 + y), (15, 11 + y), (14, 13 + y), (9, 13 + y), (8, 11 + y)],
        INK,
    )
    p.dot(11, 0 + y, "#dfeaff", 2, 6)
    for s, x in ((-1, 9), (1, 13)):
        p.dot(x, 6 + y, ROT, 2)
        p.dot(x + (s > 0), 5 + y, ROT)
    heat = ["#ff5a2a", "#ff8a35", "#ffc95c", "#ff8a35"][i]
    for x, h in ((8, 3), (10, 5), (13, 5), (15, 3)):
        p.dot(x, 8 + y, heat, 1, h)


def flyer(p: Pen, i: int) -> None:
    """A fallen angel on rotting wings, with a cracked halo."""
    up = [5, 1, -4, 1][i]
    y = [1, 0, -1, 0][i]
    for s in (-1, 1):
        root = 12 + s * 2
        p.poly(
            [
                (root, 9 + y),
                (12 + s * 7, 7 - up + y),
                (12 + s * 11, 6 - up + y),
                (12 + s * 11, 12 - up // 2 + y),
                (12 + s * 9, 10 - up // 3 + y),
                (12 + s * 8, 15 - up // 3 + y),
                (12 + s * 6, 12 + y),
                (12 + s * 4, 16 + y),
                (root, 14 + y),
            ],
            "#56607e",
        )
        p.line(
            [(root, 9 + y), (12 + s * 7, 7 - up + y), (12 + s * 11, 6 - up + y)], BONE
        )
        p.line([(12 + s * 4, 10 + y), (12 + s * 8, 13 - up // 3 + y)], "#8b97b8")
    p.poly(
        [(9, 9 + y), (14, 9 + y), (15, 16 + y), (12, 22 + y), (9, 16 + y)], "#b9a99a"
    )
    p.dot(9, 13 + y, RUST, 6, 2)
    p.ball(12, 7 + y, 3, 3, "#d8cbbb")
    p.dot(10, 7 + y, INK, 2, 2)
    p.dot(13, 7 + y, INK, 2, 2)
    p.dot(10, 7 + y, ROT)
    p.dot(13, 7 + y, ROT)
    p.line([(9, 2 + y), (11, 1 + y)], "#c9a24a")
    p.line([(13, 2 + y), (15, 3 + y)], "#c9a24a")


def swarm(p: Pen, i: int) -> None:
    """A clockwork scarab, small enough to come in dozens."""
    for k, x in enumerate((7, 11, 15)):
        lift = (i + k) % 2
        p.line([(x, 17), (x - 3 + lift, 20)], "#45233a")
        p.line([(x + 2, 17), (x + 4 - lift, 20)], "#45233a")
    p.ball(12, 15, 5.5, 4, "#b5763a")
    p.d.line((12, 11, 12, 18), INK)
    p.dot(8, 14, "#6d3a2a", 3)
    p.dot(14, 14, "#6d3a2a", 3)
    p.dot(10, 17, ROT if i % 2 else "#8fae3a")
    p.dot(14, 17, "#8fae3a" if i % 2 else ROT)
    p.ball(12, 10, 3, 2, "#5d5a6c")
    p.dot(10, 10, ROT)
    p.dot(13, 10, ROT)
    p.line([(10, 8), (8, 5 + i % 2), (10, 4 + i % 2)], BONE)
    p.line([(14, 8), (16, 5 + i % 2), (14, 4 + i % 2)], BONE)


def stealth(p: Pen, i: int) -> None:
    """A cloak with nothing in it but eyes and two knives."""
    y = [0, -1, 0, 1][i]
    color = "#41505a"
    p.poly([(12, 0 + y), (18, 7 + y), (20, 18), (4, 18), (6, 7 + y)], color)
    p.poly([(12, 0 + y), (8, 7 + y), (5, 18), (10, 18)], "#73868e")
    for k in range(5):
        x = 4 + k * 3 + round(sin(i * pi / 2 + k))
        p.line([(x + 1, 18), (x + 1, 20 + (k + i) % 3)], color, 2)
    p.d.ellipse((8, 4 + y, 16, 12 + y), "#120e26")
    p.dot(9, 7 + y, ROT, 2)
    p.dot(13, 7 + y, ROT, 2)
    for s in (-1, 1):
        p.line([(12 + s * 6, 14 + y), (12 + s * 10, 9 + y)], "#dfe9ff")
        p.dot(12 + s * 6 - (s < 0), 14 + y, RUST, 2, 2)


def breaker(p: Pen, i: int) -> None:
    """A bull-horned brute whose steam maul is bigger than its head."""
    y, _, _ = step(i)
    hide = "#c06a35"
    feet(p, i, "#5a2f34", 3, 20)
    p.line([(18, 19 + y), (19, 6 + y)], WOOD, 2)
    p.box(13, 0 + y, 11, 7, "#5d6480")
    p.box(13, 0 + y, 2, 7, "#aeb8d0")
    p.box(22, 0 + y, 2, 7, "#aeb8d0")
    p.dot(17, 3 + y, ROT, 3)
    p.ball(10.5, 15 + y, 7, 5.5, hide)
    p.line([(5, 11 + y), (15, 19 + y)], "#45233a", 2)
    p.ball(9, 9 + y, 4, 3.6, hide)
    p.line([(5, 8 + y), (2, 7 + y), (1, 3 + y)], BONE, 2)
    p.line([(11, 6 + y), (12, 3 + y)], BONE, 2)
    glare(p, 9, 9 + y, 2)
    p.dot(7, 11 + y, INK, 5)
    p.dot(7, 11 + y, BONE)
    p.dot(11, 11 + y, BONE)
    p.ball(18, 14 + y, 2.2, 2.2, hide)


def siege_golem(p: Pen, i: int) -> None:
    """A landslide of sandstone blocks, bent double, dragging a wrecking ball."""
    y, left, right = step(i)
    rock = "#c39a5c"
    p.box(2, 19 - left, 6, 4, dark(rock))
    p.box(11, 19 - right, 6, 4, dark(rock))
    p.box(0, 9 + y, 8, 10, rock)
    p.box(7, 11 + y, 10, 8, dark(rock))
    p.box(2, 3 + y, 9, 7, light(rock))
    p.box(10, 5 + y, 7, 7, rock)
    p.d.line((0, 15 + y, 16, 15 + y), SLAG)
    p.d.line((0, 16 + y, 16, 16 + y), "#8d847d")
    p.line([(4, 3 + y), (6, 6 + y), (5, 9 + y)], "#6d4a35")
    p.box(13, 7 + y, 7, 5, light(rock))
    p.dot(14, 8 + y, INK, 6, 2)
    p.dot(15, 9 + y, ROT)
    p.dot(18, 9 + y, ROT)
    swing = [0, 1, 0, -1][i]
    p.line([(12, 14 + y), (17, 15 + y)], "#8d847d", 2)
    p.ball(19, 18 + swing, 4, 4, SLAG)
    p.dot(17, 16 + swing, "#b0a69e", 2, 2)
    for x, z in [(19, 14), (22, 18), (15, 19)]:
        p.dot(x, z + swing, "#d8cec4")


def battering_ram(p: Pen, i: int) -> None:
    """A steam ram with a demon's iron head and curled horns."""
    y = i % 2
    p.box(3, 2 + y, 3, 6, SLAG)
    steam(p, 3, 1, i, "#6b6474")
    p.poly([(1, 11 + y), (3, 7 + y), (13, 5 + y), (17, 11 + y)], RUST)
    p.line([(3, 7 + y), (13, 5 + y)], light(RUST))
    p.box(1, 11 + y, 17, 5, "#5d5a6c")
    for x in (3, 7, 11):
        p.dot(x, 12 + y, "#aeb8d0")
    p.ball(19, 12.5 + y, 3.8, 4.4, STEEL)
    p.d.arc((13, 5 + y, 21, 14 + y), 100, 340, BONE, 2)
    p.dot(20, 11 + y, INK, 3)
    p.dot(20, 11 + y, ROT, 2)
    p.dot(21, 15 + y, INK, 2)
    for x in (6, 14):
        p.ball(x, 19, 3.4, 3.4, "#4a3a42")
        for k in range(2):
            a = i * pi / 8 + k * pi / 2
            reach = (2.2 * cos(a), 2.2 * sin(a))
            p.line([(x - reach[0], 19 - reach[1]), (x + reach[0], 19 + reach[1])], RUST)
        p.dot(x, 19, BONE)


def healer(p: Pen, i: int) -> None:
    """A fallen priest under a broken halo. The lamp mends whoever it lights."""
    y, _, _ = step(i)
    robe = "#4c8a6a"
    p.poly([(8, 11 + y), (15, 11 + y), (18, 22), (5, 22)], robe)
    p.poly([(8, 11 + y), (11, 11 + y), (9, 22), (5, 22)], light(robe))
    for x in (6, 10, 14):
        p.dot(x, 21, INK, 1, 2)
    p.dot(11, 14 + y, CREAM, 2, 6)
    p.dot(9, 16 + y, CREAM, 6, 2)
    p.poly([(6, 12 + y), (12, 2 + y), (18, 12 + y)], robe)
    p.line([(6, 12 + y), (12, 2 + y)], light(robe))
    p.ball(12, 9 + y, 3.4, 3, "#120e26")
    p.dot(10, 8 + y, ROT, 2)
    p.dot(13, 8 + y, ROT, 2)
    p.d.arc((6, 0 + y, 17, 5 + y), 150, 330, "#c9a24a")
    p.line([(20, 22), (20, 4 + y), (22, 3 + y)], WOOD)
    glow = ["#8dffc0", "#b9ffd9", "#f2ffe9", "#b9ffd9"][i]
    p.ball(21, 8 + y, 2.2, 2.6, "#3fd08a")
    p.dot(20, 7 + y, glow, 2, 2)
    p.dot(17 + i, 3, "#8dffc0")
    p.dot(3, 14 - i * 2, "#8dffc0")


def shielded(p: Pen, i: int) -> None:
    """A hell knight behind a ward as tall as itself."""
    y, _, _ = step(i)
    blue = "#3f66c8"
    feet(p, i, "#2c2f4c")
    p.box(9, 11 + y, 10, 9, "#5d5a6c")
    p.ball(19, 12 + y, 2.6, 2.6, RUST)
    p.ball(14, 7 + y, 4.6, 4.4, "#69645f")
    horn(p, 11, 4 + y, -2, 4)
    horn(p, 17, 4 + y, 2, 4)
    p.dot(12, 7 + y, INK, 7, 2)
    p.dot(13, 7 + y, ROT, 2)
    p.dot(16, 7 + y, ROT, 2)
    p.poly([(0, 7 + y), (12, 7 + y), (12, 17 + y), (6, 22), (0, 17 + y)], "#9fd0ff")
    p.poly([(1, 8 + y), (11, 8 + y), (11, 16 + y), (6, 21), (1, 16 + y)], blue)
    p.poly([(2, 9 + y), (5, 9 + y), (5, 18 + y), (2, 15 + y)], light(blue))
    rune = ["#9fe4ff", "#d8f6ff", "#ffffff", "#d8f6ff"][i]
    p.poly([(6, 10 + y), (9, 13 + y), (6, 17 + y), (3, 13 + y)], rune)
    p.poly([(6, 12 + y), (7, 13 + y), (6, 15 + y), (5, 13 + y)], blue)


def imp_face(p: Pen, x: int, y: int, color: str) -> None:
    """One horned head. The splitter wears three of them and its shards are one each."""
    p.ball(x, y, 4, 3.6, color)
    p.line([(x - 3, y - 2), (x - 4, y - 5)], BONE)
    p.line([(x + 3, y - 2), (x + 4, y - 5)], BONE)
    p.dot(x - 2, y - 1, INK, 2, 2)
    p.dot(x + 1, y - 1, INK, 2, 2)
    p.dot(x - 2, y, ROT)
    p.dot(x + 2, y, ROT)
    p.dot(x - 2, y + 2, INK, 5)
    p.dot(x - 1, y + 2, BONE)
    p.dot(x + 1, y + 2, BONE)


def splitter(p: Pen, i: int) -> None:
    """Three imps chained into one body, each pulling its own way."""
    pull = [0, 1, 0, -1][i]
    feet(p, i, "#5a4a2c", 5)
    p.ball(12, 16, 9.5, 5, "#8c7f3c")
    imp_face(p, 6, 13 + pull, "#a89a48")
    imp_face(p, 18, 13 - pull, "#a89a48")
    imp_face(p, 12, 9, "#c4b45a")
    for x in range(4, 21, 3):
        p.dot(x, 18 + (x // 3) % 2, "#aeb8d0", 2)


def mini(p: Pen, i: int) -> None:
    """A single imp, loose and furious, with its broken chain."""
    hop = [0, 2, 0, 1][i]
    p.line([(10, 18), (9 - i % 2, 21)], "#5a4a2c", 2)
    p.line([(14, 18), (14 + i % 2, 21)], "#5a4a2c", 2)
    imp_face(p, 12, 16 - hop, "#c4b45a")
    p.dot(17, 17 - hop + i % 2, "#aeb8d0", 2)
    p.dot(19, 18 - hop + i % 2, "#aeb8d0", 2)


def regen(p: Pen, i: int) -> None:
    """A stitched hulk. New flesh swells out as fast as it is cut away."""
    y, left, right = step(i)
    flesh = "#2f8f86"
    feet(p, i, "#28405a")
    p.ball(12, 14 + y, 7.5, 6.5, flesh)
    p.ball(4, 14 + y + left / 2, 2.6, 4, flesh)
    p.ball(20, 14 + y + right / 2, 2.6, 4, flesh)
    p.ball(12, 6 + y, 4, 3.6, flesh)
    glare(p, 12, 6 + y, 2)
    p.dot(10, 8 + y, INK, 5)
    p.line([(7, 11 + y), (16, 18 + y)], "#174a55")
    for k in range(3):
        p.dot(8 + k * 3, 11 + k * 3 + y, BONE, 1, 3)
    swell = [1.6, 2.2, 2.8, 2.2][i]
    for x, z in [(5, 7), (19, 8), (7, 18)]:
        p.ball(x, z + y, swell, swell, "#7fe0a0")
        p.dot(x, z - 1 + y, "#e4ffd8")


def boss_golem(p: Pen, i: int) -> None:
    """A toppled angel of stone that got up again. The cracks knit as it walks."""
    y, left, right = step(i)
    stone = "#a29c8c"
    for s in (-1, 1):
        p.poly(
            [
                (16 + s * 5, 12 + y),
                (16 + s * 10, 2 + y),
                (16 + s * 14, 3 + y),
                (16 + s * 12, 6 + y),
                (16 + s * 15, 8 + y),
                (16 + s * 11, 12 + y),
            ],
            "#7d776a",
        )
        p.line([(16 + s * 6, 10 + y), (16 + s * 10, 3 + y)], "#d6d0c0")
    p.box(8, 25 - left, 7, 6, dark(stone))
    p.box(17, 25 - right, 7, 6, dark(stone))
    p.box(8, 12 + y, 16, 13, stone)
    p.poly([(8, 25 + y), (12, 18 + y), (15, 25 + y)], dark(stone))
    p.ball(4.5, 17 + y + left / 2, 4, 6, stone)
    p.ball(27, 17 + y + right / 2, 4, 6, stone)
    p.box(1, 21 + y, 7, 6, light(stone))
    p.box(24, 21 + y, 7, 6, light(stone))
    p.box(11, 3 + y, 10, 10, light(stone))
    p.dot(11, 3 + y, stone, 10, 2)
    p.dot(12, 6 + y, INK, 3, 3)
    p.dot(17, 6 + y, INK, 3, 3)
    p.dot(13, 7 + y, ROT, 2)
    p.dot(17, 7 + y, ROT, 2)
    p.dot(14, 11 + y, INK, 4)
    crack = ["#8fae3a", ROT, "#f4ffc0", ROT][i]
    p.line([(16, 13 + y), (14, 16 + y), (18, 19 + y), (16, 23 + y)], crack)
    p.line([(18, 19 + y), (22, 17 + y)], crack)
    p.line([(26, 14 + y), (28, 18 + y)], crack)
    p.line([(20, 3 + y), (18, 5 + y)], crack)


def swarm_queen(p: Pen, i: int) -> None:
    """An iron wasp. Her belly is a hatchery with lit cells."""
    beat = [4, 0, -3, 0][i]
    y = [0, -1, 0, 1][i]
    for s in (-1, 1):
        wing: list[tuple[float, float]] = [
            (16 + s * 4, 13 + y),
            (16 + s * 12, 6 - beat + y),
            (16 + s * 15, 10 - beat // 2 + y),
            (16 + s * 10, 17 + y),
        ]
        p.poly(wing, "#8f9ab0")
        p.line([wing[0], wing[1]], BONE)
        p.line([wing[0], wing[2]], SLAG)
        p.line([(16 + s * 5, 18 + y), (16 + s * 10, 20 + y), (16 + s * 9, 25 + y)], INK)
    p.ball(16, 21 + y, 6.5, 8, "#a3622e")
    for k in range(3):
        p.d.line((10, 18 + k * 4 + y, 22, 18 + k * 4 + y), "#3a2436")
        for x in (12, 15, 18):
            lit = (x // 3 + k + i) % 4 == 0
            p.dot(x, 19 + k * 4 + y, "#f4ffc0" if lit else ROT, 2, 2)
    p.poly([(14, 28 + y), (16, 31), (18, 28 + y)], BONE)
    p.ball(16, 12 + y, 5, 3.6, "#5d5a6c")
    p.ball(16, 8 + y, 4.6, 4, "#a3622e")
    for x, h in [(10, 5), (13, 7), (16, 8), (19, 7), (22, 5)]:
        p.line([(16 + (x - 16) // 2, 5 + y), (x, max(0, 7 - h + y))], BONE)
    p.poly([(11, 7 + y), (15, 9 + y), (12, 10 + y)], ROT)
    p.poly([(21, 7 + y), (17, 9 + y), (20, 10 + y)], ROT)
    p.line([(14, 11 + y), (13, 13 + y)], BONE)
    p.line([(18, 11 + y), (19, 13 + y)], BONE)


def frost_wyrm(p: Pen, i: int) -> None:
    """A dead wyrm frozen round an iron spine, rearing over its own coils."""
    ice, bone = "#3f86b8", "#dcecf4"
    sway = [0, 1, 0, -1][i]
    p.ball(16, 26, 12, 4.5, dark(ice))
    p.ball(15, 23, 10, 4, ice)
    for x in range(6, 25, 4):
        p.line([(x, 21), (x + 1, 26)], bone)
    spine = [
        (21 + sway * 0.4, 21),
        (23 + sway * 0.6, 17),
        (20 + sway * 0.8, 13),
        (16 + sway, 10),
    ]
    for k, (x, y) in enumerate(spine):
        p.ball(x, y, 4.6 - k * 0.3, 3.8, ice)
        p.poly([(x + 2, y - 3), (x + 9, y - 6), (x + 4, y + 1)], "#c9f4ff")
        p.line([(x - 3, y), (x + 1, y + 2)], bone)
    hx = 11 + sway
    p.ball(hx, 8, 6, 4.2, bone)
    p.poly([(hx - 3, 6), (hx - 10, 9), (hx - 9, 11), (hx, 11)], bone)
    p.poly([(hx - 1, 12), (hx - 8, 14), (hx - 6, 16), (hx + 2, 13)], bone)
    p.line([(hx - 8, 11), (hx - 1, 12)], INK)
    for x in (hx - 8, hx - 5, hx - 2):
        p.dot(x, 11, "#ffffff", 1, 2)
    p.line([(hx + 3, 5), (hx + 7, 3), (hx + 11, 0)], "#7f8fa8", 2)
    p.line([(hx, 4), (hx + 3, 0)], "#7f8fa8", 2)
    p.dot(hx - 3, 6, INK, 4, 3)
    p.dot(hx - 2, 7, ROT, 2)
    p.dot(max(0, 3 - i), 17 + i, "#dff8ffc0", 3, 2)
    p.dot(5 - i, 20 - i % 2, "#dff8ffa0", 2, 2)


def phase_phantom(p: Pen, i: int) -> None:
    """A seraph that lost its body: a cracked mask, claws and tattered wings of smoke."""
    y = [0, -1, 0, 1][i]
    smoke = "#5a6a6c"
    for s in (-1, 1):
        for k, (x, z) in enumerate([(14, 1), (15, 8), (12, 14)]):
            flap = round(sin(i * pi / 2 + k)) * s
            p.poly(
                [
                    (16 + s * 4, 9 + k * 2 + y),
                    (16 + s * x, z + y + flap),
                    (16 + s * 6, 15),
                ],
                [light(smoke), smoke, dark(smoke)][k],
            )
    p.poly(
        [(16, 3 + y), (23, 11 + y), (22, 23), (16, 28), (10, 23), (9, 11 + y)], smoke
    )
    for k in range(4):
        x = 9 + k * 4 + round(1.5 * sin(i * pi / 2 + k * 1.4))
        p.poly([(x, 22), (x + 4, 22), (x + 1, 28 + (k + i) % 4)], smoke)
    p.ball(16, 11 + y, 5.4, 6.8, BONE)
    p.poly([(11, 9 + y), (15, 11 + y), (12, 13 + y)], "#120e26")
    p.poly([(21, 9 + y), (17, 11 + y), (20, 13 + y)], "#120e26")
    p.dot(13, 11 + y, ROT)
    p.dot(19, 11 + y, ROT)
    p.line([(17, 4 + y), (18, 7 + y), (16, 9 + y)], "#6b5a58")
    p.dot(14, 15 + y, "#120e26", 5)
    for s in (-1, 1):
        hx, hy = 16 + s * 11, 20 + round(2 * sin(i * pi / 2 + s))
        p.ball(hx, hy, 2.2, 2, BONE)
        for k in (-1, 1):
            p.line([(hx + k, hy + 1), (hx + k * 2, hy + 4)], BONE)


def necromancer(p: Pen, i: int) -> None:
    """A crowned skull in a grave shroud, with a lantern of borrowed souls."""
    y = [0, 1, 0, 1][i]
    robe = "#3d4a4c"
    p.poly([(16, 1 + y), (23, 9 + y), (26, 30), (5, 30), (9, 9 + y)], robe)
    p.poly([(16, 1 + y), (10, 9 + y), (6, 30), (12, 30), (13, 12 + y)], "#6d7f7c")
    for x in range(6, 26, 4):
        p.dot(x, 28 + (x // 4 + i) % 2, INK, 1, 3)
    for k in range(3):
        p.line([(12, 19 + k * 3 + y), (16, 20 + k * 3 + y), (20, 19 + k * 3 + y)], BONE)
    p.d.ellipse((10, 4 + y, 22, 16 + y), "#120e26")
    p.ball(16, 10 + y, 4.6, 4.2, BONE)
    p.box(14, 13 + y, 5, 3, BONE)
    p.dot(13, 9 + y, INK, 2, 3)
    p.dot(17, 9 + y, INK, 2, 3)
    p.dot(13, 10 + y, ROT, 2)
    p.dot(17, 10 + y, ROT, 2)
    p.dot(15, 14 + y, INK, 1, 2)
    p.dot(17, 14 + y, INK, 1, 2)
    for x, tip in [(11, 8), (14, 13), (18, 19), (21, 24)]:
        p.line([(x, 5 + y), (tip, 0 + y)], "#8f7a4a")
    p.line([(28, 30), (28, 4 + y)], WOOD, 2)
    p.line([(28, 4 + y), (24, 3 + y)], WOOD)
    glow = ["#5fe07a", "#8dff9a", "#e5ffd0", "#8dff9a"][i]
    p.box(22, 5 + y, 5, 7, "#5d5a6c")
    p.dot(23, 6 + y, "#5fe07a", 3, 5)
    p.dot(24, 7 + y, glow, 1, 3)
    p.dot(4, 24 - i * 3, "#8dff9a")
    p.dot(7, 20 - i * 2, "#5fe07a")


def iron_colossus(p: Pen, i: int) -> None:
    """A walking foundry with a horned helm and fists like anvils."""
    y, left, right = step(i)
    iron = "#4c4a50"
    for x in (7, 22):
        p.box(x, 3 + y, 4, 9, SLAG)
        p.box(x - 1, 3 + y, 6, 2, "#69645f")
    steam(p, 8, 2, i, "#6b6474")
    steam(p, 22, 2, (i + 2) % 4, "#6b6474")
    p.box(6, 24 - left, 8, 7, "#36333a")
    p.box(18, 24 - right, 8, 7, "#36333a")
    p.box(6, 11 + y, 20, 13, iron)
    p.ball(4.5, 13 + y, 4, 4.5, "#77726e")
    p.ball(27, 13 + y, 4, 4.5, "#77726e")
    p.box(1, 18 + y + left // 2, 7, 9, "#69645f")
    p.box(24, 18 + y + right // 2, 7, 9, "#69645f")
    p.box(11, 3 + y, 10, 9, "#77726e")
    p.line([(11, 5 + y), (8, 3 + y), (8, 0 + y)], BONE, 2)
    p.line([(20, 5 + y), (23, 3 + y), (23, 0 + y)], BONE, 2)
    p.dot(12, 6 + y, INK, 8, 2)
    p.dot(13, 6 + y, ROT, 2)
    p.dot(17, 6 + y, ROT, 2)
    for x in (13, 15, 17):
        p.dot(x, 9 + y, INK, 1, 2)
    heat = ["#d8642a", "#ff8a35", "#ffc95c", "#ff8a35"][i]
    p.dot(10, 14 + y, INK, 12, 8)
    p.dot(11, 15 + y, heat, 10, 6)
    p.dot(13, 18 + y, "#ffe9a0", 6, 2)
    for x in (12, 15, 18, 20):
        p.dot(x, 14 + y, INK, 1, 8)
    for x, z in [(7, 12), (24, 12), (7, 22), (24, 22), (3, 20), (28, 20)]:
        p.dot(x, z + y, "#d7deee")


# Castles: 40 x 40, filling the canvas's width and standing on its bottom edge.


def turret(p: Pen, x: int, y: int, w: int, wall: str, roof: str, lit: str) -> None:
    p.box(x, y, w, 38 - y, wall)
    p.poly([(x - 1, y), (x + w // 2, y - 8), (x + w, y)], roof)
    p.line([(x - 1, y), (x + w // 2, y - 8)], light(roof))
    p.box(x - 1, y, w + 2, 2, light(wall))
    p.dot(x + w // 2 - 1, y + 5, lit, 2, 4)


def clock(p: Pen, x: int, y: int, i: int, rim: str, face: str, hand: str) -> None:
    """A dial in a turning cog."""
    gear(p, x, y, 5.4, i / 4, rim, 10)
    p.ball(x, y, 3.6, 3.6, face)
    p.line([(x, y), (x, y - 3)], hand)
    p.line([(x, y), (x + 2, y + (i > 1))], hand)


def keep(p: Pen, i: int) -> None:
    """The unclaimed keep, for a player with no side: plain stone, slate and one brass clock."""
    wall, roof = "#8f8c9e", "#4f5a78"
    turret(p, 3, 18, 7, wall, roof, EYE)
    turret(p, 30, 18, 7, wall, roof, EYE)
    p.box(12, 9, 16, 20, "#a3a0b2")
    for x in (12, 17, 23):
        p.box(x, 6, 5, 4, light(wall))
    clock(p, 20, 16, i, BRASS, CREAM, INK)
    # Mirrored, and inside columns 1 to 38 so the outline fits on both edges.
    for x in (1, 7, 13, 23, 29, 35):
        p.box(x, 25, 4, 3, light(wall))
    p.box(1, 27, 38, 12, wall)
    for row, y in enumerate((30, 34)):
        for x in range(3 + row * 4, 37, 8):
            p.d.line((x, y, min(x + 4, 37), y), dark(wall))
    p.d.pieslice((14, 25, 25, 38), 180, 360, INK)
    p.dot(14, 31, INK, 12, 8)
    p.dot(16, 31, "#6d4a3a", 8, 8)
    p.dot(18, 34, ["#ffb84d", "#ffc766", "#ffdf8c", "#ffc766"][i], 4, 5)
    for y in (32, 36):
        p.d.line((16, y, 23, y), "#4a4558")


def keep_light(p: Pen, i: int) -> None:
    """The Radiant Order's clockwork cathedral, winged, with a cog for a halo."""
    wall, roof = "#f1e8d3", "#d9a441"
    beat = [0, 0, 1, 1][i]
    for s in (-1, 1):
        for k, (x, y) in enumerate([(18, 10), (17, 14), (14, 17)]):
            tone = "#dff0f8" if k % 2 == 0 else "#a9cfe4"
            p.poly(
                [(20 + s * 6, 15 + k * 2), (20 + s * x, y + beat), (20 + s * 7, 21)],
                tone,
            )
        p.line([(20 + s * 6, 14), (20 + s * 13, 12), (20 + s * 18, 9 + beat)], GOLD)
    for x in (1, 32):
        p.box(x, 23, 7, 15, wall)
        p.poly([(x, 23), (x + 3, 12), (x + 6, 23)], roof)
        p.line([(x, 23), (x + 3, 12)], light(roof))
        p.dot(x + 3, 26, GLASS, 1, 5)
    p.box(13, 14, 14, 24, wall)
    p.poly([(12, 14), (19, 3), (20, 3), (27, 14)], roof)
    p.line([(12, 14), (19, 3)], light(roof))
    for x in (12, 26):
        p.box(x, 11, 3, 12, wall)
        p.poly([(x, 11), (x + 1, 6), (x + 2, 11)], GOLD)
    for k in range(10):
        a = (k + i / 4) * tau / 10
        p.dot(19.5 + 6.5 * cos(a), 3 + 2.4 * sin(a), "#fff3b8" if k % 2 else GOLD, 2)
    clock(p, 20, 18, i, GOLD, "#dff6ff", "#24507c")
    p.box(1, 28, 38, 11, wall)
    p.box(1, 27, 38, 2, BRASS)
    for x in (5, 9, 29, 33):
        p.dot(x, 31, INK, 3, 6)
        p.dot(x + 1, 30, INK)
        p.dot(x + 1, 31, GLASS, 1, 5)
    p.poly([(13, 38), (13, 32), (19, 25), (20, 25), (26, 32), (26, 38)], GOLD)
    p.poly([(15, 38), (15, 33), (19, 28), (20, 28), (24, 33), (24, 38)], INK)
    glow = ["#5cc0ea", "#8adcf8", "#dff8ff", "#8adcf8"][i]
    p.poly([(17, 38), (17, 34), (19, 31), (20, 31), (22, 34), (22, 38)], glow)
    p.d.line((1, 38, 38, 38), "#b9ab95")


def keep_dark(p: Pen, i: int) -> None:
    """The Shadow Covenant's foundry: a horned furnace between smoking stacks."""
    wall = IRON
    for x, y, w in [(3, 9, 6), (31, 13, 6), (10, 14, 4)]:
        p.box(x, y, w, 29 - y, wall)
        p.box(x - 1, y, w + 2, 3, RIM)
        p.dot(x + 1, y, ["#c23a22", "#ff7a2a", "#ffb03c", "#ff7a2a"][i], w - 2)
        p.d.line((x, y + 7, x + w - 1, y + 7), RED)
    steam(p, 4, 7, i, "#7a6a80")
    steam(p, 32, 11, (i + 2) % 4, "#7a6a80")
    p.poly([(12, 28), (14, 11), (26, 11), (28, 28)], wall)
    p.poly([(12, 28), (14, 11), (17, 11), (17, 28)], light(wall))
    for s in (-1, 1):
        p.poly(
            [
                (20 + s * 4, 14),
                (20 + s * 11, 10),
                (20 + s * 10, 1),
                (20 + s * 7, 7),
                (20 + s * 3, 9),
            ],
            "#6d6385",
        )
        p.line([(20 + s * 3, 9), (20 + s * 7, 7), (20 + s * 10, 1)], RIM)
    spikes(p, [20], 11, 7, RIM)
    glow = ["#8a4fd0", "#b070f0", "#e2b8ff", "#b070f0"][i]
    for s in (-1, 1):
        p.poly([(20 + s * 2, 17), (20 + s * 6, 14), (20 + s * 6, 18)], INK)
        p.dot(20 + s * 4 - (s < 0), 16, glow, 2, 2)
    gear(p, 20, 23, 4.4, i / 4, RIM)
    p.ball(20, 23, 2.4, 2.4, RUNE[i])
    spikes(p, [3, 8, 32, 37], 28, 5, RIM)
    p.box(1, 28, 38, 11, wall)
    p.box(1, 27, 38, 2, RIM)
    for x in (3, 7, 31, 35):
        p.dot(x, 30, INK, 3, 3)
        p.dot(x, 31, ["#d9432a", "#ff7a2a"][i % 2], 3)
    runelight(p, 2, 34, 36, i)
    p.d.pieslice((11, 26, 28, 46), 180, 360, INK)
    p.dot(11, 36, INK, 18, 3)
    heat = ["#c23a22", "#ff7a2a", "#ffb03c", "#ff7a2a"][i]
    p.d.pieslice((14, 30, 25, 46), 180, 360, heat)
    p.dot(17, 35, "#ffe08a", 6, 4)
    for x in range(13, 28, 4):
        p.poly(
            [(x - 1, 28 + abs(x - 20) // 4), (x + 2, 28 + abs(x - 20) // 4), (x, 33)],
            BONE,
        )
    p.d.line((1, 38, 38, 38), INK)


SIDES = ("light", "dark")
# The same order as TOWER_ROWS in ui/components/board_painter.gd.
TOWERS: dict[str, tuple[Drawing, Drawing]] = {
    "archer": (archer_light, archer_dark),
    "cannon": (cannon_light, cannon_dark),
    "frost": (frost_light, frost_dark),
    "flame": (flame_light, flame_dark),
    "lightning": (lightning_light, lightning_dark),
    "support": (support_light, support_dark),
    "wall": (wall_light, wall_dark),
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
    """One row per unit and one column per frame, plus each first frame on its own.

    A key that ends in a side's name gets that side's aura.
    """
    atlas = Image.new("RGBA", (cell * FRAMES, cell * len(units)))
    for row, (key, draw) in enumerate(units.items()):
        for i in range(FRAMES):
            pen = Pen(side(key))
            draw(pen, i)
            frame = pen.outlined(AURAS.get(key.rpartition("_")[2], ""))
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
    for k, side in enumerate(SIDES):
        skins = {f"{key}_{side}": pair[k] for key, pair in TOWERS.items()}
        sheet(f"towers_{side}", skins, CELL, lambda _: CELL)
    sheet("enemies", ENEMIES, CELL, lambda key: CELL if key in BOSSES else 24)
    sheet("castles", CASTLES, 40, lambda _: 40)
    portal()

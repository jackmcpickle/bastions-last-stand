"""Build 20 original 24-frame pixel death sequences from the game's own sprites.

Run after unit_art.py. The motions are written for a 16-pixel body in a 48-pixel cell and
scaled to the 72-pixel cell. Bosses have larger bodies but move no farther, so their
pieces stay inside the cell.
"""

from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "assets/pixel"
COLORS = {
    "grunt": "ffad65",
    "runner": "ffdf78",
    "tank": "afc6ef",
    "flyer": "8deaff",
    "swarm": "ffb65c",
    "stealth": "a9c0c8",
    "breaker": "ff7246",
    "siege_golem": "ecc27e",
    "battering_ram": "e9ac69",
    "healer": "65ffb7",
    "shielded": "6cacff",
    "splitter": "cbfd64",
    "regen": "3ee5b4",
    "mini": "ffd85d",
    "boss_golem": "d4f25c",
    "swarm_queen": "ffe277",
    "frost_wyrm": "7ceeff",
    "phase_phantom": "d6e4dc",
    "necromancer": "b4ff87",
    "iron_colossus": "ffcf93",
}
SIDE, COUNT = 72, 24
REACH = SIDE / 48


def frame(name, sprite, i):
    rng = Random(739)
    im = Image.new("RGBA", (SIDE, SIDE))
    pen = ImageDraw.Draw(im)
    color = "#" + COLORS[name]
    t = max(0, (i - 1) / (COUNT - 2))
    arc = sin(t * pi)
    fade = min(1, 2.7 * (1 - t))
    unit = sprite.width / 16
    for row in range(sprite.height):
        for column in range(sprite.width):
            pixel = sprite.getpixel((column, row))
            x, y = int(column / unit), int(row / unit)
            if not pixel[3]:
                continue
            u, v = (column + 0.5) / unit - 8, (row + 0.5) / unit - 8
            side = -1 if u < 0 else 1
            noise = rng.uniform(-1, 1)
            if rng.random() > fade:
                continue
            dx = dy = 0
            if name == "grunt":  # Knees buckle, helmet tips to one side.
                dx, dy = (7 - v) * t * 0.55, (7 - v) * t
            elif name == "runner":  # Skid into a forward tumble.
                dx = 13 * t + u * (cos(t * 5) - 1) - v * sin(t * 5)
                dy = v * (cos(t * 5) - 1) + u * sin(t * 5) - 5 * arc + 5 * t
            elif name == "tank":  # Armor plates shear off the falling core.
                dx, dy = (
                    (side * t * 12, 8 * t * t - 7 * arc)
                    if abs(u) > 3
                    else (0, (7 - v) * t)
                )
            elif name == "flyer":
                dx, dy = (
                    (side * 10 * t, -10 * arc)
                    if abs(u) > 2
                    else (4 * sin(t * 6), 15 * t * t)
                )
            elif name == "swarm":
                dx, dy = u * t * 3, v * t * 2 - 6 * arc + noise * t * 6
            elif name == "stealth":  # Disappear in offset scan lines.
                dx, dy = (-1) ** y * 13 * t * t, -10 * t
                if t > (y + 1) / 18:
                    continue
            elif name == "breaker":
                dx, dy = (
                    side * arc * 10 + noise * 4 * t,
                    -12 * arc + 13 * t * t + noise * t * 6,
                )
            elif name == "siege_golem":
                layer = y // 4
                dx, dy = (
                    (-1) ** layer * layer * 3 * t,
                    (7 - v) * min(1, t * 1.8) - layer * arc,
                )
            elif name == "battering_ram":
                dx, dy = -12 * t + noise * t * 6, (7 - v) * t - (x % 4) * arc * 3
            elif name == "healer":  # Release the cross above the body.
                dx, dy = (
                    (0, -15 * t)
                    if 9 <= y <= 13 and min(pixel[:3]) > 205
                    else (-u * t, -8 * t + noise * t * 6)
                )
            elif name == "shielded":
                dx, dy = -u * t, (7 - v) * t * t
            elif name == "splitter":
                dx, dy = side * t * 13, -7 * abs(sin(t * pi * 2)) + 6 * t
            elif name == "regen":
                dx, dy = sin(v + t * 8) * 5 * t, (7 - v) * min(1, 2 * t) + noise * t * 2
            elif name == "mini":
                dx, dy = -u * t, -13 * arc - v * t
            elif name == "boss_golem":
                dx, dy = (x // 4 - 1.5) * 7 * t, (7 - v) * t - (3 - y // 4) * arc * 3
            elif name == "swarm_queen":
                dx, dy = (
                    (0, -10 * arc + 15 * t * t)
                    if y < 4
                    else (side * t * 12, (7 - v) * t)
                )
            elif name == "frost_wyrm":
                dx, dy = u * 1.2 * t, -6 * arc + noise * 5 * t + v * t / 2
            elif name == "phase_phantom":
                dx, dy = -u * min(t * 3, 1), v * arc * 1.6
            elif name == "necromancer":
                dx, dy = sin(t * 9 + v) * t * 7, -14 * t + noise * t * 6
            elif name == "iron_colossus":
                quadrant = x // 4
                dx = (quadrant - 1.5) * 6 * t
                dy = (7 - v) * min(1, t * 1.7) - (quadrant % 2) * arc * 8
            ink = "#fff5ce" if i == 1 else pixel
            if i > 2 and noise > 0.7:
                ink = color
            at = (
                SIDE / 2 - 0.5 + u * unit + dx * REACH,
                SIDE / 2 - 0.5 + v * unit + dy * REACH,
            )
            pen.point((round(at[0]), round(at[1])), ink)

    if i < 2 or i == COUNT - 1:
        return im
    if name in ("shielded", "phase_phantom", "iron_colossus"):
        radius = 9 + 12 * t if name != "phase_phantom" else 18 * (1 - t)
        for j in range(54):
            a = tau * j / 54 + t
            if j % 3 or t < 0.3:
                flat = 0.4 if name == "iron_colossus" else 1
                ring = (24 + radius * cos(a), 24 + radius * sin(a) * flat)
                pen.point((ring[0] * REACH, ring[1] * REACH), color)
    for j in range(12):
        a = j * tau / 12
        r = (7 + 13 * t) * (1 - 0.15 * (j % 3))
        px, py = 24 + r * cos(a), 24 + r * sin(a)
        if name in ("tank", "boss_golem", "siege_golem", "grunt", "battering_ram"):
            py = 31 - abs(sin(a)) * arc * 6
        if name in ("healer", "regen", "necromancer", "stealth"):
            py = 32 - (t * 27 + j * 5) % 28
        if name in ("runner", "mini"):
            px, py = 24 - 15 * t, 27 + sin(a) * 4
        if name == "swarm_queen":
            px, py = 24 + r * cos(a + t * 5), 24 + r * sin(a + t * 5)
        if t > 0.6 + j * 0.035:
            continue
        px, py = px * REACH, py * REACH
        if name in ("frost_wyrm", "breaker"):
            pen.line((px, py, px + 3 * cos(a), py + 3 * sin(a)), color)
        elif name in ("healer", "necromancer") and j % 3 == 0:
            pen.line((px - 1, py, px + 1, py), color)
            pen.line((px, py - 1, px, py + 1), color)
        else:
            pen.point((px, py), color if j % 3 else "#fff9da")
    return im


sheet = Image.new("RGBA", (SIDE * COUNT, SIDE * len(COLORS)))
for row, name in enumerate(COLORS):
    sprite = Image.open(ROOT / (name + ".png")).convert("RGBA")
    for i in range(COUNT):
        sheet.paste(frame(name, sprite, i), (i * SIDE, row * SIDE))
sheet.save(ROOT / "deaths.png")

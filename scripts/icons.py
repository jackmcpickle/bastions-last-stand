"""Draw the app and browser icons from each side's castle.

Run from the repo root after pixel_art.py. scripts/build-game also runs this on its
temporary copy, so exported icons always match the castle sprites.
"""

from pathlib import Path

from PIL import Image, ImageDraw

PIXEL = Path("assets/pixel")
OUT = Path("assets/icons")
# Sky top, sky bottom and ground. The Dark castle keeps a lit horizon so its
# near-black outline still shows on a dark home screen or tab bar.
SCENES = {
    "light": ((52, 104, 176), (150, 214, 240), "#3b6359"),
    "dark": ((34, 24, 78), (179, 68, 124), "#252744"),
}


def castle_tile(side: str, size: int, scale: int) -> Image.Image:
    """Centre the castle at a whole-number scale so every art pixel stays square."""
    castle = Image.open(PIXEL / f"keep_{side}.png").convert("RGBA")
    castle = castle.resize((castle.width * scale, castle.height * scale), 0)
    margin = (size - castle.width) // 2
    top, bottom, ground = SCENES[side]
    tile = Image.new("RGBA", (size, size))
    draw = ImageDraw.Draw(tile)
    floor = margin + 15 * scale
    # Step the sky in the castle's own pixel rows, two at a time.
    for y in range(size):
        t = max(0, min(14, (y - margin) // (2 * scale) * 2)) / 14
        r, g, b = (int(a + (z - a) * t) for a, z in zip(top, bottom, strict=True))
        draw.line((0, y, size, y), (r, g, b))
    draw.rectangle((0, floor, size, size), ground)
    tile.alpha_composite(castle, (margin, margin))
    return tile


def desktop_icon() -> Image.Image:
    """Round the tile and leave the margin macOS expects around app icons."""
    tile = castle_tile("light", 824, 40)
    # Draw the mask large and shrink it for smooth corners.
    mask = Image.new("L", (824 * 4, 824 * 4))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 3295, 3295), 185 * 4, 255)
    icon = Image.new("RGBA", (1024, 1024))
    icon.paste(tile, (100, 100), mask.resize(tile.size, Image.Resampling.BOX))
    return icon


def tinted_icon() -> Image.Image:
    """iOS colours this one itself, so give it a grey castle on black."""
    castle = Image.open(PIXEL / "keep_light.png").convert("RGBA")
    castle = castle.resize((768, 768), 0)
    icon = Image.new("RGBA", (1024, 1024), "black")
    icon.alpha_composite(castle, (128, 128))
    return icon.convert("L").convert("RGB")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    desktop_icon().save(OUT / "app.png")
    tinted_icon().save(OUT / "ios_tinted.png")
    for name in SCENES:
        # The App Store rejects icons with an alpha channel.
        castle_tile(name, 1024, 48).convert("RGB").save(OUT / f"ios_{name}.png")
        # Four screen pixels per art pixel stays sharp when a tab shows 16 or 32.
        castle_tile(name, 64, 4).convert("RGB").save(OUT / f"web_{name}.png")
    # Home screen bookmarks have no dark variant.
    castle_tile("light", 180, 9).convert("RGB").save(OUT / "web_touch.png")

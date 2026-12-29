"""Launch the exported game under a subpath like GitHub Pages."""

import sys
from contextlib import suppress
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
from pathlib import Path
from threading import Thread
from typing import Literal

from PIL import Image, ImageChops
from playwright.sync_api import CDPSession, Page, TimeoutError, sync_playwright

# Browsers number touches with Touch.identifier, which Chrome counts up per touch.
# Godot passes it on as the touch index, so test a finger that is not index 0.
FINGER = 7

# The gold counter in the bar over the board
GOLD = (385, 44, 525, 72)


def screenshot(page: Page) -> Image.Image:
    return Image.open(BytesIO(page.screenshot())).convert("RGB")


def changed(
    before: Image.Image, after: Image.Image, box: tuple[int, int, int, int]
) -> int:
    diff = ImageChops.difference(before.crop(box), after.crop(box)).convert("L")
    return sum(diff.histogram()[25:])


def touch(cdp: CDPSession, kind: str, x: float, y: float) -> None:
    points = [] if kind == "touchEnd" else [{"x": x, "y": y, "id": FINGER}]
    cdp.send("Input.dispatchTouchEvent", {"type": kind, "touchPoints": points})


def touch_build(page: Page, cdp: CDPSession, errors: list[str]) -> None:
    """Hold an empty tile with a finger, slide to the archer and lift."""
    # Tile (7, 7) of First Steps is grass. The archer sits straight above in the wheel.
    tile = (576, 496, 644, 564)
    x, y = 610, 530
    before = screenshot(page)
    touch(cdp, "touchStart", x, y)
    page.wait_for_timeout(500)
    touch(cdp, "touchMove", x, y - 85)
    page.wait_for_timeout(150)
    touch(cdp, "touchEnd", x, y - 85)
    page.wait_for_timeout(800)
    after = screenshot(page)
    after.save("results/web-touch-build.png")
    if changed(before, after, tile) < 300 or changed(before, after, GOLD) < 50:
        errors.append("Holding a tile with touch and choosing the archer built nothing")


def tap_build(page: Page, cdp: CDPSession, errors: list[str]) -> None:
    """Tap an empty tile to open the build wheel, then tap the archer."""
    # Tile (2, 7) is grass. The archer sits straight above it in the wheel.
    tile = (236, 496, 304, 564)
    x, y = 270, 530
    before = screenshot(page)
    touch(cdp, "touchStart", x, y)
    touch(cdp, "touchEnd", x, y)
    page.wait_for_timeout(400)
    opened = screenshot(page)
    if changed(before, opened, (x - 40, y - 130, x + 40, y - 40)) < 300:
        errors.append("Tapping an empty tile did not open the build wheel")
        return
    touch(cdp, "touchStart", x, y - 85)
    touch(cdp, "touchEnd", x, y - 85)
    page.wait_for_timeout(800)
    after = screenshot(page)
    after.save("results/web-tap-build.png")
    if changed(before, after, tile) < 300 or changed(opened, after, GOLD) < 50:
        errors.append("Tapping the archer in the build wheel built nothing")


def castle_icons(page: Page, errors: list[str]) -> None:
    """Switch the system theme while playing and expect the matching castle."""
    themes: tuple[Literal["light", "dark"], ...] = ("dark", "light")
    for theme in themes:
        page.emulate_media(color_scheme=theme)
        # The change event arrives on a later frame. A wrong icon is reported below.
        with suppress(TimeoutError):
            page.wait_for_function(
                "name => document.querySelector('link[rel=icon]').href.endsWith(name)",
                arg=f"/icon-{theme}.png",
                timeout=5000,
            )
        links = page.locator("link[rel=icon]").evaluate_all(
            "links => links.map(link => link.href)"
        )
        if len(links) != 1 or not links[0].endswith(f"/icon-{theme}.png"):
            errors.append(f"The {theme} theme shows the wrong tab icon: {links}")
        elif not page.request.get(links[0]).ok:
            errors.append(f"The {theme} tab icon is missing from the site")


def check(url: str) -> None:
    errors: list[str] = []
    with sync_playwright() as engine:
        browser = engine.chromium.launch(
            channel="chrome", args=["--enable-unsafe-swiftshader"]
        )
        context = browser.new_context(
            viewport={"width": 1280, "height": 720}, has_touch=True
        )
        page = context.new_page()
        cdp = context.new_cdp_session(page)
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.on(
            "console",
            lambda msg: errors.append(msg.text) if msg.type == "error" else None,
        )
        page.goto(url)
        page.locator("#status").wait_for(state="detached", timeout=60000)
        page.locator("canvas").wait_for()
        page.wait_for_timeout(2000)
        castle_icons(page, errors)
        # A new player goes title -> pick a side -> confirm -> hub, starts the
        # Dark campaign from Switch side, switches straight back to Light, then
        # Escapes to the title, which now leads straight to the hub.
        # Clicks are at the project's 1280x720 viewport; a string is a key to press.
        steps: list[tuple[str, tuple[int, int] | str]] = [
            ("The title did not open the side picker", (640, 640)),
            ("The Radiant Order card did not ask for confirmation", (356, 388)),
            ("Confirming the side did not open the level list", (787, 564)),
            ("Switch side did not reopen the side picker", (707, 121)),
            ("The Shadow Covenant card did not ask for confirmation", (924, 388)),
            ("Joining the Dark side did not open its level list", (787, 564)),
            ("Switch side did not open the picker from Dark", (707, 121)),
            ("The started Light side did not open its level list", (356, 388)),
            ("Escape on the level list did not return to the title", "Escape"),
            ("The title did not reopen the level list", (640, 640)),
            ("First Steps did not open the story's opening", (247, 336)),
            ("Skipping the opening did not open the play screen", (1181, 682)),
        ]
        before = screenshot(page)
        for message, target in steps:
            if isinstance(target, str):
                # Godot spends Escape on closing an open tooltip, so leave the rows first.
                page.mouse.move(1270, 710)
                page.wait_for_timeout(300)
                page.keyboard.press(target)
            else:
                page.mouse.click(*target)
            page.wait_for_timeout(1500)
            after = screenshot(page)
            diff = ImageChops.difference(before, after).convert("L")
            if sum(diff.histogram()[25:]) < 0.15 * after.width * after.height:
                errors.append(message)
                break
            before = after
        before.save("results/web-play.png")
        if not errors:
            touch_build(page, cdp, errors)
            tap_build(page, cdp, errors)
        # Rotate during play. Opening Add should reveal the build list below the board.
        page.set_viewport_size({"width": 380, "height": 680})
        page.wait_for_timeout(1000)
        panel = (15, 510, 365, 650)
        closed = screenshot(page).crop(panel)
        page.mouse.click(80, 445)
        page.wait_for_timeout(500)
        portrait = screenshot(page)
        portrait.save("results/web-portrait.png")
        opened = portrait.crop(panel)
        diff = ImageChops.difference(closed, opened).convert("L")
        if sum(diff.histogram()[15:]) < 1000:
            errors.append("Portrait Add did not open the build list below the board")
        if errors:
            raise RuntimeError("\n".join(errors))
        browser.close()


if __name__ == "__main__":
    if len(sys.argv) > 1:
        check(sys.argv[1])
    else:
        handler = partial(SimpleHTTPRequestHandler, directory=Path("results"))
        with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
            Thread(target=server.serve_forever, daemon=True).start()
            try:
                check(f"http://127.0.0.1:{server.server_port}/web/")
            finally:
                server.shutdown()

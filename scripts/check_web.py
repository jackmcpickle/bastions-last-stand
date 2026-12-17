"""Launch the exported game under a subpath like GitHub Pages."""

import sys
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
from pathlib import Path
from threading import Thread

from PIL import Image, ImageChops
from playwright.sync_api import Page, sync_playwright


def screenshot(page: Page) -> Image.Image:
    return Image.open(BytesIO(page.screenshot())).convert("RGB")


def check(url: str) -> None:
    errors: list[str] = []
    with sync_playwright() as engine:
        browser = engine.chromium.launch(
            channel="chrome", args=["--enable-unsafe-swiftshader"]
        )
        page = browser.new_page(viewport={"width": 1280, "height": 720})
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.on(
            "console",
            lambda msg: errors.append(msg.text) if msg.type == "error" else None,
        )
        page.goto(url)
        page.locator("#status").wait_for(state="detached", timeout=60000)
        page.locator("canvas").wait_for()
        page.wait_for_timeout(2000)
        # A new player goes title -> pick a side -> confirm -> skip intro -> hub.
        # Clicks are at the project's 1280x720 viewport.
        steps = [
            ("The title did not open the side picker", 640, 640),
            ("The Radiant Order card did not ask for confirmation", 356, 388),
            ("Confirming the side did not open the story intro", 787, 468),
            ("Skipping the intro did not open the level list", 640, 658),
            ("First Steps did not open the play screen", 247, 336),
        ]
        before = screenshot(page)
        for message, x, y in steps:
            page.mouse.click(x, y)
            page.wait_for_timeout(1500)
            after = screenshot(page)
            diff = ImageChops.difference(before, after).convert("L")
            if sum(diff.histogram()[25:]) < 0.15 * after.width * after.height:
                errors.append(message)
                break
            before = after
        before.save("results/web-play.png")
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

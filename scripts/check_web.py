"""Launch the exported game under a subpath like GitHub Pages."""

import sys
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
from pathlib import Path
from threading import Thread

from PIL import Image, ImageChops
from playwright.sync_api import sync_playwright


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
        menu = Image.open(BytesIO(page.screenshot())).convert("RGB")
        page.mouse.click(247, 336)  # First Steps at the project's 1280x720 viewport
        page.wait_for_timeout(3000)
        game = Image.open(
            BytesIO(page.screenshot(path="results/web-play.png"))
        ).convert("RGB")
        diff = ImageChops.difference(menu, game).convert("L")
        if sum(diff.histogram()[25:]) < 0.15 * game.width * game.height:
            errors.append("First Steps did not open the play screen")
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

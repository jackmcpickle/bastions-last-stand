"""Fail when two image directories differ in file names or decoded pixels.

PNG bytes depend on the zlib build, so compare decoded images, not files.
"""

import sys
from pathlib import Path

from PIL import Image


def _pixels(path: Path) -> tuple[str, tuple[int, int], bytes]:
    with Image.open(path) as image:
        return image.mode, image.size, image.tobytes()


def main(expected: Path, actual: Path) -> int:
    names = {p.name for p in expected.glob("*.png")}
    regenerated = {p.name for p in actual.glob("*.png")}
    failures = [f"missing from regenerated: {n}" for n in sorted(names - regenerated)]
    failures += [f"not committed: {n}" for n in sorted(regenerated - names)]
    for name in sorted(names & regenerated):
        if _pixels(expected / name) != _pixels(actual / name):
            failures.append(f"pixels differ: {name}")
    for failure in failures:
        print(failure, file=sys.stderr)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1]), Path(sys.argv[2])))

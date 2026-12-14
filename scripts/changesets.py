"""Validate new changesets or write release notes for the current commit."""

import re
import subprocess
import sys
from pathlib import Path

BUMPS = ("major", "minor", "patch")
TAG = re.compile(r"v(\d+)\.(\d+)\.(\d+)")


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], text=True).strip()


def changes(base: str) -> list[tuple[str, str]]:
    notes = []
    for line in git(
        "diff", "--no-renames", "--name-status", base, "HEAD", "--", ".changeset/"
    ).splitlines():
        status, name = line.split("\t")
        match = re.fullmatch(r"\.changeset/(major|minor|patch)-[a-z0-9-]+\.md", name)
        path = Path(name)
        if status != "A" or not match or path.is_symlink():
            sys.exit(
                f"Invalid changeset {name}. Only add new .changeset/<major|minor|patch>-<slug>.md files."
            )
        note = path.read_text(encoding="utf-8").strip()
        if not note or "\n" in note:
            sys.exit(f"Write one nonempty line in {name}.")
        notes.append((match[1], note))
    if not notes:
        sys.exit("Add a player-facing note, e.g. .changeset/patch-tower-controls.md")
    return notes


def release() -> None:
    tags = set(git("tag", "--merged", "HEAD").splitlines())
    versions = [
        tuple(map(int, m.groups())) for tag in tags if (m := TAG.fullmatch(tag))
    ]
    version = list(max(versions, default=(0, 0, 0)))
    previous = "v" + ".".join(map(str, version))
    if previous in tags and git("rev-list", "-1", previous) == git("rev-parse", "HEAD"):
        return
    base = previous if versions else git("hash-object", "-t", "tree", "/dev/null")
    notes = changes(base)
    index = min(BUMPS.index(kind) for kind, _ in notes)
    version[index] += 1
    version[index + 1 :] = [0] * (2 - index)
    tag = "v" + ".".join(map(str, version))
    lines = ["## What changed", ""]
    lines.extend(f"- {note}" for _, note in notes)
    lines += [
        "",
        "## Play",
        "",
        "Extract the ZIP for your platform. Keep the game and its .pck file together.",
        "Open the macOS app, Bastion.exe on Windows, or Bastion.x86_64 on Linux.",
        "These builds have no verified publisher. macOS builds are ad hoc signed and unnotarized.",
    ]
    if versions:
        lines += [
            "",
            f"[Full comparison](https://github.com/jackmcpickle/bastions-last-stand/compare/{previous}...{tag})",
        ]
    Path("results").mkdir(exist_ok=True)
    Path("results/notes.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(tag)


if __name__ == "__main__":
    if len(sys.argv) == 2:
        changes(git("merge-base", sys.argv[1], "HEAD"))
    else:
        release()

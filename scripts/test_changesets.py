"""Exercise release planning in an isolated Git history."""

import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().with_name("changesets.py")
# Ignore the developer's Git config (such as commit signing that needs a prompt)
# and the GIT_* variables Git sets while running hooks for the real repository.
GIT_ENV = {
    key: value for key, value in os.environ.items() if not key.startswith("GIT_")
}
GIT_ENV |= {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}


class ReleaseTest(unittest.TestCase):
    def test_release_history(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)

            def git(*args: str) -> None:
                subprocess.run(["git", *args], cwd=root, check=True, env=GIT_ENV)

            def plan(*args: str, valid: bool = True) -> str:
                result = subprocess.run(
                    [sys.executable, str(SCRIPT), *args],
                    cwd=root,
                    capture_output=True,
                    text=True,
                    check=False,
                    env=GIT_ENV,
                )
                self.assertEqual(result.returncode, 0 if valid else 1, result.stderr)
                return result.stdout.strip()

            git("init", "-q")
            git("config", "user.email", "test@example.invalid")
            git("config", "user.name", "Test")
            git("commit", "-qm", "base", "--allow-empty")
            plan("HEAD", valid=False)
            self.assertEqual(plan("--version"), "0.0.0")
            folder = root / ".changeset"
            folder.mkdir()

            def commit(name: str, note: str) -> None:
                (folder / name).write_text(note, encoding="utf-8")
                git("add", ".changeset")
                git("commit", "-qm", name)

            commit("minor-first.md", "First game")
            plan("HEAD~1")
            self.assertEqual(plan("--version"), "0.1.0")
            self.assertEqual(plan(), "v0.1.0")
            git("tag", "v0.1.0")
            self.assertEqual(plan(), "")
            self.assertEqual(plan("--version"), "0.1.0")
            commit("patch-fix.md", "Fix input")
            self.assertEqual(plan("--version"), "0.1.1")
            self.assertEqual(plan(), "v0.1.1")
            commit("major-next.md", "New saves")
            self.assertEqual(plan(), "v1.0.0")
            notes = (root / "results/notes.md").read_text(encoding="utf-8")
            self.assertIn("Fix input", notes)
            self.assertIn("New saves", notes)
            self.assertNotIn("First game", notes)
            commit("minor-first.md", "Edited")
            plan("HEAD~1", valid=False)
            self.assertEqual(
                plan("--version"), "0.1.0", "invalid changesets keep the last release"
            )
            commit("patch-empty.md", "")
            plan("HEAD~1", valid=False)

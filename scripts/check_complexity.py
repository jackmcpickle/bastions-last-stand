"""Gate balance functions on CRAP using Radon and coverage.py line data."""

import json
from pathlib import Path

from radon.complexity import cc_visit

ROOT = Path(__file__).resolve().parents[1] / "balance_ai"


def main() -> None:
    files = json.loads((ROOT / "coverage.json").read_text())["files"]
    failures = []
    for path in sorted(ROOT.rglob("*.py")):
        relative = path.relative_to(ROOT)
        if relative.parts[0] == "tests" or any(
            p.startswith(".") for p in relative.parts
        ):
            continue
        stats = files[relative.as_posix()]
        missing = set(stats["missing_lines"])
        statements = missing.union(stats["executed_lines"])
        for block in cc_visit(path.read_text()):
            if block.letter == "C":
                continue  # Radon also reports methods individually.
            lines = statements.intersection(range(block.lineno + 1, block.endline + 1))
            if not lines:
                lines = {block.lineno}
            uncovered = len(lines & missing) / len(lines)
            score = block.complexity + block.complexity**2 * uncovered**3
            if score > 10:
                failures.append(
                    f"{relative}:{block.lineno} {block.name} CRAP {score:.2f}"
                )
    if failures:
        raise SystemExit("\n".join(failures))
    print("All balance functions meet the CRAP limit of 10.")


if __name__ == "__main__":
    main()

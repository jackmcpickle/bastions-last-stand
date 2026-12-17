"""Check mutant generation and GUT parsing without launching Godot."""

import importlib.util
import sys
import unittest
from pathlib import Path

SPEC = importlib.util.spec_from_file_location(
    "mutate", Path(__file__).resolve().with_name("mutate.py")
)
assert SPEC and SPEC.loader
mutate = importlib.util.module_from_spec(SPEC)
sys.modules["mutate"] = mutate  # Dataclasses look up their module while loading.
SPEC.loader.exec_module(mutate)


def mutated(source: str, operator: str) -> list[str]:
    """Mutated lines one operator makes from a GDScript fixture."""
    return [
        m.mutated.strip() for m in mutate.generate_mutants("a.gd", source, [operator])
    ]


class OperatorTest(unittest.TestCase):
    def test_relational_flips_each_comparison(self) -> None:
        self.assertEqual(
            mutated("if a < b and c >= d and e == f:\n", "relational"),
            [
                "if a <= b and c >= d and e == f:",
                "if a < b and c > d and e == f:",
                "if a < b and c >= d and e != f:",
            ],
        )

    def test_relational_ignores_return_arrows_and_shifts(self) -> None:
        self.assertEqual(
            mutated("func f(a) -> int:\n\treturn a << 2\n", "relational"), []
        )

    def test_arithmetic_swaps_binary_and_compound_operators(self) -> None:
        self.assertEqual(
            mutated("x += a * b - c / d\n", "arithmetic"),
            [
                "x -= a * b - c / d",
                "x += a / b - c / d",
                "x += a * b + c / d",
                "x += a * b - c * d",
            ],
        )

    def test_arithmetic_skips_unary_minus_and_exponents(self) -> None:
        self.assertEqual(
            mutated("x = -1 * (-y) + 1e-5\n", "arithmetic"),
            ["x = -1 / (-y) + 1e-5", "x = -1 * (-y) - 1e-5"],
        )

    def test_integer_adds_one_and_skips_floats_and_names(self) -> None:
        self.assertEqual(
            mutated("var v := Vector2i(0, 1_000) * 2.5\n", "integer"),
            ["var v := Vector2i(1, 1_000) * 2.5", "var v := Vector2i(0, 1001) * 2.5"],
        )

    def test_boolean_logical_and_not(self) -> None:
        source = "return not a and true\n"
        self.assertEqual(mutated(source, "boolean"), ["return not a and false"])
        self.assertEqual(mutated(source, "logical"), ["return not a or true"])
        self.assertEqual(mutated(source, "not"), ["return a and true"])
        self.assertEqual(mutated("if !a != b:\n", "not"), ["if a != b:"])

    def test_min_max_swaps_calls_only(self) -> None:
        self.assertEqual(
            mutated("var max := mini(a, maxi(b, c))\n", "min-max"),
            ["var max := maxi(a, maxi(b, c))", "var max := mini(a, mini(b, c))"],
        )

    def test_return_uses_declared_type(self) -> None:
        source = (
            "func f() -> bool:\n\treturn a\n"
            "func g() -> int:\n\treturn 0\n"
            "func h() -> String:\n\treturn s\n"
        )
        self.assertEqual(
            mutated(source, "return"), ["return true", "return false", "return 1"]
        )

    def test_delete_replaces_assignments_and_calls_with_pass(self) -> None:
        source = (
            "func f() -> void:\n"
            "\tvar a := 1\n"
            "\tgold -= 5\n"
            '\temit_signal(&"x")\n'
            "\tif a == 1:\n"
            "\t\tpass\n"
            "\tcall(a,\n"
            "\t\tb)\n"
        )
        deleted = mutate.generate_mutants("a.gd", source, ["delete"])
        self.assertEqual(
            [(m.line, m.mutated) for m in deleted], [(3, "\tpass"), (4, "\tpass")]
        )

    def test_skips_comments_strings_and_declarations(self) -> None:
        source = (
            "## Doc 1 < 2\n"
            "# x = 1 + 2\n"
            '"""\nblock 3 > 4\n"""\n'
            "@export var speed := 5\n"
            "signal changed(value: int)\n"
            "class_name Foo2\n"
            'push_error("bad %d" % 7)\n'
            'var label := "a < b + 1"  # 9 - 1\n'
        )
        self.assertEqual(mutate.generate_mutants("a.gd", source), [])

    def test_duplicate_mutations_are_tested_once(self) -> None:
        mutants = mutate.generate_mutants("a.gd", "func f() -> bool:\n\treturn false\n")
        self.assertEqual([m.mutated for m in mutants], ["\treturn true"])

    def test_apply_replaces_only_the_mutated_line(self) -> None:
        source = "a = 1\nb = 1\n"
        mutant = mutate.generate_mutants("a.gd", source, ["integer"])[1]
        self.assertEqual(mutate.apply_mutant(source, mutant), "a = 1\nb = 2\n")


GUT_PASS = """
\x1b[0m\x1b[33m= Run Summary
Totals
------
Scripts              2
Tests               30
Passing Tests       30
Asserts            120
Time              1.2s
---- All tests passed! ----
"""

GUT_FAIL = """
SCRIPT ERROR: Invalid call. Nonexistent function 'foo'.
ERROR: Unknown enemy type: swarm_queen
Totals
------
Scripts              2
Tests               30
\x1b[32mPassing Tests       28
\x1b[31mFailing Tests        2
Risky/Pending        1
"""


class GutTest(unittest.TestCase):
    def test_parse_reads_totals_and_errors(self) -> None:
        run = mutate.parse_gut(GUT_FAIL)
        self.assertEqual(
            (run.tests, run.passing, run.failing, run.risky, run.errors),
            (30, 28, 2, 1, 2),
        )
        self.assertTrue(run.complete)

    def test_classify(self) -> None:
        base = mutate.parse_gut(GUT_PASS)
        self.assertEqual(mutate.classify(base, base, 0, False)[0], "survived")
        self.assertEqual(
            mutate.classify(mutate.parse_gut(GUT_FAIL), base, 1, False)[0], "killed"
        )
        self.assertEqual(mutate.classify(base, base, 0, True)[0], "timeout")
        broken = mutate.parse_gut("SCRIPT ERROR: Parse Error: Expected expression.\n")
        self.assertEqual(mutate.classify(broken, base, 1, False)[0], "invalid")
        crashed = mutate.parse_gut("Segmentation fault\n")
        self.assertEqual(mutate.classify(crashed, base, 139, False)[0], "killed")


class SelectionTest(unittest.TestCase):
    def test_direct_then_indirect_tests(self) -> None:
        files = {
            "sim/economy.gd": "class_name Economy\n",
            "sim/state.gd": "class_name State\nvar e := Economy.new()\n",
            "ui/menu.gd": 'const S := preload("res://sim/state.gd")\n',
            "tests/unit/test_economy.gd": "extends GutTest\n",
            "tests/unit/test_state.gd": "var s := State.new()\n",
            "tests/unit/test_menu.gd": "var m := Menu.new()\n",
            "tests/unit/test_other.gd": "extends GutTest\n",
        }
        graph = mutate.reference_graph(files, {"Menu": "ui/menu.gd"})
        self.assertEqual(
            mutate.select_tests("sim/economy.gd", graph),
            (
                ["tests/unit/test_economy.gd"],
                ["tests/unit/test_menu.gd", "tests/unit/test_state.gd"],
            ),
        )

    def test_changed_lines_reads_new_side_of_hunks(self) -> None:
        diff = "@@ -3 +3,2 @@\n-a\n+b\n+c\n@@ -10,2 +12,0 @@\n@@ -20 +21 @@\n"
        self.assertEqual(mutate.changed_lines(diff), {3, 4, 21})

    def test_thresholds_per_file_and_total(self) -> None:
        def result(path: str, status: str):
            return mutate.Result(
                mutate.Mutant(path, 1, 0, "integer", "a", "b"), status, "", 0
            )

        results = [result("a.gd", "killed"), result("b.gd", "survived")]
        self.assertEqual(
            mutate.check_thresholds(["a.gd=100", "b.gd=10", "40"], results),
            ["b.gd scored 0.0%, below 10%"],
        )

    def test_thresholds_fail_when_a_path_has_no_scored_mutants(self) -> None:
        results = [
            mutate.Result(
                mutate.Mutant("a.gd", 1, 0, "integer", "a", "b"), "invalid", "", 0
            )
        ]
        self.assertEqual(
            mutate.check_thresholds(["a.gd=50", "typo.gd=50"], results),
            [
                "a.gd has no scored mutants, so 50% is unmet",
                "typo.gd has no scored mutants, so 50% is unmet",
            ],
        )

    def test_sample_keeps_a_seeded_subset_across_plans_in_order(self) -> None:
        def plans():
            return [
                mutate.Plan(
                    path,
                    [],
                    [
                        mutate.Mutant(path, line, 0, "integer", "1", "2")
                        for line in range(10)
                    ],
                )
                for path in ("a.gd", "b.gd")
            ]

        first, again = plans(), plans()
        mutate.sample_mutants(first, 5, 1)
        mutate.sample_mutants(again, 5, 1)

        kept = [m for plan in first for m in plan.mutants]
        self.assertEqual(len(kept), 5)
        self.assertEqual(kept, [m for plan in again for m in plan.mutants])
        for plan in first:
            lines = [m.line for m in plan.mutants]
            self.assertEqual(lines, sorted(lines))


WORKFLOW = (
    Path(__file__).resolve().parents[1] / ".github" / "workflows" / "mutation.yml"
)


class WeeklyWorkflowTest(unittest.TestCase):
    """The weekly job's groups must cover DEFAULT_TARGETS exactly, each with a minimum."""

    def setUp(self) -> None:
        self.paths: list[str] = []
        self.floors: list[str] = []
        for line in WORKFLOW.read_text().splitlines():
            word = line.strip()
            if word.startswith("--min-score "):
                self.floors.append(word.removeprefix("--min-score ").split("=")[0])
            elif word.endswith(".gd"):
                self.paths.append(word)

    def test_groups_mutate_exactly_the_default_targets(self) -> None:
        self.assertEqual(sorted(self.paths), sorted(mutate.DEFAULT_TARGETS))

    def test_each_target_appears_in_one_group_only(self) -> None:
        self.assertEqual(len(self.paths), len(set(self.paths)))

    def test_every_target_has_a_minimum_score(self) -> None:
        self.assertEqual(sorted(self.floors), sorted(mutate.DEFAULT_TARGETS))


if __name__ == "__main__":
    unittest.main()

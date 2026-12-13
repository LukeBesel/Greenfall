"""Run from the project root with python3 -m unittest discover -s tests -p test_verdance_pace.py."""
import unittest

from tools.verdance_pace import Route, Run, verify_pacing


class VerdancePaceTests(unittest.TestCase):
    def test_purchase_wait_cannot_hide_an_early_survey(self):
        with self.assertRaisesRegex(ValueError, r"15% survey 209\.75m .*Mk V purchase 235\.00m"):
            verify_pacing({"Scoopie": 25, "gate": 209.75, "Orbital drive": 235})

    def test_survey_window_includes_both_endpoints_before_checkout(self):
        for gate in (210, 300):
            with self.subTest(gate=gate):
                verify_pacing({"Scoopie": 25, "gate": gate, "Orbital drive": gate + 0.5})

    def test_late_survey_invalid_purchase_order_and_first_hire_drift(self):
        for first, gate, drive in [(25, 300.25, 301), (25, 220, 219), (19, 220, 221), (31, 220, 221)]:
            with self.subTest(first=first, gate=gate, drive=drive), self.assertRaises(ValueError):
                verify_pacing({"Scoopie": first, "gate": gate, "Orbital drive": drive})

    def test_regular_route_has_separate_survey_and_purchase_marks(self):
        run = Run(Route()).play()
        verify_pacing(run.times)
        self.assertLess(run.times["gate"], run.times["Orbital drive"])
        self.assertEqual(run.times["Orbital drive"], run.time)

    def test_first_order_leaves_depot_parts_and_does_not_charge_twice(self):
        run = Run(Route())
        run.woken = run.base = 2
        run.mark("Bot Fabricator")
        run.money, run.parts = 12650, 379
        run.advance(0.25, work=False, moving=True)
        self.assertIsNone(run.assembly)
        run.parts += 1
        run.advance(1, work=False, moving=True)
        self.assertEqual(run.assembly, "scoopie")
        self.assertEqual((run.money, run.parts), (12500, 350))
        self.assertEqual(run.count("scoopie"), 1)
        run.advance(1, work=False, moving=True)
        self.assertEqual(run.count("scoopie"), 2)
        self.assertEqual((run.spent, run.spent_parts), (150, 30))
        self.assertAlmostEqual(run.times["First delivery"] - run.times["First automatic payment"], 2)

    def test_line_protects_drive_then_delivers_the_mix_without_touching_manual_prices(self):
        run = Run(Route())
        run.woken = 5
        run.mark("Bot Fabricator")
        run.money, run.parts = 1200149, 500
        run.advance(1, work=False, moving=True)
        self.assertIsNone(run.assembly)
        run.money = 1200700
        run.advance(6, work=False, moving=True)
        self.assertEqual(run.made, {"scoopie": 2, "haulbug": 1})
        self.assertEqual((run.money, run.parts), (1200000, 400))
        # Spend down to a manual hire. Sales at checkout cannot fund another auto order.
        run.money, run.parts = 203, 36
        before = run.spent, run.spent_parts
        run.robot("scoopie")
        self.assertEqual((run.spent - before[0], run.spent_parts - before[1]), (203, 36))

    def test_stack_reserve_applies_before_checkout_can_trigger_an_order(self):
        run = Run(Route())
        run.woken = 4
        run.mark("Bot Fabricator")
        run.money, run.parts = 14000, 500
        run.buy("Stack Works", {"cubes": 1000}, wake={"gift": {"parts": 20}})
        self.assertEqual(run.woken, 5)
        self.assertGreaterEqual(run.parts, 520)
        self.assertIsNone(run.assembly)

    def test_purchase_at_either_station_keeps_the_sixth_wake_and_survey_distinct(self):
        for yard in ("gantry_works", "signal_heights"):
            with self.subTest(yard=yard):
                run = Run(Route(land=8727, fabricator=yard)).play()
                self.assertLessEqual(run.times["Bot Fabricator"], run.times["First automatic payment"])
                self.assertLess(run.times["First automatic payment"], run.times["First delivery"])
                self.assertGreater(run.times["Orbital drive"], run.times["Stack Works"])
                self.assertGreater(run.times["Orbital drive"], run.times["gate"])
                self.assertEqual(sum(run.made.values()) + 13, run.count("scoopie") + run.count("haulbug"))

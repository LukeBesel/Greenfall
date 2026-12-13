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

    def test_gantry_budget_starts_the_first_order_before_the_next_purchase(self):
        run = Run(Route(fabricator="gantry_works", fund_first_order=True))
        run.woken = run.base = 2
        run.money, run.parts = 17650, 580
        run.build_table()
        self.assertEqual(run.assembly, "scoopie")
        self.assertEqual(run.times["First automatic payment"], run.times["Bot Fabricator"])
        self.assertEqual((run.spent, run.spent_parts), (5150, 230))
        self.assertGreaterEqual(run.money, 12500)
        self.assertGreaterEqual(run.parts, 350)
        run.buy("Tower II", {"cubes": 900, "parts": 60})
        self.assertLess(run.parts, 350)
        run.advance(1.5, work=False, moving=True)
        self.assertEqual(run.made["scoopie"], 1)
        self.assertAlmostEqual(run.times["First delivery"] - run.times["Bot Fabricator"], 2)

    def test_builder_tip_leaves_the_larger_of_the_job_and_reserve_after_first_payment(self):
        for job, cubes, parts in [({"cubes": 900}, 17650, 580),
                                  ({"cubes": 16000, "parts": 450}, 21150, 680)]:
            for wakes, dc, dp in [(1, 0, 0), (2, -1, 0), (2, 0, -1), (2, 0, 0), (5, 0, 0)]:
                with self.subTest(job=job, wakes=wakes, dc=dc, dp=dp):
                    run = Run(Route(builder_tip=True))
                    run.base, run.woken = 2, wakes
                    run.money, run.parts = cubes + dc, parts + dp
                    before = run.time
                    run.offer_builder(job)
                    if wakes != 2 or dc or dp:
                        self.assertNotIn("Bot Fabricator", run.times)
                        self.assertEqual((run.spent, run.spent_parts, run.time), (0, 0, before))
                        continue
                    self.assertEqual(run.assembly, "scoopie")
                    self.assertGreaterEqual(run.money, cubes - 5150)
                    self.assertGreaterEqual(run.parts, parts - 230)
                    run.money = run.parts = 50000
                    run.offer_builder(job)
                    self.assertEqual((run.spent, run.spent_parts), (5150, 230))

    def test_saving_for_the_first_order_changes_the_wait_not_the_price(self):
        for seed in (None, 0):
            with self.subTest(seed=seed):
                early, funded = [Run(Route(land=8727, fabricator="gantry_works", fund_first_order=ready),
                                     drop_seed=seed).play() for ready in (False, True)]
                self.assertLess(early.times["Bot Fabricator"], funded.times["Bot Fabricator"])
                self.assertLess(funded.times["First delivery"], early.times["First delivery"])
                self.assertAlmostEqual(funded.times["First delivery"] - funded.times["Bot Fabricator"], 2)
                for run in (early, funded):
                    self.assertAlmostEqual(run.times["First delivery"] - run.times["First automatic payment"], 2)
                    self.assertGreater(run.times["Orbital drive"], run.times["gate"])

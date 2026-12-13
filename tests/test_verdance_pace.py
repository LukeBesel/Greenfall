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

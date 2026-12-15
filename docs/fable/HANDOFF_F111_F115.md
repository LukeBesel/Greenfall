# Handoff · F111–F115 Skimmer shoreline work

15 Dec 2026. Fable 5.2 worker. Base `codex/planet-one` e263ed9a. Branch
`fable/verdance-F111-e263ed9`. All five IDs done. New files only; no existing file edited; nothing
merged; no PR.

| ID | Result | Tests | For Codex |
|---|---|---|---|
| F111 | Order closes on land-only paint (no defect). 31% of same-river Skimmer routes cut over a bank | 5 | Optional 4-line diff in `_land_route` (`systems/fable/f111/skim_route.gd`) |
| F112 | No trip to a beach exists; 0 s stall. Full bank piles loads on one point (64 after an unattended hour) | 3 | Apply F042's swap (branch `fable/verdance-F041-c8b2c21`) |
| F113 | Ownership holds through stream-out. Cargo leaks when a boat is promoted mid-hex (18% if Lumi paces the edge) | 4 | SUPERSEDED: Codex fixed it in 1f0f59f/3a3af71; verified on 44b7733 (flicker 98.05 of 99). Do not apply my diff, it would pay twice |
| F114 | Cove plan halves the longest pond wait but is not faster (−8% to +12%) | 3 | Not wired: Lucas decided closest water first |
| F115 | Exhausted lakes rest; wake on junk in reach or orders (no defect) | 5 | Nothing |

Run all: `for n in 111 112 113 114 115; do godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_$n.gd -gexit; done` (20 tests, about 60 s after import).
Neighbours unchanged at F111: test_sphere_crew 27/27, test_crew_handoff 66/66, test_bellford_crew 31/31.
Full `tools/run_tests.sh` not run.

Decided by Lucas 15 Dec 22:31Z: a Skimmer serves the water closest to its own base, so far ponds do not come first and the F114 cove plan stays unwired. (The F113 pay question is settled by Codex's fix.)

Fixture notes: real Verdance ground in 3 s as `tests/test_bellford_crew.gd` builds it; a GutTest
helper must not be named `_compare`; `SphereCrew.rings` defaults to 4 in a bare test (reach 78 m),
the game's home yard is 16; apply a proposed diff by subclassing `SphereCrew` in the test.

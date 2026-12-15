# Handoff · F146–F147 (navigation correctness)

15 Dec 2026, Fable 5.2. Branch fable/verdance-F146-e263ed9 on codex/planet-one e263ed9a. Push only: no PR, no merge, no existing file changed. F148–F150 are with other workers.

| ID | State | Report | Finding |
|---|---|---|---|
| F146 | done | docs/fable/F146.md | Bridge open: every bank start reaches the lane dry. Bridge down: every east start was aimed into the Wend. Lucas decided: point at the bridge. Four river-island bank cells cannot be reached on foot. |
| F147 | done | docs/fable/F147.md | At boost Lumi overshoots the ramp line-up and the arrow turns him back; with 0.25 s lag he hunts (up to 2.8x the distance, one start never crosses). Moving line-up offered. |

Pending for Codex (text diffs in the reports, nothing wired):
1. `systems/glim/glim_route.gd` `road_turn`: bridge down and east of the Wend, aim at the bridge's east end (F146). Card/Juno wording there is Codex's.
2. `story/waypoint.gd` `road_heading`: pass Lumi's speed and call `RampLineUp.aim` (F147). Optional follow-up in `Bellford.crossing_target`: widen the 2 m acceptance with speed to remove the remaining short flips.
3. Check the four island cells (152546, 6326, 100135, 100155 on seed 4471) for junk counted toward the east bank.

Reusable: `systems/fable/f146/journey_fixture.gd` (real opening ground, lane, banks, bridge), `dry_oracle.gd`, `lane_field.gd` (walking metres to the lane: F148 can start here), `turn_follower.gd`, `systems/fable/f147/speed_follower.gd`.

Tests: test_fable_146 8/8, test_fable_147 6/6. Neighbours unchanged: test_bellford_crew 31/31, test_glim_projection 17/17, test_glim_guide 68/68, test_journey 8/8, test_service_road 2/2.

Stray branches holding only a note (cannot be deleted from the cloud box): fable/verdance-F101-e263ed9, fable/verdance-F146-3b4ba95.

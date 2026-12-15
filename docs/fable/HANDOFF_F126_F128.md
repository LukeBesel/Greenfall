# Handoff: F126 to F128 (travel and recovery)

Branch `fable/verdance-F126-e263ed9`, base `e263ed9` (codex/planet-one).
New files only. Nothing is wired into the game, merged or published.
F129 and F130 were handed to another worker and are not on this branch.

| ID | commit | result | note |
|---|---|---|---|
| F126 | e210e7b | 4,096 orders of drive payment, cuts and launches: 0 rule breaks | docs/fable/F126.md |
| F127 | 820d5d9 | home is always one free flight away with an empty wallet; 30 real flights, 112,572 lists | docs/fable/F127.md |
| F128 | see log | solver for the nearest safe pad; home pad is 5 cm from the Fabricator with the largest ship | docs/fable/F128.md |

Run one test file:

    godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_126.gd -gexit -glog=1

(also `test_fable_127.gd`, 110 s, and `test_fable_128.gd`, 4 s). The full
`tools/run_tests.sh` was not run. Nothing was run on a Mac.

## Open for Codex

- F127: `HubHop.hop_with` waits for the destination town with no time limit.
- F127: if the unused recharge timer returns on the globe, keep Home exempt.
- F128: wire `LandingOffsets.plan()` into the landing pose, or move the home
  pad 0.5 m east for the largest ship; `FarYard.ROCKET_R` (3.5 m) is smaller
  than every ship's solid (3.9 to 4.6 m).
- F128 did not measure the telescope, composter, stations, bench or crash
  pod models at home, and did not fly the four later planets.

## Tools

- `tools/fable/f127/home_probe.gd`: flies to far bases and home with no money.
- `tools/fable/f128/pad_probe.gd`: reads the real landing and its room.
Both are `-s` scripts: use a throwaway `XDG_DATA_HOME`, arguments after `--`.

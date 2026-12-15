# Fable queue group 6 · handoff for F051 to F055

Written 15 Dec 2026. Base `c8b2c2185585d14c821a667580fd19b0187d9c2f` (codex/planet-one).
Branch `fable/verdance-F051-c8b2c21`, five commits, one per ID. Nothing merged, no pull request.
F056 to F060 belong to another worker and were not started here.

| ID | Commit | Code | Tests | Report |
|---|---|---|---|---|
| F051 signal mask | 3eb44db | systems/fable/f051/, tools/fable/f051/ | tests/test_fable_051.gd (11) | docs/fable/F051.md |
| F052 selection kernel | 78d8eb4 | systems/fable/f052/ | tests/test_fable_052.gd (11) | docs/fable/F052.md |
| F053 reversible orders | 0c9b1c8 | systems/fable/f053/ | tests/test_fable_053.gd (10) | docs/fable/F053.md |
| F054 destinations | 48e82c5 | systems/fable/f054/ | tests/test_fable_054.gd (6) | docs/fable/F054.md |
| F055 Part search | this commit | systems/fable/f055/ | tests/test_fable_055.gd (6) | docs/fable/F055.md |

All five together with eight neighbouring suites: 13 scripts, 214 tests, 214 passing, 224,081
asserts, 176 s on Godot 4.7.2 headless. The full `tools/run_tests.sh` was not run.

No existing file was changed. Everything is new files under the paths the queue allows. None
of it is called by the game; each report ends with the proposed diff for the Codex-owned file.

## How the pieces fit

- F051's `SignalMask.sees_cell` is the `in_signal` / `allow` input of F052, F054 and F055.
- F052 `select` and `commit` give the hexes of a click or drag; F054 `judge_cells` says which
  of them the yard can work and why not; F053 `place` and `undo` order one worker.
- F056 (linked bases) can add sources to the same mask. F060 (remembered ground) sits on top.

## Decisions waiting on Lucas or Codex

1. What earns a signal level (the Signal Tower's five saved tiers fit) and the reach values.
2. What earns a brush size; saving it is a save-format change.
3. Whether Part finding rides on the Hex Scanner track, and how weak the first tier should be.
4. Player wording for the reason keys in F053 and F054 (six locales).

## For the owner of robots/sphere/sphere_crew.gd (group 3)

`order()` drops the job in hand before it looks for a route, and overwrites another worker's
claim. `route()` to a land hex ringed by water returns a route that ends on a different hex.
Reproductions: `tests/test_fable_053.gd`, first three tests.

## Setup on a fresh box

No `godot` on PATH. Download Godot 4.7.2 from the godotengine GitHub release, then
`godot --headless --import --path .` (about 3 minutes). One suite:
`godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_051.gd -gexit`.

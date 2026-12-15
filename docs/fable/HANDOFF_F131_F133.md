# Handoff: F131 to F133 (CD collection and playback rights)

Branch `fable/verdance-F131-17ecc8b`, base `codex/planet-one` 17ecc8b. Only new files.
Never merged, no PR. F134 and F135 were released to another worker (stubs say so).

| ID | Result | Needs from Codex |
|---|---|---|
| F131 | No defect: one listen per scratched disc under every interruption | nothing |
| F132 | No defect: a used-up copy never blocks the owned song | optional wording: the break message still says "Find the intact CD" when the song is already owned |
| F133 | No defect in consent; "random songs" repeats unevenly; no-repeat bag delivered | optional 4-line diff in `audio/tunes_director.gd` (docs/fable/F133.md) |

Files: `tools/fable/f131/deck_rig.gd` (bench on the real deck), `tools/fable/f132/both_copies.gd`,
`tools/fable/f133/bag_bench.gd`, `systems/fable/f133/shuffle_bag.gd`,
`tests/test_fable_131.gd`, `132`, `133`, `docs/fable/F131.md`, `F132.md`, `F133.md`.

Tests (Godot 4.7.2 headless, one file each): F131 6 tests, 112 asserts, 202 s. F132 5 tests,
227 asserts, 100 s. F133 8 tests, 19,790 asserts, 59 s. Full `tools/run_tests.sh` not run.

Bench notes for whoever reuses it:

- The bench swaps a hand-stepped deck in as `Audio/TunesDirector` and puts the game's own back in `end()`.
- Let a frame pass every 200 runs, or the engine's deferred-call queue grows without limit.
- A step that calls `Tunes.skip_track` moves the deck from background music to a chosen song.
- On this base every intact Verdance CD is a treasure at a base, so the rubble drops no intact CD there.

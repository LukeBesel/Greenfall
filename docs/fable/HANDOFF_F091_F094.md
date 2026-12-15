# Handoff: F091 to F094

Branch `fable/verdance-F091-b153c3f`, base `b153c3f` (codex/planet-one). One commit per ID.
New files only. Nothing merged, no pull request. F095 was done by another worker
(`fable/verdance-F095-fdeaf5b`); F096 onward belongs to another worker.

| ID | Commit | Result | For Codex |
|---|---|---|---|
| F091 | `60c2c23` | Under the Mac's loader slice the longest step that cannot yield is the curiosities plan, which repeats the outposts scan in one go (94 ms) and plans without a yield (48 ms). | Two hunks in `story/eggs.gd` (docs/fable/F091.md): 136 to 164 ms down to 61 to 67 ms, same world hashes. |
| F092 | `7036bf6` | First launch is 2 s slower because of grid files written to the user folder; file cache warmth is 0.2 to 0.5 s; all 968 resource loads are on the main thread (0.73 s); 547 of 559 scripts compile before the first frame (9.3 s on the cloud box). | No patch. Time icon-click to title on the Mac. Compare builds only in the same launch state. |
| F093 | `06c2675` | A laid-out cell written clean in one call costs about 94 ms: the leftover check (2.4 ms) runs after every piece from 80% to 95%. | `SphereField.reduce_to` holds the rule and asks once (docs/fable/F093.md): 1,290 to 113 ms for 16 cells, same state. Run `tests/test_hex_leftovers.gd` with it. |
| F094 | this commit | Crew tick with 96 robots: median 2.9 ms, p99 6.3 to 6.7 ms; near robots are 92% of it; far robots all step in one frame every 0.25 s. | Far robots in 4 turns (`far_turns.gd`): far-step tick 2.34 to 0.65 ms, whole-tick p99 down 1.1 to 1.5 ms, same work done. |

## Open

- F091: four other load steps of 100 to 160 ms remain (junk pieces, the scene's first frame,
  mesh preload, start models). `Treasures.setup` could use the stepped planner too.
- F092: `scenes/slice.tscn` (125 ms) and `landing_yard.gd` (90 ms) load in one call each on the
  main thread; candidates for a threaded request.
- F093: about 20 slower frames (20 to 32 ms) follow a burst near Lumi; not split. Why one
  `HexLeftovers.findable` call costs 2.4 ms.
- F094: the near tail (a Scoopie pickup of 0.4 to 4.5 ms, 14% of near time); one unexplained
  30 ms tick in six runs.

## Not done anywhere here

Nothing ran on a Mac or with a GPU. The full `tools/run_tests.sh` was not run. New suites:
`tests/test_fable_091.gd` (9), `093` (5), `094` (4), all passing; F092 is measurement only.

## Running the tools

Godot 4.7.2, headless, a throwaway `XDG_DATA_HOME` per run, one run at a time on a 4-core box.
Each `docs/fable/F09x.md` has its commands. An empty user folder is the first-launch state
(2 s slower): keep that in mind when comparing with other numbers.

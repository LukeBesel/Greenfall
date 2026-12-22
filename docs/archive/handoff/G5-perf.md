# Hand-off: track G5 perf (paused 9 Dec 2026)

For a model that has not seen the session. Branch `game/perf`; the sha is the commit that adds
this file (`git log -1 -- docs/archive/handoff/G5-perf.md`). The batch `origin/wt/batch5` (as of 9 Dec
06:20 UTC, with 8a03b313) is merged in. The tree compiles and imports (two import passes).
Everything measured here is headless or software GL (Mesa llvmpipe, Low, 960x540): no Mac number
exists yet. Long form of all of it: `docs/PERFORMANCE.md`, the sections dated 8-9 Dec.

## Done and tested (merged into the batch unless said)
- **Test time**: `tools/run_tests.sh` 76 min -> 20 min at the time (now about 30: 37 jobs).
  `tools/check_exit.sh` runs each step as a `job_NAME` function, 4 at a time, GUT beside them
  with its own `user://`; a lock stops a second run in the same checkout; `FIRST` lists the long
  jobs. A new step is one function. Three planted faults fail the run.
- **Model textures**: 386 vendor model textures VRAM-compressed with mipmaps: texture memory at
  the art guard's views 1366 -> 381 MB (427 with the art), model loads 3.8 -> 0.27 s.
- **Load**: headless ready 17 s -> 8 s, longest frame 5.2 s -> 0.18 s (preload and junk warm-up
  sliced where no worker thread may make meshes). Rendered: built 7-8 s, longest build slice
  0.2-0.26 s; longer frames are the shader warm-up (only a Mac can time it).
- **Art guard**: `run_views` waits for the loader (the "lumi" view's 2139 draw calls were the
  loading screen; really about 1045). `--scene-stats` skips far stand-ins up close.
- **Lumi's far stand-in** (`planet/lumi_lod.gd`): 97,878 -> 7,416 triangles, merged once and
  again only when his look changes (`tests/test_lumi_lod.gd`).
- **Outpost ruins** batched (`automation/outpost.gd`): hub frame 185 -> 92 meshes.
- **Speed test** (`systems/perf_bench.gd`): F9 in play, Shift+F9 for the late game (73 hexes
  grown, 26 robots, set up in memory), `--bench` / `--bench-late` from the command line. Card,
  `user://perf_report.json`, a one-line summary on the clipboard. The save, the profile
  (`CradleMode.profile`) and Steam are kept out of it; the old world is freed before the state
  goes back. `tools/check_bench.sh [--late] [--fault]`, job `bench`, `tests/test_perf_bench.gd`.
- Heavy tools run at `renice 10`; render tools set `LP_NUM_THREADS = cores - 1` (boxes restarted
  with all cores busy for 20-50 min; no leak found; not proven to be the cause).
- Last full unit-test run on this branch: 1745 pass, 0 fail (before the last batch merge).
  Last full `run_tests.sh` of mine: on 6f20af4 (34 of 37 job steps passed; the two failing jobs
  and three failing unit tests failed the same way on the untouched batch of that hour).

## Half done: exactly where
1. **`tools/check_bench.sh` is not stable under CPU load.** With 6 busy loops beside it, 2 of 4
   plain runs failed with NO state difference listed (`--bench-diff` printed nothing; save, world
   and Lumi's place equal). The failing term is almost certainly the clock tolerance in
   `PerfBench._run`: `absf(before["clock"] - after["clock"]) < 2.0` (play time at the control
   load against play time after the test). In this session's last edit `_restore()` waits
   `create_timer(2.0, false)` of game time and then 8 frames before the state is read (so the
   world's first refreshes are always in); that edit is in this commit and NOT yet proven. Next:
   print both clock values on failure, widen or drop the clock term (the clocks are already
   removed from the compared save by `CLOCKS`), rerun `tools/check_bench.sh` five times with six
   `while :; do :; done &` loops, then `--late` twice.
2. **The main session's question**: are the control load and the after-test state read at the
   same point relative to the world's first refresh? Both go through `_restore()` and the same
   wait, so yes by construction since this commit; under load before it, no (8 frames only).
3. **Readers that write the save** (the class of fault the check found): `YardBuilds.built()`
   is fixed in the batch (8a03b313). Not yet looked at: `Camp.bench_ok()` writing `st["bench"]`,
   and `state()` callers in `migrate()` / `migrate2()` writing `"migrated"`. Use
   `--bench-control --bench-diff` to see whether either shows between a played game and a load.
4. **Outpost repair not rendered.** The batch is taken apart in `Outpost._clear_ruin`
   (`PropBatch.unmerge(old)`) so the pieces fly off one by one; unit tests pass, nobody has looked
   at it. Render: `--fixed-fps 10 ... -- --fresh --orbit --no-intro --outpost-spawn=0
   --outpost-repair=0 --outpost-repair-at=3 --shot=... --shots=12 --shot-delay=60 --shot-every=1`.

## Not verified
- Anything on the owner's Mac: frame rate, the warm-up frame, ETC2 textures on Metal, the
  clipboard, vsync off, the card at Retina size. GitHub's runner (workflow does not run on game/*).
- The macOS preset is "universal" and ships two texture formats (+700 MB before zip); an
  arm64-only preset is the main session's recommendation to the owner: undecided.
- Whether the achievements' always-running scan (`systems/achievements.gd`,
  `PROCESS_MODE_ALWAYS`) can write one world's finds into another save in normal play.
- Lamp pools (town track) and the clean trail's cost once both are in the batch: to be measured
  with `--hitch` and `--scene-stats`; say plainly if either is over 1 ms a frame here.

## Next three steps
1. Make `check_bench` stable under load (half-done item 1), then a full `tools/run_tests.sh`.
2. Render the outpost repair and look at it.
3. When the owner sends the four speed-test lines (F9 and Shift+F9, at High and at Low), turn
   them into the Low preset (proposal in `docs/PERFORMANCE.md` "Where Low stands") and the
   texture-format decision.

## Commands
- Everything: `tools/run_tests.sh` (never start two in one checkout; never edit it while it runs).
- One job: `tools/check_exit.sh --only=bench` (`--list` names them).
- Speed test check: `tools/check_bench.sh`, `--late`, `--fault` (must fail).
- Load: `godot --headless --path . -- --fresh --orbit --no-intro --load-report --quit-after=28`.
- Hitches: `... --orbit-spawn=0,-260 --orbit-walk=boost --hitch --quit-after=75`.
- Census: `... --scene-stats=40 --quit-after=45` (`STATS_SPLIT=HubFrame`), crew:
  `--robots=scoopie:8,haulbug:6,drip:4,seedling:4,multibot:4`, grown: `--life-clean=6,5 --life-grown`.
- Rendered guard views: `ART_GUARD_RENDER=1 tools/art_guard.sh` (one render at a time).

## Rulings and open questions I worked under
- Owner (8 Dec): looks and feel first, no bugs, one planet; a steady frame rate matters more than
  peak quality. Owner (9 Dec): only Fable models keep working; then: pause everything.
- Never skip or loosen a check; "flaky" is not a cause. Renders are software GL: say so.
- Budgets sent to other tracks: a robot near the camera 12 meshes / 6 shadow casters / 8k
  triangles; unshadowed omnis lit and in view, all tracks together: 16 on High, 4 on Low; lamp
  glow as one MultiMesh. Engine limits, not measurements.
- Low preset: left alone until Mac numbers exist (main session's ruling).
- Draft PR #95 (`game/perf` -> main line) is open and stale: the main session merges this branch
  through its batch; do not merge the PR.
- Two stray files from an early mistake sit in the container's root (`/map_b.log`,
  `/map_b.time`); they are not in the repository.

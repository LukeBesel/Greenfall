# Hand-off: track G11 robots (paused 9 Dec 2026)

Branch `game/robots` (draft PR 23 into `claude/kind-wright-rhxixd`; do not merge by hand, the integrator merges).
Head: the commit that adds this file, on top of 3be0829. It is `origin/wt/batch5` as of 9 Dec 05:25Z merged + this track.
The tree compiles; nothing is half written. Track rules and file ownership: `docs/archive/HELPERS.md` (G11 owns `robots/**` logic,
`automation/**`, `planet/sphere/sphere_bot.gd` in practice, the robot steps of `tools/walk_home.gd`).
History and numbers in more detail: `docs/archive/ROADMAP.md`, "Track G11 robots".

## Done and tested
All in `robots/sphere/sphere_crew.gd`, `sphere_bales.gd`, `sphere_robot_kinds.gd`, `planet/sphere/sphere_bot.gd`;
tests in `tests/test_g11_robots.gd` (9 tests, all pass on 3be0829).
- **Scoopies mow their hex in 2 m lanes** at one steady crawl (`_sweep_of`, `_next_piece`, `_lane_stand`, the pacing in
  `_work_pieces`). Was: nearest piece first, a zig-zag. Board: `docs/qa/g11_lanes_3robots.png` (software GL, Low).
- **Avoidance push along the way to the goal**, not the heading (`SphereBot.step`, the `way` variable): no shimmy past posts
  and robots. `--robots=scoopie:3,haulbug:2 --bot-motion --time-scale=4 --quit-after=90`: 9.0 -> 1.5 steering reversals a
  robot-minute, same 3 hexes.
- **No failed route searches**: `haul_land(hub)` (land joined to a base's scale; a bale elsewhere is not picked) and
  `_strict_way` / `_pocket_of` (pockets of the blocked cells). 104-minute save, 150 s, `--hitch`: 38 frames of 30-156 ms from
  routes -> 4; `[crew] no path` 20 -> 0.
- **Lumi's bale becomes the crew's only where a Haul Bug will come** (`SphereBales._a_hauler_can_fetch`).
- **Calm top speed**: 6.0 m/s for a Haul Bug, 3.4 m/s for the others between jobs (`SphereRobotKinds.CALM_TOP`,
  `speed`, `stat_speed`, `load_mult`); a Haul Bug's speed past the top is load (cap in `_find_haul`; at most 8 bales drawn,
  `SphereBales.CARGO_SHOWN`); a Scoopie's lane pace follows its scoop rate. `--robots=scoopie:6@3,haulbug:2@3`,
  before / after: 23 / 22 hexes, 1085 / 1041 cubes. No price, stat or text changed.
- `--crew-debug` prints `[crew] stall` lines; `--motion-debug` covers every robot (`robots/sphere/crew_probe.gd`).
- `tools/autoplay.gd` (not this track's file, small): after 30 s of pressing E at a bale it leaves it and prints
  `[bot-trap] pickup ...`.

Kept from the bugs track (qa/bugs) at the merge, this track's own versions dropped: the fast robot's turning circle, bales
side by side on the conveyor's hopper (`conveyor_drop_spots`), a stalled Haul Bug skipping its bale, `_no_land_way`.

## Test state
- Full `tools/run_tests.sh` last ran on fd2fc0e (before the newest batch5 merge, the speed cap and the autoplay change):
  GUT 1692/1696, check_exit 34 PASS / 4 FAIL. Every failure also fails on batch5 218bd23 without this track:
  test_bloom_closed_release, test_end_card_overlay (2), test_one_planet; walk_travel, walk_travel_all, walk_input, beam_audit.
- On the head: only the crew files were run (test_g11_robots 9, test_sphere_crew 25, test_crew_v6 19, test_v4bots 11,
  test_soak_faults 6: green). **The full suite has NOT run on the head.**
- Soak on 3be0829 (`--autoplay --soak --bale-watch --crew-debug --time-scale=8`), stopped by its time limit at bot minute 84,
  166 samples: 0 robots stuck, 0 `no path`, 0 bales in the air, at most 1 bale on the home pad, at most 20 waiting at base 1,
  6 bales lying in the whole world at the end (250 before the far-bale fix). 7 `[bales] WARN 1 bales on an E spot` (single
  loose bales). It did not reach 100 minutes.

## Not verified
- Nothing after the lanes was rendered; the speed cap and big loads have not been looked at on screen.
- All timings are headless on a 4-core cloud box; nothing here says anything about a Mac.
- The far-bale fix and the speed cap have not been through the walks (`walk_home`, `walk_stations`) on the head.

## Open faults found, not this track's files
- **A loose bale within the workbench's E reach cannot be picked up**: the prompt there is "Open the workbench". It stalled a
  whole soak (autoplay pressed E for 88 bot minutes). Reported to the integrator; no owner yet.
- `planet/sites/hub_purpose.gd:181` says "while you were away" (sent to G2).
- Bot Bay screen: upgrading sits behind TIERS / FLEET tabs, five rows say only LOCKED (sent to G7; this track was told to
  wait on `ui/bench_bots.gd`).

## Next three steps
1. Full `tools/run_tests.sh` on the head, then one soak to a full 100 bot minutes (`--quit-after=2400`, nothing else running).
2. Render 3 Scoopies working a hex at play distance, day and dusk, and say what makes their work read (lane band, lamp,
   dust); talk to track A5 (fx). From the play camera a robot is small against the trash.
3. Haul Bugs still weave when they meet in the open with 20 robots (about 5.7 reversals a minute): `--bot-motion
   --motion-debug` with `--robots=scoopie:12,haulbug:6,scoopie:2`. Easing off behind a same-way robot was tried and gave no
   gain beyond noise (not kept).
Open question to the integrator, unanswered: put back the one-bale-at-a-time unload onto the belt (commit be146c3,
`SphereCrew._unload`, `Conveyor.can_take` / `take_bale`) on top of the bugs track's `conveyor_drop_spots`? Its soak had no
loose bales on the hopper pad.

## Commands
- Crew tests: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit -glog=1 -gselect=test_g11_robots.gd`
- Motion: `godot --headless --path . -- --fresh --orbit --no-intro --robots=scoopie:3,haulbug:2 --bot-motion --time-scale=4 --quit-after=90`
- Soak: `godot --headless --path . -- --fresh --orbit --autoplay --soak --bale-watch --crew-debug --time-scale=8 --save-dir=NAME --quit-after=2400`
  then read `[bales]`, `[soak] WARN`, `[crew] no path`, `[crew] stall`, `[bot-trap]` lines.
- Hitches from routes: load a late save with `--orbit --save-dir=NAME --nosave --hitch --crew-debug --quit-after=150`, grep `crew route`.

## Rulings worked under
- Keep the bugs track's fixes where they overlap this track's. Wait on `ui/bench_bots.gd` (G7). No price changes without the
  integrator. One heavy job at a time on this box (a soak plus renders restarted it twice).

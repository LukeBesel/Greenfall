# Hand-off: track A0, art direction (paused 9 Dec 2026, about 06:30 UTC)

For a model that has never seen this session. Branch `art/direction` (draft PR #18 against `claude/kind-wright-rhxixd`; not to be merged by
this track: the integrator, session_01RfzdfCucsHSY2tLsWjATmX, integrates). Tree is clean; nothing half-written in game files (this track
changes only its own files: `docs/ART_DIRECTION.md`, `docs/art/review/**`, `tools/art_shots.sh`, `tools/art_board.py`, `tools/frame_stats.py`).

## What this track is
The art director and looks critic. It wrote the style bible and reviews every art/screens/film branch against it, sending numbered findings
(worst first, each with a frame and an owner track) to the integrator. It judges and directs; it does not edit other tracks' files.
Brief: docs/archive/HELPERS.md (owner's direction of 8 Dec at the top, track A0).

## Done
- `docs/ART_DIRECTION.md`: the bible (look in one line, what we take from Moon Sweepers, palette with values, 8 materials, accents, light per
  hour, shapes, interface, effects, do-not list, "How work is judged", rulings log at the end). Read the rulings log first: it holds every
  decision made after the first issue.
- Baseline tour of the 8 Dec game: `docs/art/review/base/*.jpg` (+ `target_world.jpg`).
- Reviews 1-4: `docs/art/review/FINDINGS_01.md` .. `FINDINGS_04.md`; boards `docs/art/review/r3/main_607940f_board.jpg` and
  `r3/batch5_7c5bc742_board.jpg`.
- `tools/art_shots.sh`: the repeatable tour. Sets: yard, play (HUD on, 12 stops, day/dusk/night), lake_day, lake_dusk, lake_night, far,
  travel (slow), film (`FILM_SHOTS="window bench"`), title.
- Tests: none apply (no game files touched). Nothing here was seen on a real GPU: all frames are software GL, Low, 960x540.

## Half done (pick up here)
- **Review 5 on wt/batch5 @ 9f99ed26: rendered, NOT looked at, NOT written.** The tour was stopped by the pause while rendering the film set;
  play, lake and far frames were complete. An unreviewed 12-frame board is committed: `docs/art/review/r5/batch5_9f99ed26_UNREVIEWED_board.jpg`.
  Frame numbers (tools/frame_stats.py) are at the end of this file. The full PNGs were in the container (`screenshots/a0/r5batch`, not in git)
  and are probably gone: re-render.
- What review 5 was to judge, per the integrator's last brief: the recoloured water (bible section 2 values), the 30 px rimmed edge arrow,
  A3's dark landing and the workbench coming alive, A4's meadow colours, G7 screens stage 2 (item pictures, one-planet system screen, end
  card), G8's film on game/film cf00fed+ (dome room approved from its before/after board; check the "hit" shot's clipped white deck, the pink
  ball robot, the ending sheet `docs/art/g8_ending_sheet.jpg`), art/fauna fe2de257 (cat, rabbit, frog, pigeon redone; the heron was a flat white
  splat in batch5_close.jpg), and G4's "Ugly" list U1-U6 in `docs/archive/PLAYTEST_CRITIC.md` on game/playtest.

## Standing list (after corrections): worst things a new player sees in the first ten minutes
1. Water (A4): judge the recolour first; it may be fixed.
2. Night: no warm pool from FIXED things (mended workbench, built machines: A3; powered lamps: A2; Lumi's own light on the ground: A1).
   Dark lamps are correct by an owner rule (see below).
3. Blot-noise props at Lumi's height: the round sign on a post in the street (A3), the lake hut's rust (A2).
4. The guide marks' shape: flat triangles pinned to the screen edge, flat chevrons on the ground, a hard white column and ring (A5 on game/guide).
5. The pink facade with shutters pasted at angles (A2). Runners-up are in FINDINGS_04.md.

## Rulings and open questions this track works under
- Owner, 8 Dec: looks and feel first, one planet, Moon Sweepers mood, professional sci-fi, must not look made by AI.
- Cyan = Lumi only. Signal red = no/danger. Living green = clean, plants only. Amber is the interface accent.
- **OPEN, with the owner: the guide's colour** (violet or amber). Until answered: violet, one constant, beam at least 40 m tall; judge its shape
  only. I proposed amber; the owner calls it "the purple beam".
- **OPEN, with the owner: workers' colour.** Until answered they stay yellow/orange with the Settler livery behind a constant.
- Owner rule ([world3], planet/street_power.gd): nothing in a town works when Lumi lands; lamps come on at hex level 4 / hub level 3. Night
  light is earned: a dark moonlit town with one warm fixed thing in it.
- 9 Dec rulings (in the bible): cleaned soil and plants read 30+ at dusk, 28+ at night (40 is for hard ground), reached by wet-earth sky
  reflection and a raking key, not fill; polluted water is cold grey-green with scum only as a thin film (values in section 2); noon sky
  zenith about #5880ba.
- Settled by the integrator from review 2: one ground ramp owned by A2 (dirty asphalt -> swept dark earth -> moss -> grass), A4 builds regrowth
  on it; A2 removed all murals; A3 turns pad outline and teal sheet into painted lines; screens are "painted hardware" plates (style B).
- Withdrawn by me: "camera inside a wall" at the stop 40 E / 30 N (a tour artefact); "film dome room unchanged" (I judged a stale sheet).

## Next three steps
1. Re-render the tour on the newest batch branch (or main once the batch lands), LOOK at every frame, write `docs/art/review/FINDINGS_05.md`
   (numbered, worst first, owner track + frame per item; a small board under `docs/art/review/r5/`), push, send it to the integrator.
2. Read the tracks' newest boards (list them with `git log --since=... --name-only origin/<branch> -- docs/art docs/qa`) and fold in G4's U1-U6.
3. When the owner answers the two open questions, record the answer in the bible's section 4 and rulings log, and tell A5 / A1.

## Commands
```
# the tour, in a worktree of the branch to judge (one render at a time; each set is one globe load, 3-8 minutes)
git fetch origin wt/batch5 && git worktree add --detach /workspace/a0wt FETCH_HEAD && cp -r .godot /workspace/a0wt/.godot
cp tools/art_shots.sh /workspace/a0wt/tools/ && cd /workspace/a0wt && godot --headless --import --path .
YARD_START=125 PLAY_DELAY=420 tools/art_shots.sh /abs/out play
tools/art_shots.sh /abs/out lake_day lake_dusk lake_night far title
FILM_SHOTS="window bench" tools/art_shots.sh /abs/out film
python3 tools/frame_stats.py /abs/out/*.png      # mean, p5, p95, crush%, clip%, saturation, sky, far, ground band
# screens and far bases at night: add --walk-travel-shots=PREFIX to a rendered --walk-travel run (30+ minutes)
# before switching the worktree: git checkout -- . && git clean -fdq -e .godot -e screenshots
```
Known tour limits: the first render after an import is slow (allow a longer start); a still shot right after a teleport can read the camera's
spring arm before physics moves it (the "in a wall" false alarm).

## Scheduling
The 08:00 UTC review round (a scheduled task) was cancelled for the pause and this session no longer watches PR #18. Nothing will wake it.

## Unreviewed numbers, wt/batch5 @ 9f99ed26
```
image                                          mean     p5    p95   crush%    clip%   sat    sky    far ground
screenshots/a0/r5batch/far_bench.png          105.6   44.4  179.7     0.13     0.00  0.30   98.9  121.5  103.7
screenshots/a0/r5batch/far_bot_bay.png         94.4   26.7  156.2     0.32     0.00  0.31   58.9   88.0  112.8
screenshots/a0/r5batch/far_locker.png          98.2   21.1  161.0     0.52     0.06  0.29   56.4   91.8  126.8
screenshots/a0/r5batch/far_pad.png            108.2   45.2  179.8     0.10     0.00  0.29  104.2  120.8   97.5
screenshots/a0/r5batch/far_rocket.png         110.4   38.4  167.2     0.17     0.00  0.27  105.5  120.3  105.9
screenshots/a0/r5batch/lake_day.png           115.6   41.1  183.1     0.53     0.06  0.33  161.6   65.0  108.6
screenshots/a0/r5batch/lake_dusk.png           85.4   21.1  172.3     0.82     0.06  0.28  157.0   62.4   45.3
screenshots/a0/r5batch/lake_night.png          63.0   27.9  112.9     0.00     0.06  0.34   78.8   42.7   57.3
screenshots/a0/r5batch/play_field_day.png      81.4   19.3  159.6     0.81     0.05  0.38   56.1   76.5   97.3
screenshots/a0/r5batch/play_field_dusk.png     79.8   12.2  166.3     0.02     0.02  0.25  125.8   69.2   54.6
screenshots/a0/r5batch/play_green_day.png      83.0   32.1  142.6     0.06     0.11  0.46   80.9   93.1   78.2
screenshots/a0/r5batch/play_green_night.png    44.3   14.6   64.3     0.03     0.05  0.54   37.7   45.3   46.7
screenshots/a0/r5batch/play_green_wide.png     83.8   29.4  134.2     0.01     0.05  0.39   79.1   88.3   83.2
screenshots/a0/r5batch/play_street_a_day.png   32.7    0.0  166.3    52.64     0.10  0.29   58.5   40.7   11.4
screenshots/a0/r5batch/play_street_b_day.png   91.5   21.9  177.6     0.08     0.08  0.30  107.9   79.4   89.0
creenshots/a0/r5batch/play_street_c_dusk.png   61.6   18.6  128.5     0.15     0.10  0.25   64.8   67.6   48.4
reenshots/a0/r5batch/play_street_d_night.png   46.4   11.3   86.5     0.02     0.10  0.29   29.4   53.3   49.1
screenshots/a0/r5batch/play_yard_dusk.png      75.2   22.6  160.1     0.06     0.05  0.26  110.8   71.7   58.6
screenshots/a0/r5batch/play_yard_night.png     61.8   18.7   94.5     0.14     0.05  0.38   66.1   57.4   59.2
screenshots/a0/r5batch/play_yard_noon.png     103.7   20.2  168.2     0.34     0.11  0.24   95.2  110.4   97.1
screenshots/a0/r5batch/title.png              103.9   28.6  176.8     0.00     1.84  0.41  129.3  122.7   71.6
```

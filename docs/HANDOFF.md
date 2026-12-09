# Hand-off: paused 9 Dec 2026, about 06:30 UTC

The owner paused all work because usage was about to run out ("Save all that we can so I can
continue later with other models. Pause these at the closest safe stop point."). This file is
for whoever continues, on any model, with no memory of the sessions that wrote it. Read it
first, then `CLAUDE.md`, `docs/ROADMAP.md` and `docs/HELPERS.md`.

## Where the work is

| What | Branch | State at the pause |
|---|---|---|
| Main line (PR LukeBesel/Greenfall#1, draft) | `claude/kind-wright-rhxixd` | `607940f9` plus this file. CI "Build game" green on `607940f9`; the rolling `latest` release (the owner's Mac build) is that commit. |
| The batch waiting to go to main | `wt/batch5` | See "The batch" below. NOT yet on main: no full run has been green on its head. |
| One branch per helper track | `art/*`, `game/*` | Each has its own `docs/handoff/<track>.md` written at the pause, with its sha, what is half done and its next steps. Some heads are ahead of the batch (list below). |

The owner updates the Mac build with `~/update-greenfall.sh` after "Build game" publishes `latest`.

## The batch (`wt/batch5`)

Everything the helper tracks handed off on 8 and 9 Dec, merged one by one; each merge was
imported and compile-probed, and the tests it touched were run, before it was pushed.

Full runs (`tools/run_tests.sh` = GUT beside `tools/check_exit.sh`, about 36 minutes here):

| Head | GUT | check_exit | Red |
|---|---|---|---|
| `233e3d14` | 1725 pass, 0 fail | 35 of 36 | `walk_input` (RB with planting gone): fixed by `dc9cb83f` |
| `6289828d` | 1745 pass, 0 fail | 39 of 40 | `bench` (the F9 speed test's "state is the same" check): see below |
| later heads | not run | not run | the pause came first |

The `bench` red on `6289828d`: `[bench] diff /world/camp: null -> {"built":{}}`. Cause:
`YardBuilds.built()` went through `YardBuilds.state()`, which creates the base's "camp" record
when it is missing, so a question left a key in the save. Fixed in `8a03b313`
(`systems/camp/yard_builds.gd`, test in `tests/test_camp.gd`). The job passes alone with and
without the fix; it showed only under the full run's load, so the next full run is the proof.

Merged into the batch after `6289828d` and therefore in no full run yet: game/perf (ruined
outposts drawn as merged meshes; late-game speed test on Shift+F9), game/screens `33df1283`,
game/qa `fc1e3e98` and `622a43fa`, game/sound `cf728d8b` and `a110a4d1`, art/light `9f379470`,
art/lumi `946857e7` (its own full run: GUT 1741 of 1741, every exit job green), `8a03b313`.

### To put the batch on main

1. In a clean worktree of `wt/batch5`: `godot --headless --import --path .`, then
   `tools/run_tests.sh`. Everything must pass. Never skip, loosen or delete a check; fix the cause.
2. `ART_GUARD_RENDER=1 tools/art_guard.sh`. Against the old baseline (`docs/art_baseline.json`,
   recorded at `e2c32ce3`) it reports 5 fails and 4 warnings, all known and intended:
   - deer / fox / stag animations trimmed: unused in game (the game plays Idle, Walk, Gallop,
     Eating, and Sit on the fox, through `FaunaRig.play`);
   - cat materials Mouth / Nose / Whisker gone: painted into the skin, `fauna_rig.gd` no longer names them;
   - Skimmer 6,873 triangles against 3,242 (robot faces);
   - look settings changed (the art pass: contrast, saturation, exposure, ambient, sky clarity);
   - collider counts town 585 / yard 31 (present without the town work too; not traced further);
   - "1423 targets, baseline 1426": the audit counted too early; fixed by game/qa `fc1e3e98`
     (steady 1426 on 3 hubs).
   If only these remain, re-record on main once the batch has landed:
   `ART_GUARD_RENDER=1 tools/art_guard.sh --write-baseline`. Do not commit
   `screenshots/art_guard/static.json`.
3. Fast-forward `claude/kind-wright-rhxixd` to the exact tested sha (only while no "Build game"
   run is in progress; the owner's own project thread also pushes the main line). Never force-push.
4. When "Build game" is green and `latest` is republished, tell the owner the Mac build is live
   and ask for the speed test: "Press F9 at your base, wait a minute, paste what it copied.
   Then Shift+F9. Once at High, once at Low."

### Merging a helper branch into the batch

```bash
git fetch origin <branch> wt/batch5
git checkout -q --detach origin/wt/batch5
git merge --no-ff --no-commit origin/<branch>
# locale conflicts: keep both sides of every hunk in each .po / .pot, then
python3 tools/extract_strings.py      # must say N/N for all six languages
# a string that lost its translation: take the msgstr from either parent
godot --headless --import --path .
godot --headless --path . -- --fresh --orbit --no-intro --quit-after=20 --save-dir=probe_x 2>&1 \
  | grep -E 'Parse Error|SCRIPT ERROR|Failed to compile|Failed to load script'   # must print nothing
git push origin HEAD:wt/batch5
```

Art is not merged unseen: open the board or frame the track committed under `docs/art/` or
`docs/qa/` and look at it first. Nothing rendered in the cloud container (software GL, Low,
960x540) is evidence about a real Mac GPU.

## Helper tracks at the pause

Heads move as each track saves; `git log -1 origin/<branch>` and its `docs/handoff/<track>.md`
are the truth. "In batch" = its head at the pause was already merged.

| Track | Branch | In batch at the pause | Waiting on that branch |
|---|---|---|---|
| A0 art direction | `art/direction` | no (docs only) | review round 4 was due at 08:00 UTC |
| A1 Lumi and workers | `art/lumi` | yes (`946857e7`) | one light for Lumi, contact disc under robots |
| A2 town | `art/town` | no | ivy only on brick (black blotches on plaster in minute one), powered lamp pools |
| A3 bases | `art/bases` | no | far bases wake in warm light, field bench (stage 3) |
| A4 light, sky, water | `art/light` | all but one frame commit | nothing open |
| A5 effects | `art/fx` | NO, held | see "Held" below |
| A6 animals | `art/fauna` | no | cat / rabbit / frog / pigeon redone after my notes |
| G1 goals | `game/goals` | no | rewards, walk_home purse comparison, save fault below |
| G2 travel | `game/travel` | no | far-base arrival frames |
| G3 qa | `game/qa` | all but one commit | pod hatch and pegboard colliders (not decided) |
| G4 playtest | `game/playtest` | no | Photo mode button fix, save_storm, more pad walks |
| G5 perf | `game/perf` | yes (`7df93604`) | bench under load, outpost repair render |
| G6 sound | `game/sound` | no | ding / squeak / full-chest buzz |
| G7 screens | `game/screens` | no | stage 3: clipped detail pane, title at scale 1.5 |
| G8 film | `game/film` | no | toasts held during the ending, title over the last frame |
| G9 feel | `game/feel` | NO | E priority at stations, clean trail hook (needs art/fx) |
| G10 words | `game/words` | no | stage 9: rocket not shuttle, plain words |
| G11 robots | `game/robots` | no | calm top speed, belt hand-off, soak result |
| G12 guide | `game/guide` | no | teach queue (one new thing per 20 s) |
| G13 lake edge | `game/lake` | NO (no branch on origin when I looked) | the dead push at the lake edge |

## Held, and why

- **art/fx (A5)**: restyles the guide beam to amber and 28 m tall. Ruling: the guide stays
  violet `(0.74, 0.48, 1.0)` on the one constant `FxPalette.GUIDE` until the owner answers
  amber or violet (the owner called it "the purple beam"), and `BEAM_H` stays 40 m or more:
  `tests/test_v1guide_guidance.gd` `test_beam_is_a_tall_sky_beam` stands. game/feel's clean
  trail and game/guide's hex outline wait on this merge.
- **game/lake (G13)**: `player/patch.gd` `shore_clamp_at`: Lumi can go dead when pushed along a
  lake edge (seen at (-9.1, -9.3) and (-13.1, -15.8), clamp 0.09). G13 had a fix and was
  running proof runs. With it, `tools/walk_opening.gd` `_spot_test` line 618 goes back to
  `cl > 0.05` (it reads `cl > 0.1` now).

## Known faults, not fixed

1. **A bale within the workbench's E reach cannot be picked up**: the prompt is "E  Open the
   workbench" and E opens it (found by G11's soak at yard (-5.9, 5.2); G3's `--bale-spots`
   reproduces it; `Patch._bench_first`). Wanted rule: what Lumi faces wins, the nearer on a
   tie, a bale at his feet is never unreachable. Owner track: G9.
2. **tools/walk_home.gd `_reload`** reads `cubes_loaded` only after `_wait_world()`, so cubes
   sold while the world builds count as "made up by the load" ("shuttle just built: saved and
   loaded (kill)", intermittent on main). Read the purse when the save is applied and account
   for later cubes through `_on_cubes`. Owner track: G1.
3. **Lake-edge dead push** (above), intermittent on main (`shore` job).
4. **Possible save fault, not proven**: `systems/achievements.gd` runs with
   `PROCESS_MODE_ALWAYS`; while a state is restored and the old world still stands, its scan
   wrote the old world's finds into the restored state (seen in the speed test, worked round
   there). Check quit-to-title then Continue, switching profile, New Game from a running game.
5. **Readers that write the save**: `Camp.bench_ok()` writes `st["bench"]` on a read;
   `migrate()` / `migrate2()` write flags. `YardBuilds.built()` is fixed.
6. One travel walk on an older head failed once at a far base's Locker spot ("E did nothing,
   nothing said"); never reproduced.

## The first-time-player list (G4, `docs/PLAYTEST_CRITIC.md` on game/playtest)

Rulings given, work not done:
- Guide: one new thing at a time (a queue for toasts, WREN lines and card changes; no BURST
  lines in the clarity log from New Game to base 2); no side hints before the first robot; one
  card, one hint, one beam; steps already met are skipped; the photo toast off until a step
  introduces it; the card says where parts come from.
- Goals: a reward is never bigger than what the player is saving for (4.6K cubes arrived while
  saving 2K for the rocket); no waiting bar for the Haul Bug; one message per build.
- Words: "rocket" everywhere, never "shuttle"; "workbench", never "bench"; "District" goes;
  "Thriving" only as the top hex level's name ("fully green" in sentences); "Bloom Core" stays
  only if its teaching line comes before its first use.
- Screens: nothing clipped in the detail pane under the item picture; the title with three
  profiles at scale 1.5; the subtitle never on the HUD line; no "+/s" before the first robot.

## Questions only the owner can answer

- Guide beam: violet (as now) or amber (the art direction's proposal)?
- Worker robots: yellow / orange as now, or the white Settler livery?
  (board: `docs/art/workers_livery_choice.jpg`; the livery is built, behind a switch, off)
- "Rocket" everywhere (my pick, text only) or "shuttle"?
- Lumi's head shape and eyes against `art/concept/lumi_concept.png`.
- Chest 12 to 36; the Skimmer's coral livery; Mac build arm64 only or universal.
- The speed test's four lines from the real Mac (F9 and Shift+F9, High and Low).

## Standing rules

- Never skip, disable, delete or loosen a test or check. Root causes only; "flaky" is not a
  cause; a CI job gets one re-run at most.
- Owner's rule (`planet/street_power.gd`): nothing works when you land. Only broken things you
  fix with parts and cubes; no lit lamp before its base is powered.
- One planet (Verdance), one guide (one card, one beam), musical events through the turn queue
  (`Audio.play_turn`, one per 4 s).
- Helpers never push `claude/**`. No model names inside pushed files.
- GitHub from the cloud sessions: `gh api` REST only.

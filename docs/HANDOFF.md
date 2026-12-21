# Hand-off: paused 9 Dec 2026, about 06:30 UTC (all helpers stopped by 06:35)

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

## Consolidating (for the next model or a Claude project)

- The Fable usage limit was reached at the pause (helper sessions report "resets Dec 15, 7pm
  UTC"). The 20 helper sessions are idle, not deleted; their chats hold the detail behind each
  hand-off doc. None of them has a scheduled task or a PR watch left (G9's draft PR 96 and G13's
  missing PR are the exceptions noted above). The integrator session keeps watching PR 1.
- Everything that matters is on GitHub: this file on `claude/kind-wright-rhxixd` and
  `wt/batch5`, one hand-off doc per track branch, `docs/ROADMAP.md`, `docs/HELPERS.md`,
  `docs/qa/GUIDANCE.md` (game/guide), `docs/PLAYTEST_CRITIC.md` (game/playtest).
- Nothing lives only in a container except scratch logs and G9's measuring hook (lost, minor).
- Suggested order when work resumes: (1) full run + art guard on `wt/batch5`, fast-forward main;
  (2) merge the tracks that are clean and small first (A4, G3, G11, G12, G10, G1, G13, G7, G8,
  G2, G6, G4), each with a touched-test run; (3) the art tracks after looking at their boards
  (A1, A2, A3, A6); (4) art/fx + game/feel together once the owner answers violet or amber;
  (5) a full run, then main again.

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

## Helper tracks at the pause (final, 9 Dec ~06:40 UTC)

Every helper session was told to stop, commit its tree on its own branch, push, write
`docs/handoff/<track>.md` and cancel its scheduled tasks and PR watches. The sha below is what
each one reported (and what origin showed). Nothing in this table is on the main line; only
what is marked "in batch" is on `wt/batch5`. Read the track's hand-off doc before merging it.

| Track | Session | Branch @ paused sha | Hand-off doc | In batch | Tested on the paused head |
|---|---|---|---|---|---|
| A0 art direction | session_01RfzdfFaaTm2QGUtd6mhdNE | `art/direction` @ `f36ca22d` | `docs/handoff/art-direction.md` | no (docs only) | n/a. Review 5 rendered but NOT looked at: `docs/art/review/r5/batch5_9f99ed26_UNREVIEWED_board.jpg` |
| A1 Lumi and workers | session_01RfzdfDcahv9C7hC2MN9q44 | `art/lumi` @ `60416e19` | `docs/handoff/art-lumi.md` | `946857e7` yes | WIP on top (one light for Lumi, contact patch under workers): hero/worker tests pass, renders not looked at, no full run. `946857e7`: 1741/1741 |
| A2 town | session_01RfzdfDG9PZ2kx8RP6jGkDE | `art/town` @ `e244d9cc` | `docs/handoff/art-town.md` | no | `ce2647a7` (ivy on brick only, lamp light counts) rendered, no full run. Last full: `a5ecffb` |
| A3 bases | session_01RfzdfFFjtP5vdAC3X8q8gF | `art/bases` @ `40d43431` | `docs/handoff/art-bases.md` | no | `5f634407` + `7ac69939` (field bench, wake beat, light budget): unit tests + renders only |
| A4 light, sky, water | session_01RfzdfDCMh7eZ4ARvZ1TSj7 | `art/light` @ `295bc7d7` | `docs/handoff/A4-art-light.md` | all but the hand-off | clean, nothing open |
| A5 effects | session_01RfzdfFfFzmwiRfnAkbgxMo | `art/fx` @ `21dbae45` | `docs/handoff/art-fx.md` | NO, held (below) | `b6b02a0`: GUT 1736/1736, check_exit 39/40 (walk_travel "carries a bale to sell (0)"; passes on wt/batch5; cause not found) |
| A6 animals | session_01RfzdfE5JJbjyePckRAByh9 | `art/fauna` @ `ba7ac044` | `docs/handoff/art-fauna.md` | no | fauna tests 27/27 on `fe2de257`; no full run on the last 4 commits |
| G1 goals | session_01RfzdfFeDFLDERi8Xdd2d2H | `game/goals` @ `5448cbf6` (code `0791aa6`) | `docs/handoff/G1-goals.md` | no | base 2 = 80 Parts and the last walk_home / walk_input fixes run alone only; full run on `fdd1968` |
| G2 travel | session_01RfzdfDC7ZBXq6LqX5uxhZ2 | `game/travel` @ `f3cb0be8` | none: the session hit the usage limit before writing it | no | one commit past the batch (rocket list says flying costs nothing; sleeping bases read "Asleep: 0 of 4 hexes clean"; rocket upgrade text says what it does; six languages; walk checks added). Unit tests run; the travel walk and the render it started were cut by the pause |
| G3 qa | session_01RfzdfGywBXrA2Agyad9kai | `game/qa` @ `7815c5a4` | `docs/handoff/qa.md` | all but one commit | clean |
| G4 playtest | session_01RfzdfCxSn7HJK1wGbdFZYt | `game/playtest` @ `13d14ed5` | `docs/handoff/G4-playtest.md` | no | full run cut by the pause: GUT 1722/1725 done, 6 exit jobs passed (incl. walk_travel). Has the Photo mode button fix |
| G5 perf | session_01RfzdfF4eeZDPeZe9niLwHz | `game/perf` @ `96856785` | `docs/handoff/G5-perf.md` | `7df93604` yes | WIP: `tools/check_bench.sh` fails 2 of 4 under six busy loops on clock tolerance (no state difference); outpost repair not rendered |
| G6 sound | session_01RfzdfDe7yuc26g5pPVeS59 | `game/sound` @ `1d7f7c7a` | `docs/handoff/G6-sound.md` | no | `55ea3987`'s full-chest buzz still repeats (4.8/min in a partial walk); no full run |
| G7 screens | session_01RfzdfCPqUdJgu52UbxNVXH | `game/screens` @ `bc180b6c` | `docs/handoff/G7-screens.md` | no | compiles; full run on `739b1a18` cut at 11 exit jobs, none failed |
| G8 film | session_01RfzdfFHq9DEtBiqya2EUZR | `game/film` @ `2d2e3f17` (code `7d5d850f`) | `docs/handoff/g8-film.md` | no | stage 3 full run cut by the pause, 27 exit jobs passed, none failed |
| G9 feel | session_01RfzdfEqMCQdqFoiYpKFVNX | `game/feel` @ `0512dd9f` | none: the session hit the usage limit before writing it; its notes are in `docs/ROADMAP.md` / `docs/ADJUSTING.md` on the branch and boards `docs/qa/g9_*.jpg` | NO | 22 commits past the batch: the swept path (`CleanTrail.sweep`, the scoop marks cleared ground as one strip), shore sweep, the scoop's slower work pace, guide hex outline on the pad. It MERGED `origin/art/fx` (held, amber beam) at `cb18ad06`, so it can only go in with or after art/fx. A full run on it was going (one travel-walk check had failed) and an A/B of the scoop pace was cut by the pause; an uncommitted measuring hook (`--scoop-pace-off`) was left in its container and is lost. Draft PR 96 still open; its question to the integrator: whether the swept path reads at night |
| G10 words | session_01RfzdfDhPBcrPQK9y25Ycr6 | `game/words` @ `8b21d7b7` | `docs/handoff/words.md` | no | stage 9 (rocket not shuttle, plain words) untested; stages 1-8 on `d5573f29`: 1735/0, 40/40. Six languages 4061/4061 |
| G11 robots | session_01RfzdfGmaHT1r9gJRVte9eq | `game/robots` @ `011e0eb1` | `docs/handoff/g11-robots.md` | no | crew tests green; soak to bot minute 84: 0 stuck, 0 no path, 6 bales lying at the end; no full run |
| G12 guide | session_01RfzdfFkk9KVH1n1EiikqBE | `game/guide` @ `431c63c8` (code `cefce633`) | `docs/handoff/G12-guidance.md` | no | test_guide 28/28 and 6 walks pass; no full run. Changed two tests on purpose by my ruling (test_onboard: fourth message now waits; test_events: no visitor without `photo_taught`): a reviewer should confirm |
| G13 lake edge | session_01RfzdfFVU8d53W2tJKMyqtf | `game/lake` @ `32507a79` (code `4b94f90`) | `docs/handoff/lake.md` | NO | fix in `player/patch.gd` (shore_settle / shore_way), `tests/test_shore_hold.gd` 7 pass; not run: 10 runs alone, full run, merge of main. No PR |

Every session above and this integrator session ran on the same model; none had sub-agents
running at the pause. The integrator session is session_01RfzdfCucsHSY2tLsWjATmX.

Open questions the helpers left for the integrator (also in their hand-off docs):
- G12: Glim's "Tap F" hint is now cut (before the first robot), so F is taught nowhere; it
  belongs on the "Repair Glim" card line (G1/G10). German "Leere deine Brust in die Mülltonne"
  means a person's chest (G10). `rare_part_signal`'s toast says "Follow the violet beam": a
  second beam behind the Signal Finder (G3). The visitor event needs `photo_taught`, nothing sets it.
- G11: one-bale unload on `conveyor_drop_spots`, workbench and station E spots into bale-watch,
  G7's three Bot Bay questions.
- G4: merge wt/batch5 into game/playtest, then test_g4pad, the three pad walks, save_storm.

## Held, and why

- **art/fx (A5)**: restyles the guide beam to amber and 28 m tall. Ruling: the guide stays
  violet `(0.74, 0.48, 1.0)` on the one constant `FxPalette.GUIDE` until the owner answers
  amber or violet (the owner called it "the purple beam"), and `BEAM_H` stays 40 m or more:
  `tests/test_v1guide_guidance.gd` `test_beam_is_a_tall_sky_beam` stands. game/feel's clean
  trail and game/guide's hex outline wait on this merge.
- **game/lake (G13)**: `player/patch.gd` `shore_clamp_at`: Lumi can go dead when pushed along a
  lake edge (seen at (-9.1, -9.3) and (-13.1, -15.8), clamp 0.09). The fix is on `game/lake`
  `4b94f90` (before: 1 of 10 runs failed on `607940f9`, 96 put-backs in 96 ticks; after: 5 of 5
  green under load), not yet merged or fully run. With it, `tools/walk_opening.gd` `_spot_test`
  line 618 goes back to `cl > 0.05` (it reads `cl > 0.1` now).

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
7. **`walk_opening_spots` farbale, intermittent on the main line**: CI on `cb97b4c3` (docs only,
   same game as `607940f9`): `[walk-opening] FAIL farbale: with Lumi near it the bale is a loose
   bale again, on the ground` (spot `-7.4,-6.7@shackwall+farbale`, `tools/walk_opening.gd`). The
   same code passed on `4b6e2ca6` and `607940f9`. Root cause not looked for; reproduce with
   repeated runs of `job_walk_opening_spots` from `tools/check_exit.sh`, under load.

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

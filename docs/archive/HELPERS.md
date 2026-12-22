# Helper sessions: rules and tracks (8 Dec 2026)

The owner (8 Dec): "Continue to build at full speed. Put as many agents as you can ... Go heavy." Each track below runs in
its own cloud session on its own machine and its own branch. One integrator session (the "main session", id
`session_01RfzdfCucsHSY2tLsWjATmX`) merges branches into the main line `claude/kind-wright-rhxixd` (PR #1) after a full test run.

Greenfall: a cozy 3D Godot 4.7.2 game. A small robot, Lumi, crash-lands on the trashed round planet Verdance and cleans it;
robots help; cleaned land turns green. The round planet is the only game. Kid-simple, satisfying, a real story.
Read first: `CLAUDE.md` (commands and every check), the top of `docs/archive/ROADMAP.md` (hand-off of 26 Nov), `docs/OWNER_FEEDBACK.md`
(the owner's words; items 89-116 are the current spec), `docs/archive/QA_VERDANCE.md`.

## The owner's direction, 8 Dec (overrides anything older; every track follows it)
"Focus on perfecting vibe and feel / looks. This needs to look really good and have no bugs. It should guide you easily through the
game and solely just focus on this one planet. Moon sweeper vibes but dont make it feel like ai. Like a professional sci-fi game to
clean up this planet."

What that means for the work:
- **One planet.** Verdance is the whole game for this release. No work on other planets, the system map beyond what leaving
  Verdance needs, Cradle modes or post-game. Where the game points at other planets, it should end well on Verdance instead.
- **Looks and feel come first**, then bugs, then guidance. New features only when they serve those three.
- **Moon Sweepers mood:** a calm, satisfying clean-up job on a lonely world. Slow sweeps that leave a clean trail, chunky readable
  machines doing honest work, quiet atmosphere, the pleasure of a tidy patch growing. Not loud, not busy, not jokey.
- **Professional sci-fi, not "made by AI".** The usual tells to remove: everything glowing cyan; a different style on every object;
  random greebles with no function; noise textures that mean nothing; purple-pink gradients; over-saturated colour; too many things
  moving and popping at once; walls of text and toasts; names and lines that sound generated. What a studio does instead: ONE
  restrained palette and material language used everywhere (see docs/ART_DIRECTION.md once track A0 has written it); forms that
  follow function (you can see how a machine opens, lifts, rolls, is serviced); light with a clear key and soft fill; empty space
  left empty; few, deliberate accent colours with a meaning (one colour = interact, one = danger, one = Lumi); motion with weight
  and a reason; short plain text, said once.
- **No bugs:** a fault found in play is fixed at its cause with a check that fails before the fix. Nothing is "known flaky".
- **Easy guidance:** at every moment a new player knows the one next thing to do and where; one card, one beam, no bursts.

When two goals pull apart, the order is: no bugs a player can hit > looks and feel > guidance > anything new. When a track's list
item would make the game look busier, louder or more generic, drop it and say why in the hand-off.

## How the work is split
- **One track = one area of files.** The track list at the end names who owns which files. Two tracks never own the same file. A
  track is sized for one session: a first solid hand-off in 2-3 hours, at most about a day of work in total.
- **Split by files, not by feature.** A feature that crosses areas (e.g. "regrowth is the reward": A4 owns the look, G1 the logic) is
  cut at the seam between files; each side names what it needs from the other in its hand-off, and the main session relays it.
- **Judging and doing are separate.** A0 (looks) and G4 (playtest) find and rank problems with evidence; the owning track fixes
  them. A critic changes only its own files.
- **Files nobody owns** (only the main session edits them; a track that needs a change sends one line asking for it):
  `CLAUDE.md`, `docs/archive/ROADMAP.md`, `docs/archive/HELPERS.md`, `project.godot` (autoloads, input map, settings), `export_presets.cfg`,
  `.github/**`, `tools/run_tests.sh`. Exceptions named in a track's list (e.g. G3 adds lines to `tools/check_exit.sh`) stand.
- **Shared by everyone, merged by rule:** `locale/*.po` and `locale/greenfall.pot` (G10 owns the wording; any track that adds a
  `tr()` string runs `python3 tools/extract_strings.py` and commits the result; on a merge keep every string from both sides, then
  rerun it); `data/orbit_preload.json` (regenerate after the merge with `--record-preload`, never
  hand-merge); `tools/check_exit.sh` (add your own lines at the end of your area's block, never reorder or remove others').
- **New tests go in new files** named after your area (`tests/test_<area>_<thing>.gd`), so two tracks never edit one test file.
- **A new track or a re-split** is the main session's call: it adds the track here (branch, base, owned files, list) before the
  session starts. A helper that finds its list done picks the next most valuable thing inside its own files (rule 5 below).

## Words (track G10's glossary: one name per thing in everything the player reads)
trash (never junk) · base (never station or hub) · rocket (never shuttle) · signal tower (never relay) · workbench (never bench) ·
robot (never bot or helper, except the name Bot Bay) · map (never globe or survey) · "pick up" as the verb, "scoop" only as the
tool's name · upgrades: Bale Pressure, Auto Bale, Scoop Reach. WREN is a tired, kind ship's mind: short, plain, never repeats the
card. Code names and file names stay as they are; only player text changes.

## Rules for every track
- Work only on your own branch (named in your prompt). Push only to it. Never push to `claude/kind-wright-rhxixd`, never force-push,
  never touch another track's branch. Open no pull request unless your prompt says so (if your session's own rules make you open a
  draft PR for your branch, that is fine; do not merge it).
- Stay inside the files your track owns (listed below). A needed change in another track's file: make it as small as possible, name
  it in your hand-off, or send the main session one line asking for it.
- Never skip, disable, delete or loosen a test or a check to get green. "Flaky" is not a cause: find the cause. A fault where a child
  player could get stuck, lose progress or be misled is a blocker: fix the game, and add a check that fails before the fix.
- Nothing is done until it is played with real input (the walks in tools/) and, for anything on screen, rendered from the play camera
  and LOOKED at (read the image). Renders here are software GL: `--rendering-driver opengl3`, 960x540, Low, one at a time. Nothing
  here is evidence about a real Mac GPU, Metal/Forward+, 60 fps or the High preset: say so.
- The Mac build must not get slower: measure load and hitches before and after anything heavy (`--load-report`, `--hitch`).
- Saves must keep loading (old saves too). Colliders and walkable areas change only on purpose, with `--city-walk`, `--target-reach`,
  `--site-reach`, `--hex-audit` still passing.
- Player text: plain words a child can read; six languages (`python3 tools/extract_strings.py`, docs/LOCALIZATION.md).
- Commits: small, signed if git signs here, message says what and why, ending with
  `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>` (or the model you are running on, if not Fable). No model names inside files. No bulk frames in git: keep a few
  before/after boards under docs/art/ or docs/qa/.
- Model (owner, 8 Dec): Fable 5.2 (`claude-fable-5-2`) wherever possible; when it runs out, carry on with Opus 5.5
  (`claude-opus-5-5`) and say so in the hand-off.
- Sub-helpers inside your session: allowed (same model rule), at most 3 at a time, each in its own worktree; your machine has 4 cores.
  (The owner's "go heavy" of 8 Dec lifts the older "at most 6 agents" note in CLAUDE.md for this push.)

## Branches and merging
- **The main line is `claude/kind-wright-rhxixd`** (PR #1 into `main`). GitHub's `main` is only the empty first commit; nothing
  merges into `main` without the owner.
- **Track branches are `art/<name>` or `game/<name>`**, cut from the base your track names. `wt/*` branches are the main session's
  scratch lines (e.g. `wt/art-main`); read them, never push to them. Old `claude/*` and `codex/*` branches are read-only history:
  a track that is told to review one takes what is right by cherry-pick or by hand onto its own branch.
- **Never push a branch named `claude/...`.** `.github/workflows/build.yml` runs on every push to `claude/**` and, when it passes,
  replaces the rolling `latest` release, which is what the owner's Mac updater installs. An unmerged branch there puts untested
  work on the owner's machine. If your session's own rules pick a `claude/...` name, rename the branch to your track's name before
  the first push.
- **History only moves forward.** No force-push, no rebase of a pushed branch, no rewriting another track's commits. Bring main in
  with `git merge`, not rebase, so the main session can see what was resolved.
- **How the main session merges** a hand-off:
  1. Only a branch whose hand-off reports a green full `tools/run_tests.sh` on a sha that already contains the current main line.
  2. One track at a time, art before game when both are waiting (art changes what the game checks render).
  3. Full `tools/run_tests.sh` (and `tools/art_guard.sh` for art) on the merged commit before the main line is pushed.
  4. A merge that fails is not pushed: the failure (check name, log lines, sha) goes back to the track, which fixes it first.
  5. A fault found on the main line after a push is fixed forward with a revert commit or a fix, never by rewriting the line.
  6. After each push of the main line: tell every running track the new sha, and note the merge in `docs/archive/ROADMAP.md`.

## Testing and hand-off
1. While working: the GUT files and check_exit steps your change touches.
2. Before a hand-off: `git fetch origin claude/kind-wright-rhxixd && git merge FETCH_HEAD` (resolve keeping both sides' intent;
   translations: keep every translated string from both sides, then `python3 tools/extract_strings.py`), then the FULL
   `tools/run_tests.sh` on that merged commit (60-80 minutes: run it in the background and wait). Art tracks also run
   `tools/art_guard.sh` (docs/ART_BASELINE.md).
3. Push your branch. Then send the main session a message (send_message tool of the Claude Code Remote MCP server,
   session_id `session_01RfzdfCucsHSY2tLsWjATmX`), at most 20 lines: TRACK, branch + sha; what is DONE AND TESTED (which checks, on
   which sha); what you played and what you rendered and looked at (paths of 1-3 board images in the repo); files outside your
   track that you touched; OPEN items; what you could not verify.
4. Hand off in stages: a first solid stage within about 2-3 hours, then carry on with the next items of your track on the same
   branch, merging main again before each later hand-off. If the main session reports a merge-run failure in your area, fix it first.
5. When your list is done, look for the next most valuable thing inside your track's area and say what you chose and why.

### Which checks a change needs (step 1; the full suite still runs before every hand-off)
All headless with `-- --fresh --orbit --no-intro` unless noted; exact flags in `CLAUDE.md`.

| You changed | Run while working |
|---|---|
| Colliders, props, buildings, junk placement, the hop | `--city-walk`, `--target-reach`, `--site-reach`, `--hex-audit --hex-audit-quit`, `--ground-probe` |
| Lumi, robots, machines (visual) | `tools/turnaround.sh`, `tools/art_guard.sh`, a play-camera render, `--load-report`, `--hitch` |
| Light, sky, water, regrowth look | renders at day, dusk and night, `--lake-view`, `tools/art_guard.sh`, `--load-report` |
| Goals, story, saves, `GameState`, `SaveManager` | `--walk-goals`, `--walk-home`, `res://tools/save_roundtrip.tscn`, `tools/check_old_ledger_save.sh`, `tools/check_clock_save.sh`, `tests/test_goal_audit.gd` |
| The opening and early game | `--walk-opening` (with and without `--no-intro`), `tools/check_intro.sh`, `--autoplay --clarity-log` |
| Travel, bases, the rocket | `--walk-travel` (plus `--walk-travel-save` / `-resume` / `-end`), the all-bases walk (`tools/walk_bases.gd`, coming with G2), `--hex-audit-hubs` |
| Screens, HUD, prompts, text | renders at 1280x720, 1440x900, 1920x1080 and big interface scale, `--title-walk`, `--walk-map`, `extract_strings.py`, `tests/test_l10n.gd`, `--locale=pseudo --l10n-audit` |
| Input, controller | `--walk-jump`, `--walk-opening`, the pad walk, `--walk-map` |
| Sound | `tools/dump_audio.tscn` + `check_audio.py`, `--sound-log` + `check_audio.py --repeat` |
| Film | `tools/check_intro.sh`, `tools/check_rewatch.sh`, frame renders + `tools/intro_sheet.py` |
| Load paths, streaming, meshes | `--load-report`, `--hitch`, `res://tools/rid_race_stress.tscn`, `--record-preload` if the load list changed |

### Done means (all of these, or the hand-off says which is missing and why)
- The fault or item is fixed at its cause; a bug fix comes with a check that fails on the old code and passes on the new.
- Played with real input (a walk in `tools/`), not only unit-tested.
- For anything on screen: rendered from the play camera, opened and looked at, compared with `docs/ART_DIRECTION.md`, and none of
  the "made by AI" tells above in the frame. 1-3 before/after boards committed under `docs/art/` or `docs/qa/`.
- No new error lines in the run's logs and no new GDScript warnings in your files (`tools/warnings_audit.sh`).
- Load time and hitches no worse than before (numbers in the hand-off), old saves load, text in all six languages.
- Main merged in and the full `tools/run_tests.sh` green on that merged sha.

### Hand-off message (copy and fill; at most 20 lines)
```
TRACK: G3 qa   BRANCH: game/qa @ <sha> (contains main @ <sha>)
DONE AND TESTED: <item> - <check that proves it> (full run_tests.sh green on <sha>)
PLAYED: <walks / autoplay run>   LOOKED AT: docs/qa/<board>.png
NUMBERS: load <before> -> <after> ms, longest frame <before> -> <after> ms
OUTSIDE MY FILES: <path> - <one line why>
NEEDS FROM OTHER TRACKS: <track>: <one line>
OPEN: <item> - <what is known>
NOT VERIFIED: real Mac GPU / High preset / sound by ear / <other>
```

## Tracks and the files they own
Art tracks start from branch `wt/art-main` (= main + the art overhaul branch `claude/practical-meitner-eipd0h` merged; read
`studio/HANDOFF.md`, `studio/BRIEF.md`, `studio/BARS.md`, `docs/archive/HANDOVER_AURORA.md` there). Target: more realistic, still super
futuristic; real far-future hardware and places in real light; big changes welcome. Character target `art/concept/lumi_concept.png`.
Blender 4.0 (`blender -b --python x.py`); for bakes `pip install --break-system-packages bpy` (Blender 5.3 as a module; the 4.0
build bakes black). Look tools: `tools/art_shots.sh`, `tools/frame_stats.py`, `tools/art_board.py`, `--life-tour` flags.

- **A0 art-direction** (`art/direction`): the art director and looks critic. Owns `docs/ART_DIRECTION.md`, `docs/art/review/**`,
  `tools/art_shots.sh`, `tools/art_board.py`, `tools/frame_stats.py`. List: write the style bible first (palette with values, the
  material set, light rules per time of day, shape language for machines and buildings, the accent colours and their meaning, UI
  and effects rules, a "do not" list with pictures from the current game), short enough to follow; then tour the whole game from
  the play camera (yard, town, lake, far bases, flight, screens, film) on every art and screens branch as they push, and send each
  track, through the main session, a numbered list of what breaks the bible or looks cheap or generated, worst first, with frames.
  You judge and direct; you change only your own files.
- **A1 art-lumi** (`art/lumi`): Lumi and the worker robots. Owns `player/patch_model.gd`, `player/lumi_style_rig.gd`,
  `art/models/aurora/**`, `tools/hero/**`, `scenes/hero_preview.*`, robot visuals (`robots/**` visual code only, `art/models/robots/**`),
  `docs/archive/HANDOVER_AURORA.md`. List: staged render of everything unrendered (portrait, play camera, the six designs, Locker choices,
  film shots, title); surface (warmer, stained shell, deeper seams), forearms, hands, back views; animation in play with weight;
  workers' ground glow, far mesh, other tiers. Locker "held: holo" must show on Lumi.
- **A2 art-town** (`art/town`): buildings, streets, ground, junk. Owns `planet/city_view.gd` visuals, `art/kit/**`, building
  detail and street dressing code, `planet/sphere/sphere_ground.gdshader`, junk looks (`planet/orbit/sphere_junk_view.gd` looks,
  JunkLooks, litter art), `art/models/junk/**`. List: ivy cards (drew black), inner kit fronts, streets, far shore, skyline that
  is not boxes, open ground to mid values, `--litter-art` showing and default, kit plastics too bright, boards.
- **A3 art-bases** (`art/bases`): bases, machines, shuttle. Owns `systems/camp/yard_art.gd`, `systems/camp/machine_art.gd`,
  visuals in `planet/sites/yard_site.gd` and `planet/sites/far_yard.gd` (colliders and spots stay), `art/models/shuttle/**`,
  `art/models/outpost/**`, rocket/shuttle effects, the film's and system map's ship. List: `studio/pending/bases_round2.patch`
  (render, fix, merge or drop), outpost pad LODs (art guard fails on it), far bases as a far-future outpost, shuttle Mk II-VII,
  plume, Locker paints on the ship, night crush on the built yard.
- **A4 art-light** (`art/light`): light, sky, water, atmosphere, regrowth look. Owns `planet/sky_director.gd`, `planet/sky_body.gd`,
  `planet/binary_sun.gd`, sky/sun/weather/water/cloud shaders, `planet/sites/sphere_water.*`, environment/fog/tonemap, the flora kit
  and `plants/cell_verdure.gd` visuals. List: day, dusk, night all readable (night crush, washed-out day frames behind the map),
  `--look-fx` reviewed as far as software GL allows, regrowth stages that look great (it becomes the game's main reward once
  planting is removed: coordinate with G1 through the main session), wind, light through leaves.
- **A5 art-fx** (`art/fx`): effects and the feel of the job. Owns `art/vfx.gd`, `art/feel_fx.gd`, `player/pickup_fx.gd`, the scoop
  beam and bale press effects, the hex clean-up reveal and outline (`story/objective_hex.gd` visuals, hex overlays), dust, sparks,
  toasts' motion. List: the Moon Sweepers satisfaction: scooping leaves a visibly clean trail, a hex finishing is a small quiet
  event you feel, a bale pressed and sold has weight; every effect restrained, physical and in the palette; nothing cyan by default.
- **A6 art-fauna** (`art/fauna`): animals and small life. Owns `fauna/**`, `art/models/fauna/**`. List: cats, birds, fish and the
  rest look and move like animals (the owner heard a cat that sounded like a helicopter and saw odd ears and fur); they arrive as
  land gets clean and make the world feel alive, calmly; perches and paths that never put an animal inside geometry.
- **A7 art-landmarks** (`art/landmarks`, from `wt/art-main`; run by the project thread "Redesign Greenfall buildings"): the nine
  hub landmarks and the Future Layer. Owns `planet/sites/hub_landmarks.gd`, `planet/sites/hub_landmark_node.gd`,
  `data/landmarks.json`, `planet/future_layer.gd`, `planet/future_layer_sphere.gd`, its lineup tool, `tests/test_landmarks_*.gd`.
  Visuals only (kinds, foot, solids, kiosk spot and states unchanged); the Future Layer pulled back from "everything glows".
- **A8 art-junk** (`art/junk`, from `wt/art-main`; run by a project thread, "redesign trash"): junk and litter looks, taken over
  from A2. Owns `planet/junk_looks.gd`, `data/junk_looks.json`, `art/models/junk/**`, junk/litter shaders, the looks part of
  `planet/orbit/sphere_junk_view.gd` and `planet/sites/sphere_litter.gd`, `tools/junk_lookdev.*`. A2 keeps buildings, streets, ground.
- **A9 art-launch** (`art/launch`, from `wt/art-main`; run by a project thread, "rockets and launches"): take-off and landing as a
  sequence. Owns `planet/sites/hub_hop.gd` camera and timing, `automation/rocket_plume.gd`, `art/shaders/rocket_plume.gdshader`,
  launch dust and sounds' cues. A3 keeps the ship models; G2 keeps travel logic.
- **G1 goals** (`game/goals`, from `wt/v13goals`): planting removed, cleaned land greens by itself, short goal chain. Owns `story/**`
  (not the film: `story/intro.gd`, `story/space_stage.gd`; not guidance: `story/waypoint.gd`, `story/tutorial*.gd`, see G12), `plants/**` logic, `data/objectives.json`, goals/achievements/requests/
  research data, `autoload/SaveManager.gd`, `autoload/GameState.gd`, `tools/goal_audit.gd`, `tools/walk_goals.gd`, `tools/walk_home.gd`.
  List: merge main into wt/v13goals (16 conflicted files; main's no-offline work took save version 6: planting's migration gets the
  next version), full tests, hand off; then pacing gaps (30-49 and 80-92 bot minutes; 7-16 saving for the first robot), message
  burst at a far base's wake, one number called "clean", trees needing hex level 3+ without planting.
- **G2 travel** (`game/travel`, from `wt/v14travel`): bases and flights. Owns `scenes/slice_orbit.gd` travel code, `planet/orbit/**`
  travel, `planet/sites/site_manager.gd`, `planet/sites/hub_purpose.gd`, `planet/sites/far_yard.gd` logic and spots,
  `ui/rocket_picker.gd`, system map UI, `tools/walk_travel.gd`, `tools/walk_bases.gd`. List: the new all-bases walk fails "the beam
  points at this base's step (hex, -1 m from the pad)" at Gantry Works and Stack Works: game fault or walk fault, settle and fix;
  merge main; far Locker sign in the camera's line at the rocket; arrivals rendered at all five far bases; 851 cubes missing after
  Ochre and back; leaving Verdance ends in a proper, satisfying end card for this release.
- **G3 qa** (`game/qa`, from main): base 1 faults. Owns `planet/sites/yard_site.gd` colliders, `ui/globe_view.gd`, `tools/walk_map.gd`,
  `tools/walk_opening.gd`, `systems/events.gd`,
  `planet/sites/jump_reach.gd`, town placement rules for pockets, `docs/archive/QA_VERDANCE.md`. List (docs/archive/QA_VERDANCE.md "First 90 minutes
  at base 1, again"): map view opens inside a yard machine; the art guard's walk-through props and invisible walls; a world event running at save time is not saved (a new event starts at every
  load); hub 4 pocket (`--target-reach` exits 1); add target_reach and city_walk to tools/check_exit.sh; check_old_ledger_save.sh
  writes into a tracked file.
- **G4 playtest** (`game/playtest`, from main): play-tester and controller. Owns `docs/archive/PLAYTEST_CRITIC.md`, new `tools/walk_pad*.gd`,
  `player/player_input.gd`, `player/input_source.gd`, `ui/key_hints.gd`, `Settings` controls. List: play Verdance from New Game to
  leaving the planet as a child would (walks + autoplay + clarity log + renders), a prioritised list of what is confusing, boring,
  broken or ugly with evidence; the whole game on a controller (every screen, every prompt glyph) with a pad walk in check_exit;
  fix what is in your files, send the rest to the main session by area.
- **G5 perf** (`game/perf`, from main): speed and smoothness. Owns `systems/build_budget.gd`, `planet/orbit_preload.gd`,
  `planet/sphere/sphere_streamer.gd`, `ui/loading_screen.gd`, quality presets, `docs/PERFORMANCE.md`. List: load time and hitches on
  main and on `wt/art-main` (what did the art cost: triangles, draw calls, textures, shaders), cut the cost without changing the
  look, a low preset that stays playable, memory (rendered runs use 7+ GB here), export size, CI time (the suite takes 80 minutes:
  make it faster without dropping a check, e.g. sharing one globe build between checks).
- **G6 sound** (`game/sound`, from main): Owns `audio/**`, `autoload/Audio.gd`, `data/sound.json`, `systems/tunes.gd`,
  `tools/check_audio.py`, `tools/dump_audio.*`. List: review `origin/codex/greenfall-audio-2026-11-26` (2 commits) and take what is
  right; per-planet music themes and moods wired on the globe; every action has a sound that fits the new look; nothing loops
  annoyingly (the `--repeat` rules); all measured (nobody can listen here: say so).
- **G7 screens** (`game/screens`, from main): every screen. Owns `ui/**` except `ui/globe_view.gd`, `ui/rocket_picker.gd`,
  `ui/key_hints.gd`, `ui/loading_screen.gd`. List: review `origin/codex/greenfall-playtest-fixes` (1 commit) and take what is right;
  workbench, Bot Bay, Locker, pause, settings, Codex, HUD at 1280x720, 1440x900 (MacBook), 1920x1080 and with big interface scale:
  nothing overlaps, cut off or unreadable; a look that fits "super futuristic, real hardware" (holo panels done properly); the
  upgrade and build flows a child understands without reading much.
- **G9 feel** (`game/feel`, from main): how Lumi handles. Owns `player/patch.gd`, `planet/sphere/sphere_motor.gd`,
  `planet/sphere/sphere_cam.gd`, `planet/sphere/sphere_input.gd`, `data/patch.json`, `tools/feel_probe.gd`. List: movement, turning,
  stopping, the hop, the scoop's reach and rhythm, carrying, the camera in town and by walls, on keyboard+mouse, trackpad and pad:
  measured (feel_probe) and tuned so the job feels calm, weighty and precise; no snag points, no camera clipping; nothing here may
  break the walks.
- **G10 words** (`game/words`, from main): every word the player reads. Owns `locale/**`, WREN's lines and other story text data,
  Codex text, names of places, robots and upgrades, `tools/extract_strings.py`, `docs/LOCALIZATION.md`. Text inside goal data
  (`data/objectives.json` and friends) belongs to G1: send G1 the rewrite through the main session. List: read all player text in
  play order; rewrite what sounds generated, padded or cute into short, plain, human lines with one voice for WREN; one name per
  thing everywhere; six languages kept complete and natural; nothing said twice.
- **G11 robots** (`game/robots`, from main): the crew. Owns `robots/**` logic (not visuals), `automation/**`, the Command view and
  Bot Bay screens' behaviour, `tools/walk_home.gd` robot steps. (Takes `robots/sphere/sphere_crew.gd`, `sphere_bales.gd` and
  `automation/**` over from G3.) List: robots are the fun heart: what each is doing is readable at a glance, they never get stuck
  or pile bales (a 100-minute soak with `--bale-watch` stays clean), building and upgrading them is one clear step, they keep
  working at other bases while the game runs, and watching them clean is satisfying.
- **G12 guidance** (`game/guide`, from main): "it should guide you
  easily". Owns `story/waypoint.gd`, `story/tutorial.gd`, `story/tutorial_marker.gd`, the objective card's UI, `tools/clarity_log.gd`
  (taken over from G1, which keeps the goal chain and goal data). List: one card, one beam, no bursts for the first 60 minutes:
  clarity-log runs, every stretch with nothing to do or two things shouting fixed, beam, trail and card rendered and looked at;
  goal-data text changes go to G1/G10 through the main session.
- **G13 lake edge** (`game/lake`, from main 607940f9, started 9 Dec 04:05 UTC): one job. Lumi goes dead at the lake's edge with a key
  held (check_exit `walk_opening_spots`, every second GitHub build). Owns `Patch.shore_clamp_at` and the step-back in
  `player/patch.gd` `_move`, and the shore part of `tools/walk_opening.gd` `_spot_test`, until it hands off; G9 keeps `--feel=shore`.
- **Q1 broad bug hunt** (`qa/bugs`; a second QA session started by the project coordinator): full suite, soak and autoplay logs for
  SCRIPT ERROR/WARN, save/load edge cases, a static read of the scripts for crash paths; fixes on its own branch, findings in other
  tracks' files sent to the main session as short notes. It leaves the QA_VERDANCE list to G3.
- **G8 film** (`game/film`, from `wt/art-main`): opening film and story moments. Owns `story/intro.gd`, `story/space_stage.gd`,
  `data/intro_shots.json`, `story/homecoming.gd`, `story/bloom_finale.gd`, the ark and pod models. List: the film with the new Lumi,
  light and town (re-render every shot, fix what the art changed); the dome breaking as a real shatter; the hazy sky shot over the
  city; the ending moment when Verdance is done; `tools/check_intro.sh` and `tools/check_rewatch.sh` green.

## Sessions started 8 Dec (for the integrator: send_message / get_session ids)
| Track | Branch | Session |
|---|---|---|
| A0 art-direction | art/direction | session_01RfzdfFaaTm2QGUtd6mhdNE |
| A1 art-lumi | art/lumi | session_01RfzdfDcahv9C7hC2MN9q44 |
| A2 art-town | art/town | session_01RfzdfDG9PZ2kx8RP6jGkDE |
| A3 art-bases | art/bases | session_01RfzdfFFjtP5vdAC3X8q8gF |
| A4 art-light | art/light | session_01RfzdfDCMh7eZ4ARvZ1TSj7 |
| A5 art-fx | art/fx | session_01RfzdfFfFzmwiRfnAkbgxMo |
| A6 art-fauna | art/fauna | session_01RfzdfE5JJbjyePckRAByh9 |
| G1 goals | game/goals | session_01RfzdfFeDFLDERi8Xdd2d2H |
| G2 travel | game/travel | session_01RfzdfDC7ZBXq6LqX5uxhZ2 |
| G3 qa | game/qa | session_01RfzdfGywBXrA2Agyad9kai |
| G4 playtest | game/playtest | session_01RfzdfCxSn7HJK1wGbdFZYt |
| G5 perf | game/perf | session_01RfzdfF4eeZDPeZe9niLwHz |
| G6 sound | game/sound | session_01RfzdfDe7yuc26g5pPVeS59 |
| G7 screens | game/screens | session_01RfzdfCPqUdJgu52UbxNVXH |
| G8 film | game/film | session_01RfzdfFHq9DEtBiqya2EUZR |
| G9 feel | game/feel | session_01RfzdfEqMCQdqFoiYpKFVNX |
| G10 words | game/words | session_01RfzdfDhPBcrPQK9y25Ycr6 |
| G11 robots | game/robots | session_01RfzdfGmaHT1r9gJRVte9eq |
| A7 art-landmarks | art/landmarks | session_01RfzdfCxHbzeveTxzj6iFQw (project thread) |
| A8 art-junk | art/junk | session_01RfzdfE8Nbf3Wt6Cm7Rnz7N (project thread) |
| A9 art-launch | art/launch | session_01RfzdfGfzvjPLAkVAwd5ez3 (project thread) |
| G12 guidance | game/guide | session_01RfzdfFkk9KVH1n1EiikqBE |
| G13 lake edge | game/lake | session_01RfzdfFVU8d53W2tJKMyqtf |
| calm pop-ups and message bursts | game/calm | session_01RfzdfFeWMp7xjsvowacY5d (project thread) |
| first-play review (docs/qa/FIRST_PLAY_REVIEW.md, draft PR 22) | game/first-play | project thread |
| environment and rain | art/environment | project thread |
| robots' body language | art/robot-life | project thread |
| rain sound | game/rain-sound | project thread |
| healing score between songs | game/soundscape | project thread |
| home and far base machines | game/stations | project thread |
| integration checker (read-only; says which branches merge cleanly) | none | session_01RfzdfDj6dCwGFj561czZvC (project thread) |
| Q1 broad bug hunt | qa/bugs | session_01RfzdfEaNHJLxxtcM55kvpB (project thread) |

Art direction: track A0's style bible is `docs/ART_DIRECTION.md` on `art/direction` (findings per track in
`docs/art/review/FINDINGS_01.md`). Its calls bind every track: cyan = Lumi only; amber #ffb342 = the one next step / usable; red =
no / danger; green = clean, plants only; violet and white beams retired, one guide at a time; Settler livery warm white #d9d2c4,
graphite, one orange band; ground dark damp asphalt #55453d; greens olive / moss, never lime.

Pushes to the main line cancel the build that is running, so the integrator pushes in batches.
Since 9 Dec a second session of the owner's ("Build a playable test version", session_01RfzdfEUN8vFwvLHYvVxgA6, a project
thread: it cannot be messaged from here) also merges tracks into the main line. Always `git fetch` before branching; hand-offs name
the main-line sha they were tested on. Batches under test are pushed as `wt/batchN` so tracks can merge the coming base.

Integration order when hand-offs arrive: G2 travel, G3 qa, G1 goals, then `wt/art-main` (the art base, once its own suite and the
art guard pass), then art and other tracks as they come; each merge batch gets one full run on the integrator's machine before the
push to `claude/kind-wright-rhxixd`.

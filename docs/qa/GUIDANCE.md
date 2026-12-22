# Guidance: the first 60 minutes (track G12, 8 Dec 2026)

The owner: "It should guide you easily through the game"; goals and story "walk you through simply without overdoing it".
The rule (docs/ART_DIRECTION.md section 4): one guide at a time: one beam, one ring, one trail; amber `#ffb342` is the next step.

Everything here was seen in headless runs and software-GL frames (opengl3, Low, 960x540). Nothing here says anything about a real
Mac GPU. Frames named `screenshots/...` are not in git (the folder is ignored); the boards under `docs/qa/guide/` are.

## How it was looked at
- `godot --headless --path . -- --fresh --orbit --no-intro --autoplay --time-scale=8 --clarity-log --quit-after=3700`: 64 game
  minutes on main + game/calm, before any change (`screenshots/guide/clarity60.log`).
- `--walk-opening` on main: PASS (143 checks), read for the same faults.
- Step frames, the checklist's four cards and story steps 0-10, Lumi stood 12 m from the step's target:
  `tools/shot.sh guide/steps_day --orbit --no-intro --step-shots=6 --step-shots-checklist --step-shots-to=10 --step-shots-goals=0
  --step-shots-tag=_day` (before the fixes) and the same with `--orbit-time=0.02 --step-shots-tag=_night` (after the first fixes).
  Boards: `docs/qa/guide/steps_day_before.jpg`, `docs/qa/guide/steps_night_after1.jpg`, and the day frames again after all
  the fixes, `docs/qa/guide/steps_day_after.jpg`.
- After the fixes: `--walk-opening` PASS and `--walk-home` PASS (17 reloads) on the first stage (74228c2); `tools/check_guide.sh`
  PASS on the second (15 game minutes played, 0 faults; after the load the card and guide were up in 0.1 s); the full
  `tools/run_tests.sh` on the merge with main: see the hand-off message.

## Found
| # | What | Where seen | Whose | State |
|---|---|---|---|---|
| 1 | Step 1 "Fix the bench": five marks on the bench at once: beam, ring, trail, the checklist's amber chevron and its own ring | `steps_day_before.jpg` top left; clarity log `drawn: beam, marker` | G12 | fixed |
| 2 | The beam slid across the yard as a streak when its place changed by under 30 m, and popped at full strength when over | code read; the log's beam line flips bin, hex, bin inside 2 s at 5.2-5.4, 6.3-6.4, 8.0-8.6 min | G12 | fixed |
| 3 | A far base has a second Waypoint (its landmark beam) that can draw while the card's beam draws | `planet/sites/hub_purpose.gd` `_way` | G12 | fixed (only one draws) |
| 4 | The trail ran from Lumi's feet all the time, wherever he went: a player who wanders off is followed by arrows | play frames | G12 | fixed (trail only for a new place or when Lumi stands still) |
| 5 | The goal card's picture, pips, bar and border were cyan (cyan is Lumi's only) | `steps_day_before.jpg` | G12 | fixed (amber, hairline border) |
| 6 | The first CD's gold ray and big disc stand 4 m from the bench and are brighter than the guide beam by day: at step 1 it reads as "go here" | `steps_day_before.jpg` top row | `planet/cd_finds.gd` (owner item 108 asked for the ray) | open: sent to the main session |
| 7 | The guide beam is a thin white line by day (additive on a bright sky); the arrows are violet; the hex outline is a cyan curtain | both boards | A5 (look), A0 | open: sent |
| 8 | "Carry your bale to the scale by the bin" and the beam to the bin come back on every bale for the whole hour: the beam went to another place 4.4 times a minute | clarity log 4.7-13 min and on | G1 (`story/objectives.gd` `situation_hint`) | open: sent. Say it for the first few bales only |
| 9 | "Build a Haul Bug" shows with "84% .. 97%" for a minute before the plans exist: nothing the player can do matches the card | clarity log 16.0-17.0 min | G1 | open: sent |
| 10 | "Wake base 2 of 6" stood 5.5 minutes with no line saying what to do there; "Wake base 3 of 6" the same | clarity log 32.1-37.5, 39.5-47.3 min | G1 (fixed on game/goals: the far base's step is on the card) | open until game/goals merges |
| 11 | At a far base two cards say what to do (the goal card and the base's own) and the landmark's own tall mark draws beside the card's beam: in a 63-minute strict run after the fixes, 0 faults at home (0-37 min), then `FAULT(cards)` on arriving at bases 2, 3 and 4 and `FAULT(two)` 44 times in 25 minutes there | `screenshots/guide/clarity60_new2.log`; `planet/sites/hub_purpose.gd` `_card`, `_mark`, `_beacon` | G2 / G1 | open: sent |
| 12 | Message bursts: 8 in 60 minutes. Worst 47.3-48.1 min (base 3 wakes, tower boost, research, rocket Mk II: 14 messages in 50 s); also 6.5 (tower), 10.1 (first robot), 13.2 (seed tin), 22.2 (shuttle), 37.6 (base 2 wakes) | clarity log `BURST` lines | game/calm | open: sent |
| 13 | The goal card's title wraps to two lines at 960x540 for six of the first eleven steps (210 px for the title beside a 56 px picture) | both boards | G7 / G12 | open: a layout choice with the panel under it (`ChecklistCard.W`) |
| 14 | The clarity log named the beam's place by the nearest yard object, so a hex beam near the bench read "beam: bench" | clarity log 7.4-8.5 min | G12 | fixed ("beam: hex, site 0 (x, z)"; the log also prints what is drawn: `drawn: beam`) |

Not faults, checked: the checklist's "Bring your chest to the trash bin" has no beam only when the chest is empty (the frame forced
that state; in play the step starts with the eight pieces just scooped in the chest). No stretch without a card in 64 minutes
(longest 0 s). The beam's spot is on walkable ground wherever the log's reach check looked.

## Fixed (each with a check that fails without it)
- **One beam** (`story/waypoint.gd`): every Waypoint is listed; the card's (child of Objectives) goes first, another waits while it
  has a place. `tests/test_guide.gd` (3 tests).
- **A fade, never a slide** (`story/waypoint.gd` `_settle`): the beam shows a first place at once and stays there as long as that
  place is asked for at least once every 0.6 s; then it fades out and comes up wherever is asked now (about 1.4 s in all). A flip
  shorter than 0.6 s moves nothing. `tests/test_guide.gd` (7 tests). The first version waited for the NEW place to be asked 0.6 s
  without a break: a cleaning step's hex beam flickers with the camera (it is asked for only while the hex is off screen), so the
  beam stayed 19 m from the card's place. The log's own `mismatch` check caught it (`screenshots/guide/clarity_dbg.log`, 2.2 min).
- **The amber marker stays off places the beam marks** (`story/tutorial.gd` `marker_yields`). With the fix taken out,
  `--clarity-log --clarity-strict` writes `FAULT(two): 2 guides at once for 1.5 s: beam, marker` and exits 1
  (`screenshots/guide/clarity_before_fix.log`); with it, 0 faults.
- **The trail rests** (`story/waypoint.gd` `_trail_for`, `_trail_wanted`): 12 s of arrows when the beam comes up at a place it has
  not stood on in the last 5 minutes, 12 s again when Lumi has stood still for 5 s. `tests/test_guide.gd` (3 tests).
- **Card colours** (`ui/objective_card.gd`, `ui/checklist_card.gd`): amber mark, pips and bar; hairline border.
- **The clarity log watches the guide** (`tools/clarity_log.gd`): `FAULT(kind)` lines, `--clarity-strict` exits 1:
  `empty` (no card 60 s), `nothing` (a card and nothing to act on 60 s), `two` (two guides drawn 1.5 s), `cards` (two cards),
  `mismatch` (the drawn beam is not where the card's step sends Lumi for 4 s), `reach` (the beam stands where Lumi cannot walk),
  `late` (after a load the card and guide took over 3 s). The summary line adds how often the beam moved.
- **`tools/check_guide.sh`** (in `tools/check_exit.sh`): a new game played about a quarter of an hour and its save loaded, strict.

## Left
- For G1, new: a cleaning step's beam is asked for only while its hex is off screen or over 15 m away (`Objectives.hex_beam`), so
  the ask flickers as the camera turns while Lumi works 6 m from the hex. The beam now holds steady through it, but a beam on the
  hex Lumi is already working beside adds nothing: ask for it only when Lumi is outside the hex and some way off.
- For G10: the checklist's lines in `story/tutorial.gd` say "bench" ("Fix the Settlers' old bench", "Buy an upgrade at the
  bench"); the glossary says workbench. Left to the words track with its six translations.
- Not looked at: the guide at the far bases in rendered frames (the log's `cards` and `two` checks will speak there), a controller,
  the High preset, a real Mac.
See the table: 6 (CD ray), 7 (beam look and colours), 8-10 (goal logic), 11 (far-base card and marks), 12 (bursts), 13 (title width).

## 9 Dec: on the new art (branch merged with the integrator's batch 5)
Frames: `docs/qa/guide/steps_day_newart.jpg` (day, the checklist's first and last card, steps 0, 2, 6, 8; software GL).
- Step 1 shows one guide: beam, ring, trail. The first CD's ray no longer stands beside the workbench.
- **Open, for A5 (the hex outline's look): at "Clean the glowing hex" nothing glows by day.** The outlined hex is a faint blue
  tint along the pad's edge; the card says "Clear the outline" and a player cannot see one from 12 m (`step_06_hex`, also steps
  0 to 5 and 7, which all lean on the outline). Before the art overhaul the outline was a bright cyan curtain
  (`steps_day_before.jpg`): too loud, but visible. It needs a line that reads in daylight, in amber.
- Open, for A5: the beam is still a thin pale line by day and violet in the file (not recoloured here: the owner's call).
- Open, for G7: WREN's line still shows scrambled glyphs at its end in these frames ("so we can 1\>= &0$"); G7 reports it removed
  on its branch.
- The beam now leaves an old place inside 0.75 s (0.3 s hold, 0.2 s fade-out) to meet `tools/beam_audit.gd` (0.9 s); the nudge
  (`Objectives.nudged`) brings the resting trail back.
- Suite on the merge (38512e7 / 74d27a2): see the hand-off; failures left are the batch's own (codex text naming other planets,
  the end card, the bloom finale, `walk_input` RB, `beam_audit` hub_fly_N short of the price); `walk_travel_all` not yet attributed.
- Night frames on the new art: `docs/qa/guide/steps_night_newart.jpg`. The beam, ring and trail read well at night; the outlined
  hex at "Clean the glowing hex" cannot be seen at night either (a faint blue patch).
- A 59-game-minute strict clarity run on the merged branch (`screenshots/guide/clarity60_merged.log`): 0 faults at home (0 to
  30 min); no second card at the far bases any more; 51 `FAULT(two)`, every one "beam, landmark mark" at a far base (G2,
  `planet/sites/hub_purpose.gd` `_mark`). No `empty`, `nothing`, `stuck`, `mismatch` or `reach` fault. 1 nudge. 8 bursts of 4
  messages in 30 s, at 3.7, 6.7, 23.0, 26.8, 33.4, 41.3, 42.4 and 49.6 min (calm).
- Far-base and travel-step frames on the new art: `docs/qa/guide/far_base_newart.jpg` (base 2 on arrival, twice; "Fly to the
  next base" at home with 0 and with 5K cubes; states forced with `--orbit-hop=9 --hop-skip --objective=16` / `--objective=15`).
  - **Arrival at Garden Row: the card says "Wake base 2 of 6" and two price chips, and nothing in the picture says what to do
    first** (no beam, no visible outline, no line on the card after its why has folded; Lumi stands at the rocket with its
    prompt). For G1/G2: the card's line for the base's first step ("Clean hexes round this base") should stay up while that
    step runs, and the first hex needs a visible outline (A5).
  - "Fly to the next base" at home: the rocket is behind the camera; all that points is the edge arrow, about 8 px, violet, on
    the screen's left edge (and the trail, which starts behind Lumi here). The pad's own painted amber arrows on the ground
    sit beside it and are far larger: once the guide turns amber they will read as the guide (A3/A5).
  - The clarity log now prints `drawn: beam + trail` while the trail's arrows draw.
- Controller only, the opening to the first robot (`--walk-opening --walk-opening-pad --walk-opening-no-reload`, headless, on
  ab77153): 161 checks pass, 4 fail, all in the prompts' key names (G4: `ui/key_hints.gd`, the prompt's glyph), none in the
  guide: the key strip shows "M map", "V lens", "G goals" on a pad, and at the first step the workbench prompt reads
  "E   Fix the workbench" where the pad's A is meant. The card, the beam and the steps themselves are the same as on keys.
- Fixed, 9 Dec (`docs/qa/guide/edge_arrow_far_card.jpg`, before and after): the edge arrow is about 30 px on a 960x540 screen
  (it was 8), the guide's colour with a dark rim and a notch, one slow swell when it appears and then still
  (`ui/edge_arrow.gd`, `Waypoint.EDGE_INSET`); at a far base that is not awake the card keeps the base's step line under the
  title ("Clean hexes round this base. Then wake its Windpump.") after other steps' reasons fold away
  (`ObjectiveCard.why_stays`). Tests in `tests/test_guide.gd`.
- Step 1's card (A0's review 4): "Fix the Settlers' old workbench: press E" wrapped to three lines. Now the title "Fix the
  workbench" and the key as an amber chip under it (`docs/qa/guide/step1_card_after.jpg`); the chip takes whatever glyph the
  active device has (`ObjectiveCard.key_of`, `split_key`; `story/tutorial.gd` text "Fix the workbench  {interact}", six languages).

## 9 Dec, after G4's first-timer play of batch 5 (docs/archive/PLAYTEST_CRITIC.md on game/playtest)
| # | Found | Done |
|---|---|---|
| 1 | Bursts: 7.0-7.3 min three toasts, three WREN lines and two card changes in 20 s, two keys taught at once; 39.7 min five things in 10 s | The message bar (`ui/subtitles.gd`) starts at most 3 messages (a toast, or one whole WREN line) in any 32 s of its clock and one new hint per 20 s; the rest wait in their order; a hint or goal line held back 45 s is stale and goes; story and WREN lines are never dropped. The film's lines are not paced. The clarity log counts a message when it STARTS ON THE BAR and a burst is `FAULT(burst)`. |
| 2 | Minute 0.7: "A robot part is buried nearby..." under the card "Buy an upgrade" | Hints (kinds hint / tip) are cut until the first robot is built (`Subtitles.cut`, `hints_wait`). |
| 3 | 32.0 min: "Fly to the next base" with "Head home: follow the beam to the tall smoke." under it | The card drops the "head home" line on a travel step (`ObjectiveCard.one_direction`); the beam still leads to the rocket. |
| 4 | A card that arrives already done ("Clean 20 hexes 20 / 20") | The card moves on without its green DONE beat when a step ends before its card has faded in. Open for G1: `Objectives.complete` still sends "Objective complete" and its chime for such a step. |
| 5 | Bases 2-4: beam and landmark mark together | G2's (`planet/sites/hub_purpose.gd`); not touched. |
| 6 | 19.4 min: "parts 95 / 150" and nothing says where parts come from | When only Parts are short the card's line reads "Parts are buried in the trash. Dig where it beeps." (six languages). |
| 7 | "A visitor north-west of you ... press E for a photo" (no compass, photos never introduced) | The visitor event needs the flag `photo_taught` (data/events.json); nothing sets it yet. |

Before / after, New Game to the landing at base 2, autoplay, strict (`--clarity-quit-at-far`):
- before (the merged branch, `screenshots/guide/clarity60_merged.log`): bursts at 3.7, 6.7, 23.0 and 26.8 min.
- after (`screenshots/guide/clarity_pace_after.log`): landed at 27.5 min; 0 bursts, the busiest 30 s had 3 messages; 0 guide
  faults; 14 toasts and 16 WREN lines shown, 87 cut.
`tools/check_guide.sh` now plays exactly that stretch (job `guide` in tools/check_exit.sh), so a burst before base 2 fails the suite.

Changed on purpose, by the ruling "one new thing at a time": `tests/test_onboard.gd` test_story_goes_before_info_and_speech_before_both
expected four messages back to back; the fourth (a plain info line) now waits for the pace and goes stale, the order of the
first three is still asserted. `tests/test_events.gd` now expects no visitor without `photo_taught`.

Open:
- Glim's key hint ("Tap F: Glim shows the trash you missed...") comes at minute 7, before the first robot, so it is cut with
  the other early hints and F is not taught on the bar any more. It belongs on the "Repair Glim" card's line (G1/G10).
- "New sighting: ..." lines arrive as kind hint (four inside a minute at 20.2-21.3 min) and were already cut as low value.
- German "Empty your chest into the trash bin" reads "Leere deine Brust in die Mülltonne" (Brust is a person's chest): G10.
- data/events.json rare_part_signal still says "Follow the violet beam": a second beam by design, behind the Signal Finder.

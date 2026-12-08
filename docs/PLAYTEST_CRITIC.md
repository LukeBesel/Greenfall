# Play-tester's list: Verdance from New Game to leaving the planet (track G4, 8 Dec 2026)

Played the way a child of eight would meet it, on main 5874e71 (before the planting removal of track G1 and the travel
work of track G2). Software GL at 960x540, Low: nothing here says anything about a real Mac, a real controller in a real
hand, or how it sounds (nobody can listen here).

## What was played and looked at

- **Soak, New Game to the end of the story:** `--fresh --orbit --autoplay --soak --clarity-log --time-scale=8`
  (105 bot minutes; a person takes about twice as long). Every card, toast, beam and WREN line was read from the
  `[clarity]` log. 0 script errors, no stuck spot, no warning that held. The story ends at 102.6 bot minutes.
- **Rendered and looked at** (frames named below; boards in `docs/qa/`): the first view after the film, the rendered
  home walk (`--walk-home --walk-home-shots`, 26 frames: every step start, the Bot Bay, the workbench rows, the shuttle,
  the map, Requests), the controller tour of every screen (`--pad-audit --audit-shots`), the pad walk's own frames.
- **Real input:** the pad walks of this track (`--walk-pad`, `--walk-pad-screens`, `--menu --walk-pad-title`).
- The corner hint of the film ("A pause · B skip", "Space pause · Esc skip") is 12 px at 45% white: a child will not
  see that the film can be paused or skipped (frame pad/00; film).
- Still to look at (next stage): the opening film frame by frame, the travel walk's frames (arrivals, the end card),
  day against night, the far bases.

Areas are the tracks of `docs/HELPERS.md` as of 8 Dec: goals (G1), travel (G2), qa (G3), screens (G7), film (G8),
feel (G9), words (G10), robots (G11), guidance (G12), art (A0-A9). The owner's direction of 8 Dec (one planet, looks and
feel first, no bugs, easy guidance: "one card, one beam, no bursts") is the yardstick.

## Pacing as the autoplay bot played it (bot minutes)

| Step | From | To | Wait |
|---|---|---|---|
| Fix the bench, three upgrades, Baler, 3 bales, signal tower | 0.0 | 5.9 | steady: something new every minute |
| **Build your first robot** | 5.9 | 14.8 | **8.9** |
| Clean 3 hexes, first seed, Haul Bug, 10 hexes, map, base 2 | 14.8 | 27.3 | 1-4 each |
| Build the shuttle | 27.3 | 34.0 | 6.7 |
| Fly, wake base 2, fly, wake base 3 | 34.0 | 50.2 | 2.6, 5.0, 1.4, **7.2** |
| Tower 2, research, rocket Mk II, base level 3 | 50.2 | 53.6 | under 2 each |
| Fly, wake base 4, Seedling, base level 4 | 53.6 | 68.9 | 3-5 each |
| Fly, wake base 5 | 68.9 | 80.7 | **8.6**, 3.2 |
| Rocket Mk III, base level 5 | 80.7 | 85.2 | under 3 |
| Fly, wake base 6 | 85.2 | 101.9 | **10.4** (the bot kept spending while the card asked for 200K), 6.3 |
| Build the Mk V drive | 101.9 | 102.6 | 0.7 |

About 3.4 hours for a person. The owner asked for 4-5 (item 57): the planet is a little short, and the first
quarter hour holds its one real hole.

## The list

### Blockers
| # | What | Evidence | State |
|---|---|---|---|
| X1 | **A Bot Bay bought at a far base is forgotten at the next save.** `SliceOrbit.persist_save` rebuilds `GameState.orbit` at every save and kept only the rocket's keys; `BotBay.mark_built` writes `GameState.orbit["bot_bays"]`. 450 cubes and 20 parts gone within a minute (the 60 s autosave) or at Quit. It is also why `walk_travel` failed now and then ("E with the price builds it there", "E at this base's Bot Bay opens its own screen": an autosave in the 1.5 s after the build). | full run of 8 Dec on an idle box: `check_exit walk_travel` exit 1 | fixed here ("bot_bays" kept; `tests/test_g4_save.gd` fails on any key a save would drop, 2 failures before). A Bot Bay already lost in a save stays lost. |

Nothing else in 105 bot minutes, the home walk or the pad walks stopped a player, lost progress or pointed somewhere
unreachable. (Known and owned elsewhere: the hub 4 pocket of `--target-reach`, track G3.)

### Confusing

| # | What a child meets | Evidence | Area |
|---|---|---|---|
| C1 | **The map tells him he has done nothing.** The step "Look at the map" comes after ten clean hexes; the map opens on "VERDANCE 0% CLEAN" and "1 of 4,955 hexes around the bases". The first big reward moment reads as a zero. Show the home base's own % (it moves) or "10 hexes clean" in the big number. | frame home/09_map_open | guidance (G12) / qa (G3, map) |
| C2 | **The end of the game is a toast.** The Mk V drive is built: one toast "To be continued: the trip to Ochre comes in a future update. Keep restoring Verdance!", two WREN lines ("we can't reach Ochre yet. Its sky is still full of dust." / "So we stay a while."), and the card drops to "Find a memory shard, Reward: +60 cubes" while he holds 500K cubes and sells at x525. No picture, no card, no "you did it". | soak 102.6-102.9 | travel (G2) / goals (G1): "end well on Verdance" |
| C3 | **Workbench and Bot Bay text is hard to read.** The panels are glass over the busy world; the grey description sits on junk, a white machine or a black pole. Locked rows say LOCKED with no reason and no "when". The Bot Bay's header ("ROBOTS 1 · CREW SPOTS 3 · ABOUT 18 HEXES AN HOUR") and its BUILT / CREW / TIER rows are tiny capitals a child will not read. The price stands twice (row and above the button). What works: the one big green button and "You can buy this now!". | frames home/05, home/11, home/19 | screens (G7) / robots (G11, Bot Bay) |
| C4 | **Three texts on top of each other at the workbench.** The prompt "E Open the workbench", the red detector line "BURIED PART · SIGNAL 67%" and a fading WREN subtitle bar all lie on the same spot at the bottom centre. None can be read. (Owner, item 81: "overlapping text".) | frame home/12 | screens (G7, HUD) / guidance (G12) |
| C5 | **"While you were away, your robots here cleaned 66 hexes and earned 719.54K cubes."** Shown on flying back to a base. It is true (the base worked while Lumi was at another one), but these are the words of the offline card the owner had removed (item 110). "Your robots here cleaned 66 hexes" says the same without "away". | soak 99.6; robots/sphere/crew_talk.gd:156 | robots (G11) / words (G10) |
| C6 | **The map explains itself two or three times and is small.** "Drag to turn the planet. Scroll to zoom." then "Drag to spin · Wheel to zoom · M close · V Find Lumi" then a Find Lumi button; on a controller two rows of the same glyphs. The globe is about a fifth of the screen's height with the yard showing behind and through it; "Landing Yard" and "Garden Row" print over each other; WREN's subtitle stays on top. | frames home/09, uitour/09 | qa (G3, map) |
| C7 | **"Fly to the next base" carries a price.** The card shows "cubes 61K / 200K, parts 17 / 60" under "Fly": it reads as the fare. It is the price of waking the base he flies to. Either say so ("Save 200K to wake the next base, then fly") or show it on the Wake step only. | soak 85.4-95.6, frame home/14 | travel (G2) / guidance (G12) |
| C8 | **Too many lines at once at three moments.** (a) Right after the tower: six WREN lines in 40 seconds (hello, the Cradle, green again, the Bloom Core, Glim, the Bot Bay): four new ideas before he can move. (b) Waking a base: four toasts together, among them "Everything sells for x525 now." and "Home: fuel 2/10, power 2/10". (c) "Air Scrubber online. The fans spin up with a long, dusty sigh." came three times in 25 seconds (99.3-99.7) and once more at 86.4. | soak 5.7-6.4, 101.8, 99.3 | guidance (G12) / words (G10) |
| C9 | (withdrawn) "The first goal is behind him": only with the dev start `--no-intro`. After the film the first view looks at the yard with the gold beam on the bench in frame (frame pad/01). | frames first/first.png, pad/01_first_view | - |
| C10 | **Parts: needed, never explained where from.** "Base level 2 needs 150 parts" shows "Need 50 more parts." and stops there; cubes get "Pick up trash to earn them." | frame home/11 | guidance (G12) |
| C11 | Beside a building the camera looks at the wall: the whole frame is a facade, Lumi is under the junk and the subtitle. | frame home/25_heavy_piece | feel (G9, camera) |
| C12 | On the profiles page "Rename" opens a text box. With a controller alone there is nothing to type with (B leaves it, so nobody is stuck). Hide Rename on a pad, or offer a few ready names. | `--menu --walk-pad-title` | screens (G7) |

| C13 | **Card, toast and prompt say the same thing at the same time.** After the Baler: the card "Sell 3 bales: Press [X] for a bale. Cubes for the signal tower.", a toast "Baler in! Fill your chest, then press [X] for a bale." and the prompt "A Open the workbench" directly above the toast. After the bench: card "Buy an upgrade at the bench" and toast "Workbench fixed! Press A at it to buy upgrades." Say it once (the card), and let the toast only cheer. Also "bench" against the glossary's "workbench". | frames pad/08_baler, pad/02_after_checklist | guidance (G12) / words (G10) |
| C14 | A rate "+0.53/s" stands beside the cube count from the first minute. It means nothing to a child, and after a purchase it goes negative ("0  -2.2/s", "PARTS 11  -25"): it looks as if cubes are draining away. | frames pad/02, pad/08, pad/09_glim | screens (G7) |

### Boring

| # | What | Evidence | Area |
|---|---|---|---|
| B1 | **Saving for the first robot.** 8.9 bot minutes (15-20 for a person) of one loop: fill, press, carry, sell, about 8 cubes a bale against a price of 220. Nothing new appears, nothing is said. This is where a child puts the game down. Halve the price, or put one small new thing in the middle (a second scoop upgrade that pays for itself, a first found CD, a visitor). | soak 5.9-14.8; also QA_VERDANCE V6 | goals |
| B2 | **"Build a Haul Bug" starts as a waiting bar.** "Keep cleaning. WREN is looking for Haul Bug plans. 29%". Nothing he does moves it faster. Tie the bar to something he does (bales made), or skip the wait. | frame home/06 | goals (G1) / robots (G11) |
| B3 | The long saves before bases 3, 5 and 6 (7.2, 8.6, 10.4 bot minutes) with the card standing still. The robots earn; the child watches a number. A small job at the far base while the number grows (its own first hex, its bench) would fill them. | soak, table above | goals / travel |
| B4 | The card after the story is the first unfinished early goal ("Find a memory shard, +60 cubes"). Rewards of early goals should scale, or the card should pick a goal of the player's size. | soak 102.7 | goals (G1) |

### Ugly

| # | What | Evidence | Area |
|---|---|---|---|
| U1 | A thick black pole (a bunting pole by the bench) stands between the camera and the workbench: it cuts the play view and the workbench screen in two. | frames home/12, home/19 | art-bases (A3) |
| U2 | The First Seed greenhouse is thin black sticks over flat brown slabs. (It goes with planting if G1 removes it.) | frame home/02 | art-town / goals |
| U3 | The Bot Bay is a plain white box with a blue bin; beside the yard's other machines it looks unfinished. | frames home/05, home/06 | art-bases (A3) |
| U4 | A white glare blob at the lower left screen edge by the bench (a marker's bloom at the edge of the frame). | frame home/12 | art-light (A4) |
| U5 | HUD small print: "CORE 4%" under the hotbar and the three stacked boxes at the top right ("FIRST STEPS", "LANDING YARD 0% CLEAN", "VERDANCE BASES 1/6") are tiny at 960x540; "BASES 1/6" in minute zero means nothing yet. | frame first/first.png | screens |
| U6 | The pause menu's key list lies over the hotbar, which still shows through behind the menu. | frame uitour/16 | screens |

### Tools that misled (fixed or to fix)
- `--pad-audit --audit-shots` in a rendered run photographs the loading screen for its first eight screens (it starts
  before a slow load ends) and reports "Locker: no bots section" on a fresh game. It is not in CI; the pad walks
  below replace it.
- `screenshots/autoplay_report.json` in the repo is an old tracked file, not this run's.

## The whole game on a controller

Walks added (all in `tools/check_exit.sh`; each fails on any key or mouse event and on any key or mouse name in a text
on screen):

- `--walk-pad`: film (A pauses and resumes, B skips), key strip (lens, goals on a held View, map), right stick and
  bumpers, the restart checklist, bench rows by D-pad and A, Start, Settings, B back; Quit by D-pad and A and Continue
  from the title, twice; the map (stick turns, bumper zooms, B closes); Baler, tower, Glim, hex, Bot Bay, first robot.
  PASS, 260 checks.
- `--walk-pad --walk-pad-screens` (with `--rocket --locker`): the Locker and one rocket flight. PASS.
- `--menu --walk-pad-title`: PLAY, the profile buttons, Settings, the Profiles page, Delete behind its question. PASS.
- `--walk-pad-fault` sends one key press: the walk fails, as it must.

Found and fixed on this branch:

| What | Where |
|---|---|
| Settings' first page showed "Mouse sensitivity" to a pad player. One "Look speed" row now, for the device in use. | ui/settings_panel.gd |
| The pause list showed `[P]`, `[N]` and `[Share]` key tags, the key list "P photo", on a controller. | ui/pause_menu.gd, ui/key_hints.gd |
| The three tool buttons read "D-pad up D-pad left D-pad right". Now "D-pad up / left / right". | ui/key_hints.gd |
| A on the rocket's "Fly" closed the list instead of flying: a controller could not travel. (The travel track's own four lines, taken as they are.) | ui/rocket_picker.gd |
| The Locker's preview said "Drag to turn · Wheel to zoom" on a pad; it takes the right stick and the triggers and says so now. | ui/lumi_builder.gd |
| The opening walk checked the bench prompt against the world's raw "E ..." text; it reads the HUD's line now. | tools/walk_opening.gd |

Open on a controller (not in this track's files, or a decision):
- Rename on the profiles page (C12).
- Photo mode, the radio and Garden Mode have no button; they are in the pause menu. Fine, but the late-game
  "Garden Mode [H]" tag (ui/late_menu.gd) still shows its key on a pad.
- A is "use" before "hop": no hop while carrying a bale or standing at a prompt (known, jump hand-over).
- D-pad down opens the Command view, which the game no longer asks for; a child will open it by accident.
- Photo mode's hint line is all keys ("Drag orbit/look · Wheel distance · WASD move ..."); not played on a pad yet.

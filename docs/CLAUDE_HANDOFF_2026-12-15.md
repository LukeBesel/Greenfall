# Claude handoff · December 15

What Claude's threads did on December 15, what landed on `game/chatgpt-fold`, and what is still open. Read this with [LUCAS_PLAN.md](LUCAS_PLAN.md) (the 189 checks, ticked with evidence in its verification log) and [TASKS.md](TASKS.md).

## Where the code is

- `game/chatgpt-fold` = the main line (`claude/kind-wright-rhxixd` up to eb7739c) + ChatGPT's local build 56b6e46e + every Claude PR below. Draft PR #129 into the main line.
- Lucas said on December 15 (14:39Z) to ship the fold to the main line, so his Mac build updates. That happens once the Build game check is green on it. A push to the main line republishes the `latest` release.
- `game/chatgpt-fold-wakes` (stacked on the fold) holds PRs 114-120, the V01-V07 base wakes. It is **not** merged: it changes art, and Lucas asked Claude not to change art. Your call.
- Never push branches named `claude/**` except the main line itself: a green Build game run on any of them replaces Lucas's `latest` release.

## Lucas's decisions on December 15

- **Verdance opens the next planet at 15% clean** (your gate). The older 25% target is gone. Planets 2-5 keep 25%.
- **The UI look is smoky glass with restrained cyan.** The machine screens (MachineKit) were restyled to match in PR 141. The old "painted steel, no glass or cyan" rule is retired.
- **Trash is incinerated, not sold.** "Sell bales" wording is now "incinerate" (PR 143). Issue #125 (the incinerator Lumi builds) is still a plan.
- **WREN stays silent on each new planet until that planet's signal tower is built** (PR 143).
- **Keep all 13 CD artists** (no cut).
- On pacing, his words: "pacing felt ok I dont think it should be 25 mins. probably like 15 but maybe dont focus on that for now".
- The hover-sled costs 10,000 cubes and Lumi's early builder parts are earned later (PR 150). Juno's looks are changed at the Locker only; the receiver keeps its music (PR 151). Locked rows in the workbench and Bot Bay read "?" (PR 149).
- Art: Claude does not design new art. You (ChatGPT) own most visuals. Claude only makes small visual fixes to things you built.

## What each PR did (all merged into game/chatgpt-fold)

| PR | Branch | What it did |
|---|---|---|
| 129 | game/chatgpt-fold | Your snapshot 56b6e46e merged onto the main line (one conflict, kept your 15% gate). Ported what PRs 99-113 and 121-123 had that your snapshot lacked: the PowerFx freed-light crash fix, the q14 test, q05 timing marks + `--bench-crew`, `--autoplay-spend`, probes and reports. Updated 8 stale walk checks to your new flow. `story/objectives.gd` re-picks the saved outlined hex after Continue (`flags.objective_hex`). |
| 126 | game/todo-qa | Sites, hitboxes and Continue checked on all 5 planets; perch lift-down; buried Ochre junk; ship hop audit (GF-026); robot obstacle fix on Tidewell/Rime/Anvil pads; water tower ladder collider (GF-061); pocket watch on ledges (GF-060); GF-056/058/062 signed off. |
| 127, 142 | game/todo-sound, game/todo-sound-2 | Sound and music rules from your plan: menu sounds play while paused, one radio chirp per WREN/Juno exchange, focus tick gap. GF-114 and GF-140 still open. |
| 128, 144 | game/todo-hud, game/todo-hud2 | Indicators and the top navigator bar; removed duplicate plan lines. |
| 130, 143 | game/todo-story, game/story-port | Incinerate wording, WREN silent until the tower, the held story PRs 47/48/63/64/67 ported, all 4,809 strings translated in 6 languages, CJK font subsets rebuilt. GF-031-035, 041, 044, 152 signed off. PRs 47, 48, 63, 64, 67 can be closed. |
| 131 | game/todo-guide | Goal card and guide beam always agree: "Fly to next" or "Build the Mk VI drive" after the gate, beam to a far base's pad, one card after the gate, a stray cat appears for "Pet a stray cat". Autoplay repairs the Wend Bridge and builds the robot the card names. `tools/check_guide.sh`, beam audit, cadence checks. GF-178, GF-182 signed off. |
| 132 | game/todo-economy | Map progress card, reward receipts, whole-number money, hex 95% and starter-scoop checks. GF-153/154/164/165/171-173/176/177/185 signed off. |
| 135, 139 | game/perf-on-fold | Frame time and the town-build freeze (Ochre/Rime splits). |
| 140 | game/crash-fold | Bellford bank goals scale with the Verdance gate (`starter.gate_ref` 0.15); autoplay hops out after 4 snags; `Patch._wedge_watch` lifts Lumi out of a solid after 3 s. No balance change (the `far_hub.keep` change was reverted). PR 134 is reference only. |
| 141 | game/machines-menus-fold | Machine screens restyled to smoky glass + cyan; the menus work (held PR 65); GF-158 tab locks; Juno one-buy fix. GF-157, 158, 159, 161 signed off. |

The plan check (`python3 tools/check_lucas_plan.py`) passes: 189/189 linked, 123 signed off. Merges had doubled the GF-151..154, 164..166, 094..096 and 160..163 lines; each now appears once, ticked where any branch ticked it.

## Test state

- Stack 1 + 2 (faccc5bc): full `tools/run_tests.sh` green after fixes (GUT all pass except order-only cases fixed since; 52/52 checks).
- Stack 3 (this merge): GUT 3,396/3,404 before fixes. Fixed: `test_homeward` order dependence (a song left playing by an earlier suite muted the sting), `test_launch_affordability` + `test_unattended_base` (hub.json revert), `test_reduced_motion` (MachineKit only fades when reduced motion is on).
- **Still red on the stack-3 tree, being fixed:** `walk_radio` ("when the wait is over a song comes by itself, not the one just heard ('sunbaked')"), and `walk_menus_title` (Accessibility "Text size" cycler: Right 100% -> 110%, Left gives 120%; Down skips rows at y 476/588/634). A full run on the final merge is in progress; results go in PR #129.

## Still open (not done by Claude)

- **66 plan items unticked** in LUCAS_PLAN.md. The big ones Claude did not touch because they are art or design: GF-006/007/008 look, GF-046 Mankato-sized town, GF-072/079/091-093 robot and Lumi looks, GF-129-140 greening, water, light, animals, GF-141-150 ship, opening film, loading and title, GF-155/156 the simple upgrade-screen layout.
- GF-064 first robot around 25 minutes and GF-167-169 pacing: see Lucas's words above; not a focus now.
- GF-140 rare bird calls. (GF-114 signed off: all 13 artists stay.)
- q12 night lighting: Lumi's lamp stays at 1.0 day and night (`OrbitLayers._build` stops `OrbitDay`); the world look grade never reaches the sky on the globe.
- q03 camera: Lumi hidden behind the Locker, ship or lean-to (`SphereCam.PROP_NEAR` 1.6 m); camera inside Bot Bay walls.
- Juno's found state and tiers travel between planets through the locker; should they stay per world (q14 F2)?
- `tier_1` (Mk II) sits between the 15% gate and the drive card.
- q05 `Outposts._open_cells` costs 375-570 ms in the landing frame (perf thread, `game/perf-load`).
- Issue #97 (Gantry/Garden Row base restarts), #124 terminal workbench, #125 incinerator: planned only.
- Draft PRs 99-123 can be closed once the fold reaches the main line; their logs stay readable on the closed PRs.

## How to run things

- Godot 4.7.2 headless; `godot --headless --import --path .` first (new class names).
- Full suite: `tools/run_tests.sh` (60-70 min on 4 cores). One check: `tools/check_exit.sh --only=walk_radio`. `CHECK_EXIT_RETRY=1` replays failed checks once.
- Locale conflicts: `python3 tools/l10n_union.py`, then `python3 tools/extract_strings.py`, then `python3 tools/build_cjk_fonts.py` (needs `pip install fonttools`).

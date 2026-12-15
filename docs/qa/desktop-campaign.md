# Greenfall desktop release evidence · 15 December 2026

**Private playtest only.** Gameplay snapshot [ef1284ed](https://github.com/LukeBesel/Greenfall/commit/ef1284edb698a2ea41602ad22b055f711b8bd672). [Windows and Mac run](https://github.com/LukeBesel/Greenfall/actions/runs/49672938650) queued. Read actual job conclusions before calling a platform verified. The manual run does not publish to Steam.

## What the automated runs covered

The following Linux checks ran during development of this snapshot. They include isolated test setups. Each run used its own temporary user directory and save name.

| Run | Evidence | Limits |
|---|---|---|
| 268 | Opened and closed the map at 18 start-yard and eight far-yard camera angles | Automated camera checks |
| 271–272 | Fresh west quota 100, east next, Garden Row without a west cleanup detour. Legacy quota 16, remaining west work retained. Carried the same bale across the repair | Cleanup amounts and repair funds staged |
| 274 | Five landings with real rocket controls, crew and objective checks. Separate homecoming test planted the final seed, launched, reached credits, verified checkpoint and regained movement | Money and prior progress staged. Later departure percentages simulated. Credits skipped after starting |
| 277–281 | Return goal tests used each planet as the last world. Verified named flights, intermediate cleanup targets, final home instruction. Rendered Garden Row with a personal flag and active rare signal at three headings | Survey percentages advanced by tests. Homeward state does not establish physical reachability |
| 284 | Checked exact final-cell accounting on detached copies of all five landing surveys. Live surveys remained unchanged | Direct cell writes bypass travel, work, economic costs and technology locks |
| 285 | Checked conditions for 92 Verdance goals and 92 visible achievements. Sampled scoop, deposit, purchase, exact shortage feedback and petting via inputs | Individual completions of all 92 were not played |
| 288 | 80 tests passed on cloud payloads, profile names, save trees, landmarks and field behavior | Simulated storage. No real Steam account or Mac to Windows sync tested |

The detached surveys counted 8,864 cells on Verdance, 5,499 on Ochre, 10,239 on Tidewell, 12,924 on Rime and 17,666 on Anvil. Every survey stayed below full with one cell left and reached exactly 100% on the final clear.

To rerun the survey in a disposable environment use Godot 4.7.2 after importing the project.

```bash
godot --headless --path . -- --no-steam --fresh --orbit --no-intro --walk-planets --walk-planets-all --walk-planets-survey --hop-skip --save-dir=qa-tour-$(date +%s)
```

## Human acceptance still needed

Start from a clean profile on Windows x64 and on Mac. Record OS, graphics hardware, input device, language and exact build. Repeat with an older save on a copy. Keep a separate backup. A tester should get no walkthrough or outside hints. At each transition ask what the next goal is, where to go and how to get home. Record the displayed card, what the tester tried and time spent stuck. Any step requiring a verbal explanation needs another guidance pass.

1. Name Lumi, land, pick up junk, sell it and buy a useful upgrade. Identify why a second purchase is unavailable and how to get what is missing.
2. Find the Locker, start a robot, leave it building and release it later. Use Juno to send help, mark a path and find home. Finish the near bank before crossing. Navigate from the far bank to Garden Row.
3. Work through the six main bases without granting money. Leave a busy crew, fly and Continue mid-trip. Check the old base, crew, wallet and optional discoveries when returning.
4. Leave Verdance at the normal threshold. On each arrival follow the local card to the first upgrade. Check the reason for the next flight and how to earn its price. Learn where each restoration tool comes from without reading this document.
5. Try returning early to a planet with a missing tool. Follow the named trip, earn the tool, come back and resume. At the final one percent, find the last dirty land without outside directions. Repeat on all worlds.
6. Reach Landing Yard, buy the last drive, plant, launch, watch the full credits and Continue. Check remaining collectibles, photos and free play. Record any inaccessible optional content separately from story completion.

Before publishing follow [Steam readiness](../steam/README.md), including commercial music approval, controller and keyboard testing, Mac signing and notarization, private depot installs and cross-device saves. A successful headless boot alone cannot sign off frame pacing, audio, text readability, controller focus or onboarding.

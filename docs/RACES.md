# Races beside the story

Twelve optional races, two or three on every planet. They never block the story, losing costs nothing,
and a race can be tried again at once.

- **What there is:** `data/races.json` (ride, robot, its time, prize, course). The `_doc` line explains each field.
- **Code:** `planet/races/`. `races.gd` runs a race, `race_rival.gd` drives the robot, `race_props.gd` builds
  gates and boards, `race_hud.gd` shows the clock.
- **Start:** a board stands at each start line. A race on land opens when its course is free of trash. At sea it
  needs the mail boat; the Grand Regatta also needs the Stone Arch Run won.
- **Prizes:** five hats in the Locker (`player/lumi_hats.gd`), two CDs (`"secret"` in `data/songs.json`) or
  Parts. Who has the CD already gets `owned_parts` instead.
- **Achievement:** "Local Champion", for every race on one planet. The game now shows 100, Steam's limit.
- **Saved:** `GameState.flags["races"][id]` (best time, won, tries), stats `races_won` and `race_<id>`.

## How hard they are

`rival_s` is the robot's time for the whole course, or the time limit of a flag hunt. Times of the test driver
without upgrades (25 Dec 2026):

| Race | Driver | Robot or limit |
|---|---|---|
| Town Dash | 56.7 s | 60 s |
| Flag Hunt | 78.5 s | 88 s |
| Ring Road (sled) | 50.7 s | 55 s |
| Dune Slalom (sled) | 55.2 s | 58 s |
| Sandstorm Run (chased) | 40.1 s | 43 s |
| Stone Arch Run (boat) | 59.8 s | 65 s |
| Lost Buoys (boat) | 68.2 s | 80 s |
| Grand Regatta (boat, stronger boost) | 111 to 123 s, 103.0 s with 1 Boost Cell, 99.9 s with 6 | 110 s |
| Ice Ring (sled) | 67.3 s, 63.0 s with sled 2 | 68 s |
| Frost Flags | 82.3 s | 90 s |
| Night Express (sled, chased) | 51.5 s | 53 s |
| Double Shift | about 113 s, 69.8 s with Hover Speed 3 and 1 Boost Cell, 57.2 s with 10 and 6 | 72 s |

## Changing or adding one

1. Edit `data/races.json`. Course points are metres in the base's own frame, at sea in the frame of the dock.
2. Lay the courses out again: `godot --headless --path . -- --fresh --save-dir=bake --planet-start=PLANET
   --orbit-planet=PLANET --no-intro --rocket-tier=9 --hop-skip --race-bake=all`. It says where a way is blocked;
   `--race-site=N --race-chart=165` prints a chart of the ground. Courses belong to a planet's seed.
3. Drive it: the same with `--race=ID` (`tools/race_play.gd` lists the switches).
4. `tests/test_races.gd`, and new texts into `tools/words/new/`.

## What a race changes around it

- The start line turns to face Lumi's arrival halfway through (`Races.finish_xf`): Stone Arch Run comes home at
  about 100 degrees to the way it sets off.
- Story lines, hints and rewards wait until it is over (`Subtitles.race_hold`); warnings still come.
- The mail boat clears its way, but those hexes pay nothing (`Research.unpaid_hex`).
- What a course shows for the first time must be made ready before, or it stops the race: the first sea turtle did, for
  5.7 s on a MacBook. `--race-audit` lists what nothing prepares; put it in `later_shaders` and `later_layouts` of the
  planet's `preload.json`. `--race-draw` (in a window, with an empty shader cache) names every frame over 0.9 s.

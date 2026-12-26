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
- **Achievement:** "Local Champion", for every race on one planet. Steam's list has 100 with it, the limit.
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
| Grand Regatta (boat, stronger boost) | 101.4 to 126 s, 95.6 s with 1 Boost Cell, 92.7 s with 6 | 101 s |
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

## How the next gate shows (planet/races/race_guide.gd)

Lucas, 25 Dec 2026: the next checkpoint was hard to see; "beacons in sky or arrows on the ground". Both:

- A green light column stands over the next gate with an arrow under it. It shows through houses, arches, fog and
  sand, never gets thinner than 3% of its distance, and fades when Lumi is within 30 m.
- Green arrows lie on the ground (or the water) along the course from Lumi to the gate, paler past it, so the
  next bend shows too. They lie flat like road paint: over kerbs and litter, under everything taller than 35 cm, and none on a boost mat. They keep one brightness and come and go softly, so nothing blinks at a gate.
- In a flag hunt every flag left has a slim column; the full one and the arrows go to the nearest, and stay with it
  until another flag is clearly nearer. More than 16 m off the course the arrows rest.
- When the gate is out of the picture, the arrow at the screen's edge points to it.
- The clock stands at the left under the counters during a race, so nothing covers the light; the result comes back to the middle.

Green belongs to the way alone: boost mats stay cyan. All sizes: `guide` in data/races.json, for each ride.

## What a race changes around it

- `"weather": "<spell>"` in data/races.json brings a spell of that planet's weather for the race
  (`PlanetWeather.lend`): in within 7 s, out over 10 s after the finish, then the earlier weather goes on. It is
  never saved. Sandstorm Run brings `race_storm`, which has weight 0 and so never comes by itself.
- The finish cloth hangs above the camera (7.6 m on land, 10.2 m at sea). The test driver prints the highest view
  ("view up to"); it was 5.4 m on land.
- The mint light that runs round a hex when it comes clean (art/hex_finish.gd) rests: its lines lay over the green arrows.
- Base cards wait until the finishing time is gone (`Races.on_screen`).
- The start line turns to face Lumi's arrival halfway through (`Races.finish_xf`): Stone Arch Run comes home at
  about 100 degrees to the way it sets off.
- Story lines, hints and rewards wait until it is over (`Subtitles.race_hold`); warnings still come.
- The mail boat clears its way, but those hexes pay nothing (`Research.unpaid_hex`).
- What a course shows for the first time must be made ready before, or it stops the race: the first sea turtle did, for
  5.7 s on a MacBook. `--race-audit` lists what nothing prepares; put it in `later_shaders` and `later_layouts` of the
  planet's `preload.json`. `--race-draw` (in a window, with an empty shader cache) names every frame over 0.9 s.

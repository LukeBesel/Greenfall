# Races beside the story

There are twelve optional races, two or three on each planet. Losing costs nothing.
The board accepts another try once the race closes.

`data/races.json` defines each ride, rival, prize and course. In `planet/races/`, `races.gd`
runs a race, `race_rival.gd` drives the robot, `race_props.gd` builds gates and boards,
and `race_hud.gd` shows the clock.

- On land, look for the board near the line at home or at an awakened base. Sled races
  also require an owned sled. The board can appear before the course is clean. Its prompt
  counts the hexes still to clear. Interact at the board when the way is clear.
- At sea, finish the mail route and bring the boat to the board. Grand Regatta also
  requires a win in Stone Arch Run. A boat course can still have trash.
- The first win pays once. Five races award a hat, five pay Parts and two set a secret CD
  flag. `Tunes.collect_secret_cds()` needs the first CD and the song file. An already owned CD
  pays `owned_parts` instead (200 for Sandstorm Run, 400 for Grand Regatta).
- `GameState.flags["races"][id]` holds `best` in seconds, `won` and `tries`. A first win sets
  `race_<id>` and increments `races_won`. Winning all races on one planet sets
  `races_all_here` for Local Champion, one of the 100 entries in `docs/steam/achievements.csv`.
  Across the Line (first win) and There and Back (Verdance's Flag Hunt) are in-game achievements.

## How hard they are

The board adds `behind_s` to the robot's driving time `rival_s`. In the two chases that gives
Lumi 43 s (37 + 6) and 53 s (49 + 4). A tie counts as a win. In a flag hunt, collect the flags
in any order and return to the start within `rival_s`.

The driver times below were recorded on 25 Dec 2026. Upgrades are listed where used.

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
2. Bake the courses for that planet. Replace `PLANET` in both places.

   ```sh
   godot --headless --path . -- --fresh --save-dir=bake --planet-start=PLANET \
     --orbit-planet=PLANET --no-intro --rocket-tier=9 --hop-skip --race-bake
   ```

   Use the bare switch for all races on that planet or `--race-bake=ID` for one. The tool treats
   `all` as a race ID and skips every course. With `--race-site=N --race-chart=165` it charts the
   ground and exits. Check `data/race_courses/<planet>.json` for the expected courses.
   The game loads only courses baked for the current seed.
3. To drive a race, replace the bake switch with `--race=ID`. See `tools/race_play.gd`.
4. Run `tests/test_races.gd` and put translations in `tools/words/new/`.

## How the next gate shows (planet/races/race_guide.gd)

Lucas, 25 Dec 2026: the next checkpoint was hard to see; "beacons in sky or arrows on the ground". Both:

- The green beam shows through houses, arches, fog and sand. The shader keeps its width at
  least 3% of the distance from the camera. The light and its tip dim between 30 m and 9 m.
- On a course with a rival the green arrows continue past the next gate to show the bend.
  They fade at either end of the trail and leave gaps at boost mats. The shader lets them
  show over low litter and kerbs, fading them behind obstacles around 35 cm high.
- In a flag hunt each remaining flag has a slim column. The full light and arrows pick the
  nearest flag, then stay with it until Lumi takes it or another is at most 60% as far away.
  The arrows stop at the target and disappear more than 16 m off the course. The beam stays.
- An arrow at the screen's edge points to a target behind the camera or outside the inner
  screen rectangle with a 30 px margin.
- The clock stands at the left under the counters during a race, so nothing covers the light; the result comes back to the middle.

Green belongs to the way alone: boost mats stay cyan. All sizes: `guide` in data/races.json, for each ride.

## What a race changes around it

- `"weather": "<spell>"` in `data/races.json` borrows a spell through `PlanetWeather.lend`.
  Sandstorm Run borrows `race_storm`, whose weight is zero. It rises in up to 7 s and fades
  over up to 10 s once the race closes. Ordinary weather resumes. A storm already active
  or announced when the loan began is cancelled. The borrowed spell stays out of the save.
- The finish cloth hangs above the camera (7.6 m on land, 10.2 m at sea). The test driver prints the highest view
  ("view up to"); it was 5.4 m on land.
- The mint light that runs round a hex when it comes clean (art/hex_finish.gd) rests: its lines lay over the green arrows.
- Base cards wait until the finishing time is gone (`Races.on_screen`).
- In a race with a robot the start line turns after roughly half the gates to face Lumi on his
  return (`Races.finish_xf`). Stone Arch Run comes home about 100 degrees from its starting direction.
- `Subtitles.race_hold` holds notices except warnings until the race closes. The usual message
  filters still apply when it releases them.
- The mail boat clears its way, but those hexes pay nothing (`Research.unpaid_hex`).
- What a course shows for the first time must be made ready before, or it stops the race: the first sea turtle did, for
  5.7 s on a MacBook. `--race-audit` lists what nothing prepares; put it in `later_shaders` and `later_layouts` of the
  planet's `preload.json`. `--race-draw` (in a window, with an empty shader cache) names every frame over 0.9 s.

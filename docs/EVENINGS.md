# How a base celebrates

Verdance has ten evenings, one at every town when its land is completely clean.
Ochre, Tidewell, Rime and Anvil each have four, starting at 50% clean. Check the waiting
message in the rocket list. There is no time limit.

`HubPurpose` reports the clean share at home and at awakened far bases. Reaching the target
sets `due` even if trash blows in again. The crew waits for Lumi to join in.
`TownEvenings.use()` marks the party done and pays once **at the start** of the dance.
A reload during the dance restores the photo without repeating the dance or paying again.

## Add them to a planet

1. Create `data/planets/<id>/evenings.json`. It overrides the defaults in
   `data/town_evenings.json`. Its `towns` table stands alone. A planet without entries has
   no evenings. Use hub IDs from the planet's `planet.json`. For example, this is the
   Bench Cut entry with its script and trigger from Ochre.

   ```json
   {
     "script": "res://planet/planets/ochre/evenings.gd",
     "party_at": 0.5,
     "towns": {
       "bench_cut": {
         "act": "kites", "layout": "arc", "at": [[5, 21, 193], [6, 21.8, 195], [4.2, 22, 191]],
         "call": "The wind never stops at Bench Cut, so the crew made kites. One is for you.",
         "prompt": "E   Fly your kite",
         "juno": "Yours has the longest tail. Don't tell the others.",
         "caption": "Bench Cut. One kite stayed up."
       }
     }
   }
   ```

   - The defaults include 300 `cubes`, `robots` limits of 4, 5, 6 and 6 by quality,
     `dance_s` 10, `see_m` 70, `use_m` 4.2, `music_db` −7 and the `flags` colours.
     Set `party_at` to the required clean fraction (default 1). Below 1, supply `call`
     because the default announcement says the town is finished.
   - `at` lists candidates in order. Each is `[x, z, yaw]` in the base's local metres and
     degrees, facing +Z at zero. Keep the ground level and clear of props. If none fits,
     the search tries 5–24 m from the landmark, then 14–46 m from the pad. If there is
     still no room the party cannot appear.
   - Use `line` and `half` together for the washing line at `half_at` (default 0.5).
     If the party is already due the line goes up quietly. Omit both to skip it.
   - The shared props read `layout`, `table`, `extra`, `hats` and `gnome`. On Verdance
     `dusk` selects a miniature above the bunting. A planet's script can read its own
     `act` and options.

2. A custom script extends `EveningAct` in `story/evening_act.gd`. It has the evening
   in `eve` and the town entry in `def`. Override only what differs.

   | Method | Purpose |
   |---|---|
   | `rooms()`, `in_trace(at)` | Give preferred and minimum footprints. Check where the lasting props would overlap Lumi. |
   | `trace(caption, colors, robots)`, `party()` | The lasting model needs a child named `Photo`. The temporary party needs one named `Flash`. |
   | `use_at()`, `place(k, n)`, `dress(holder, rv, k)` | Set the interaction point, robot positions and costumes. |
   | `tune()`, `begin()`, `step(delta, t, dance)` | Supply the music and the action. The step runs during the dance even if Lumi moves away. At rest it runs for the visible party within 34 m, with `t` set to −1. |

   `story/town_evening_props.gd` supplies `frame()`, `camera()`, `table()`, `hat()`, `cloth()`
   and the mesh helpers `_p()`, `_rod()` and `_merged()`.

3. Write English in the file and six translations in `tools/words/new/<branch>.json`.
   Start `prompt` with `E` followed by exactly three spaces so the HUD can show the current binding.
4. `tests/test_planet_evenings.gd` checks the four later planets. Use four quality counts,
   at most 700 cubes and distinct 8–110 character lines for `call`, `juno`, `half` and
   `caption`. Avoid em dashes and spaced hyphens there. Keep fewer than 48 non-robot
   geometry instances and disable shadows on prop lights. The test runs the dance and
   checks the photo and the single use. Add a test on the real base for placement and the
   custom action, as in `tests/test_ochre_evenings.gd`.

Ochre's is there to look at: `data/planets/ochre/evenings.json`, `planet/planets/ochre/evenings.gd` (kites at Bench Cut, a ball of
broken mirrors at Mirror Field, a film at Truck Stop OH-7, a band on slag glass at Slag Dunes), and in `planet/planets/ochre/sites.gd`
`evening_ground()`, which keeps the first place level and free.

### The files of such a job

- New: `data/planets/<id>/evenings.json`, `planet/planets/<id>/evenings.gd`, `tests/test_<id>_evenings.gd` (each script with its `.uid`),
  the words file.
- Perhaps a few lines in the planet's own site builder, so that nothing is strewn on the place.
- Leave alone: `story/town_evenings.gd`, `story/evening_act.gd`, `story/town_evening_props.gd`, `data/town_evenings.json`,
  `planet/sites/hub_purpose.gd`, `scenes/slice_orbit.gd`, `tests/test_planet_evenings.gd`, `tests/test_planet_files.gd`,
  `tools/extract_strings.py`. They know every planet's file already.

## What stays after the party

`story/town_evenings.gd` keeps `GameState.flags["town_evenings"][str(site)]` in the current
planet's save. `half_due` and `half` track the washing line. `due`, `told` and `done` track
the invitation and completion. `spot` and `line` store `[x, y, z, yaw]` with yaw in radians.
`near` records the fallback location and `n` the number of robots when Lumi joins.

The game uses `see_m` to put up the trace and party when the space is clear of Lumi.
The crew can stay beyond that range. The photo appears 2.2 seconds before the dance ends.
Afterwards the party packs up once Lumi is more than 45 m away. The trace and photo remain.

An announced or active storm sends an idle party inside. An unfinished party can return
when the storm passes. A dance in progress continues. Its prompt yields to other jobs
and is unavailable during a race or yard game, its result, a storm or a planet finale.

The invitation waits for a quiet moment, including the end of flights, films, lessons
and other events. Joining uses a separate check. Juno's line goes through the companion
when available, otherwise through an info notice.

To stage Bench Cut, use `-- --fresh --orbit --no-intro --orbit-planet=ochre --orbit-hop=3
--hop-skip --town-party --town-party-use=5`. For Verdance's washing line use
`--town-party-half` in place of the two party switches on a Verdance visit.
See “Town evenings” in `docs/TOOLS.md`.

# Evenings: how a base celebrates

On Verdance the crew of a finished town waits for Lumi with a small party (`data/town_evenings.json`, `story/town_evenings.gd`).
Every later planet can have the same for some of its bases, in its own manner. A planet without the file has none.

## Add them to a planet

1. **`data/planets/<id>/evenings.json`**. It goes over the numbers of `data/town_evenings.json` (`cubes`, `robots` for each quality
   preset, `dance_s`, `see_m`, `use_m`, `music_db`, `flags`); its `towns` stand alone. Write only what differs:

   ```json
   {
     "_doc": "...",
     "script": "res://planet/planets/<id>/evenings.gd",
     "party_at": 0.5,
     "flags": ["#c9503f", "#e3b04b", "#f1e6cf", "#5f8f5b", "#4f86a6"],
     "towns": {
       "<hub id from planet.json>": {
         "act": "kites", "at": [[12.0, -9.0, 180]], "layout": "arc", "table": "bolts", "hats": "cone", "gnome": 2,
         "call": "said once when it begins", "prompt": "E   Join in", "juno": "said as it starts", "caption": "under the photo"
       }
     }
   }
   ```

   - `party_at`: the share of the base's land that must be clean (Verdance: all of it).
   - `call` is needed when `party_at` is below 1: the shared sentence says "is finished".
   - `at`: places to try first, `[x, z, yaw in degrees]` in the base's own metres (the middle of the base is 0, 0; yaw 0 looks along +z).
     When none is free, or without `at`, the nearest free ground by the landmark is taken, then by the pad. What the base strews
     about there (boulders, plants) should keep off it.
   - `line` and `half`: the washing line at half clean. Leave both out and there is none.
   - `layout`, `table`, `extra`, `hats`, `gnome`: as on Verdance. `act` and any other key are for your script.
2. **The script** (optional) extends `EveningAct` (`story/evening_act.gd`) and overrides only what is different:
   `rooms()` ground needed, `trace()` what stays (with a child `Photo`), `party()` what stands there while they wait (with a child
   `Flash`), `use_at()`, `place(k, n)` where the robots stand, `dress()` what they wear or hold, `tune()`, `begin()` when E is
   pressed, `step(delta, t, dance)` every frame while Lumi is near. `eve` is the evening, `def` its entry. Ready to use from
   `story/town_evening_props.gd`: `frame()` (the photo on its post), `camera()` (with its `Flash`), `table()`, `hat()`, `cloth()`,
   and `_p()`, `_rod()`, `_merged()` for shapes of your own: many small parts, one mesh. No lamp with a shadow.
3. **Words**: English in the file, translations in `tools/words/new/<branch>.json`.
4. **Tests**: `tests/test_planet_evenings.gd` checks every planet's file by itself and plays each evening once. The place on the real
   base and what is special about yours: a test of your own (`tests/test_ochre_evenings.gd` shows how).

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

## What the shared code does for all of them

Once for each base; the crew waits as long as it takes; nothing is said over a film, screen, flight, race, event or somebody's words,
and E does nothing during a race or the planet's own finish. While a storm (a "storm" block in `data/weather/<id>.json`) blows or has
been announced there is no party: robots and table go in and come back afterwards. A dance that has begun is danced to its end.
The place, "told" and "had" are in `flags.town_evenings {site: ...}` of that planet's save, so a load goes on where it was. Models
stand only while Lumi is within `see_m`.

Look at one: `-- --fresh --orbit --no-intro --orbit-planet=<id> --orbit-hop=<site> --hop-skip --town-party --town-party-use=5`
(docs/TOOLS.md, "Town evenings").

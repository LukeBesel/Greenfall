# story_apply: Rime's card, chapters, base lines and WREN lines in the shared files

What: the content of `data/planets/rime/` (route.json, chapters.json, planet.json hubs, story.json) copied
into the files the game reads today.

- `data/rime_route.json`: the whole file becomes `data/planets/rime/route.json` (7 entries -> 17: tower,
  Ice, Heater 1 and 2, base level 3 and 4, Frost Plow 1 and 2, 25 hexes, the bases in order, 4 goals).
  Includes the `tower` step of PR 171 with the same id and text.
- `data/planets.json` rime.hubs: every hub gains `reason` and `hint`; nine hubs get a real `desc`
  (Snowcat Depot, Relay Ridge, Cold Store, Mess Hall, Ice Road Halt, North Shaft, Ferry Cut, Weather Hut,
  Pipe Bend). No other key is touched.
- `data/chapters.json`: a new `"rime"` list of 7 chapters.
- `data/story_arc.json` planets.rime: `arrive` and `leave` each keep their line and gain a second.
  `half` is unchanged (tests/test_story_arc.gd wants exactly one reply to the diary).

Why: without the per-planet loader the game does not read `data/planets/rime/`. With this applied Rime has
its full card today. Once the loader lands, this patch is not needed (planet.json also sets
`chain` to `res://data/planets/rime/route.json`, which story/planet_steps.gd already understands).

How: `git apply planet/planets/rime/shared_requests/story_apply.patch`, or run
`python3 planet/planets/rime/shared_requests/story_apply.py` from the repo root (it rebuilds the same
change from the data files, so it still works if the shared files moved on; safe to run twice).

Checked with it applied: tests/test_rime_data.gd (its last test then compares the live card and chapters
with these files), test_planet_data, test_away_objectives, test_chapters, test_story_arc, test_hub_plan,
test_guide_clarity, test_l10n; headless play on Rime (`--fresh --planet-start=rime --no-intro --autoplay
--clarity-log`).

Not in the patch, worth doing in shared code or data (small):
1. story/objectives.gd names step ids. `rime_plow` works through the generic robot path with
   `needs_bench: 2`; the Dredger has a nicer one (card turns into "Build the Bot Bay", bench row
   preselected). Adding `rime_plow` beside `tw_dredger` (lines near 684 and 2601, row `build_frost_plow`)
   would give the Frost Plow the same.
2. data/story_reasons.json has no `goal_reasons.by_planet.rime`, so every "Wake base k of 7" step shows the
   shared line "A woken base keeps cleaning, and makes the signal stronger." Per-base wake lines could go
   there (`hub_wake_2` ... `hub_wake_7`); this folder has no file for them in interface v1.
3. A WREN line in the game contradicts Rime's story: "The miners melted this moon's lakes for coolant and
   shipped the water off-world." (heard at 0.7 min on a Rime landing; the story says they sold the heat and
   the lakes froze). It is not in data/planets/rime/; grep "ice-haul lists".

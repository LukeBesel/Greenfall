# Making a new planet

Start with a two-base planet that only developers can visit. Once its flight and save work,
connect it to the campaign, then add places, jobs and a finish. This order lets you tell a
terrain problem from a missing chart or a story gate.

The examples follow the source at `31e8c85eb`. The Mini example and commands have
not been run for this guide. Run them on your branch with a separate save directory
for each experiment. Read [the toolchain](TOOLS.md) and [the art kit](ART_KIT.md)
before adding assets.

## 1. Start with a globe you can visit

From the project root, with Godot 4.7.2 on `PATH` and Bash for the scripts, import once
and try the existing **Testworld**. It has a red yard, a radio mast and a second base with
a smokestack. It lives in `data/planets.json` and has no campaign slot.

```sh
godot --headless --path . --import
godot --path . -- --fresh --save-dir=planet6_reference --orbit --orbit-planet=testworld --no-intro
bash tools/planet_smoke.sh testworld
```

Close the game before running the last command. The smoke script uses its own save directory.
It starts the globe, walks Lumi, hops to site 1, wakes it, checks the card and saves. A new
process loads that slot. Look for both phases to pass and the final `[smoke] testworld: PASS`.
If the reference fails, fix the setup before judging your planet.

### Make a second test planet

Choose a stable lower-case id without spaces or a leading underscore. This example uses
`mini` throughout. Merge the following single member into the **top-level object** of
`data/planets.json`, beside `testworld`. If editing by hand, omit the outer pair of braces and
separate the members with a comma. Leave `_default` and Testworld intact.

```json
{
  "mini": {
    "name": "Mini",
    "dev": true,
    "globe": {"frequency": 64, "hub_count": 2, "seed": 93217},
    "hub_defaults": {"main_path": 2, "clean_hexes": 4},
    "hubs": [
      {
        "site": 0, "order": 1, "id": "mini_yard", "home": true,
        "name": "Mini Yard", "town": "suburb",
        "landmark": {"kind": "radio_mast", "name": "Mini Mast"}
      },
      {
        "site": 1, "order": 2, "id": "mini_works",
        "name": "Mini Works", "town": "industrial",
        "landmark": {"kind": "smokestack", "name": "Mini Stack"},
        "desc": "The stack at Mini Works needs a clean yard."
      }
    ]
  }
}
```

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_planet_data.gd -gexit
bash tools/planet_smoke.sh mini
godot --path . -- --fresh --save-dir=planet6_globe --orbit --orbit-planet=mini --no-intro
```

`tests/test_planet_data.gd` calls `PlanetCfg.problems()` for development planets too.
Expect two named hubs and the generated steps `hub_fly_2` and `hub_wake_2`. Inspect the
landing point, exit and signs at both ends. The smoke walk speeds up travel and arranges
the wake. It cannot prove that a new player can afford the trip.

Keep `dev` true while experimenting. Leave Mini out of `data/homeward.json` and
`data/story_arc.json` for now. `--orbit-planet` chooses a globe. It can discard incompatible
orbit state and uses the current campaign world's economy. Always use a test save. A real
arrival and the campaign-only `--planet-start` switch come in step 6.

## 2. Build the planet

### Step 1. Give the planet a folder

Create `data/planets/mini/planet.json`. Move the **value** of the Mini member there,
including `"dev": true`, and leave `"mini": {}` in `data/planets.json`. The new file starts
with the fields `name`, `dev` and `globe` at its root. Do the same smoke check again.

`core/planet_files.gd` looks up registered ids and overlays the files it finds. A folder
alone does not register a planet. `PlanetCfg.deep_merge()` in `core/planet_cfg.gd` merges
nested dictionaries and replaces arrays and scalar values. A two-row `hubs` list replaces
the entire old list. Use `PlanetFiles.read(id, file)` for a single local block and the
merged accessors for campaign data. A missing local block reads as an empty dictionary.

The four later planets supply examples. Verdance still uses shared data. Pick the files
your systems read. The following are the 20 top-level filenames accepted by
`tests/test_planet_files.gd`.

| File inside `data/planets/<id>/` | What to put there | Example |
| --- | --- | --- |
| `planet.json` | Size, environment, sites, hubs and chains | Ochre |
| `homeward.json` | Seed, travel, economy, technology caps and departure | Rime |
| `story.json` | Contribution to the Cradle, WREN's story, Juno's lines and directions | Ochre |
| `route.json` | Objectives followed by goals | Tidewell |
| `chapters.json` | Chapter titles and start ids | Anvil |
| `life.json`, `fauna.json` | Regrowth and regional animals | Anvil for regrowth, Ochre for fauna |
| `base_lines.json`, `robots_character.json` | Local repair lines and robot habits | Tidewell |
| `marks.json`, `evenings.json` | Changes at clean milestones and celebrations | See [clean marks](CLEAN_MARKS.md) and [evenings](EVENINGS.md) |
| `visions.json`, `treasures.json` | Television scenes and later-base treasures | Rime |
| `finds.json`, `odd_finds.json` | Finds from robots and from scooping | Rime for robot finds, Ochre for scooping |
| `road_folk.json`, `museum.json` | Riders and the Museum site | Tidewell for both. See [the content guide](ADJUSTING.md). |
| `finish.json`, `finish_shots.json` | Film data read by a specific finish script | Rime and Ochre |
| `preload.json` | Models, scripts, shaders and materials needed on first use | Anvil and Tidewell |

A new file type needs a reader, test coverage, an export check and extraction rules for
any player text. Some large jobs have their own subfolder, for example Anvil's `fun/`.
Inspect its reader before adopting its layout.

### Step 2. Set size and seed before placing anything

`GlobeSpec.of()` in `planet/orbit/globe_spec.gd` takes `globe.frequency` as the size.
The grid has `10 × frequency² + 2` cells at a nominal 10 m scale. Doubling frequency
roughly quadruples the land to process. With only `globe.radius`, the engine infers
frequency from a multiple of Verdance's radius. Set `globe.hub_count` to the number of
physical pads. Give the planet a unique `globe.seed` and use the same integer in its local
`homeward.json`. Changing it later moves pads, water, jobs and race routes under saved positions.

| Globe | Frequency | Cells | Pads | Bases on main path, including home |
| --- | ---: | ---: | ---: | ---: |
| Testworld | 64 | 40,962 | 2 | 2 |
| Verdance | 128 | 163,842 | 10 | 6 |
| Ochre | 109 | 118,812 | 8 | 8 |
| Tidewell | 166 | 275,562 | 12 | 12 |
| Rime | 205 | 420,252 | 16 | 11 |
| Anvil | 256 | 655,362 | 20 | 19 |

### Step 3. Plan every base and its local jobs

Give every pad a row in `hubs`, including optional stops. Each row needs a unique `id`,
a unique zero-based `site`, a unique one-based `order` and a readable `name`. Set
`home` true only at site 0, order 1. Keep all three identifiers stable after release.
`hub_defaults.main_path` counts the home base. A row belongs to the main route when
its order is at most that number. Anvil is a useful example of site and order differing.

Two approaches use the same hub plan.

- For towns, keep the default `site_kit`. Choose `town` from `HubPlan.TOWN_NAMES` and
  `landmark.kind` from `PlanetCfg.landmark_kinds()`. The landmark colours live in `data/landmarks.json`.
- For custom buildings, adding `sites` selects the prefab kit unless overridden.
  Set each hub's `prefab` to a real site id. `planet/sites/site_builders.gd` accepts an array
  of individual records with `id`, `script` and `size_m` like Anvil, a shared `script` and
  keyed `list` like Ochre, or a shared `script` with keyed entries beside it like Rime
  and Tidewell. Use one format consistently.

For a first custom building, follow `planet/planets/ochre/sites.gd`. The static builder
receives the site id, parent, stage and restoration fraction. A typed `String` first
argument puts the id first. Otherwise the parent comes first. A fifth `Dictionary`
receives site options. A `build` method gets stages 1–5. A `place` method gets 0, 1 or 2.
Work in the site frame with local +Y up. Preview an existing builder, then change the
planet and prefab id to yours.

```sh
godot --path . res://planet/sites/site_preview.tscn -- --site=ochre/hub_base --stage=1
```

`HubPlan.chain()` in `planet/sites/hub_plan.gd` puts the bin first and the wake last on
every far base. Leave `chain` out to inherit the default sequence. A custom array replaces
the middle with `clean`, `build`, `robot`, `outposts` or `job` entries. An empty array has
no middle. Check `clean_before_crew` too. It can split the first cleaning requirement around
a hire. Test that the required machine exists, a robot has a free slot and the next step is
affordable using the ground and equipment available **at that step**.

### Step 4. Shape the land, sky and wildlife

In `planet.json`, tune `mix.water_fraction`, `city_count`, `dust_m`, `frost_lat` and
`marsh_m`. Use `look.ground` for surface colours and texture ids from `data/assets.json`.
Check the distant shell too. `tests/test_planet_files.gd` checks shader uniforms for the
far and orbit settings. Resist copying unused fields from an older planet.

For every heap, sand skirt, bank of snow or pool, blend the edge into the local ground
material. Break up straight seams. Keep the floor readable on Low, at night and from orbit.
Leave the Museum footprint, machine pads, rocket approach, roads and Lumi's saved position
clear at **every** base level. Test a loaded save while a base is changing level.

| System | Where to begin |
| --- | --- |
| Sky and day cycle | `data/globe_skies/<id>.json` and `planet/sky_director.gd` for the sky, `data/solar_system.json` for the orbit and suns |
| Weather and temperature | `data/weather/<id>.json` and [weather](WEATHER.md). The optional `climate` block in `planet.json` feeds `systems/thermal_control.gd`. |
| Returning life | Local `life.json` over `data/life.json`, plus the planet's plant choices in `data/plants.json` |
| Animals | Local `fauna.json` and `data/fauna.json`, read by `fauna/fauna_rules.gd`. Check nests, water depth, silhouettes and collisions. |

### Step 4b. Junk and colours

Read `PlanetLook.register_junk()` in `core/planet_look.gd`. Shared settings come from
`data/planet_looks.json`. Local `look.junk` in `planet.json` wins. Use `tint` and `density`
to change colour and amount. A custom set needs a nonempty `biome` id, a `set.path` and
the `set.key` inside that file. An empty key means the whole file. Without a biome id the
custom list is skipped. Check the actual objects on the ground, the price of the first
upgrade and how early Lumi can lift the pieces that block the path.

### Step 5. Give the planet a sound

In `data/sound.json` add a member of `planets` under your id. Testworld uses
`{"like":"verdance","theme":"ochre"}`. This borrows an existing ambience and score.
Check arrival, a busy yard, a quiet stretch and a fully cleaned base. See [audio](AUDIO.md)
for score and ambience controls. For existing tracks, check the planet and CD discovery
conditions in `data/songs.json` and the conditions in `data/radio.json`.

### Step 6. Connect the sixth campaign slot

Make this change on a branch after the prototype is stable. Keep the existing five ids
and their order. Append Mini **after Anvil**, at zero-based campaign index 5. This index
is independent of the local site number and of a profile's save slot.

| Shared registry | Registration | Local file |
| --- | --- | --- |
| `data/planets.json` | Keep `"mini": {}` at the root | `planet.json`, remove `dev` |
| `data/homeward.json` | Append `{"id":"mini"}` to `planets` | `homeward.json`, one object with the matching id |
| `data/story_arc.json` | Add `"mini": {}` to `planets` | `story.json`, one story block |

Wire all three in the same change. An empty registry slot lets `PlanetFiles` find the
local file. The campaign needs the actual content. Follow `data/planets/rime/homeward.json`
for the shape. Set `name`, `seed`, `color`, `orbit`, `twist` and `mods`. Choose a valid `type`
from `world_types` in `data/cradle.json`, checked by `WorldGen.world_type()`. Register the
new `relic` in the shared `relics` dictionary and its letters as `mini_arrive`,
`mini_half` and `mini_restored` in the shared `docs` dictionary.

#### Prove there is a route both ways

Read `systems/homeward.gd` and `systems/homeward_director.gd` as you test these gates.

1. **Discovery.** `Homeward.discovered_of()` checks the earlier planets first. A previously
   visited or spotted world can be known before the drive can reach it. The ordinary
   threshold is `discover_at`, currently 0.15, limited by a lower positive departure
   threshold on the previous planet.
2. **Chart.** Anvil currently has no `leave` block. Give it an onward gate and a line
   that names the new destination. Pick a reachable positive `leave.pct` and, for
   `leave.story`, a real id in Anvil's **expanded objectives**. The director checks
   `card.step >= i`, so reaching that step is enough. Use a later step if a handoff
   must finish first. A goal id alone is never found in this scan. With no percentage
   gate, check the fallback in `Homeward.charted()`, including `chart_at`, currently 0.5.
3. **Drive.** Use a reachable `nav`. Under the current progression, 6 matches Rime and
   Anvil. Mk V reaches Ochre and Tidewell. Mk VII is the flight home and requires every
   planet restored. Requiring 7 to visit Mini would make that impossible. Review the
   drive descriptions, requirements and the order of charts in `data/homeward.json`.
4. **Tools.** The shared `tech` list grants a tool at its source planet's `at` fraction.
   Each local `needs_tech` pair caps restoration until that tool is owned. For example,
   Anvil gives `heat_core` at 25%, lifting Rime's 80% cap. Draw every dependency.
   Keep each departure reachable before requiring a tool from its destination. Verify
   both the live map and a saved profile. `Homeward.clean_share()` preserves old credit.
5. **Release gate.** `open` defaults to true. A closed successor can change the preceding
   planet's ending through `Homeward.ends_here()`. Even a closed row participates in
   some totals. Keep an unfinished prototype in development mode. If a release needs a
   closed slot, compare normal play with `--open-planets` and test the ending both ways.

#### Start the economy at zero

Give a first landing **no money, Parts or robots**. Robots start at level 1 when
built. Lumi keeps his own upgrades and research. The existing later planets use only
`arrival.research_tier`, which grants research **below** that tier. Preserve the arrival
flag and existing receipts. `systems/cradle_mode.gd` sets `own_parts` for new later
worlds. Older worlds can share the legacy balance in `systems/campaign_parts.gd`.

Test a profile with Heirlooms as well as a clean one. `CradleMode.prepare_new_world_state()`
can apply kit money and queue robots before `Homeward.apply_arrival()` runs. Check the
actual balances and the yard after the queued robots would have appeared. An empty
arrival block alone cannot guarantee an empty yard.

Set the local money display in `data/currencies.json` under `local` and check the icon
with the owner of `ui/currency_icon.gd`. The key for balances and costs stays `cubes`
(`core/currencies.gd`). Tune local `far_hub` overrides against `data/hub.json` and
`automation/hub.gd`. Follow [balance](BALANCE.md) and [pacing](PACING.md). Count income
before the bin, first hire, first paid wake and each rocket tier. Repeat with the least upgraded
arrival and with a fully upgraded Lumi. Check every price in local units.

### Step 7. Write the story and the playable route

In local `story.json` give the planet one question and answer. See [the story arc](STORY_ARC.md)
and `tests/test_story_arc.gd`. Give `reason`, `question`, `from` and `answers` more than
12 characters each, keep the reason within 80, and end the question with a question mark.
Use one or two short lines each for `arrive` and `leave`, 13–100 characters per line.
Write the halfway line for `half` and review what WREN says when the player returns.

Put a positive fuel or power contribution in `gives`. The five existing worlds contribute
10 fuel and 10 power together. Keep their contributions and add the new amounts to the
shared `home.fuel` and `home.power` totals. Check both currencies independently with
`StoryArc.meter_of()` in `systems/story_arc.gd`. Test the earlier exit beats, the
restored-world fallback and an older save with full meters or the ending already seen.

### The card's hub steps

Local `route.json` holds two arrays. `objectives` replaces the shared story sequence
and `goals` replaces the later goal list. Start by inspecting `data/planets/ochre/route.json`.
Use the actual keys, targets and marker types consumed by `story/objectives.gd` and
`story/goals.gd`. A goal with an unsupported counter will never complete.

`PlanetSteps.steps_for()` in `story/planet_steps.gd` numbers **main-path bases in order**,
including home as 1. In `objectives`, `{"hub":2}` expands to `hub_fly_2` then `hub_wake_2`.
`{"hubs":"rest"}` inserts the remaining unused main-path groups. A tier step precedes
a group when its number exceeds the local rocket's hub limit. With `data/rockets.json`
as shipped, tier 1 holds 3 bases and tier 2 holds 5. Expect `rocket_tier_2` before base
4 and `rocket_tier_3` before base 6. Keep these distinct from interplanetary drives.

- Preserve ids for every step, goal, find, hub, job and robot once saves exist. Never
  recycle a retired id. Test Continue both before and after a new step.
- In `chapters.json` use `chapters` entries with `id`, `title`, `starts_at`, `line` and
  `done`. Match `starts_at` against the expanded route or a real goal. Test a chapter
  skipped by a save where its work already happened.
- Give a stalled step a concrete `hint` and a goal its own `why`. Normal guidance can
  nudge after 50 seconds without progress, strong guidance after 30. Check waiting
  conditions such as `wait_flag` and `needs_bench`. The `features.guidance` default is on.
- Generated steps read `steps.<step id>.why` in `story.json`. A flight first uses the
  hub's `reason`, then its step's reason, then the hub's `desc`.
- Put Juno's automatic remarks in `juno` and requested directions in `ways` in
  `story.json`. Use step ids as keys. At a repair the current job can take priority.
  Check `systems/glim/glim_guide.gd` and `systems/glim/base_lines.gd`. Try each instruction
  from another base and again beside the actual target. Name real markers and controls.

### Step 8. Add places worth returning to

Put optional static hooks in `planet/planets/<id>/hooks.gd`. `core/planet_hooks.gd`
defines their signatures and looks up the script by path. Read the Tidewell and Rime
examples side by side.

| Hook | What it owns |
| --- | --- |
| `outskirts(host, ctx)` | Attach and return the terrain between bases. Register each building's ground with `keep_out.add_world()` so junk stays outside. |
| `hub(frame, ctx)` | Attach local scenery near one base. Expect its frame to be freed when Lumi leaves. |
| `ahead()` | Return callables for work that can be prepared early. |
| `rehearsal(host, ctx)` | Build the unseen film set for preheating. |
| `finish(world, ctx)` | Return a node signalling `finished` once. |

For a `job`, start with `planet/planets/tidewell/island_jobs.gd`. Its instance registers
itself with `HubPurpose.jobs`. Follow the attachment in `planet/planets/rime/hooks.gd`
or `planet/planets/anvil/hooks.gd`. A JSON instruction alone cannot move a machine.
Check the prompt, marker, progress, saved state and [puzzle help](PUZZLE_HELP.md).
A player who leaves mid-job must be able to finish after returning. Count each reward once.

For a landmark wake, use `data/wakes/<id>.json` keyed by **hub id**. See [wakes](WAKES.md).
For each numbered clean milestone, pair `marks.json` with its action. Follow [clean
marks](CLEAN_MARKS.md) and [evenings](EVENINGS.md) to keep later visits interesting.
Check the Museum footprint with `systems/museum.gd` at all stages. For races, finish
terrain and site placement first, then follow [race baking and checks](RACES.md).
Recheck every course after moving a wall or job.

### Step 9. Make the finish and replay safe

`systems/homeward_director.gd` starts preparation at 95%. The rehearsal contract in
`systems/finish_ahead.gd` asks the set to build one piece at a time, expose its views,
and seek through the film. See `planet/planets/anvil/finish_rehearsal.gd`. At 100% the
finish hook runs while the world keeps ticking. Hand back camera, HUD, movement and input
on completion and on skip. Clear residual walking, sled and boost motion when taking control.

The director has a 60-second timeout with playback guards. Emit `finished` yourself.
Check the look back, letter and relic after the film, then replay from the pause menu.
`story/finish/look_back.gd` passes `again` to replayable films. Rime's `FILM_ONCE`
exception keeps the comparison available without running its one-time scene again.
Check that replay never pays twice. The first preview uses the rehearsal hook to time the set and shots. The second shows
the comparison. Also watch the actual handoff in a saved game.

```sh
godot --path . res://tools/film_start.tscn -- --film=anvil
godot --path . res://tools/look_back_preview.tscn -- --lb-planet=ochre
```

### Step 10. Prepare the first load and the words

Run a fresh visit with `--record-preload`, `--record-shaders` and `--scripts-used`.
Check their output against local `preload.json`. Model ids, shader and material paths,
later effects and film shaders have separate lists. Scripts are relative to the planet's
script folder. Include every new shader and material at its point of first use. Recheck
a cold load and a return visit separately.

Put player text through `tr()` or the project's translation helper. For a planet's
replacement of a Verdance sentence, use `data/planet_words.json` and add the planet id
to that file's `pools` in `JSON_RULES` in `tools/extract_strings.py`. Keep placeholders
in order and use `{interact}` instead of a key letter. Lumi, WREN and Juno use he/him.
Provide German, Spanish, French, Japanese, Brazilian Portuguese and Simplified Chinese
(`de`, `es`, `fr`, `ja`, `pt_BR`, `zh_CN`) in a branch-specific JSON file under
`tools/words/new/`. See [localization](LOCALIZATION.md).

```sh
python3 tools/extract_strings.py --missing
python3 tools/extract_strings.py
python3 tools/words/check.py tools/words/new/planet-six.json
```

The first command prints missing entries. Fill the translation file before running the
other two. Substitute your filename for `planet-six.json` and install `fonttools` for the
check. Without an input path the checker reads no files. Require zero faults.
Inspect the translated map, goal card and longest names at 1280×720 with large text
and a controller.

## 3. Lists that name the planets

Audit these when turning a development world into a campaign world. Some are optional
feature lists. Add a row only where the planet participates. For shared systems, verify
the intended fallback explicitly. Search again after pulling newer work.

| Data outside the planet folder | Decision to check |
| --- | --- |
| `data/planets.json`, `data/homeward.json`, `data/story_arc.json` | Registrations, travel order, drive prices, tools, letters, relics, story totals |
| `data/currencies.json`, `data/crew_pace.json`, `data/upgrades.json` | Local money, worker rates, chart-gated upgrades |
| `data/achievements.json`, `data/events.json`, `data/banter.json` | Conditions, exclusions such as `not_on`, and planet-specific conversations |
| `data/fauna.json`, `data/plants.json`, `data/planet_looks.json`, `data/planet_words.json` | Animals, plants, appearance and vocabulary |
| `data/solar_system.json`, `data/telescope.json`, `data/ship_style.json` | Map position, telescope sightings and paint unlocks |
| `data/sound.json`, `data/songs.json`, `data/radio.json` | Score, ambience, discovery and radio conditions |
| `data/robots.json`, `data/robot_character.json` | Types and keepsakes. See [later robots](ROBOTS_LATER_PLANETS.md) and [habits](ROBOT_CHARACTER.md). |
| `data/treasures.json`, `data/museum.json`, `data/races.json` | Collections, exhibits and race registrations |
| `data/late_works.json`, `data/look_back.json`, `data/homecoming.json` | [Late works](LATE_WORKS.md), comparison views and the final journey |

| Scripts | What to inspect |
| --- | --- |
| `planet/globe_size.gd`, `planet/sites/site_preview.gd`, `planet/sky_director.gd` | Globe ids, preview enumeration and sky exceptions. Check the older fallback table in `planet/planets/planet_envs.gd` separately from `GlobeSpec`. |
| `ui/planet_globe.gd`, `ui/system_map.gd` | Small globe ids, shader choice, radius, spacing, selection and controller reach. Check a sixth orbit at the narrowest supported size. |
| `ui/loading_screen.gd`, `ui/currency_icon.gd` | Planet colour lookup and currency token. Coordinate additions with their owners and preserve the loading screen's look. |
| `audio/planet_themes.gd`, `audio/planet_synth.gd`, `audio/music_tracks.gd`, `audio/weather_sounds.gd`, `systems/tunes.gd` | Existing themes and tracks, rain selection and fallback planet ids |
| `systems/camp/yard_models.gd`, `robots/kinds/planet_robots.gd`, `story/treasure_props.gd` | Yard models, robot bodies and treasure models |
| `story/world_parcels.gd`, `systems/museum.gd` | Parcel ids, source and destination eligibility, and which Museum is complete |
| `story/homecoming.gd`, `story/finish/homecoming_worlds.gd`, `story/finish/look_back.gd` | Survey globes, the view outside the ship, final sequence and replay |
| `planet/late/anvil/great_orrery_arms.gd`, `planet/late/anvil/great_orrery_planets.gd` | The working model of the system on Anvil |

Adding a sixth slot moves `Museum.whole()` to that slot. Parcels use the normal departure
gate or, without a positive leave percentage, `LAST_SHARE` of 0.15. Check the old last
planet's parcel as well as the new one. Inspect old save behavior before changing any
published completion rule. Search for “five planets”, “five worlds”, Anvil's final chapter,
and loops with a fixed upper bound. Include tools, artwork and translations in the review.

```sh
git grep -n -i -E 'five (planets|worlds)|four more worlds' -- data story systems ui
git grep -n -E '"anvil"|range\(1, 5\)' -- tests tools
```

## 4. Check the campaign as a player

Once the three registrations and content exist, run these **separately**. The first
command opens the campaign slot directly. The other commands check travel and reach.
Use the id you chose instead of `mini`. Keep the development globe save separate.

```sh
godot --path . -- --fresh --save-dir=planet6_arrival --orbit --planet-start=mini --orbit-planet=mini --no-intro
godot --headless --path . -- --fresh --save-dir=planet6_hubs --orbit --planet-start=mini --orbit-planet=mini --no-intro --hop-skip --hub-walkthrough
godot --headless --path . -- --fresh --save-dir=planet6_reach --orbit --planet-start=mini --orbit-planet=mini --no-intro --target-reach
godot --headless --path . -- --fresh --save-dir=planet6_sites --orbit --planet-start=mini --orbit-planet=mini --no-intro --site-reach
```

Then take the real flight from Anvil on a disposable campaign save. Visit the new
planet and return through the rocket menu. Run Continue with the same
`--save-dir` and omit `--fresh`, `--planet-start` and `--orbit-planet`.

| Symptom | First check |
| --- | --- |
| Local globe boots, map is empty | Verify registry placeholders, release gate, visibility, chart, drive and the small globe lists. |
| A new job never appears | Inspect the expanded hub order, the local job node and the actual interaction marker. Only one action should win a press. |
| The card stalls on a clean share | Compare live clean share, stored credit, tool cap and reachable terrain. Check away crews after a return flight. |
| A base changes around Lumi | Load from the yard at each level. Check the ramp, bin, workbench, rocket, Museum and paths between them. |
| A save changes the reward or step | Reload during the job, just before payout and just after it. Test quitting before the first local save. Check ids and receipts. |
| A finished save asks for work again | Inspect completion beats, replay flags and the old last-world rules. Test a profile from before the new slot existed. |

## 5. Check performance and art in motion

Follow [performance targets](PERFORMANCE.md) and [asset preparation](ART_PIPELINE.md).
Use `--load-report` and `--hitch` to separate startup delays from long frames in play.
Exercise Forward+ and OpenGL, Low and higher settings, daylight and night.

- Batch static geometry by material and use MultiMesh for repeaters. Check procedural
  surfaces at the 600-triangle threshold in `art/auto_lod.gd`. Supply a Low mesh of
  roughly a quarter of the triangles and a Far mesh with matching colour.
- Stagger long builds with `await BuildBudget.check()` in `systems/build_budget.gd`.
  Keep far bases idle. Avoid reading meshes back during play.
- Change live layers only with `LiveLayers.put()` and `LiveLayers.shine_on()` in
  `art/live_layers.gd`. Direct writes on live nodes can crash the Low renderer.
- Commit each new script's `.uid` and asset's `.import`. Set texture import
  `compress/high_quality=false`. Record sources and licenses in `docs/ASSET_SOURCES.md`.

## 6. Extend tests before trusting a green run

Several tests enumerate five planets. Add the new case and its expected outcome. Keep
the old assertions for saves, tools, story and the final flight. Begin with these files.

| Area | Checks to extend under `tests/` |
| --- | --- |
| Registration | `test_planet_data.gd`, `test_planet_files.gd` including `NEW_PLANETS`, order and seed count, `test_planets_gate.gd` |
| Travel and saves | `test_homeward.gd` including its five-world list and bounded loops, `test_campaign_parts.gd`, `test_old_steps.gd`, `test_remote_progress.gd` |
| Money and map | `test_planet_money.gd` including `WANT`, `test_planet_globe.gd`, `test_system_map.gd`, `test_globe_sizes.gd` |
| Hubs and route | `test_hub_plan.gd`, `test_hub_sites.gd`, `test_site_reach_reload.gd`, `test_rocket_tiers.gd`, `test_planet_guidance.gd`, `test_goal_audit.gd`, `test_wakes.gd` |
| Terrain, robots and content | `test_planet_junk.gd`, `test_planet_weather.gd`, `test_robots_every_planet.gd`, `test_clean_marks.gd`, `test_world_parcels.gd`, `test_planet_evenings.gd` |
| Story and finish | `test_story_arc.gd` including exact meter totals, `test_planet_hooks.gd`, `test_finish_ahead.gd`, `test_look_back.gd`, `test_homecoming.gd` |
| Presentation | `test_planet_words.gd`, `test_planet_audio.gd`, `test_shader_preheat.gd`, `test_live_layers.gd`, `test_no_mesh_reads_in_play.gd` |

Write a local test for each new job, including leave, save mid-job, return and completion
once. Add a route test for the new chart and at least one test in which a fully restored
five-world profile makes its first trip. Run a focused file, then the suite and save checks.

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_planet_files.gd -gexit
bash tools/run_tests.sh
```

Before release, verify the exported game includes the planet folder, dynamic scripts
and assets. Play from first landing to the finish with a controller. Record the tested
commit, renderer, save starting point, results and any checks still outstanding.

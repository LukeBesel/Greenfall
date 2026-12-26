# Making a new planet

For whoever builds planet six. A planet is a folder of data, its own base models, and as much of its own
story, jobs and film as you like. Work in the order below: after every step the planet still starts, and
what you leave out comes from a default.

The worked example is **Testworld**, a planet for testing in `data/planets.json`: half of Verdance's size, two
bases, red earth, no code of its own. Players never see it.

`tests/test_new_planet_guide.gd` reads this page. It fails when a file, function, key or switch named here is
gone, and when a new list of planets appears in the game that this page does not name. How to write so that
it understands you: the last section.

---

## 1. The smallest planet that runs

One block in `data/planets.json` is enough. Put it behind the block of `"testworld"`, with a comma between the two and
without the first and the last brace below: the file has its own. `<id>`, here mini, is lower case, without spaces.

```json
{"mini": {"name": "Mini", "dev": true,
  "globe": {"frequency": 64, "hub_count": 2},
  "hub_defaults": {"main_path": 2},
  "hubs": [
    {"site": 0, "order": 1, "id": "mini_yard", "home": true, "name": "Mini Yard", "town": "suburb",
     "landmark": {"kind": "radio_mast", "name": "Mini Mast"}},
    {"site": 1, "order": 2, "id": "mini_works", "name": "Mini Works", "town": "industrial",
     "landmark": {"kind": "smokestack", "name": "Mini Stack"}}]}}
```

```
godot --headless --import --path .                                            # once, in a new copy of the project
godot --path . -- --fresh --save-dir=mini --orbit-planet=mini --no-intro     # look at it
tools/planet_smoke.sh mini                                                    # starts it, walks, flies, wakes base 2, saves, loads
```

The engine is the one in `docs/TOOLS.md` "Toolchain". The script needs Bash (on Windows: Git Bash), and its last line
must say PASS.

It has Verdance's towns, sky, animals and sounds, and `PlanetCfg.problems()` finds nothing wrong with it.
`"dev"` keeps it away from players. Always use `--orbit-planet` with `--fresh` or `--save-dir`: a save of
another planet is thrown away otherwise.

A planet of the campaign needs four things more: a place in `data/homeward.json`, a story block in
`data/story_arc.json`, a hub entry for every site, and no `"dev"`.

---

## 2. From there to a real planet

### Step 1. The folder: `data/planets/<id>/`

Everything of a planet lives in its folder. The shared file only names the planet, which sets the order:
`{"id": "<id>"}` in `data/homeward.json`, an empty `{}` under its id in `data/planets.json` and in
`data/story_arc.json` `planets`. The planet's own file is laid on top (`PlanetCfg.deep_merge()`): blocks merge
key by key, lists and values replace. Every file is optional. Read them only through `PlanetFiles`
(`core/planet_files.gd`) and `PlanetCfg` (`core/planet_cfg.gd`), never directly.

| File in the folder | What it holds | Step |
|---|---|---|
| `planet.json` | size, ground, bases | 2 to 4 |
| `homeward.json` | its place in the campaign, what you land with, when you may leave | 6 |
| `story.json` | what it gives toward home, WREN's and Juno's lines | 7 |
| `route.json` | the steps on the card, the goals | 7 |
| `chapters.json` | the chapters of its story | 7 |
| `life.json` | how the ground turns green | 4 |
| `fauna.json` | its animals | 4 |
| `visions.json` | old TVs and what they show | 8 |
| `treasures.json` | what people left at its later bases | 8 |
| `finds.json` | what the robots turn up | 8 |
| `odd_finds.json` | odd things in the trash Lumi scoops | 8 |
| `base_lines.json` | what Juno says at each base | 8 |
| `robots_character.json` | habits of its robots | 8 |
| `marks.json` | what each "Clean N%" step puts into the world | 8 |
| `road_folk.json` | two old things that want a lift | 8 |
| `museum.json` | where its Museum stands | 8 |
| `finish.json`, `finish_shots.json` | numbers of its film (Rime, Ochre) | 9 |
| `preload.json` | what its first load needs | 10 |

A new kind of file must be added to the list in `tests/test_planet_files.gd`, and its texts to `JSON_RULES` in
`tools/extract_strings.py`.

### Step 2. Size

- `planet.json`: `globe.frequency` decides everything. The globe has 10 · f² + 2 hexes of 10 m each.
- `globe.hub_count` in `planet.json` is the number of bases. `hubs[].site` counts them: 0 is where you land.
- `globe.seed` in `planet.json` makes the map. Every planet needs its own, the same as `seed` in
  `homeward.json`. **Fix the seed before you place anything:** jobs, races and paths belong to one map.
- `mix` in `planet.json` is how much water, dust, frost and marsh there is: `mix.water_fraction`, `mix.dust_m`,
  `mix.frost_lat`, `mix.marsh_m`, `mix.city_count`.
- The size is worked out in `planet/orbit/globe_spec.gd` (`GlobeSpec.of()`).

| Planet | f | Radius | Bases |
|---|---|---|---|
| Testworld | 64 | 920 m | 2 |
| Ochre | 109 | 1,567 m | 8 |
| Verdance | 128 | 1,840 m | 10 |
| Tidewell | 166 | 2,387 m | 12 |
| Rime | 205 | 2,948 m | 16 |
| Anvil | 256 | 3,681 m | 20 |

Hexes stay 10 m, so a big planet is more work for the player, not only a longer walk.

### Step 3. The bases

- Each entry of `hubs[]` in `planet.json` needs `site`, `order`, `id` and `name`. Exactly one has `home`, at
  site 0. A campaign planet needs an entry for every site, the optional ones too: without one, robots
  strand there.
- `hub_defaults.main_path` in `planet.json` says how many bases the story needs. The rest are extra.
- **Never change `site`, `order` or `id` of a hub in `planet.json` once somebody has played it.** Saves use them.
- `reason` in `planet.json` is why to fly there, `desc` is for the card, `hint` helps on arrival, `gift` is
  what waits there.
- `chain` in `planet.json` lists the jobs before the base can be woken (`HubPlan.chain()`). `do` is one of
  `"clean"`, `"build"`, `"robot"`, `"outposts"` or `"job"`. The bin always comes first and the wake last.
- A `"job"` in a chain is work of your own (step 8): `text`, `count`, `near`, `far`, `gap` and `in_order` in
  `planet.json` tell where its places may lie.
- `landmark.kind` in `planet.json` is one of `PlanetCfg.landmark_kinds()`. Colours: `data/landmarks.json`.

What the bases look like is `site_kit` in `data/planets.json`. A planet with `sites` in its
`planet.json` gets `"prefab"` by itself.

- `"towns"`: Verdance's town kit. `town` of a hub in `data/planets.json` is one of `HubPlan.TOWN_NAMES`. No models needed.
- `"prefab"`: your own models, as on all four later planets. `sites` in `planet.json` lists them with `id`,
  `script`, `size_m` and `clear_core_m`, and `hubs[].prefab` says which one a base uses.

A site script has a static function that builds the base for each stage from trashed to healed. The contract is
at the top of `planet/sites/site_builders.gd`. Good models to read: `planet/planets/anvil/anvil_sites.gd` and
`planet/planets/rime/rime_bases.gd`. Look at one without the game: `planet/sites/site_preview.tscn`.

### Step 4. The land and the sky

- **Ground:** `look.ground` in `planet.json`. `look.ground.dirt_tex` and `look.ground.clean_tex` are texture ids
  of `data/assets.json` (`tools/fetch_assets.py` gets them); `look.ground.dirt`, `look.ground.clean` and
  `look.ground.grass` are colours. Every key must reach a shader (`tests/test_planet_files.gd`).
- **Sky:** `data/globe_skies/<id>.json`, read by `planet/sky_director.gd`. Suns, orbit and day:
  `planets.<id>` in `data/solar_system.json`.
- **Weather:** `data/weather/<id>.json`, see `docs/WEATHER.md` "The file".
- **Green coming back:** `life.json` in the folder, the same shape as a planet in `data/life.json`
  (`docs/ADJUSTING.md` "The world coming back to life").
- **Animals:** `fauna.json` in the folder has `species`, `regions` and `looks`; `planets.<id>` in
  `data/fauna.json` names the regions. Rules: `fauna/fauna_rules.gd`.
- **Plants:** `planets.<id>` in `data/plants.json`.
- **Heat or cold:** `climate` in `planet.json` (`systems/thermal_control.gd`).

These keys stand in some older `planet.json` files but the round world does not read them. Do not copy them:
sky, fog, sun, ambient, night, restored, junk_tint, junk_biome, pieces_mult, no_lakes, music_mood, ground_tint.

### Step 4b. Junk and colours

- **Junk:** `<id>.junk` in `data/planet_looks.json`, or `look.junk` in `planet.json`, which wins. `junk.tint` dyes
  it, `junk.density` is how much of it there is (1 as on Verdance). For junk of your own give `junk.biome` a new name and
  say in `junk.set.path` which file lists it, and in `junk.set.key` where in that file (empty: the whole file).
  **Without `junk.biome` the list is never read** and Verdance's junk lies there.
- **Colours** of the bases stand in the planet's own site scripts. `PlanetLook.palette()` could read them from data, but
  nothing in the game asks it yet.
- Code: `core/planet_look.gd` (`PlanetLook.junk()`).

### Step 5. Sound and songs

- `planets.<id>` in `data/sound.json`: `theme` is the score, `ambience` the background. `like` starts from another
  planet's block: `{"like": "verdance", "theme": "ochre"}` is all Testworld has.
- A score of its own is code: `audio/planet_themes.gd` and `audio/planet_synth.gd` (`docs/AUDIO.md` "Planet themes and
  motifs"). Until then borrow one of the five.
- Songs in `data/songs.json` name their `planets`. A song on a CD has `unlock` `"cd"` and says where it is `found_on`.

### Step 6. Its place in the campaign

- The order in `data/homeward.json` is the order of travel. `homeward.json` in the folder has `seed`, `name`,
  `color`, `orbit`, `twist`, `relic`, and what you land with in `arrival`.
- `leave` in `homeward.json` opens the way onward: `leave.pct` is the clean share needed, `leave.story` the step of
  the card that must come first. **The last planet has no `leave`: when planet six follows Anvil, Anvil needs
  one.** Code: `Homeward.leave_def()`, `Homeward.leave_ready()`.
- `far_hub` in `homeward.json` is the price curve of its bases. How to choose prices: `docs/BALANCE.md` "Retuning
  for another planet" and `docs/PACING.md`.
- Three letters `<id>_arrive`, `<id>_half` and `<id>_restored` go into `docs` in `data/homeward.json`, and the thing it
  gives home into `relics` there.
- An entry with `"open": false` in `data/homeward.json` stays shut, with all goals that need it. `--open-planets`
  opens it for you.

### Step 7. Story

- `story.json`: `gives` (fuel and power toward home), `reason`, `question`, `answers`, `arrive`, `half` and `leave`.
  All `gives` together must be `home.fuel` and `home.power` in `data/story_arc.json`, today 10 and 10. Taking points
  from an old planet changes saves, so raise the totals instead. The whole story: `docs/STORY_ARC.md` "One question per
  planet". Code: `systems/story_arc.gd`.
- `route.json` holds `objectives` (the card) and `goals`. `{"hub": 3}` puts the steps of base 3 there,
  `{"hubs": "rest"}` all that are left. A step may have a `hint` for a player who stands still, and a `why`.
- `chapters.json`: each of its `chapters` has `id`, `title`, `starts_at` (a step or goal of the route), `line` and `done`.
- `juno` in `story.json` is what Juno says at a step, `steps` why a step matters.
- **Never rename a step or use its id for something else.** Saves hold the ids. Steps can be added, moved or
  dropped at any time.

### The card's hub steps

The steps of the bases are made from `hubs[]` by `story/planet_steps.gd` (`PlanetSteps.steps_for()`): one to fly there
and one to wake it, for each base of the main path. A step for a better rocket comes by itself before the first
base that the rocket cannot keep (`tiers` in `data/rockets.json`). Verdance alone uses the shared list: `hub_steps` in
`data/planets.json` is `"shared"` there and `"generated"` for all others.

### Step 8. What makes it worth the trip

All of this is optional, and no planet has every piece. Rime and Anvil have the most.

- **Scenes between the bases:** `planet/planets/<id>/hooks.gd`, no class name, static functions, all optional:
  `outskirts()`, `ahead()`, `rehearsal()`, `finish()`. What each gets and returns is at the top of `core/planet_hooks.gd`.
- **Jobs:** `HubPurpose.jobs` (`planet/sites/hub_purpose.gd`) is the node that plays them. Models:
  `planet/planets/rime/jobs/rime_jobs.gd`, `planet/planets/anvil/foundry_jobs.gd`,
  `planet/planets/tidewell/island_jobs.gd`. Every puzzle can be made easier or skipped: `docs/PUZZLE_HELP.md`.
- **Old TVs:** `visions.json` has `slots` and `visions`; each scene is a script in `story/visions/`
  (`docs/ADJUSTING.md` "Old TVs and their visions").
- **Treasures and CDs:** `planets.<id>` in `data/treasures.json` is the main person's set, `treasures.json` in the
  folder the later bases (`story/treasures.gd`).
- **Finds:** `finds.json` (`story/crew_finds.gd`), `odd_finds.json` (`story/odd_finds.gd`, Ochre's is the model).
- **Something new at each "Clean N%" step:** `marks.json` and a script for each mark (`docs/CLEAN_MARKS.md` "Add one").
- **Two old things that want a lift:** `road_folk.json` (`docs/ADJUSTING.md` "What wants a lift on the later planets").
- **Juno at each base:** `base_lines.json` (`systems/glim/base_lines.gd`).
- **Its own robots:** `data/robots.json`, models in `robots/kinds/planet_robots.gd` (`docs/ROBOTS_LATER_PLANETS.md`). Habits:
  `robots_character.json` (`docs/ROBOT_CHARACTER.md`).
- **Museum:** every planet has one at home. `museum.json` or `planets.<id>` in `data/museum.json` says where
  (`docs/ADJUSTING.md` "The Museum"). The base must keep that ground free at every level (`Museum.ground()`).
- **Races:** two or three, beside the story: `data/races.json`, courses in `data/race_courses/<id>.json`, made with
  `--race-bake=all` once the map and the bases are final (`docs/RACES.md` "Changing or adding one").
- **Late works:** three big things to buy at the end: `planets.<id>` in `data/late_works.json`, models in
  `planet/late/<id>/` (`docs/LATE_WORKS.md`).
- **Parcels:** the new planet needs one thing that only an older one has, and Lumi flies back for it: `WorldParcels.IDS`
  (`story/world_parcels.gd`), words and numbers in `data/parcels/`, a script in `story/parcels/`.

### Step 9. The film at 100%

`finish()` of the planet's hooks plays it and returns a node with a signal called finished. `HomewardDirector.FINISH_MAX_S`
ends a film that never says so. After it comes the look back (`planets.<id>` in `data/look_back.json`,
`story/finish/look_back.gd`), then the letter and the relic. Good models: `planet/planets/rime/rime_finish.gd`,
`planet/planets/anvil/finish_scene.gd`, `story/finish/ochre_finish.gd`.

- Build the set in pieces, and give `rehearsal()` a node that draws it unseen from 95% on
  (`systems/finish_ahead.gd`). Without it the film starts with a long black picture.
- Watch it alone: `tools/film_start.tscn` with `--film`. The look back: `tools/look_back_preview.tscn`.

### Step 10. First load, words, and ready

1. `preload.json`: start the planet with `--record-preload` (prints `models`), `--record-shaders` (`shaders`,
   `materials`, `later_shaders`) and `--scripts-used` (`scripts`). The film's go into `film_shaders`.
2. Words that name Verdance or its things: `<id>` in `data/planet_words.json` swaps them. Add the id to the line of
   `"planet_words.json"` in `JSON_RULES` (`tools/extract_strings.py`) too, or these words are never translated.
3. Translations: `python3 tools/extract_strings.py --missing`, then the file for your branch in `tools/words/new/`, then
   `tools/words/check.py` (`docs/LOCALIZATION.md` "Extracting strings"). Never name a key by its letter. WREN is "he" in
   every language.
4. Go through sections 3, 4 and 6.

---

## 3. Lists that name every planet

A sixth planet that is missing in one of these is **silently left out**: no error, just nothing there.

Data, each with an entry for the planet:

| File | What |
|---|---|
| `data/crew_pace.json` | how fast robots work there |
| `data/currencies.json` | its money; the icon is drawn in `ui/hud_icons.gd` |
| `data/events.json` | `not_on`: events that make no sense there |
| `data/fauna.json`, `data/plants.json` | animals and plants |
| `data/homecoming.json` | `worlds`: what it brings to the last film |
| `data/homeward.json` | its place, letters, relic, tech, the reach of each `drive` |
| `data/late_works.json`, `data/look_back.json`, `data/museum.json`, `data/treasures.json` | see steps 8 and 9 |
| `data/planet_looks.json`, `data/planet_words.json`, `data/planets.json` | see steps 1, 4b and 10 |
| `data/races.json` | races (optional) |
| `data/radio.json`, `data/songs.json`, `data/sound.json` | music and sound |
| `data/robots.json`, `data/robot_character.json` | its robots, and habits only some planets have |
| `data/ship_style.json` | paints for the rocket, won there |
| `data/solar_system.json` | suns, orbit, day |
| `data/story_arc.json` | the story block |
| `data/telescope.json` | what can be seen from afar |
| `data/upgrades.json` | levels that need the planet |

Scripts with a list or a special case:

| File | What |
|---|---|
| `audio/planet_themes.gd`, `audio/planet_synth.gd`, `audio/music_tracks.gd` | scores and tracks |
| `audio/weather_sounds.gd` | `RAIN`: how rain sounds |
| `systems/tunes.gd` | which songs belong where |
| `planet/globe_size.gd` | `IDS`: sizes for maps |
| `planet/planets/planet_envs.gd` | `GLOBE_DEFAULTS`: an old size table. Nothing in the game needs it, leave it alone |
| `planet/sky_director.gd` | how much moves at night |
| `planet/sites/site_preview.gd` | the viewer for base models |
| `ui/planet_globe.gd`, `ui/system_map.gd` | the small globe (with a shader of its own in `art/shaders/`), the map |
| `ui/loading_screen.gd` | `PLANET_LOOKS`: one entry of colours. The screen's look stays |
| `systems/camp/yard_models.gd` | `PLANET_PATHS`: yard machines |
| `robots/kinds/planet_robots.gd` | `BODIES`: robots of one planet |
| `story/treasure_props.gd` | `THINGS`: models of the treasures |
| `story/world_parcels.gd` | `IDS`: parcels |
| `story/homecoming.gd` | `SURVEY_GLOBES` and `OUTSIDE`: the last film |
| `story/finish/homecoming_worlds.gd` | what each planet brings to it |
| `story/finish/look_back.gd` | `FILM_ONCE`: planets whose film shows once |
| `planet/late/anvil/great_orrery_arms.gd`, `planet/late/anvil/great_orrery_planets.gd` | Anvil's orrery shows every planet |

Tools: search `tools/` for `"anvil"`; `tools/globe_shots.gd`, `tools/codex_pictures.gd` and `tools/planet_robot_lineup.gd` have lists.

**What is tied to the last planet or to the number five.** The Museum is whole and the last parcel is due on the last
planet (`Museum.whole()`, `story/world_parcels.gd`). Texts say "five planets" or "five worlds": search `data/`, `story/`,
`ui/` and `systems/` for the word five, above all `data/story_arc.json`, `data/achievements.json`, `data/goals.json`,
`data/wren_lines.json`, Anvil's `chapters.json` and `route.json`, `story/homecoming.gd` and `ui/credits_roll.gd`.

---

## 4. Easy to forget

Nearly all of these were real faults on the last four planets.

**Ground and places**

- Lumi and trash ended up inside solid things: on landing, on loading, and when a base grew a level round him. Nothing
  may stand where he can be saved, and no trash under a base.
- The ground for the Museum and for the yard's machines must be free at **every** level of the base, not only the first.
- The rocket lands beside its pad when cables or a roof hang over it.
- Trees stood on roads, animals in stone, under ice or in each other. Near-white animals on snow cannot be seen.
- Places near the middle of the map are inside the planet: place things in the frame of the base, not with a fixed offset.
- Grass and marks flicker when they lie exactly on the ground.
- Far versions must keep the colour of the near ones. Numbers and signs must be readable at night.

**Steps and saves**

- An old save must not wait for ever for a new part of an old step. Test a save from before your change.
- Leave the base, fly away, quit and load in the middle of every job and chapter. Quit once before the planet's first
  own save.
- Chapters that are left out must count as passed at once.
- A job must not vanish before its step is done, and must work for a Lumi with every upgrade: faster feet and a
  bigger bin broke some.
- Two things on one use key at the same place: only one answers.
- What a cleaning goal costs must fit the wallet at that point, and the clean share for the way onward must be reachable
  with the land that is open by then. Play it, do not work it out: Rime's was set too high.

**Film**

- No pause menu and no card of the base over it. Skipping it must leave everything as watching it does.
- Every hard cut to something new is a long picture, unless `rehearsal()` has drawn it before.

**Code and words**

- Never set the layers of a thing, or the mask of a lamp, that already stands in the world: it crashes on the
  Low preset. Use `LiveLayers.put()` and `LiveLayers.shine_on()` (`art/live_layers.gd`).
- Every new script needs its `.uid` file. Every file from outside needs its source and licence in `docs/ASSET_SOURCES.md`.
- Sentences that are true only on Verdance: see step 10.
- Changing the map, a base or a job after the races were laid out means laying them out again (`--race-audit` finds
  blocked ones).

---

## 5. What costs frame time

The goal is 30 pictures a second on the Low preset on a Steam Deck or a laptop without a graphics card
(`docs/PERFORMANCE.md` "Targets").

- **Draw calls** cost most on weak computers, then triangles. Merge what stands still into one mesh for each material, use
  MultiMesh for things that repeat. On a fast laptop 100 draw calls cost
  about half a millisecond with the Light renderer, 100,000 triangles about 0.08 (`docs/PERFORMANCE.md` "What a frame costs on Low").
- **Meshes built in code** of more than 600 triangles: call `AutoLod.later()` (`art/auto_lod.gd`), or they are drawn in full
  at any distance.
- **Building in one go** stops the picture. Await `BuildBudget.check()` (`systems/build_budget.gd`) between pieces, and give long
  work to `ahead()` in the planet's hooks.
- **Every new shader** costs 1 to 1.5 s at the first start on a slow computer. Few shaders with settings are better than
  many shaders. Record them again after a change (step 10). The first sea turtle stopped the game for
  5.7 s because its shader was in no list: `later_shaders` in `preload.json`.
- **Lamps with shadows:** as few as you can. Lamps without shadows still cost when they shine on much.
- **Every frame:** look nodes up once and keep them. Do nothing for bases that are far away. Never read a mesh back from the
  graphics card while the game runs (`tests/test_no_mesh_reads_in_play.gd`).
- Distances for each preset are in `planet/orbit_quality.gd`. A late work has a budget: `docs/LATE_WORKS.md`.

Measure with `--load-report` (first load), `--hitch` (long frames), `--script-cost`, `--scene-stats`, `--tri-split` and
`--pix-split` (`docs/PERFORMANCE.md` "How to measure").

---

## 6. Tests a new planet must pass

Many tests hold a fixed list of planets, so they stay green **without looking at yours**. Search `tests/` for `"anvil"`
and add the new id first.

| For | Tests |
|---|---|
| Data | `test_planet_data`, `test_planet_files`, `test_planet_hooks`, `test_planet_words`, `test_planets_gate`, `test_homeward`, `test_new_planet_guide` |
| Map and size | `test_globe_sizes`, `test_planet_globe`, `test_loader_planets`, `test_loader_keeps_cover`, `test_system_map` |
| Bases | `test_hub_plan`, `test_hub_sites`, `test_site_walls`, `test_site_inside_out`, `test_site_reach_reload`, `test_target_reach`, `test_pile_gaps`, `test_yard_spots`, `test_bughunt_trash_under_home` |
| Looks | `test_planet_junk`, `test_planet_weather`, `test_sky_clarity`, `test_rainfall`, `test_fauna` |
| Sound | `test_planet_audio`, `test_planet_sound_beds`, `test_sound_mix`, `test_music_rules`, `test_tunes` |
| Story and card | `test_story_arc`, `test_story_lines_are_heard`, `test_story_reasons`, `test_chapters`, `test_goals`, `test_goal_audit`, `test_old_steps`, `test_planet_guidance`, `test_base_lines` |
| Money and rocket | `test_planet_money`, `test_rocket_tiers`, `test_bughunt_planet_tower` |
| Robots and being away | `test_robots_every_planet`, `test_planet_robots`, `test_bot_fabricator`, `test_sphere_crew`, `test_crew_ride`, `test_away_objectives`, `test_remote_progress`, `test_unattended_base` |
| Things to find | `test_visions`, `test_vision_rewatch`, `test_treasures`, `test_crew_finds`, `test_find_everything`, `test_clean_marks`, `test_museum_hall`, `test_museum_route`, `test_late_works`, `test_races`, `test_world_parcels` |
| Films | `test_finish_ahead`, `test_film_rehearsal`, `test_look_back`, `test_homecoming` |
| Speed and safety | `test_shader_preheat`, `test_no_mesh_reads_in_play`, `test_auto_lod`, `test_live_layers`, `test_every_test_loads` |
| Words | `test_l10n`, `test_keys_in_text`, `test_wren_is_he` |

Write tests of its own for jobs, story, film and bases. Good models: `test_rime_data`, `test_rime_bases`, `test_rime_jobs`,
`test_rime_finish`, `test_rime_pace`, `test_anvil_hubs`, `test_anvil_story`, `test_anvil_finish`.

One test file: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_planet_data.gd -gexit`.

Then in the game itself, each with `--fresh --orbit-planet=<id> --no-intro`:

| Check | What it shows |
|---|---|
| `tools/planet_smoke.sh` | it starts, Lumi walks, the rocket flies, base 2 wakes, a save loads again |
| `--hop-skip --hub-walkthrough` | every base of the main path can be reached and woken |
| `--target-reach`, `--site-reach` | every target and every base can be walked to |
| `--city-walk` | the way out of the start base (made for Verdance's town: read its faults with care) |
| `--base-tour`, `--bird-seats` | pictures of the bases, and birds that sit in the air |
| `--walk-planets`, `--walk-visions`, `--walk-late-works` | the way through the campaign, every TV, every late work |
| `--race-audit` | every race can be driven |
| `tools/save_roundtrip.tscn` | everything survives saving |

At last play it by hand from landing to film, once on Low, once with a controller, and look at every base by day and by night.

---

## 7. How this page is checked

`tests/test_new_planet_guide.gd` reads what stands between backticks. To be understood:

- A file has its folder (`core/planet_cfg.gd`); a file of a planet's folder may stand alone (`route.json`). `<id>` stands for
  any planet.
- A function has brackets and its class or a script before it on the same line or in the same paragraph.
- A key of a data file stands in the same paragraph as the file. If the file comes later, that is fine too.
- A word that a file holds as a value has quotes inside: `"prefab"`.
- A heading in another page stands in quotes right behind the page: `docs/WEATHER.md` "The file".
- The first example in section 1 must be a planet that `PlanetCfg.problems()` likes.
- Every script that names both `"ochre"` and `"anvil"`, every shared data file that names `"anvil"` and every kind of file in a
  planet's folder must be named here. If the test asks for one, add a line to section 3 or step 1.

**Looks:** new models follow `docs/ART_KIT.md` "The approved look", with the same care as Verdance's machines and landmarks.

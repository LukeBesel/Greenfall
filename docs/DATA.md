# Editing Greenfall data

Start with the file below and follow the reader link to the code that opens it. This index covers `data/`. Some systems also keep settings beside scripts, such as [Rime’s favours](../planet/planets/rime/fun/favours.gd#L10).

- For a wording or colour change, keep lookup keys, placeholders and model names intact. Follow [Localization](LOCALIZATION.md) when English changes.
- Saves refer to IDs, array positions and places on seeded maps. Before renaming, deleting or reordering an entry, check [GameState](../autoload/GameState.gd#L509), [orbit data](../core/save_orbit.gd#L68) and [migrations](../autoload/SaveManager.gd#L1523). Map the old value to the new one when needed.
- For prices, gates and rewards, check an old save midway through the action as well as a new start. Verify the player can finish, save and reload without paying or receiving a reward twice.

Before shipping, check [data references](../tests/test_astra_data_names.gd), [planet filenames](../tests/test_planet_files.gd#L33), [migration steps](../tests/test_save_migration_steps.gd) and [old saves](../tests/test_old_saves.gd) with [the test runner](../tools/run_tests.sh). Restart the game to refresh cached data.

## Files directly in `data/`

Reader links point to the code that opens a file. General validators and the [text extractor](../tools/extract_strings.py#L531) scan many files. Two files have no game reader here, `assets.json` and `preload_models.json`.

| File | Reader | Purpose and editing advice |
| --- | --- | --- |
| [achievements.json](../data/achievements.json) | [achievements](../systems/achievements.gd#L21) | Achievement conditions. Keep unlocked IDs and their Steam API names. |
| [album_waves.json](../data/album_waves.json) | [album_art](../ui/album_art.gd#L17) | Album artwork. [Regenerate waveforms](../tools/album_waves.py#L30) using audio filenames that match song IDs. |
| [assets.json](../data/assets.json) | [fetch_assets.py](../tools/fetch_assets.py#L62) | Tool only. Source manifest for vendored art. Preserve paths and credits. |
| [banter.json](../data/banter.json) | [banter](../story/banter.gd#L51) | Conversation gaps and lines. Keep heard IDs and trigger keys. |
| [base_looks.json](../data/base_looks.json) | [base_character](../planet/sites/base_character.gd#L59) | Local colours and details. Keep hub IDs. |
| [bellford.json](../data/bellford.json) | [bellford_river](../planet/bellford/bellford_river.gd#L26) | Wend, banks and bridge. Keep the crossing aligned with saved access. |
| [bird_seats.json](../data/bird_seats.json) | [fauna_space](../fauna/fauna_space.gd#L490) | Perches. [Rebuild perches](../tools/bird_seats.py#L13) when model names or geometry change. |
| [bloom.json](../data/bloom.json) | [bloom](../systems/bloom.gd#L24) | Milestones and Seed Ark rules. Keep milestone IDs and wave meaning. |
| [builds.json](../data/builds.json) | [hub_builds](../systems/camp/hub_builds.gd#L30) | Available buildings and level gates. Keep build IDs and prerequisites. |
| [camp.json](../data/camp.json) | [yard_builds](../systems/camp/yard_builds.gd#L22) | Yard layout and repairs. Preserve built IDs, anchors and clearance. |
| [chapters.json](../data/chapters.json) | [planet_files](../core/planet_files.gd#L77) | Verdance chapter list. Keep links to objective and goal IDs. |
| [codex.json](../data/codex.json) | [codex](../systems/codex.gd#L18) | Category text. Unlocks use compound keys such as `junk:metal`. |
| [cradle.json](../data/cradle.json) | [world_gen](../systems/world_gen.gd#L15) | World generation and carry-over. Keep seeds, type, modifiers and heirloom IDs. |
| [crew_pace.json](../data/crew_pace.json) | [sphere_crew](../robots/sphere/sphere_crew.gd#L308) | Late crew rates. Adjust the curve and check old high-cleanup worlds. |
| [currencies.json](../data/currencies.json) | [currencies](../core/currencies.gd#L23) | Names, units and conversions. Keep local mappings and legacy rates. |
| [decor.json](../data/decor.json) | [decor](../systems/decor.gd#L27) | Garden decorations. Keep item IDs and footprints for placed objects. |
| [designs.json](../data/designs.json) | [designs](../systems/designs.gd#L21) | Lumi designs. Keep worn and unlocked IDs and model variants. |
| [ducks.json](../data/ducks.json) | [duck_convoy](../story/duck_convoy.gd#L54) | Convoy timing and sightings. Keep IDs, order and waiting locations. |
| [eggs.json](../data/eggs.json) | [egg_props_late](../story/egg_props_late.gd#L15), [eggs](../story/eggs.gd#L40), [codex](../systems/codex.gd#L292) | Curiosities. Preserve IDs, prop kinds and placement filters. |
| [events.json](../data/events.json) | [collection](../systems/collection.gd#L14), [contracts](../systems/contracts.gd#L31), [events](../systems/events.gd#L47) | Events, trinkets, requests and liveries. Keep IDs and active targets. |
| [fabricator.json](../data/fabricator.json) | [bot_fabricator](../robots/fabricator/bot_fabricator.gd#L58) | Robot orders, capacity and shuttles. Check paid, unfilled orders. |
| [fauna.json](../data/fauna.json) | [fauna_rules](../fauna/fauna_rules.gd#L40) | Shared species and spawn settings. Keep species and region keys. |
| [first_files.json](../data/first_files.json) | [FirstPicture](../autoload/FirstPicture.gd#L176) | First-run warm-up list. [Rebuild the list](../tools/first_start/files.gd#L11) from resources that ship. |
| [frontiers.json](../data/frontiers.json) | [frontiers](../planet/frontiers.gd#L17) | Old district rules. Today’s [plant weights](../planet/frontiers.gd#L433) still use biome data. |
| [glim.json](../data/glim.json) | [glim](../systems/glim/glim.gd#L33) | Juno upgrades and looks. Preserve track tiers, hats and shell IDs. |
| [goals.json](../data/goals.json) | [chapters](../story/chapters.gd#L44), [goals](../story/goals.gd#L44) | Verdance uses this goal list. A planet with a `goals` array in `route.json` replaces the list. Keep completed IDs, stat names and gates. |
| [hex_levels.json](../data/hex_levels.json) | [hex_levels](../plants/hex_levels.gd#L36) | Growth thresholds and pay. Keep numeric levels and reward order. |
| [homecoming.json](../data/homecoming.json) | [homecoming_worlds](../story/finish/homecoming_worlds.gd#L22) | Ending views. Keep planet keys and allow time for the lines. |
| [homeward.json](../data/homeward.json) | [planet_files](../core/planet_files.gd#L60) | Campaign sequence, travel and arrival. [Campaign positions](../systems/homeward.gd#L42) follow this list. Keep its order and old gates. |
| [hub.json](../data/hub.json) | [hub](../automation/hub.gd#L22), [recycler](../automation/recycler.gd#L108), [hub_plan](../planet/sites/hub_plan.gd#L370) | Base levels, buildings and trade. Check previous levels and affordability. |
| [intro_shots.json](../data/intro_shots.json) | [intro](../story/intro.gd#L463) | Opening film. Preserve shot and cue keys and subtitle room. |
| [journey.json](../data/journey.json) | [journey_ground](../planet/orbit/journey_ground.gd#L20) | Verdance ground layout. Keep shoreline versions and seeded landmarks. |
| [junk.json](../data/junk.json) | [Economy](../autoload/Economy.gd#L43), [pace](../core/pace.gd#L84) | Materials, value and biome mix. Preserve type IDs, indices and seeded draws. |
| [junk_looks.json](../data/junk_looks.json) | [junk_looks](../planet/junk_looks.gd#L83) | Colour and finish. Keep model and material keys. |
| [landmarks.json](../data/landmarks.json) | [hub_landmarks](../planet/sites/hub_landmarks.gd#L47) | Base models. Keep kind IDs, interaction points and moving nodes. |
| [late_works.json](../data/late_works.json) | [late_works](../systems/late/late_works.gd#L48) | Large builds. Keep work IDs, purchased stage order and sites. |
| [life.json](../data/life.json) | [life_cfg](../core/life_cfg.gd#L20) | Greenery and town stages. Keep section and model keys. |
| [look_back.json](../data/look_back.json) | [look_back](../story/finish/look_back.gd#L115) | Restoration summary. Keep stat keys and readable holds. |
| [lumi_dances.json](../data/lumi_dances.json) | [lumi_dance](../player/lumi_dance.gd#L56) | Idle dances. Keep song IDs and style names. |
| [lumi_level.json](../data/lumi_level.json) | [lumi_level](../systems/lumi_level.gd#L40) | XP and rewards. Check partial XP, prior levels and the cap. |
| [machine_art.json](../data/machine_art.json) | [machine_art](../systems/camp/machine_art.gd#L29) | Machine signs and colours. Keep the model and label keys. |
| [machine_moods.json](../data/machine_moods.json) | [machine_moods](../story/machine_moods.gd#L48) | Machine reactions. Tune intervals without reusing first-time triggers. |
| [museum.json](../data/museum.json) | [museum](../systems/museum.gd#L55) | Halls and exhibits. Keep case IDs, find links and earned completions. |
| [nothing.tres](../data/nothing.tres) | [FirstPicture](../autoload/FirstPicture.gd#L206) | Empty Resource used to service threaded loading. Keep the file and type. |
| [objectives.json](../data/objectives.json) | [chapters](../story/chapters.gd#L36), [intro](../story/intro.gd#L436), [objectives](../story/objectives.gd#L65) | Opening tasks. [Old saves can use step numbers](../story/objectives.gd#L116). Preserve IDs, sites and order. |
| [odd_finds.json](../data/odd_finds.json) | [odd_finds](../story/odd_finds.gd#L61) | Verdance curios and bales. Later finds inherit missing timing fields. |
| [orbit_preload.json](../data/orbit_preload.json) | [orbit_preload](../planet/orbit_preload.gd#L106) | Globe warm-up models. Keep valid model and texture references. |
| [outposts.json](../data/outposts.json) | [outposts](../automation/outposts.gd#L27) | Seeded repair sites. Keep ordering, ground and repaired indices. |
| [parts.json](../data/parts.json) | [Economy](../autoload/Economy.gd#L60), [hex_salvage](../systems/hex_salvage.gd#L12) | Salvage and payouts. Preserve rarity keys and old item conversions. |
| [patch.json](../data/patch.json) | [Economy](../autoload/Economy.gd#L55), [pace](../core/pace.gd#L343), [jump_reach (dev)](../planet/sites/jump_reach.gd#L69), [input_feel](../planet/sphere/input_feel.gd#L23), [boost_charge](../player/boost_charge.gd#L22), [patch](../player/patch.gd#L150), [sled_call](../player/sled_call.gd#L26) | Lumi movement, tools and stats. Keep stat keys and old-save grants. |
| [planet.json](../data/planet.json) | [Economy](../autoload/Economy.gd#L59) | Legacy constants. The globe replaces the name. Old slice dimensions do not size it. |
| [planet_looks.json](../data/planet_looks.json) | [planet_look](../core/planet_look.gd#L36) | Later-world palettes and junk defaults. Planet-specific look keys win. |
| [planet_news.json](../data/planet_news.json) | [planet_news](../story/planet_news.gd#L28) | WREN reports. Keep the source planet and recorded news IDs. |
| [planet_words.json](../data/planet_words.json) | [planet_words](../core/planet_words.gd#L18) | Regional wording. The original English sentence is also a lookup key. |
| [planets.json](../data/planets.json) | [planet_files](../core/planet_files.gd#L52) | Planet registry and defaults. Keep planet, hub and site IDs. Leave testworld dev-only. |
| [plants.json](../data/plants.json) | [act_sprout](../planet/sites/wake/act_sprout.gd#L79), [auto_grow](../plants/auto_grow.gd#L28), [garden](../plants/garden.gd#L80), [seed_finds (inactive)](../plants/seed_finds.gd#L16), [patch](../player/patch.gd#L982), [codex](../systems/codex.gd#L57) | Species and automatic growth. Keep slot and species order. [Automatic growth skips seed finds](../scenes/slice_orbit.gd#L962). |
| [preload_models.json](../data/preload_models.json) | [test_astra_data_names](../tests/test_astra_data_names.gd#L389) | Test only. The old district loader is gone. Use orbit_preload for the globe. |
| [race_lines.json](../data/race_lines.json) | [race_lines](../planet/races/race_lines.gd#L7) | Race dialogue. Match race IDs and speaker tokens. |
| [races.json](../data/races.json) | [races](../planet/races/races.gd#L85) | Race rules and guide. Preserve IDs, rides, wins and recorded times. |
| [radio.json](../data/radio.json) | [radio](../systems/extras/radio.gd#L47) | Radio playlist. Keep unlocked track IDs and the selected song. |
| [rain_sound.json](../data/rain_sound.json) | [rain_bed](../audio/rain_bed.gd#L38) | Rain mix. Keep effects and layer names. |
| [research.json](../data/research.json) | [research](../systems/research.gd#L38) | Technology and cost. Preserve active, queued and completed IDs and dependencies. |
| [road_folk.json](../data/road_folk.json) | [road_folk](../planet/sites/road_folk.gd#L41) | Verdance roadside encounters. Keep character IDs and route geometry. |
| [robot_character.json](../data/robot_character.json) | [bot_character_book](../robots/sphere/bot_character_book.gd#L31) | Crew traits and idle actions. Preserve model, trait and pose names. |
| [robot_parts.json](../data/robot_parts.json) | [robot_builder](../systems/robot_builder.gd#L44) | Locker items. Keep part IDs and compatible slots for saved outfits. |
| [robots.json](../data/robots.json) | [Economy](../autoload/Economy.gd#L61) | Robot types, tiers and prices. Preserve type IDs and tier numbers. |
| [rockets.json](../data/rockets.json) | [rocket_tiers](../automation/rocket_tiers.gd#L18) | Rocket tiers. Keep capacity sufficient for bases already reached. |
| [scrap_beetles.json](../data/scrap_beetles.json) | [scrap_beetles](../planet/sites/scrap_beetles.gd#L80) | Encounters and rewards. The cell ID tells the game which rewards it already paid. |
| [shader_preheat.json](../data/shader_preheat.json) | [shader_preheat](../systems/shader_preheat.gd#L238) | Pipeline warm-up. Rebuild with matching shaders, layouts and materials. |
| [shards.json](../data/shards.json) | [shards](../story/shards.gd#L14), [codex](../systems/codex.gd#L63), [museum](../systems/museum.gd#L212) | Memory documents. Keep found IDs and placement order. |
| [ship_style.json](../data/ship_style.json) | [ship_style](../systems/ship_style.gd#L20) | Rocket paint, trim and glow. Keep equipped options. |
| [signal_tower.json](../data/signal_tower.json) | [signal_tower](../story/signal_tower.gd#L24) | WREN signal and tower tiers. Preserve numeric tiers and old-save rules. |
| [solar_system.json](../data/solar_system.json) | [env](../planet/planets/anvil/env.gd#L311), [solar_system](../systems/solar_system.gd#L24), [planet_globe](../ui/planet_globe.gd#L305), [telescope_view](../ui/telescope_view.gd#L134) | Orbit and sky lighting. Keep body IDs and clock scales consistent. |
| [songs.json](../data/songs.json) | [tunes](../systems/tunes.gd#L40) | Disc library. Keep track IDs, unlock sources, saved spots and audio paths. |
| [sound.json](../data/sound.json) | [sound_cfg](../core/sound_cfg.gd#L16) | Mix and ambience. Keep bus, tag, theme and planet keys. |
| [sound_files.json](../data/sound_files.json) | [Audio](../autoload/Audio.gd#L102) | [Recorded effects](../tools/build_sounds.py#L484). Keep cue names, take paths and loop tags. |
| [start_area.json](../data/start_area.json) | [start_area](../planet/sites/start_area.gd#L18) | Starting yard and repair thresholds. Check previously cleared cells. |
| [stations.json](../data/stations.json) | [auto_baler](../automation/auto_baler.gd#L46), [recycler](../automation/recycler.gd#L98), [stations](../automation/stations.gd#L41), [upgrade_card](../ui/upgrade_card.gd#L164) | Baler, recycler and belt. Keep station keys, levels and pending material. |
| [steam.json](../data/steam.json) | [steam_service](../steam/steam_service.gd#L43) | Stat bindings. Match saved stat keys to published names. |
| [story_arc.json](../data/story_arc.json) | [planet_files](../core/planet_files.gd#L69) | Campaign requirements. Keep planet, drive and technology references. |
| [story_reasons.json](../data/story_reasons.json) | [hub_plan](../planet/sites/hub_plan.gd#L75), [objectives](../story/objectives.gd#L1350), [homeward_director](../systems/homeward_director.gd#L1155) | Goal and departure text. Preserve keys and placeholders. |
| [street_wakes.json](../data/street_wakes.json) | [street_wakes](../planet/bellford/street_wakes.gd#L44) | Bellford moments. Keep played IDs and saved positions. |
| [style_parts.json](../data/style_parts.json) | [lumi_style](../systems/lumi_style.gd#L50) | Lumi editor. Preserve slots, options, swatches and preset references. |
| [telescope.json](../data/telescope.json) | [remote_progress](../systems/remote_progress.gd#L50) | Telescope and crew work on other worlds. Keep accrued play-time units. |
| [town_clock.json](../data/town_clock.json) | [town_clock](../story/town_clock.gd#L72) | Bellford clock. Preserve figures, sites and collected progress. |
| [town_evenings.json](../data/town_evenings.json) | [town_evenings](../story/town_evenings.gd#L64) | Celebrations by site. Preserve saved sites, due stages and choices. |
| [trash_bin.json](../data/trash_bin.json) | [trash_bin](../automation/trash_bin.gd#L37) | Bin levels. Retain level numbers, capacity and upgrades. |
| [trash_piles.json](../data/trash_piles.json) | [trash_piles](../planet/orbit/trash_piles.gd#L62) | Pile geometry and contents. Check saved clearances, draws and reach. |
| [treasures.json](../data/treasures.json) | [treasures](../story/treasures.gd#L40) | Keepsakes. Keep IDs and [saved spots](../story/treasures.gd#L245), including discs. Check existing Museum awards. |
| [upgrades.json](../data/upgrades.json) | [Economy](../autoload/Economy.gd#L52) | Tool prices and effects. Keep upgrade IDs, stat names and saved levels. |
| [verdance_favours.json](../data/verdance_favours.json) | [rules](../planet/planets/verdance/favours/rules.gd#L17), [favour_index](../systems/favour_index.gd#L73), [asides](../story/asides.gd#L320), [favour_guide](../ui/favour_guide.gd#L67) | Local tasks. Preserve hub and step keys and prerequisite links. |
| [visions.json](../data/visions.json) | [vision_tvs](../story/vision_tvs.gd#L43) | Old TVs. Keep found IDs, scene names and placed sets. |
| [workbench.json](../data/workbench.json) | [bench_tiers](../ui/bench_tiers.gd#L20), [upgrades_screen](../ui/upgrades_screen.gd#L57) | Tab order and tier groups. Keep action keys, unlock paths and upgrade IDs. |
| [world_looks.json](../data/world_looks.json) | [world_look](../systems/world_look.gd#L20) | World types and modifiers. Keep saved type and modifier keys. |
| [wren_lines.json](../data/wren_lines.json) | [wren](../story/wren.gd#L42) | Radio cues. Keep trigger names and formatting tokens. |
| [yard_games.json](../data/yard_games.json) | [yard_games](../planet/games/yard_games.gd#L80) | Yard challenges. Preserve game IDs, target layouts, best scores and wins. |

## Planet files in `data/planets/`

The letters link to individual files in **V** `data/planets/verdance/`, **O** `data/planets/ochre/`, **T** `data/planets/tidewell/`, **R** `data/planets/rime/`, **A** `data/planets/anvil/`.

[PlanetFiles](../core/planet_files.gd#L44) returns an empty dictionary for a missing file. For planet, campaign and story overrides, [nested keys merge](../core/planet_cfg.gd#L82) and lists replace whole lists. Each other loader decides how to use its local file.

| File | Planets | Reader | Purpose and editing advice |
| --- | --- | --- | --- |
| `base_lines.json` | [O](../data/planets/ochre/base_lines.json) [T](../data/planets/tidewell/base_lines.json) [R](../data/planets/rime/base_lines.json) [A](../data/planets/anvil/base_lines.json) | [base_lines](../systems/glim/base_lines.gd#L11) | Juno’s local lines. Keep site numbers and cue names. |
| `chapters.json` | [O](../data/planets/ochre/chapters.json) [T](../data/planets/tidewell/chapters.json) [R](../data/planets/rime/chapters.json) [A](../data/planets/anvil/chapters.json) | [planet_files](../core/planet_files.gd#L79) | Replaces the entire chapter list for this planet. Preserve step and goal links. |
| `evenings.json` | [O](../data/planets/ochre/evenings.json) [T](../data/planets/tidewell/evenings.json) [R](../data/planets/rime/evenings.json) [A](../data/planets/anvil/evenings.json) | [town_evenings](../story/town_evenings.gd#L67) | Local towns replace the shared list. Keep site keys, stage triggers and saved choices. |
| `fauna.json` | [O](../data/planets/ochre/fauna.json) [T](../data/planets/tidewell/fauna.json) [R](../data/planets/rime/fauna.json) [A](../data/planets/anvil/fauna.json) | [fauna_rules](../fauna/fauna_rules.gd#L58) | Species and regions. Preserve Codex and photo subject IDs. |
| `finds.json` | [R](../data/planets/rime/finds.json) | [treasures](../story/treasures.gd#L72), [crew_finds](../story/crew_finds.gd#L79) | Crew discoveries. Keep item IDs, waiting finds and set membership. |
| `finish.json` | [R](../data/planets/rime/finish.json) | [rime_finish](../planet/planets/rime/rime_finish.gd#L148) | Lake and ending. Preserve opened water and timing. |
| `finish_shots.json` | [O](../data/planets/ochre/finish_shots.json) | [ochre_finish](../story/finish/ochre_finish.gd#L64) | Ending shots. Keep shot keys and dialogue timing. |
| `homeward.json` | [O](../data/planets/ochre/homeward.json) [T](../data/planets/tidewell/homeward.json) [R](../data/planets/rime/homeward.json) [A](../data/planets/anvil/homeward.json) | [planet_files](../core/planet_files.gd#L63) | Overrides the matching campaign entry by ID. Preserve travel requirements. |
| `leads.json` | [O](../data/planets/ochre/leads.json) [T](../data/planets/tidewell/leads.json) [R](../data/planets/rime/leads.json) [A](../data/planets/anvil/leads.json) | [asides](../story/asides.gd#L205) | Optional invitations. Keep the route steps and sites where a player can act. |
| `life.json` | [A](../data/planets/anvil/life.json) | [life_cfg](../core/life_cfg.gd#L41) | Overlays shared greenery and town settings by section. Keep model keys. |
| `marks.json` | [V](../data/planets/verdance/marks.json) [O](../data/planets/ochre/marks.json) [T](../data/planets/tidewell/marks.json) [R](../data/planets/rime/marks.json) [A](../data/planets/anvil/marks.json) | [clean_marks](../systems/marks/clean_marks.gd#L83), [marks_early_props](../planet/planets/ochre/marks/marks_early_props.gd#L27) | Cleanup milestones. Preserve IDs, order, owned marks and thresholds. |
| `museum.json` | [T](../data/planets/tidewell/museum.json) | [museum](../systems/museum.gd#L64) | Raises Tidewell’s floor. Exhibits append to the shared list when supplied. |
| `odd_finds.json` | [O](../data/planets/ochre/odd_finds.json) | [odd_finds](../story/odd_finds.gd#L62) | Local curios with shared timing defaults. Preserve find IDs and placement. |
| `planet.json` | [O](../data/planets/ochre/planet.json) [T](../data/planets/tidewell/planet.json) [R](../data/planets/rime/planet.json) [A](../data/planets/anvil/planet.json) | [planet_files](../core/planet_files.gd#L53) | Overrides the matching entry in `planets.json`. Keep site order and geography. [Map renamed jobs](../autoload/SaveManager.gd#L1558) so partial work counts. |
| `preload.json` | [V](../data/planets/verdance/preload.json) [O](../data/planets/ochre/preload.json) [T](../data/planets/tidewell/preload.json) [R](../data/planets/rime/preload.json) [A](../data/planets/anvil/preload.json) | [planet_hooks](../core/planet_hooks.gd#L82), [orbit_preload](../planet/orbit_preload.gd#L99), [shader_preheat](../systems/shader_preheat.gd#L260) | Scripts, models and shaders. Match shipped paths and material layouts. |
| `road_folk.json` | [O](../data/planets/ochre/road_folk.json) [T](../data/planets/tidewell/road_folk.json) [R](../data/planets/rime/road_folk.json) [A](../data/planets/anvil/road_folk.json) | [road_folk_lifts](../planet/sites/road_folk_lifts.gd#L66) | Passengers. Keep encounter IDs and reachable stops. |
| `robots_character.json` | [O](../data/planets/ochre/robots_character.json) [T](../data/planets/tidewell/robots_character.json) [R](../data/planets/rime/robots_character.json) [A](../data/planets/anvil/robots_character.json) | [bot_character_book](../robots/sphere/bot_character_book.gd#L36) | Under `common` or `models.<id>`, `habits` appends to the shared list unless `"replace": true` sits alongside it. Keep model names and action keys. |
| `route.json` | [O](../data/planets/ochre/route.json) [T](../data/planets/tidewell/route.json) [R](../data/planets/rime/route.json) [A](../data/planets/anvil/route.json) | [planet_steps](../story/planet_steps.gd#L259), [ochre_lamp_line](../planet/planets/ochre/ochre_lamp_line.gd#L213) | Hub markers expand to steps. A local `goals` array [replaces the entire goal list](../story/planet_steps.gd#L223). Keep IDs, order and sites. |
| `story.json` | [O](../data/planets/ochre/story.json) [T](../data/planets/tidewell/story.json) [R](../data/planets/rime/story.json) [A](../data/planets/anvil/story.json) | [planet_files](../core/planet_files.gd#L71), [planet_steps](../story/planet_steps.gd#L236), [glim_guide](../systems/glim/glim_guide.gd#L807) | Overrides `story_arc.json`. Preserve step IDs and named scene cues. |
| `treasures.json` | [O](../data/planets/ochre/treasures.json) [T](../data/planets/tidewell/treasures.json) [R](../data/planets/rime/treasures.json) [A](../data/planets/anvil/treasures.json) | [treasures](../story/treasures.gd#L64) | Extra keepsakes. Keep item IDs, reveal conditions and old spots. |
| `visions.json` | [O](../data/planets/ochre/visions.json) [T](../data/planets/tidewell/visions.json) [R](../data/planets/rime/visions.json) [A](../data/planets/anvil/visions.json) | [vision_tvs](../story/vision_tvs.gd#L48) | Local TV sets. Preserve scene keys, slots and saved positions. |

Other `story.json` readers use individual lines in Ochre ([ochre_lamp_switch](../planet/planets/ochre/ochre_lamp_switch.gd#L143), [ochre_last_haul](../planet/planets/ochre/ochre_last_haul.gd#L596)) and Rime ([hall](../planet/planets/rime/tales/hall.gd#L885), [lake](../planet/planets/rime/tales/lake.gd#L1144), [long_night](../planet/planets/rime/tales/long_night.gd#L537), [tracks](../planet/planets/rime/tales/tracks.gd#L566)). The development [planet check](../planet/sites/planet_smoke.gd#L200) also reads `route.json`.

**Rime's own job file.** [pulse_walk.json](../data/planets/rime/pulse_walk.json) supplies the prompts and the five ordered checks to [pulse_walk](../planet/planets/rime/jobs/pulse_walk.gd). Keep the checks in job order. The `pulse_walk` job saves round progress separately from repairs.

### `data/planets/anvil/fun/`

[AnvilFun](../planet/planets/anvil/fun/anvil_fun.gd#L56) opens each part’s file by name. Keep the names used under `flags.anvil_fun` and existing site and spot keys. [Five parts](../planet/planets/anvil/fun/anvil_fun.gd#L16) run only in development with `--fun-play=NAME` or in previews and tests.

| File | Reader | Use | Purpose and editing advice |
| --- | --- | --- | --- |
| [awards.json](../data/planets/anvil/fun/awards.json) | [awards](../planet/planets/anvil/fun/awards.gd#L28) | Live | Robot of the shift. Keep reason keys and winning records. |
| [bowling.json](../data/planets/anvil/fun/bowling.json) | [bowling](../planet/planets/anvil/fun/bowling.gd#L34) | Live | Lanes. Keep site numbers, scores and one-time prizes. |
| [clock.json](../data/planets/anvil/fun/clock.json) | [clock](../planet/planets/anvil/fun/clock.gd#L33) | Live | Punch card. Preserve base stamps and surprise order. |
| [counter.json](../data/planets/anvil/fun/counter.json) | [counter](../planet/planets/anvil/fun/counter.gd#L151) | Live | Counting robot. Keep tally sheets in reading order. |
| [machines_a.json](../data/planets/anvil/fun/machines_a.json) | [machines_a](../planet/planets/anvil/fun/machines_a.gd#L40) | Live | Machines. Keep site and rig node names, act order and first gifts. |
| [machines_b.json](../data/planets/anvil/fun/machines_b.json) | [machines_b](../planet/planets/anvil/fun/machines_b.gd#L24) | Live | Machines. Keep site IDs, action order and first-use rewards. |
| [events.json](../data/planets/anvil/fun/events.json) | [events](../planet/planets/anvil/fun/events.gd#L81) | Dev only | Keep event IDs, script names and resumable scene state. |
| [finds.json](../data/planets/anvil/fun/finds.json) | [finds](../planet/planets/anvil/fun/finds.gd#L40) | Dev only | Keep lost property IDs, sites and rack positions. |
| [gardens.json](../data/planets/anvil/fun/gardens.json) | [gardens](../planet/planets/anvil/fun/gardens.gd#L31) | Dev only | Keep garden numbers, sites and task order. |
| [life.json](../data/planets/anvil/fun/life.json) | [life](../planet/planets/anvil/fun/life.gd#L41) | Dev only | Keep action keys and visit sequences. |
| [spotless.json](../data/planets/anvil/fun/spotless.json) | [spotless](../planet/planets/anvil/fun/spotless.gd#L35) | Dev only | Keep base IDs and the one-time closing ceremony. |

## Other folders

| Folder | Files | Reader | Purpose and editing advice |
| --- | --- | --- | --- |
| `data/globe_skies/` | [anvil.json](../data/globe_skies/anvil.json), [ochre.json](../data/globe_skies/ochre.json), [rime.json](../data/globe_skies/rime.json), [tidewell.json](../data/globe_skies/tidewell.json), [verdance.json](../data/globe_skies/verdance.json) | [sky_director](../planet/sky_director.gd#L766) | Sky colours by planet. Preserve shader parameter names and types. |
| `data/parcels/` | [anvil_ice.json](../data/parcels/anvil_ice.json), [ochre_trees.json](../data/parcels/ochre_trees.json), [rime_moss.json](../data/parcels/rime_moss.json), [tidewell_lens.json](../data/parcels/tidewell_lens.json) | [world_parcels](../story/world_parcels.gd#L68) | Deliveries. Match [the ID list](../story/world_parcels.gd#L21), file names and work scripts. Campaign progress is keyed by parcel ID. |
| `data/race_courses/` | [anvil.json](../data/race_courses/anvil.json), [ochre.json](../data/race_courses/ochre.json), [rime.json](../data/race_courses/rime.json), [tidewell.json](../data/race_courses/tidewell.json), [verdance.json](../data/race_courses/verdance.json) | [races](../planet/races/races.gd#L105) | Placed routes. Only matching globe seeds and race IDs load. Preserve geometry for comparable records. |
| `data/sounds/` | [an_light.json](../data/sounds/an_light.json), [an_train.json](../data/sounds/an_train.json), [core.json](../data/sounds/core.json), [ending.json](../data/sounds/ending.json), [tv.json](../data/sounds/tv.json), [tw_lost.json](../data/sounds/tw_lost.json), [tw_more.json](../data/sounds/tw_more.json), [ui.json](../data/sounds/ui.json), [weather.json](../data/sounds/weather.json) | [area_sounds](../audio/area_sounds.gd#L21) | [Generated files](../tools/build_area_sounds.py#L116) contribute effects. Keep loop names, paths and gain settings consistent. Duplicate cue names overwrite earlier entries. |
| `data/wakes/` | [_kinds.json](../data/wakes/_kinds.json), [anvil.json](../data/wakes/anvil.json), [ochre.json](../data/wakes/ochre.json), [rime.json](../data/wakes/rime.json), [tidewell.json](../data/wakes/tidewell.json) | [wake_moment](../planet/sites/wake/wake_moment.gd#L94) | Base openings. A site ID overrides its landmark kind in `_kinds.json`. Keep IDs and the order of acts. Verdance uses `street_wakes.json`. |
| `data/weather/` | [anvil.json](../data/weather/anvil.json), [ochre.json](../data/weather/ochre.json), [rime.json](../data/weather/rime.json), [tidewell.json](../data/weather/tidewell.json), [verdance.json](../data/weather/verdance.json) | [planet_weather](../planet/weather/planet_weather.gd#L70) | Weather by planet. Preserve layer keys and spell IDs so a saved spell can resume. |

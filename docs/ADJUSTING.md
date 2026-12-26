# Adjusting the game

Where to change things without reading the code. One section per area. New here? Begin with the three small changes.

## Three small changes to start with

Nearly every number is in a text file under `data/`. Open it in any text editor, change the value, save, and start the game again. `_doc` keys
explain the file; the game ignores them. Keep the commas and quotes as they are. New prices and speeds also hold in old saves.

### A price

1. Find the thing: a **robot** in `data/robots.json` (`cost` in Cubes, `parts`), a **workbench upgrade** in `data/upgrades.json` (`base_cost`,
   `growth` per level, sometimes `first_cost` for level 1 alone), a **yard machine** in `data/camp.json` (`builds.<id>.cost`), the **Bot Bay, Research
   Desk and Request Board** in `data/workbench.json` (`tiers[].cost`), a **base level** in `data/hub.json` (`levels[].cost`), a **rocket** in
   `data/rockets.json` (the first one: `builds.shuttle` in `data/camp.json`), the **Bot Fabricator** in `data/fabricator.json`,
   the **workbench, Bot Bay, Locker and Sled Post of a far base** in `data/planets.json` (`_default.hub_defaults.yard`). Later planets may replace a value in `data/planets/<id>/`.
2. Change the number. Example: the Haul Bug from 400 to 420 Cubes is `"cost": 420` in the entry with `"id": "haulbug"`.
3. Run `test_v6pace`, `test_opening_pace` and `test_crew_v6` (command below).

The price on screen can be higher: each further robot of a kind costs 1.35 times as many Cubes and 1.2 times as many Parts (`cost_growth`, `parts_growth`).

### A robot

1. In `data/robots.json`, find its entry in `types` by `id`. `stats` are the values of a new Mk I: `speed` in metres a second, `scoop_rate` how
   fast it picks up, `capacity` how much trash it holds, `carry` how many bales a Haul Bug takes, `work_rate` how fast the others
   do their job (the Parts Finder searches with it; its `speed` is only how fast it drives).
2. Change one. Example: Scoopie from 1.6 to 1.7 m/s is `"speed": 1.7`. `upgrades` below it are what the player can buy for it, `tiers` at the
   end of the file is what Mk II, III and IV multiply (1.5, 2.4, 4).
3. Run `test_crew_v6`, `test_robot_levels` and `test_bot_fabricator`.

On screen no robot rolls faster than 3.4 m/s and no Haul Bug faster than 6 (`CALM_TOP_OTHER` and `CALM_TOP` in `robots/sphere/sphere_robot_kinds.gd`); a faster hauler
carries more instead. A whole **new kind** of robot needs a body and code as well: [ROBOTS_LATER_PLANETS.md](ROBOTS_LATER_PLANETS.md), "Rules in code".

### A goal

1. Verdance: `goals` in `data/goals.json`. Another planet: `goals` in `data/planets/<id>/route.json`. The card asks for them in this order.
   (On Verdance, from the fourth base on, it leaves out small goals that are still open until free play: `Goals.verdance_card_index`.)
2. Add a line where it belongs. Example, after `pet_cat`:
   `{"id": "pet_cats_5", "text": "Pet 5 stray cats", "type": "stat", "key": "cats_petted", "target": 5, "reward": {"cubes": 400}},`
   - `id`: new, and never used before. Saves remember finished goals by it, so never rename one either. On another planet begin it like its
     neighbours (`rime_`, `anvil_g_`).
   - `type` and `key`: what is counted. The easiest is a `type` and `key` another goal already uses. The types that work are `TYPES` at the top of
     `tools/goal_audit.gd`; `_doc` in `data/goals.json` explains them, but also names a few that are gone (`zone`, `bases_l5`, `frontier_...`).
     `planet_pct` counts how clean the planet is, as a share: 30% is `0.30`.
     A new `stat` on Verdance also needs a line in `SOURCES` in the same file that says what raises it.
   - `target`: must be reachable. A robot goal at most 11, the room for one crew at base level 5.
   - `reward`: `cubes`, `parts` or both. On another planet, `cubes` below 0.001% of all earned there so far are small change: the card passes such a
     goal over (it still pays when reached), unless it has a `trail` or is a `planet_pct` goal (`Goals.SMALL_CHANGE`).
3. Give it a reason, the small line under it, 80 letters at most. Verdance: `goal_reasons` in `data/story_reasons.json`, by the goal's id (`by_id`) or by what it
   counts (`by_kind`, for example `"stat:cats_petted"`). If that kind has a line already, as here, you are done. Another planet: a `"why"` in the goal itself
   (without one the card shows a general line; a `desc` on a goal is not shown).
4. Another planet: its test asks for a little more, so copy the goal beside it. Tidewell: also `short` (32 letters at most), `desc` and
   `lines` (what WREN says). Ochre: no two goals with the same reason. Rime: a `planet_pct` goal lies above the share that opens the next planet.
   Anvil: each goal asks for more than the one of the same `type` and `key` before it. With `pay_least` the goal pays at most a tenth of
   all that was earned there, or that number if it is higher.
5. Run `test_goal_audit`, `test_story_reasons`, `test_missions` and `test_l10n`. The first two only know Verdance's goals; for another planet run its own
   `test_ochre_route`, `test_tidewell_story`, `test_rime_data` or `test_anvil_story`. New text also has to be translated: [LOCALIZATION.md](LOCALIZATION.md).

### Check it

One test file: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_goal_audit.gd -gexit`. If a test fails because it holds the
old number on purpose, change it there in the same commit. A price or goal that moves the first hours: see [PACING.md](PACING.md), "After changing a price or a step".

## The Museum

Every planet has a Museum of its own at its home base. It shows what was found on that planet, and it can be
built once Lumi has reached a planet after it. The last planet's Museum shows every find of every planet, with
an empty place for each one still missing. Nothing in the game mentions a Museum before it can be built.

| To change | Edit |
|---|---|
| One planet's Museum | Its entry in `data/museum.json` `planets`, or `data/planets/<id>/museum.json`, which goes on top of it. Both take the keys below |
| Where it stands | `pos` ([x, z] in metres from the middle of the home base, the middle of its door) and `yaw_deg` (0 faces +z). The base must keep `Museum.ground("<id>")` free at every level |
| Uneven or wet ground | `raise`: how many metres the floor stands over it, on a stone terrace with a ramp |
| What it costs | `cost` (Cubes and Parts only; the planet's own money) |
| Which find stands where | `rows`: the plinths from the door to the back wall. Rows of up to 4 make a small hall, up to 8 a wide one. A find no row names joins the last one |
| A new collectible | An entry in `exhibits` (see the kinds in `systems/museum.gd` `progress`), with its `planet`. In a planet's own `museum.json` the planet is filled in. A new keepsake in `data/treasures.json`, curiosity, trinket or CD gets its place by itself; a trinket also needs a small model in `systems/museum_small.gd` `SHAPES` |
| The building | `systems/museum_hall.gd` |
| When it unlocks | `systems/museum.gd` `unlocked` |
| When WREN mentions it, how long the goal card offers it | `systems/museum_guide.gd` |

Curiosities that turn up on every planet count as Verdance's; one that lies on a single planet gets a plinth
there as `egg_<id>`. Trinkets belong to no planet and only stand in the last one.

Pictures without loading a planet: `tools/museum_preview.tscn` with `--museum-planet=<id>` (its header has the
command). The whole way to a built hall: `--fresh --orbit --no-intro --open-planets --walk-museum --museum-guide
--save-dir=walk_museum --orbit-planet=<id>`; it also checks that nothing of the base stands in the hall.

## Old TVs and their visions

| To change | Where |
|---|---|
| Which bases have a TV, how far from the pad, which vision it shows | `slots` in `data/planets/<id>/visions.json` (Verdance: `data/visions.json`, which also explains every key) |
| Ground near a base where no TV may stand | `free` in that slot: boxes `[x, z, x, z]` in metres, in the base's own frame. A TV already placed in a save stays where it is |
| A vision's name, text and WREN's line | `visions` in the same file |
| What is seen and heard | `story/visions/<scene>.gd`, one file each: `make()`, `files()`, `BEDS`, `bed()`. Verdance's are in `story/vision_scenes.gd` |
| A new vision | An entry in `visions`, a slot for it, and its scene file. The Codex, the Museums and the counts follow |
| How it is watched | `story/vision_player.gd` |
| Recorded sounds | Names in `data/sound_files.json`: `tv_on`, `tv_hiss` (loops), `tv_slip`, `tv_off`, and `tv_bed_<scene>` (loops) for one vision's background. Without a file the made sound plays |

## Hubs: what each town is for (v6hubs)

Verdance's hubs are in `data/planets.json`, under `verdance`. Every later planet has its own file,
`data/planets/<id>/planet.json`, with the same keys. What a planet leaves out comes from `_default` in `data/planets.json`.

| To change | Edit |
|---|---|
| How many hubs are the main path (the rest are extras) | `hub_defaults.main_path` |
| Hexes to clean at a far hub before its landmark can be woken | `hub_defaults.clean_hexes`, or that hub's own `chain` |
| First cleanup before building the crew | `hub_defaults.clean_before_crew`. Split the first cleanup at this many hexes, then finish the original total after the first robot. Omit to keep the full cleanup first. |
| Outposts to repair first | `hub_defaults.outposts`, or `{"do": "outposts", "count": N}` in a hub's `chain` |
| Work only one base has | `{"do": "job", "id": .., "count": N, "near": m, "far": m, ..}` in a hub's `chain`; Tidewell's are in `planet/planets/tidewell/island_jobs.gd` |
| When a woken hub rises to level 3, 4, 5 (share of its region clean) | `hub_defaults.level_at` |
| A hub's name, the picker's "why go" line, its arrival line | `hubs[].name`, `desc`, `hint` |
| The order of the hubs | `hubs[].order` (1 = the start hub) |
| Which landmark stands there and what it is called | `hubs[].landmark.kind` and `.name` |
| The rocket piece a hub gives | `hubs[].piece` (sets flags `rocket_piece_<id>` and the count `rocket_pieces`) |
| The gift at the wake | `hubs[].gift`: `cubes`, `parts`, `seeds`, `research` (a node, free), `design` (a Lumi look), `flag` |
| What a base does when it wakes, and the sentence for it | `data/wakes/<planet>.json` (docs/WAKES.md) |
| A stat boost while a hub is woken (not used on Verdance) | `hubs[].boosts`: `[{stat, mult, text}]` |
| The price of a wake and the sell multiplier per hub | `data/hub.json` `far_hub` (v6pace) |
| How many hubs a rocket tier can keep | `data/rockets.json` tiers' `hubs` (v6pace) |

Landmark kinds: `water_tower`, `crane`, `tower_crane`, `ferris_wheel`, `radio_mast`, `smokestack`, `old_bus`,
`windpump`, `lighthouse`. The `town` field picks the town's look
(`oldtown`, `downtown`, `suburb`, `industrial`) and is what the picker and the arrival title say; a
hub where the lake reaches into the town is always built (and named) as a harbour.

Code: `planet/sites/hub_plan.gd` (data and saved state), `planet/sites/hub_purpose.gd` (arrival,
steps, the wake, the field bench, HUD lines). The small card under
the compass gives one order at a time: while the goal card asks for something else it only names the base, until
Lumi has begun there (`goal_elsewhere()`, `begun()`; tests/test_base_card.gd). Check with
`godot --headless --path . -- --fresh --orbit --no-intro --rocket --orbit-hop=9 --hub-dev-chain=3 --hub-report=20 --quit-after=50`
(`--hub-wake=9,7` wakes hubs for free at start; `--hop-skip` skips the flight; `--hop-shots=PREFIX` saves pictures in a rendered run).
The rocket hop between hubs and the arrival are `hub_defaults.hop` in the same entry: `leg_s`, `leg_m`,
`cruise_alt_m`, `fade_s`, `skip_after_s`, the approach camera, the arrival title's `title_in_s` /
`title_hold_s` / `title_out_s` and `arrive_sting` (the music sting on a first arrival, "" for none).
The title's "why we came" line is the hub's `reason`, else `hub_fly_<order>` in
data/story_reasons.json (the same line as the goal card), else its `desc`.
After changing hubs, run the six-base walkthrough:
`godot --headless --path . -- --fresh --orbit --no-intro --hop-skip --hub-walkthrough` (PASS/FAIL, docs/archive/QA_VERDANCE.md).
A new planet gets the same by adding `hub_defaults` and `hubs` to its entry.

## Music and sound (v6sound)

**Add a song (no code).** Put the file (mp3, ogg or wav) in `audio/songs/`. That is all: the game
picks it up, names it after the file (`My New Song.mp3` shows as "My New Song"), owns it from the
start and plays it everywhere. To make it a song of one planet, put it in a folder named after
the planet instead: `audio/songs/ochre/My New Song.mp3`. Then run `python3 tools/check_songs.py`:
it lists every song, whether its file is there, the files that have no entry, and each planet's
playlist. A missing or damaged file never breaks anything; the song is skipped.

**Say more about a song.** Add an entry to `"songs"` in `data/songs.json`. The `id` is the file
name in lower case with `_` for spaces (`my_new_song`). Everything else is optional:

| To change | Write in the entry |
|---|---|
| The title, the in-game artist, the CD note | `"title"`, `"artist"` (an id from `"artists"`), `"desc"` |
| Which planets it plays on | `"planets": ["verdance", "rime"]` or `["all"]` |
| When it plays | `"moments"`: any of `title` (title screen), `intro`, `explore` (day), `night`, `restored` (the planet is mostly green), `base_restored`, `launch`, `ending` |
| How often | `"weight"`: 1 is normal, 2 twice as often, 0 never in the shuffle |
| Louder or quieter | `"volume_db"`: `-3` a bit quieter, `2` a bit louder |
| Owned at once, or a CD to find | `"unlock": "start"`, or `"unlock": "cd"` with `"found_on": "verdance"` |
| A file name that does not match the id | `"file": "Some Other Name.mp3"` |

A song with `launch`, `ending`, `base_restored` or `intro` plays at that moment whether or not
its CD was found. While no song is marked for a moment, the built-in score plays it as before.
What a file with no entry gets is `"defaults"` in the same file.

**The rules** are at the top of `data/songs.json`:

| To change | Edit |
|---|---|
| Quiet between songs (seconds, shortest and longest) | `gap_s` |
| Quiet after loading a save | `first_gap_s` |
| The first song: the CD under the next trash Lumi scoops at the start base after `after_s` seconds of play (given by itself after twice that) (before it only the landing radio plays, `radio_disc`; found = that song plays and the radio, J, opens) | `first_cd.song`, `first_cd.after_s`, `first_cd.planet` |
| How often the main theme is picked (0 to 1). It still never plays twice in a row | `main_share` |
| Which song is the main theme (first on the title screen) | `main_theme` |
| Level of all songs against the rest of the game | `song_db` |
| How green a planet must be for `restored` songs (0 to 1) | `restored_at` |
| How often story songs and other planets' songs turn up | `story_weight`, `other_planet_weight` |

**A planet's playlist.** A planet plays the songs of its group (`"group": "ochre"`), the songs
whose `"planets"` name it, the files in its folder, and any ids listed in
`"planets"."ochre"."songs"` in `data/songs.json`. That block can also repeat any rule from the
table above to change it on that planet only, e.g. `"rime": {"songs": [], "gap_s": [120, 240]}`.
A new planet: add a block with its id there (and a folder if you like).

**Volumes and the mix** are in `data/sound.json`:

| To change | Edit |
|---|---|
| Where the six sliders in Settings start for a new player (Master, Music, Sound effects, Reward sounds, Wind and animals, Interface) | `volumes` (0 to 1): `master`, `music`, `sfx`, `jingles`, `ambience`, `ui` |
| A fixed trim under a slider (Music, Songs, Ambience, SFX, Voices, Robots, UI, Jingles, Jukebox) | `bus_trim_db` |
| Which slider a sound follows (menu clicks: Interface; animal calls and wind: Wind and animals; fanfare, chime, ding, coin, sparkle, buy: Reward sounds; the rest: Sound effects) | `bus_of`; for every sound with a tag (`robot`, `menu`) `bus_of_tag` |
| How loud the score's stingers are (upgrade, level up, robot built, hex clean; they follow Reward sounds) | `sting_db` |
| The shortest time between two of the same stinger (buying upgrades fast no longer stacks them) | `sting_gap_s`: `"upgrade": 0.8` |
| One sound louder or quieter everywhere | `sound_db`: `"chime": -3` |
| A sound that repeats too fast: the shortest time between two plays, in seconds | `min_gap_s`: `"clink": 0.2` |
| The same, only where one thing plays it: `tag:sound`. Tags: `scoop` (pieces flying into Lumi), `lumi` (start/stop squeak), `sweep` (litter), `lights` (street lights coming on), `robot` (robots at work) | `min_gap_s`: `"robot:servo": 2.0`, `sound_db`: `"scoop:pop": -3` |
| Mute a sound in one place (e.g. the beep on every scooped piece) | `sound_db`: `"scoop:blip": -80` (delete the line to bring it back) |
| How far music and ambience dip while WREN speaks | `duck` |
| A planet's ambience (wind, water, animal calls) and how it changes from ruined to restored | `planets`.`<id>`.`ambience` |
| Which built-in score a planet uses when no song plays (a new planet can borrow one) | `planets`.`<id>`.`theme` |

**Check what plays.** Add `--sound-log` to any run, for example
`godot --headless --path . -- --fresh --orbit --no-intro --autoplay --time-scale=4 --sound-log --quit-after=1200`.
At the end it prints a `[snd]` table: every sound, its slider group, how often it played, its
level, the shortest time between two plays, how many came within 5 seconds of the last, and how
many sounded at once, and under each sound the script lines that played it most (`from patch.gd:519 x712`).
The full list is in `screenshots/sound_log.txt`, one line per play with its source.

**The 2026-11-11 pass** (22 game minutes of autoplay from a fresh start, sound plays per minute,
before -> after): the four layers on each scooped piece plus its beep 161 -> 56 (the beep 34 -> 0), the scoop clink
ladder 61 -> 33 (same-frame duplicates dropped), Lumi's start/stop squeak 19 -> 7, the litter-sweep
whoosh 17 -> 5, all sounds together 333 -> 152. Birds stayed under one call a minute, no WREN line
repeated, and the main theme played first with quiet gaps between songs. Robots (`robot:`) and
street lights (`lights:`) got gaps too; they only show up later in a run.

**Listen by numbers (v8snd).** Nobody can hear the game in the cloud box, so check sounds by measurement:
- `godot --headless --path . res://tools/dump_audio.tscn` writes every built-in sound (SFX, loops, score instruments, ambience beds, animal calls, the eggs' sounds) to `screenshots/audio_dump/`, then `python3 tools/check_audio.py` checks each one: clipping, DC, energy under 80 Hz and at 80-200 Hz (laptop speakers rattle on it), raw spikes per second (crackle), loop seams, and a steady 15-80 Hz chop on a bass-heavy sound (reads as a helicopter). Exit 1 on a failure; limits are at the top of the script.
- `--audio-capture[=dir]` on any run (headless works) records the real mix: `master.wav` plus one WAV per bus in `screenshots/audio_capture/`. Check it with `python3 tools/check_audio.py --wav screenshots/audio_capture/master.wav`. Add `--life-sound` to a headless run, or the life bed (the dirty-ground wind) stays off.
- `python3 tools/check_audio.py --sound-log screenshots/sound_log_summary.json` after a `--sound-log` run fails any sound played over 90 times a minute or stacked over 4 deep.
- `master_highpass_hz` in `data/sound.json` is a high-pass under the whole mix (60 Hz; 0 turns it off). (The cat's purr is gone, see the 2026-11-15 pass below.)
- **Repetition (v9s).** `python3 tools/check_audio.py --repeat screenshots/sound_log.txt [--skip 30] [--json out.json]` reads a `--sound-log` run's log (one row per play, with the take and pitch) and prints, per sound: plays a minute, shortest and median gap, how regular the gaps are (cv: 0 is a metronome), how many takes it has and its pitch spread, the longest run of the same take, its level and an annoyance score (frequent x loud x alike x regular), worst first. It fails on: more plays a minute than the sound's category allows (bird 3, animal 4, ambience 2, robot 30, others 90; all birds together 4), the same take twice running for a bird or animal, metronome spacing (cv under 0.25) for birds and animals, a sound over 10 a minute with fewer than 3 takes and under 6% pitch spread, or the same take at the same pitch over 4 times in a row. Rules are at the top of the `--repeat` section of the script. `tools/check_exit.sh` runs it on 2.5 minutes of green ground (`sound_repeat`). Use time-scale 1 for these runs: the bird clock counts real seconds, the rest game seconds.

| To change | Edit (`data/sound.json`) |
|---|---|
| A sound's fast repeats come softer (scooping is a patter, not a hammer) | `variety.soften`: `"scoop:pop": [window s, dB per repeat, max dB]` (`scoop:clink` has a row too, but `sound_db` mutes it at -80) |
| At most N of one sound at once | `variety.max_voices` (chime 2, sparkle 3, fanfare 1, ding 2; `_default` for every other sound, none now) |
| The least random pitch spread of a sound | `variety.pitch_spread` (0.05 = +-5%) |
| Roots the scoop's rising combo ladder starts on (one per combo) | `variety.ladder_roots` (semitones) |
| The sound beds of Ochre, Tidewell, Rime and Anvil (recordings in `audio/planets/<planet>/`, mixed by `tools/build_planet_sounds.py`) | `planets.<id>.ambience`: `loops` (the planet's wind, sea or machinery: level while ruined, once restored), `events` (far creaks, bells, ice), `min_gap_s`; `life.loops` (the ground round Lumi: `dirty`, `green`, and under his hover ring `moving` / `moving_land` / `moving_water`), `life.events` (wildlife on green ground), `life.travel_speed` |
| How often birds call: the shared gap, per species, per minute | `wildlife.gap_s.call`, `wildlife.species_gap_s`, `wildlife.calls_per_min` |
| Birds thin out while Lumi stands still | `wildlife.still_after_s`, `still_full_s`, `still_mult` |
| A bird answering itself once (a short phrase, then silence) | `wildlife.phrase`: `sound: [chance, shortest s, longest s]` |
| Frogs (one shared clock, a little more at night) | `wildlife.gap_s.frog`, `wildlife.frog_night_mult` |

Every sound with more than one take never plays the same take twice running (`Audio.pick_take`). World events that also happen far away (a hex coming clean, a hex levelling up) use `Audio.play_at`: full level within 16 m of the camera, 6 dB softer per doubling past it.

**The 2026-11-15 pass (v10snd)** (owner: "way too much wind or waves", "too much ambient noise like wind and birds", "cats still sound like helicopter", "the sounds when i get an upgrade are just so loud ... add setting", "could use a bit more music"). Nobody heard any of it; all by measurement.
- The cat. `--cat-probe[=S]` on an orbit run brings the nearest cat to Lumi and pets it every S seconds, logging its states (`[catprobe]`); with `--audio-capture` that records a cat's real mix. Found: every purr put a steady 25-27 Hz beat (depth 0.2-0.36) on the Ambience bus at -36 dB, 9 dB over the wind bed. A purr is breath noise pulsed about 25 times a second, which is what a rotor is. `check_audio.py` had passed it twice because its chop rule only fired on bass-heavy sounds. The purr is gone: a petted cat gives one soft mew (`FaunaSounds.mew`), and the follow-meow comes every 45-110 s (was 15-35). The check now has a rotor rule: a steady 15-45 Hz beat of the loudness (its own rate, not the overtone of a slower rhythm), depth over 0.12 in any 2 s stretch of an animal, a bed, or a recorded bus without music (`--wav .../ambience.wav`, `sfx.wav`). Frogs are exempt by name (a croak is a pulse train), music is exempt (low chord notes beat). The new rule also caught the wing flutter (squared 7-12 Hz wingbeats: an 14-23 Hz overtone; now round beats) and the unused hover spray bed (a 23 Hz beat; now a slow swell).
- Ambience. Measured on the Ambience bus, standing (`--life-sound --audio-capture`, after the first 20 s): start yard -45.1 dBFS, lake shore south of the yard -45.2, town street -45.6, all of it the dust wind bed, on 100% of the time and louder than anything else while Lumi stands. Now `wind_dust` -34 (was -25), `leaves` -32 (was -23), the bus trimmed 3 dB, the slider starts at 0.5 (was 0.8). After, on the bus before its slider: start yard -54.5 dBFS, lake shore -54.2; with the slider and trim about 16 dB quieter at the speakers. Birds: one call per 50-120 s (was 22-50), at most 2 a minute, one species at most every 100-130 s; frogs 35-100 s; flutters 14-35 s; creaks and the life bed's birdsong at most once in 2.5 minutes. `--repeat` caps tightened to match (bird 2 a minute, all birds 3; animals 3 / 5; ambience 1 / 2).
- Reward sounds. In-game loudness of every one-shot = its loudest 400 ms + the dB it is played at (from a `--sound-log` autoplay run): the scoop's clink sat at -34 dB, buy at -18..-22, fanfare -23, chime -25, coin -27, ding -29, and the score's stingers peaked at -11 dBFS. They now have their own bus and slider (Jingles, "Reward sounds") and land near -30, a little over the scoop. The baler and bin thumps (crunch, pop, hydraulic, clunk, groan at -22..-24) come down 3-4 dB.
- Music. `gap_s` 3-7.5 min (was 6-15). No song before the first CD (see "The rules" above).

**The 2026-12-08 pass (track G6)** (the first 30 minutes, recorded; nobody heard any of it). A fresh game on autoplay at
time-scale 1 for 30 game minutes with `--life-sound --sound-log --audio-capture` (15 hexes, 4 robots, a bale every 20 s or so),
then `check_audio.py --repeat` on the log and `--wav` on each bus's recording.
- Clipping: none. Master peaks at -3.7 dBFS in 30 minutes.
- Repeats: every sound passes the `--repeat` rules (the scoop's clink 34 a minute in 4 takes over an 89% pitch range, birds under one call a minute).
- Rumble. The SFX bus failed the mix's sub-80 Hz rule in 64 of 176 ten-second stretches, the master in about 35. The bin's
  clunk (99% under 80 Hz, played at 0.6-0.8 of its pitch by the bin and the baler) was a 56-68 Hz thump at -17 dBFS; the bale's
  thunk (92%), the press's hydraulic (63-72%) and groan (47-68%) and the detector's dig (31-52%, peaking at full scale) were
  mostly under 80 Hz too. They had been on the check's "meant to be deep" list. Their bodies moved up an octave (clunk 140-176 Hz,
  thunk 102-122, groan 98-124, the pump 96-116, dig 128); the list now holds only the score's kick and basses, and one-shots are
  held to 30% under 80 Hz (`tools/check_audio.py`, `tests/test_audio_quality.gd`).
- Crackle. 32 stretches of the SFX bus had raw spikes (up to 25 a second). The arm's servo was a hard sawtooth (40-150 steps a
  second, on most scooped pieces), the dig set a new level on every sample, the refusal buzz was a hard square, the beep jumped
  where its note changes. Each is now built from its first harmonics or a running phase.
- After, the same first 12 minutes recorded again: SFX 0 of 71 stretches failing (was 33 of 72), master 0 of 71 (was 20 of 72).
- Reward bus. A sparkle's six notes were random: two could ring 15-45 Hz apart, a 22-33 Hz flutter (depth up to 0.58) with a
  sparkle on most scooped pieces. Notes of one sparkle are now at least 150 Hz apart. Seven upgrades bought at once played seven
  stingers on top of each other (-11 dBFS on the bus, 17 dB over one): `sting_gap_s`. What is left on that bus at 33 Hz is a
  stinger's own chord (C#5 against D5 on a major seventh): harmony, so `jingles.wav` is judged like `music.wav`.
- Levels against the owner's songs (400 ms loudness on each bus, with the default sliders): a song sits at -29 dBFS (median),
  the score at -33, effects at -36 while something sounds (loudest 1%: -22, the bale press), rewards -48 (loudest 1%: -28),
  ambience -65. While a song plays the effects are 5 dB under it at the median.
- Robots. The globe's robots made no sound at work. `audio/crew_sounds.gd` plays what the near ones do; a 5-minute run with
  three Scoopies and two Haul Bugs within 30 m (`--robots=scoopie:3,haulbug:2`): 22 robot sounds a minute in all, the tick 8 a
  minute with uneven gaps (cv 0.30). The first version had a fixed shortest gap and was a metronome (a tick every 2.2 s, 62 robot
  sounds a minute): `--repeat` failed it. Pacing: `crew` in `data/sound.json`.
- Not fixed: the refusal buzz (a 100 Hz buzz by design) trips the low-tremolo rule in one 10 s stretch of `ui.wav` at -57 dBFS.
- The opening film, recorded the same way (`--intro --audio-capture`). The SFX bus reached full scale (371 samples) at the
  meteor, the breach and the landing, and that stretch was 85% under 80 Hz: the hits were the cube's thud at 0.4-0.5 of its
  pitch and up to +4 dB, a 50-70 Hz thump. A sound made for the job, `impact` (a body falling from 190 to 95 Hz, a crack of
  noise, a tail of debris; 28% of it over 200 Hz), plays there now. After: SFX peak -1.8 dBFS, no sample at full scale, master
  peak -3.6 and all 21 of its stretches pass. Left: three stretches of the SFX bus are still over 30% under 80 Hz, from whooshes
  the film plays at 0.3-0.5 of their pitch (story/intro.gd, track G8).
- Later in a game (autoplay to minute 73, `--repeat` on minutes 30-73): all pass but the scoop beam's hum, which by then starts
  ten times a minute as one take at one pitch; a loop now starts a little higher or lower each time (`variety.pitch_spread`
  `"beam_hum": 0.06`). The hex-clean stinger played for every hex a crew cleaned anywhere on the planet (one every 23 s on
  average); it now plays for hexes within 30 m of the camera.

**The 2026-12-08 owner pass (polish)** (owner: "not as ai techy sounding ... bird chirping was constant and annoying, same for other things ... professional sound, just enough but not too much"). Branch `game/sound-polish`, PR 54. Nobody heard any of it.
- Timbre. Most sounds were sine or FM tones. They are now physical: a few inharmonic partials with their own decays and a short noise contact (`_strike`, `_burst`, `_mallet`, `_fit` in autoload/Audio.gd). UI and rewards are taps and mallets; animals are short syllables set at a distance (fauna/fauna_sounds.gd `_distant`); the beam hum is an air rush; the scoop's clink has 10 takes of small things landing. Each changed sound is at or under its old A-weighted loudness (measure A-weighted: a tap at 1-3 kHz reads louder than a low hum at the same RMS).
- Repeats. Birds 80-120 s apart (`tests/test_fauna_space.gd` keeps the longest gap at 120 s), one species at most every 200-260 s; a hex's top-level trill waits on the bird clock and, with the level-up sparkle/chime, is silent past 60 m; robot greetings once in 25-60 s; scooping keeps the clink on every piece and plays its pop, whoosh, servo and sparkle at most every 0.9, 1.5, 1.6 and 4 s.
- New sounds: `find`, `find_rare`, `cd_case`, `shelf_set` (audio/find_sounds.gd) and each robot kind's own work sounds (audio/crew_synth.gd, `VOICES` in audio/crew_sounds.gd).
- Recorded music and the click check: drum onsets in the songs are fast steps, so `--wav` on master/music/songs/jingles now counts isolated spikes (crackle) instead of steps: the seven songs read 0.00-0.15 spikes a second.

| To change | Edit (`data/sound.json`) |
|---|---|
| How often the crew's work is heard (after a tick, a press, a load, a tip: wait a random time from the range) | `crew.wait_s`: `"scoop": [4, 11]` |
| How far a robot is heard, and within what distance at full level | `crew.far_m`, `crew.near_m` |
| How often a robot's tick comes with the arm's whir | `crew.servo_chance` |

**The 2026-11-13 pass** (owner: "rattling noise constantly, like my speakers blew out"; "cat sounds like a helicopter"). Measured in the start yard (`--life-sound --audio-capture`, standing still), before -> after: the dust wind bed 42.7 -> 0.1 raw spikes a second, 57% -> 3% of the bed under 80 Hz. The purr: peak -0.4 -> -9 dBFS and played 9 dB softer, under 200 Hz 62% -> 4%, 24 Hz chop depth 1.3-1.5 -> about 0.4, at most once per 6 s. Every wind bed and the leaves 31-57% -> 1-4% under 80 Hz; the score's bass moved up an octave (E2-D#3) and its air bed was high-passed.

## The world coming back to life (v6life)

What reacts where Lumi cleans: grass on clean ground, town blocks that wake up, butterflies, and
the sound bed. All of it is in `data/life.json` (look, rules) and `data/sound.json` (sound). In
`data/life.json`, `_default` has every value; a planet's block (`"verdance": {...}`) repeats only
what it changes, e.g. `"ochre": {"ground": {"grow_s": 600}}`. All blocks are under `planets`. Nothing is saved, so a change shows
on the next start.

| To change | Edit |
|---|---|
| How green a clean cell grows, per hex level 0..5 (6 numbers, 0 to 1) | `ground.green_per_level` |
| How long a freshly cleaned cell takes to green over (seconds) | `ground.grow_s` |
| Grass tufts per cell and how far round Lumi they stand, per quality preset Low..Ultra | `ground.tufts_per_cell`, `ground.tuft_rings` |
| How many tufts are flowers, and their colours | `ground.flower_share`, `ground.petals` (`"#rrggbb"`) |
| How clean a city block must be for its first windows (stage 1) and its street lamps (stage 2) | `town.swept_at`, `town.awake_at` (share of its cells, 0 to 1) |
| Planted cells that make a clean block "alive" (stage 3: neon, string lights, shop windows) | `town.planted_cells` |
| Share of windows lit at dusk per stage 0..3 | `town.lit_windows` |
| Which stage turns street lamps and signs on | `town.lamps_at_stage`, `town.signs_at_stage` |
| How fast a block's colour and windows follow a change (seconds) | `town.ease_s` |
| Butterflies and fireflies per cell by hex level, the most at once, their colours | `flutter.per_level`, `flutter.max`, `flutter.colors` |
| The sound that follows the ground round Lumi (wind over junk, leaves over grass, rare creaks and bird phrases) | `data/sound.json` `planets.<id>.ambience.life`: `loops` (`id: [dB, dirty/green/always]`) and `events` (`[sound, min s, max s, dB, pitch lo, pitch hi, dirty/green/green_day/always, min s between]`). A loop or sound can be a `res://` file, so a recorded sound can replace a built-in one. A planet without a `life` block has none |
| When those beds come in and how the one-shots' conditions read the ground | same block: `mix` (`dirty_from`/`dirty_full`, `green_from`/`green_full`: share of junk / mean green, 0 to 1, where a bed starts / is full; `dirty_hushes_green`) and `when` (`dirty`, `green`, `night` thresholds) |
| The least time between two plays of any one life sound (birds, creaks), whatever the event says | same block: `min_gap_floor_s` (180 on Verdance: at most once in three minutes; the beds are loops and do not count) |
| How far round Lumi the bed listens, how fast it crossfades | same block: `rings` (3 is about 30 m), `fade_s` |

Check with `godot --headless --path . -- --fresh --orbit --no-intro --life-clean=6,2 --life-report --quit-after=60`
(`[life]` lines: grass tufts, butterflies, sound weights and plays, each town's blocks per stage
and its lit lights). More dev hooks are listed at the top of `planet/sites/life_dev.gd`. Tests:
`tests/test_town_life.gd`, `tests/test_cell_verdure.gd`.

The plants themselves (art stage 7) are a kit built in code: `python3 art/models/flora/build_atlas.py`
paints `flora_atlas.png` (leaf sprays, blades, bark, flower heads), `blender -b --python
art/models/flora/build_flora.py` writes `flora.glb` (grass, moss, weeds, ferns, five flowers, three
bushes, four tree species at three ages with far twins), then `godot --headless --import --path .`.
`python3 art/models/flora/preview_flora.py OUT` renders the kit alone (Cycles, no GL);
`res://tools/flora_lineup.tscn -- --out=PREFIX` (rendered) shows it under the game's own shader,
`plants/flora.gdshader`: `wind` (0 = still), `leaf_gain`/`gain` (brightness), `cut` (alpha cut).
What stands where, and at which stage of the green, is in `plants/cell_verdure.gd` ("The plants":
`TREE_AT`, `FAR_RINGS`, `PIONEERS`, the scales in `_write_block`). `ground.tufts_per_cell` now counts
grass patches (each about a metre across). `--life-green=F` (dev) shows every cell at F of its
green, to look at an early stage. Test: `tests/test_flora_kit.gd`.

## Pacing, prices and gates (v6pace)

After a change, `flock /tmp/gf-autoplay.lock godot --headless --path . -- --fresh --orbit --autoplay --time-scale=8 --quit-after=2700`
prints a `[card]` line per objective step and an `[arc]` line per hub, rocket tier and exit.
Use `python3 tools/cadence.py screenshots/autoplay_report.json run.log` for the arc, cubes per minute,
reward gaps and card waits. These times describe automated play. See [PACING](PACING.md) for the
current targets, shorter GUT checks and timing a fresh player run.

| What | File and key | Now | Effect |
|---|---|---|---|
| When the rocket appears | `data/camp.json` `builds.shuttle.cost` and `data/planets.json` Garden Row `gift` | 2,000 cubes, 100 Parts | Waking Garden Row pays for the first rocket at its marked pad. Keep the gift large enough for the launch. |
| What comes before the first flight | `data/objectives.json` steps through `shuttle` | Two Scoopies, 5 clean hexes, a Haul Bug, home base level 2 and Garden Row awake | Lumi walks to Garden Row and builds a rocket there. Home crews should be selling bales during the walk. |
| When the Haul Bug's plans arrive | `data/research.json` `story_unlocks[haul_rig].when` | 7 min after the first robot, 4 clean hexes | It must come before the Shuttle step so cubes come in by themselves at base 1. |
| Single far-hub prices | `data/hub.json` `far_hub.cost_override` (step number as the key, e.g. `"2": {"cubes": 8000}`) | hub 6 (`"4"`): 200K cubes, 60 Parts | Replaces one step of the curve without moving the others. Tidewell, Rime and Anvil have their own prices: `far_hub` in `data/planets/<id>/homeward.json`. A `cost_override` there takes the place of the whole shared one, so step 4 is repeated in it. |
| The whole planet's speed | `data/hub.json` `far_hub.pace` | 3.2 | Every sale pays 1/pace before regional bonuses. Test buying a second upgrade and saving for a robot after a change. |
| Woken bases clean while Lumi is away | `data/hub.json` `far_hub.keep` | Default 2 cells/min + 0.5 per base level above 1 + 0.3 per robot | Verdance has its own rates below. Set `home` to true to include the starting hub. |
| What the planet % counts | `data/hub.json` `far_hub.pct_over` | `all_regions` | `all_regions`: every hub region's land (only goes up). `built_regions`: only the woken hubs' regions (drops at each wake). |
| Far hub price curve | `data/hub.json` `far_hub.cost_base`, `far_hub.cost_growth` | 600 cubes x 4.0 per hub (Parts 30 x 1.4) | Price of hub n = base x growth^n, rounded to two digits: 600, 2.4K, 9.6K, 38K (then hub 6 by override). One number moves the whole ladder. |
| Income per restored hub | `data/hub.json` `far_hub.sell_growth` | 3.5 | Every sale (scale, robot bales, trash bin) is multiplied by this for each far hub restored. Raise it and hubs come faster; lower it and each hub takes longer. |
| Level of a restored far hub | `data/hub.json` `far_hub.level` | 2 | What a woken hub counts as. |
| Verdance's extra cleanup while away | `data/homeward.json` `planets[0].far_hub.keep` | 1.4 cells/min + 0.5 per base level above 1 + 0.6 per robot | A level 2 remote yard with two robots clears 3.1 cells/min in addition to crew work. Check other planets separately. |
| How many hubs a rocket tier reaches | `data/rockets.json` `tiers[].hubs` | Mk I 3, Mk II 5, Mk III all | Hubs kept restored, the start hub included. |
| Rocket tier prices | `data/rockets.json` `tiers[].cost` | Mk II 8K, Mk III 100K, Mk IV 2.5M | Mk IV (warp) is not needed to leave. |
| When Lumi may leave a planet | Verdance: `data/homeward.json` `planets[0].leave.pct`; later planets: `leave.pct` and `leave.story` in `data/planets/<id>/homeward.json` | Verdance 15%, Ochre 25%, Tidewell 25%, Rime 10% | On Verdance the six main bases and the rocket's repair count too, on the others the story step in `leave.story`. The next drive opens with it; `drive[].requires_planet_pct` in `data/homeward.json` only counts for a planet without `leave.pct`. Check the goals, map and exit dialogue together. Aim for six working yards over 3½–5 active hours on Verdance. |
| What WREN says then | `data/homeward.json` `planets[k].leave.toast` | "Your robots can keep working while we're away, Lumi." | Said once before the exit lines. |
| The drive that leaves Verdance | `data/homeward.json` `drive[0].cost` | 1,200,000 cubes, 300 Parts | Run `tests/test_launch_affordability.gd` after a change. |
| Cold and heat protection | `data/upgrades.json` `heater` and `air_conditioner` | `chart_levels` sets the planet and its optional first `wake` requirement for each level. Resistance rises to 65%, then 100%. | `travels` keeps the best level across visits. Change the base cost and growth to tune local prices. Run `tests/test_climate_upgrades.gd`. |
| Base level prices (start hub) | `data/hub.json` `levels[].cost` | 1,500 / 6,000 / 40,000 / 150,000 (Parts 40 / 70 / 80 / 90) | Upgrading before launch costs drive savings but also increases sale income. |
| Order of the card's steps | `data/objectives.json` (story), then `data/goals.json` `goals` in file order | | The card shows the first unfinished one. Move a line to move the step. |
| A goal's own "why" line | `data/goals.json` goal `desc` | none now | Shown instead of "Reward: ...". The why of every goal and step is in `data/story_reasons.json` (card and WREN). |
| First choice after baling | `data/upgrades.json` `first_cost` | Carry Stack I 8 cubes, Bale Pressure I 10 | A first-level price leaves later prices on the original curve. Each level rounds up, including bulk purchases. In `data/goals.json` keep `bale_1` ahead of `baler_1` so the first sales matter before their rewards arrive. |
| Allowance for a final scoop | `data/patch.json` `cube.overfill_grace`, `cube.overfill_grace_max` | 9% of capacity up to 1.53 units | Protects one final bite at Chest Size I. Only a 90–100% fill earns the perfect bonus. Keep the first allowance at least as large as the last bite from `SphereField.bite`. |
| The first robot's price | `data/robots.json` `scoopie.cost`, `.parts`, `cost_growth`, `parts_growth` | 150 cubes, 30 Parts | Each additional Scoopie costs 1.35× as many cubes and 1.2× as many Parts. Round both prices up after scaling. |
| Lumi's tools at the workbench | `data/upgrades.json` `base_cost`, `growth`, `first_cost`, `max_level` | see the file | Level n costs `base_cost` × `growth`^(n-1), rounded up. A lower `growth` makes late levels much cheaper; `base_cost` moves all of them. |
| Better models of a robot (Mk II, III, IV) | `data/robots.json` `tiers[].cost_mult` (Cubes); `TIER_PARTS` in `robots/fleet.gd` (Parts) | 6 / 300 / 3,000 times the robot's `cost`; 200 / 700 / 2,000 Parts | One purchase lifts every robot of that kind. Lower the last two and income runs away (see [BALANCE.md](BALANCE.md)). |
| The Bot Fabricator | `data/fabricator.json` (Verdance has its own block) | Verdance 5,000 cubes and 200 Parts, a robot every 120 / 90 / 60 s; later planets 8,000 and 300, every 240 / 150 / 60 s | The faster levels cost 20,000 and 200,000 on Verdance, 30,000 and 1,200,000 later. Lucas wants no more than about one robot a minute. |
| The Bot Bay and its robot kit | `data/workbench.json` `tiers[1].cost`, `.grants` | 180 cubes, 35 Parts after Signal Tower I and one clean hex | The first Bot Bay grants 150 cubes and 55 Parts once. Keep the kit large enough for the first Scoopie even if building the Bay empties the wallet. |
| Early Parts prices | `data/camp.json` `builds.glim/generator/lamps.cost.parts`, `data/workbench.json` `tiers[1].cost.parts` | Juno 25, generator 15, lamps 25, Bot Bay 35 | Run `tests/test_opening_pace.gd` to compare the direct route with buying the generator before the first Scoopie. |
| What a found robot part pays | `data/parts.json` `rarities[].parts` | 5 / 12 / 30 / 75 / 200 (was 10 / 25 / 60 / 150 / 450) | The main early source of Parts (robot parts inside the junk). Raise them and Parts stop mattering again. |
| How fast robot bales are sold | `data/robots.json` `haulbug.stats.carry`, `.speed` | 6 bales a trip, 3.6 m/s | One Haul Bug should keep up with about three Scoopies: they clean 150-250 m out, so a trip is long. `--bale-watch` prints `base 1: N waiting` every 30 s. |
| Length of the day | `data/solar_system.json` `globe_day` (a planet's own `globe_day` block overrides keys) | turn 36 min, day speed 0.7, night speed 1.9, start 0.32 | A full cycle is turn x (0.52 / day speed + 0.48 / night speed) = 35.8 min: 26.7 day, 9.1 night. First dusk (0.76 - start) x turn / day speed = 22.6 min after landing. `night_lift_found` (0.85): how bright nights stay once Glim is found. |
| How rare looks are | `data/designs.json` `unlock` targets; `data/robot_parts.json` `salvage.clover_one_in` | Bolt 600 bales or 15 robots; clover 1 in 120 finds | Nothing unlocks or drops before a Locker stands (`LockerCabinet.owned()`). |
| When the later planets open paints and trims for the rocket | `data/ship_style.json` `unlock.planet`, `unlock.clean` | Ochre 5 and 15%, Tidewell 5 and 15%, Rime 3 and 8%, Anvil 4, 12 and 30% | The best clean share ever reached there (kept in the profile), once a Locker stands. Put new looks at the end of a list: the first one is what a new ship wears. |
| Hexes to clean at a station before its wake | `data/planets.json` `verdance.hub_defaults.clean_hexes`, `clean_before_crew` | Clean 1, build the bench, Bot Bay and robot, then reach 4 total | Each local clear counts once, even when a save already has 4. Gantry Works also needs its outpost. |
| Goal rewards | `data/goals.json` goal `reward` | | Paid when the step completes. |

## What each base level opens

The home base has one list at the workbench, **Upgrades → Base**: what can be built at this level, the next base level with what it opens, then a look at two of the things it opens. Everything is still paid for and built one at a time.

| Base level | Opens at the workbench | Research it opens |
|---|---|---|
| 1 Lean-to | Signal Tower and its Mk II, Juno's repair, Bot Bay, Lean-to, Generator, Yard Lamps, Sled Post (once a hover-sled is owned), Twin Incinerator | |
| 2 Workshop | Locker, CD Player (not on Verdance, where the start radio moves to the workbench by itself), Blink (or after 25 minutes of play), Air Scrubbers, Research Desk, Plasma Incinerator | Conveyor |
| 3 Depot | Request Board, Core Press, Signal Tower Mk III | Auto-Baler |
| 4 Solar Yard | Fusion Incinerator, Telescope (or its research) | Recycler |
| 5 Garden Yard | Signal Tower Mk IV | |
| Story, no level | the rocket (Garden Row's pad), the Bot Fabricator (Gantry Works awake), the Museum (after Verdance's ending) | |

A far base is level 1 on arrival (Workbench, Bot Bay, and a Sled Post of its own once a hover-sled is owned) and level 2 once its landmark is woken, which opens its Locker. The Sled Post is bought at its marked spot there: the workbench, which lists the first base's builds, leaves it out.

Nothing stands after a landing. The start yard has the crashed pod, a broken workbench (E repairs it, free) and a marked spot for the trash bin. Every far base has marked spots only: the trash bin first (it is the first step of every base's chain, `HubPlan.chain`), then the Workbench and the Bot Bay. The Locker is not handed out either: base level 2 opens it. The landing yard on Ochre, Tidewell, Rime and Anvil has marked spots for the trash bin and the workbench, and both are free (`Camp.bench_missing`, played by `--planet-start=ochre --walk-landing`). The trash bin and its scale are free everywhere, because nothing can be earned before they stand. A save from before keeps its workbench, its Locker, and the bin at its start yard and at every base already visited (`Camp.bin_ok`, `FarYard._keep_old_bins`).

| What | Where | Note |
|---|---|---|
| The level that opens a build | `data/builds.json` `base_level`, or `base_levels` with one entry per tier | The only place for it. The systems read it through `HubBuilds.base_level()`. What already stands stays, whatever the level. |
| The level that opens a machine's research | `data/research.json` `min_base_level` | A researched machine can be built at any level. |
| The Research Desk and Request Board | `data/workbench.json` `tiers[].requires` | |
| A far base's spots | `data/builds.json` `far` | 1 on arrival, 2 after the wake. |
| What a far base's machines cost (workbench, Bot Bay, Locker, Sled Post) | `data/planets.json` `_default.hub_defaults.yard` | The Sled Post costs what the first base's does (`data/camp.json` `builds.sled_post.cost`): change both. |
| Order in the list | the order of `data/builds.json` | At most two locked rows show per group. |

Run `tests/test_hub_builds.gd` and `tests/test_far_yard.gd` after a change.

**Where each machine of the start yard stands: `VerdanceSite.START_YARD_ANCHORS`** (metres from the pad's middle, north is -z; used by the start yard of every planet unless its own builder says otherwise). Every machine has ground of its own with room to walk round it. The feeder pad and the recycler have anchors too (`stations`, `recycler`), and the belts are built to fit between them. After moving anything, run `tests/test_yard_spots.gd`, `tests/test_hub_sites.gd`, and the check that builds everything and measures the real models:

`godot --headless --path . -- --fresh --orbit --no-intro --open-planets --orbit-planet=verdance --yard-spots --save-dir=spots`

It prints a map of the yard and every overlap, blocked machine or machine that can't be reached. `--yard-spots-inside` also stands Lumi inside each machine, as an older save can, and checks he gets out. Rime's Drill Camp uses the same plan: its cabins, dome, tanks and lamp posts stand round the machines' ground (`RimeHubSite._camp_anchors`, `_site_camp`; tests/test_rime_yard.gd), so move those when a machine moves.

**Ice at Rime's bases: `planet/planets/rime/rime_site.gd`.** Floes and boulders up to `LOW_ICE_M` (0.45 m, what Lumi hovers over) are scenery; bigger ones are solid, all in one body a base ("SolidIce"). `ICE_GAP_M` (1.5) is the room they leave at walls, spots and the landmark, `ICE_RING_M` (2.0) how close two of them may stand before they count as one wall that must not close a ring; what would stand in the way is broken down to a low shard. No trash is laid in them (the planet's keep-out). After a change run `tests/test_rime_bases.gd`.

## How Lumi moves (v6feel)
`data/patch.json` `move` controls how Lumi meets things on a round planet: `max_step` (0.45 m) is the tallest kerb, step or low planter he hovers over instead of stopping, and `round_keep` (0.6) is how much of his speed he keeps while rounding a post, bin or heap he clipped nearly head-on (0 = a plain slide, which nearly stops him). Check a change with `--feel=walk` (tools/feel_probe.gd).

### How he starts, stops and turns, and what the camera does (G9 feel, 8 Dec)
The same `move` block now holds his handling. Nobody can feel it in the cloud box: it is tuned by numbers
(`godot --headless --fixed-fps 60 --path . -- --fresh --orbit --no-intro --feel=numbers --feel-quit`, `[num]` lines) and by
looking at rendered bursts. The target is the owner's "calm, weighty, precise clean-up job".

| What | Before | Now | The knob |
|---|---|---|---|
| Start: 90% of the walk (4.6 m/s) | 0.27 s, a straight ramp that ends like a switch | 0.32 s, brisk off the mark, eased at the top | `accel` 15, `ease_rate` 11 |
| Stop after letting go | 0.46 m, 0.21 s, dead stop | 0.58 m, most speed gone in 0.12 s, settles by 0.43 s | `decel` 20, `ease_rate`, `ease_floor` 1.5 |
| Turn back at full speed | stops after 0.63 m | 0.67 m | |
| A 90 degree corner at full speed | runs on 0.92 m | 1.01 m | |
| About-face from rest: body turned after 0.1 s | 99 degrees (a snap) | 45 degrees; faces the new way in 0.40 s (was 0.30) | `turn_rate` 10, `turn_max` 9 rad/s |
| A 0.1 s tap of a key | 0.16 m | 0.22 m | |
| Hop | 0.58 m, 0.41 s | the same (`jump` block) | |
| Boost | 18.4 m/s (x4), stops over 7.6 m | the same speed, stops over 8.5 m | `boost_mult`, `boost_ramp` |
| Scoop walk | 55% of the walk | the same | `scoop_walk` |

With the scoop running (9 Dec): `scoop_walk` (0.55) is his pace with nothing in reach, `scoop_work` (0.3) while takes are
coming (till 0.2 s after the last), `scoop_crawl` (0.07) while trash lies within a metre of the scoop's mouth. They exist so a
walk with the scoop held does not outrun the scoop; raise `scoop_crawl` and he starts walking over pieces again
(`--feel=sweep --feel-baler --feel-sweep-walk --feel-left` lists what is left). Income per second is not changed by them.

`ease_rate` 0 gives the old plain ramps back. Raise `ease_rate` for a crisper stop, lower it for more glide (under about 7 he
starts to feel like he is on ice: the stop passes 0.8 m).

The follow camera (planet/sphere/sphere_cam.gd; constants at the top of the file), audited with
`--feel=camtown --feel-hubs=N` (random walks through a town with the view kept behind him, then a look all the way round at
each leg's end; `[cam]` lines):

| In 500 s of camera | Start town before | now | Garden Row before | now |
|---|---|---|---|---|
| Arm cut by 0.45 m or more in one frame ("pop") | 9 (up to 1.7 m) | 0 | 7 | 0 |
| The view pitching faster than 1.5 rad/s ("swing") | 308 (up to 5.7 rad/s) | 0 | 174 | 0 |
| Lumi not drawn (camera in his head) | 0.0% | 0.4% | 0.0% | 0.0% |
| Camera inside a street prop | 0.2% | 0.2% | 0.4% | 0.4% |
| Lumi behind a street prop | 1.3% | 1.3% | 1.5% | 1.5% |

- `FAN`, `FAN_SLACK`, `FAN_SLACK_WIDE`, `FAN_LEAD_S`: the whiskers either side of the arm. More slack = a longer arm beside
  walls and later, harder pull-ins; more lead = the arm comes in earlier while the player looks round.
- `TILT_IN_RATE` / `TILT_OUT_RATE`: how fast the view may pitch down over him when a wall behind cuts the arm. Slower is calmer,
  but he is hidden (camera in his head) a little longer: that is the 0.4% above.
- `BOOST_BACK` / `BOOST_LENS`: the boost's pull-back and wider lens. They never ran in the game before 8 Dec (the camera looked
  for the wrong property), so the old 45% and 12 degrees were never seen; now 22% and 5 degrees.
- A MacBook trackpad: two fingers up and down and a pinch zoom (`PAN_ZOOM`). The stick's look eases in and a small push turns slowly.
- Not changed: the arm (6.2 m), the pitch (18 degrees down), the lens (62 degrees). Props (layer PROP) still do not stop the
  arm, on purpose (posts would yank it): that is where the two "prop" rows come from. (Since 8 Dec they do, softly: below.)

#### Weight, the lazy follow and street props (`[lumicam]`, 8 Dec)
Three more things the follow camera does (planet/sphere/sphere_cam.gd, `LEAD_*`, `FOLLOW_*`, `PROP_*` at the top), measured
with `--feel=numbers` (the `framing` and `follow` lines, new) and `--feel=camtown --feel-hubs=0` / `=9`:

- **It looks a little ahead of him.** The point the view looks at runs ahead by `LEAD_S` (0.36) seconds of his travel, at most
  `LEAD_AHEAD` 1.5 m ahead, `LEAD_SIDE` 0.9 m to a side, `LEAD_BACK` 0.5 m toward the camera, on a critically damped spring
  (`LEAD_SMOOTH_IN` 0.8 s as it grows, `LEAD_SMOOTH_OUT` 0.5 s as it goes). Only the look point moves: the camera's own place,
  the arm and its sweeps are as before, so the lead cannot put the camera in a wall, the camera never runs back when he stops,
  and nothing overshoots; the view tilts by a few degrees. Bigger `LEAD_AHEAD` = more ground ahead in view (and more tilt
  when he starts and stops); a longer `LEAD_SMOOTH_IN` = more of a beat before the view catches up.
- **It turns lazily behind him while he walks**, once the look (mouse or right stick) has been left alone `FOLLOW_IDLE_S` 3 s:
  at `FOLLOW_RATE` 0.45 of the angle per second, never over `FOLLOW_MAX` 0.3 rad/s (17 degrees/s), easing in over about
  1.5 s, and only while he heads within `FOLLOW_CONE_IN` 46 degrees of the view (none past `FOLLOW_CONE_OUT` 72): walking
  sideways or toward the camera never swings it round. Never with the scoop held, while boosting (the boost has its own swing),
  in the Command view, the map, a film or the lens view, or with Reduced motion on. Touching the look stops it at once.
  It is a constant, not a setting (there is no camera-follow key in Settings yet).
- **A held key never bends his path.** The view's own turns (this follow and the boost's swing) are kept apart from `frame`,
  the frame the keys and stick are read in, and handed over only when the movement input turns (`FOLD_GAIN` times as fast as
  it turns: a key change hands it all over at once, a stick steered round smoothly) or is let go. Before, the boost's swing
  turned the keys with it: W+D on a boost bent his path 49 degrees in 1.6 s (a circle), S on a boost spun the view round
  for as long as it was held. The boost's swing now also stops short of turning right round (`BOOST_CONE_*`).
- **Street props shorten the arm, softly.** A prop on the arm's line (a parked wreck, a shelter, a kiosk) brings the camera in
  front of it at no more than `PROP_IN_RATE` 14 m/s (`PROP_IN_FAST` 26 m/s while the camera is already inside it), and
  the arm goes back out only after the line has been clear `PROP_HOLD_S` 0.6 s, eased. Posts are looked past as walls' posts
  are; props nearer than `PROP_NEAR` 1.6 m along the arm are looked past too (in front of those the camera would be in his
  head). Only the line itself counts: with the side whiskers and the wall climb seeing props as well, the arm was cut to
  3.9 m all over the start yard (its kit is PROP) and a hop there pumped the camera up 0.5 m.

| What (`--feel=numbers`, start straight) | Before | Now |
|---|---|---|
| Where the view looks during a walk | 0.37 m behind him, all along | 0.17 m behind at the start, then 1.12 m ahead (settled in 1.6 s) |
| Lumi's middle on screen, walk and stop | 54-56% of the height | 55-60% (a little lower while he walks: more ground ahead) |
| After he stops | the camera is at rest 0.12 s later | the same; the look point is back on him 1.2 s after he is still, nothing runs back (0.00 m) |
| The camera's own path, start and stop | at most 17.4 m/s2, jerk 208 m/s3 | the same |
| The view turning, start and stop | 0.2 degrees/s | at most 4.5 degrees/s (angular acceleration 22 degrees/s2) |
| W held 6 s | path 0, view 0 degrees | the same |
| W+D held 6 s, the view 45 degrees off his way | the view stays 45 degrees off | it comes round behind him: 2, 15, 27, 35, 39, 42 degrees after 1..6 s, at most 15 degrees/s; path 0 |
| The same with the scoop held / with the look touched every second | 0 degrees | 0 degrees |
| Boost on W+D, 1.6 s | path bends 48.7 degrees, the view turns 60 at up to 58 degrees/s | path 0, the view turns 37 at up to 47 degrees/s |
| Boost: the look point behind him | 1.32 m | 0.09 m (the camera itself still trails; the view looks where he goes) |
| Hop: the camera rises | 0.09 m | 0.09 m |

| `--feel=camtown`, about 375 s of camera | Start town before | now | Garden Row before | now |
|---|---|---|---|---|
| Pops / pitch swings | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Lumi not drawn (camera in his head) | 0.6% | 0.6% | 0.4% | 0.4% |
| Lumi hidden behind something | 0.8% | 0.5% | 1.9% | 1.5% |
| Camera inside something | 0.1% | 0.2% | 0.4% | 0.3% |
| Arm under 2 m | 1.1% | 1.3% | 0.6% | 0.6% |
| The camera's own work a frame (new `[cam]` line) | 133 us | 161 us | | 148 us |

What is left behind props is mostly a low prop within 1.6 m of him (a bench) or the top edge of a car hiding his middle while
his head shows (the probe's line runs to his middle, the arm's from his head), in the look-rounds at the end of each leg.
The camera inside a prop is 3 to 6 frames of a post passing through the camera's spot in an 80 degrees/s look-round.
Awnings still have no collider (planet/street_dressing.gd, planet/building_detail.gd), so nothing here can keep the camera
out from under one; a camera-only collider there would. `--feel-debug` with `--feel=camtown` prints what the arm saw each
frame the camera was inside or behind something; `--feel-inside-min=0` lists even the shortest.

Other probes: `--feel=sweep [--feel-baler] [--feel-sweep-s=60]` (the scoop's rhythm along a lane of junk), `--feel=townmap
--feel-out=/abs/x.png` (a 1 m map of a town), `--feel=camshot` and `--feel=cam --feel-out=PREFIX` in a rendered run (stills and
frame bursts from the play camera). All listed at the top of tools/feel_probe.gd.

## Odd finds and odd bales

`data/odd_finds.json`. While Lumi scoops, something odd turns up now and then: the first after `first_s` seconds of play, the next after `gap_s` seconds of real scooping (time between two pieces counts up to `work_gap_s`), each once per game. A new one is a line in `finds` (its `line`, and `at` for a fixed place in the order; without `at` it is shuffled) and a builder of the same name in `story/odd_props.gd`; the crate has 24 places, and with more finds they stand closer together. Another planet has finds of its own when it has a `data/planets/<id>/odd_finds.json` (Ochre does; the first lines of `story/odd_finds.gd` say what may be in it). The crate stands at `OddFinds.SPOT`. `bales.every` is how many of Lumi's own bales go by between two odd ones. Neither changes a price, a count or a weight. What is painted on things goes in `painted.words` too, so that it is translated. Run `tools/scene_freezes/find_audit.tscn` after adding a model.

## Lumi's hop (v11jump)
`data/patch.json` `jump` holds the hop (Space, or A on a controller; rebindable in Settings > Controls as "Jump").
- `height_m` (0.6): how high a held hop lifts him. He gets onto things up to about `height_m` + 0.25 m high, because his body rides 0.25 m off the ground: bales, kerbs, benches, low crates. Not onto the workbench (0.95 m), bins, fences (1.8 m) or walls, and never onto or over a junk heap (heaps stop him at any height, so he still scoops them from the edge).
- `rise_s` (0.22) and `fall_s` (0.19): seconds up to the top and back down. Shorter = snappier.
- `cut_speed` (2.2): letting go of the button early drops his rise to this speed, so a tap is a small hop (0.1 m for the very shortest press, about 0.35 m for a quick tap).
- `coyote_s` (0.12): he can still hop this long after gliding off an edge. `buffer_s` (0.14): a press this long before he lands hops on landing.
- `air_control` (0.6): the share of his ground steering he keeps in the air.
- `puff`, `dust`: size of the take-off haze and the landing dust. `hop_db`, `land_db`: loudness of the two sounds (quiet on purpose; `data/sound.json` `min_gap_s` `lumi:hop` / `lumi:land` stop them stacking).

Rules the code keeps (planet/sphere/sphere_motor.gd, player/patch.gd):
- The top of a hop is `height_m` above what he stands on, also when the boost or a kerb has already lifted him.
- From a height (a crate, a roof, a pile of bales) he does not pass over anything a hop from the ground below could not clear. So a leap never drops him behind a wall he could not hop back over, and bales are no stair over a wall.
- No hop while pressing a bale, in a film, on the hover-sled, wading, or with a menu, the map or the Command view open. Carrying bales, a full chest and the scoop do not stop it.
- The safety net: a moment after a hop lands, the game checks for a walking way out. If there is none and the player keeps trying to move for 6 s (`Patch.RESCUE_AFTER_S`), his thrusters lift him to the nearest open ground. Junk never counts as a wall for this.
- The camera leaves out most of the rise (planet/sphere/sphere_cam.gd `HOP_KEEP_OUT`).
- `onto_heaps` (true): a trash heap stops him on foot, and a hop puts him on it, where he walks and hops higher (Lucas, 23 Dec). false makes heaps walls in the air again.

### Trash piles (data/trash_piles.json, 23 Dec)
A pile is the hex's own pieces lying on each other: nothing is drawn that cannot be scooped, and what a hex holds and pays is the same with or without piles.
- `sizes.*.share`: the part of the hex's pieces a pile takes. Changing it reshuffles what lies where in every hex (the piece draws shift), so check `tests/test_opening_pace.gd` after.
- `repose` (0.7): the steepest a pile's side stands, rise per metre. Higher = taller, narrower piles.
- `aspect` (2.0) and `bunch` (1.0): how narrow the pieces are dropped before they slide, and how much they are drawn to the middle.
- `piece_scale` (1.6) and `fill_room` (0.85): a pile's whole stack is drawn larger, up to `piece_scale` times, until it fills this part of the ground kept for it (`sizes.*.radius`). This is what makes a pile big. Looks only.
- `slide` (0.8): when a pile is first drawn its pieces slide sideways wherever they could lie lower by more than this per metre, so no thin towers stand. Lower = flatter piles.
- What is drawn decides how pieces lie (`planet/orbit/heap_settle.gd`): each comes down until its real mesh rests on the real meshes under it. `tests/test_heap_settle.gd` measures every piece and fails when one hangs over 10 cm.
- `climb` (`rim_m` 0.5, `side_deg` 36): the solid body's edge stands at most this high and its side rises at most this steeply, so one hop gets Lumi up. Where the pieces stand steeper his feet go a little into them (0.1 m on average, 0.5 m at worst). Higher values: closer to the drawn pile, more hops. Check with `--pile-walk` (docs/TOOLS.md).
- `skirt_pull` (2.2): how tightly the loose litter round a pile lies to its foot.
- Pieces above settle when one under them goes, only near Lumi; far piles are settled when he comes near.
- Big loose junk (a machine, a set, a full bag) is solid near Lumi too: `planet/orbit/junk_solids.gd`, `MIN_WIDE_M` and `MIN_BULK_M3` decide what counts as big, `BODIES` (12) how many at once.
- Pictures of piles from the game: `-- --fresh --orbit --no-intro --pile-shots=/abs/folder [--pile-cam] [--pile-clear] [--pile-kinds=street,bags or cell numbers]` (tools/pile_shots.gd).

After changing `height_m`, rerun `godot --headless --path . -- --fresh --orbit --no-intro --city-walk` and `--target-reach`. Both print what the hop adds (ground it opens, what he can get onto, what is just out of reach) and fail on any spot he could hop into and not out of, except small pockets on the ground (up to 6 m2, `JumpReach.POCKET_MAX_M2`) that the rescue lift covers (planet/sites/jump_reach.gd). A pocket they print in town coordinates can be looked at with `--orbit-hop=K --hop-skip --spot-probe=hubK:x,z`. `--jump-reach-h=0.8` tries a height without editing the file. Then `--walk-jump` (real keys) and `tests/test_jump.gd`.

## The start area round base 1 (v8hex)
`data/start_area.json` controls the start area round Verdance's Landing Yard. `radius_m` (50) is how far from the yard centre hexes hold only junk Lumi lifts with the starter scoop and no big thing stands (no wreck, drum, barrel, crate stack or landfill debris); `junk_look` is the list of words in prop names the audit treats as junk-looking. `leftover_from` (0.8) is how cleaned a hex must be before leftover pieces that are hidden (under or inside something) or out of reach stop counting and the hex clears; `heal_from` (0.9) is how cleaned a saved start-area hex must be to heal once on load; `greenhouse_half` is the First Seed greenhouse's junk-free ground (half x, z in metres).
Check a change with `godot --headless --path . -- --fresh --orbit --no-intro --hex-audit --hex-audit-quit` (exit 1 lists stuck hexes and big things; add `--seed=N` for other seeds, `--hex-audit-hubs` for the other hubs, `--hex-audit-all` for every hex). Test: `tests/test_hex_leftovers.gd`.

## The street wakes up

Seven small one-time moments while Bellford's west bank is cleaned, in `data/street_wakes.json`: `at` = due from this many
clean west blocks on (the half, 25, has its own find). A due moment waits for a block cleaned within `near_m` of Lumi, then
has `open_s` seconds to find a fitting spot in his view, `reach_m` away from him (`far_m`: a nearer limit for the small ones); `gap_s` is the least time between two.
`line_s`: when in the scene its one line may come. None is needed for anything; a save already past the bank gets none.
Scenes: `planet/bellford/street_scene.gd`; choosing, saving (`flags.street_wakes`) and the closed shops: `street_wakes.gd`.

## Which planets are open in this release (v7play)

**All five planets are open.** A planet's `"open"` is the switch, and a missing one means open: `planets[0]` in `data/homeward.json` for Verdance, `data/planets/<id>/homeward.json` for the others. With the next planet open, Verdance ends with its own film (see "The ending of Verdance" below), and the Cradle comes home only after all five worlds.

To close a planet again, give it `"open": false`. `--close-planets` closes everything after Verdance for one run, `--open-planets` opens everything. The rest of this section is about a closed planet. It still shows on the solar-system map, with `closed.map_line` ("Coming in a future update") instead of a Launch button; the goals in `closed.hide_goals` (fly to another planet, restore more planets, the Mk V to VII drives and the ending) leave the goal chain, and `closed.hide_achievements` leave the Codex, while the next planet is closed. `closed.hide_builds` (the Telescope) leaves the workbench too. While the next planet is closed the game ends on this one (owner, 8 Dec: one planet; `Homeward.ends_here`): the planet's leave gate (Verdance: `leave.closed`, six stations awake) opens no system map, sells no drive and plays no exit beat. WREN says `closed.home_line` once, the card shows `closed.home_step` ("Go home") with the beam on the home base's signal tower (the rocket, from a far base), and with Lumi within `HomewardDirector.HOME_R` metres of it the finale plays (`story/bloom_finale.gd`, its `LINES`), then the credits, then the end card once per save (`closed.card`: title, line, hint; `ui/to_be_continued.gd`). After it: free play. Tech from a closed planet caps nothing and the research that needs it is left out of the tree. Play it: `--fresh --orbit --no-intro --close-planets --walk-travel --walk-travel-ending`.
Tests: `tests/test_v7play.gd`, `tests/test_one_planet_ending.gd`. New text in `closed` needs its six translations (docs/LOCALIZATION.md).

## Yard machines and landmarks (v6yard)

**Picture signs and machine paint: `data/machine_art.json`.** Every yard machine carries a round
sign with one pictogram and no words, so a small child can tell what it does.

| To change | Edit |
|---|---|
| Size, face and ink colour of every sign | `signs.defaults` (`size` in metres, colours `#rrggbb`) |
| One machine's picture, rim colour, accent colour, size | `signs.<machine>`: `icon` (`wrench`, `bin`, `bale`, `belt`, `leaf`, `signal`, `bot`, `parts`, `locker`, `rocket`), `rim`, `accent`, `size` |
| Remove a machine's sign | `signs.<machine>.show: false` |
| Height of the bin's and the composter's sign | `signs.trash_bin.post_height`, `signs.composter.post_height` |
| The baler's paint (body, press head and hopper, crosshead) | `baler.body`, `baler.press`, `baler.trim` |
| The belt drive's paint (frame, motor) | `belt.frame`, `belt.motor` |
| The recycler's paint (housing, hopper, smelter) | `recycler.body`, `recycler.hopper`, `recycler.kiln` |
| The repair cart by the crashed pod (shown from the first upgrade until the planter stage) | `pod.service: false` removes it; `pod.cart`, `pod.cart_trim`, `pod.cone` colour it |
| The pod's cabin seen through the open hatch (inner wall, wall pads, cradle, frame, console, floor, screen, lamps) | `pod.cabin_wall`, `cabin_pad`, `cabin_seat`, `cabin_frame`, `cabin_console`, `cabin_floor`, `cabin_screen`, `cabin_lamp`; how bright the light out of the door is per repair stage: `EscapePod.CABIN_LIGHT` in story/escape_pod.gd. Look: `res://tools/yard_lineup.tscn -- --shots=pods [--night]` |

Machines: `workbench`, `trash_bin`, `baler`, `belt`, `composter`, `signal_tower`, `locker`, `bot_bay`, `shuttle`, `fabricator`, `recycler`.
Code: `systems/camp/machine_art.gd` (signs, baler, belt drive, pod cart), `systems/camp/yard_art.gd`
(the other machines). A new pictogram is a new case in `MachineArt._icon`.
The data colours the picture: the face, the ink, the accent and the thin `rim` line round the face.
The ring, hood, post and stalk that hold it are a model (`assets/yard/signs.glb`, built by
`tools/yard_build/machines/signs.py`; `MachineArt.dress` hangs it under every sign and scales it
to `size`). Look: `res://tools/yard_lineup.tscn -- --shots=signs,signs_close,signs_other,signs_far`.

**Machines with character: `data/machine_moods.json`** (story/machine_moods.gd). How many loads, sales and
bench visits lie between two reactions (`loads_gap`, `sales_gap`, `visits_gap`: [least, most]), how long
between two knocks in a Bot Bay that is building (`knock_gap_s`) and how often one of them is the claw
(`claw_every`), how near Lumi must be (`see_m`, `pass_m`) and how loud they are (`volume_db`). The burp of the
first load, the first bale's needle and the first drawer play once a game (`flags.machine_moods.done`). What
Lumi and Juno say about them is in `data/banter.json`. Nothing here touches pay, prices or timing.

**Hub landmarks: `data/landmarks.json`.** Which hub has which landmark stays in
`data/planets.json` (`hubs[].landmark.kind`, see "Hubs" above). This file is how each kind looks.

| To change | Edit |
|---|---|
| A landmark's two colours | `kinds.<kind>.main`, `.accent`: a kit colour name (cream, white, teal, mint, sky, navy, orange, yellow, red, olive, slate, plum) or `#rrggbb` |
| Its size | `height`, `radius`, `tank_height` (water tower); `height`, `wheel_radius`, `blades` (windpump); `span`, `height`, `run` (crane); `height` (mast, stack, lighthouse); `radius`, `gondolas` (wheel); `height`, `jib` (tower crane); `length` (bus) |
| How fast the fan, the wheel or the radar turns once the hub is awake | `kinds.<kind>.spin` (radians a second, 0 = still) |
| The wheel's gondola colours | `kinds.ferris_wheel.gondola_a`, `.gondola_b` |
| The room a landmark keeps clear of junk and buildings | `kinds.<kind>.foot` (metres) |
| Go back to the old thin model for one kind | `kinds.<kind>.kit: false` |
| A different look on another planet | `planets.<planet>.<kind>`: any of the keys above; what is left out comes from `kinds` |
| Which look a hub level gives | `states`: the look from that level upward (`broken` is dark and still, `repaired` and `restored` are lit and turning) |

Kinds with a kit model: `water_tower`, `windpump`, `crane` (a gantry crane), `radio_mast`,
`ferris_wheel`, `smokestack`, `tower_crane` (its jib turns), `old_bus`, `lighthouse`. On planets other
than Verdance's city biome the old thin models still stand.
Code: `planet/sites/hub_landmarks.gd` (models), `planet/sites/hub_landmark_node.gd` (state, lights,
turning). Check the numbers with `godot --headless --path . res://tools/machine_stats.tscn`
(triangles, draw calls and build time per model), and look at them with
`res://tools/yard_lineup.tscn -- --shots=v6 --lm-state=broken|repaired|restored --out=screenshots/yard/v6`
(rendered; one picture per machine and landmark).

## The walk to the second base: who stands by the road

`data/road_folk.json` (code `planet/sites/road_folk.gd`, looks `planet/sites/road_folk_props.gd`): the gnome, the scarecrow, the
telephone, the trolley, the three signs and the wind-up robot beside the road to Garden Row. `at` is each one's share of the way,
`side` its metres from the middle of the road (keep it between 3 and 5.2: past the asphalt, inside the strip kept clear of heaps).
`say` / `take` / `home` are bubbles as in `data/banter.json`, said once a game and only while play is free. Also there: how far and
fast the trolley rolls (`roll_m`, `speed`), when the telephone rings and stops (`ring_m`, `hush_m`, `again_m`) and how fast the
robot walks (`speed`; `away_speed` and `away_max_m` while nobody is near). The state is `GameState.flags.road_folk`.

## What wants a lift on the later planets

`data/planets/<id>/road_folk.json` (code `planet/sites/road_folk_lifts.gd`, looks `planet/planets/<id>/road_folk_props.gd`): two old
things on each later planet, standing on a crate by a road with a sign that names the base they long for. Taken along with E, each
gets off in the yard of that base. Like the gnome they pay nothing.

| To change | Edit |
|---|---|
| Where one waits and where it wants to go | `from`, `to`: the bases' `site` in the planet's `planet.json`; `to` is a far base, and no two on a planet share it |
| How far from the pad it stands | `out_m` (70 to 175; at Ochre's and Anvil's first base the roads begin only 146 m out). The place itself is looked for once and kept in the save: a road's verge, else any dry open ground, never on a race course. Tidewell's roads begin 175 m from a base (225 m at the first), so its two stand on open ground |
| What Lumi and Juno say | `say` (first seen), `take`, `home`: bubbles as in `data/banter.json`, under 60 letters |
| A new one | an entry in the file, and its looks in the planet's props file: `make(id, home)`, at most 0.45 m to each side, and `move(...)` |

The state is `GameState.flags.road_lifts`. Look at one: `-- --fresh --orbit --no-intro --orbit-planet=ochre --road-folk=boat`, and at home with `--road-folk-home` as well.

## A new planet (v7planet)

`data/planets.json` `_default` is what every planet gets; a planet block (`"<id>": {...}`) repeats only what it changes: `name`, `globe` (`frequency`, `hub_count`, optional `seed`: the size), `site_kit` (`towns` or `prefab`), `look.ground` (ground textures and colour multipliers), `hub_defaults`, `hubs`, `hub_steps` (`generated`: the card's fly/wake/rocket steps come from the planet's `hubs[]`; Verdance keeps `shared`). `"dev": true` makes a test planet that only `--orbit-planet=<id>` reaches.
The step-by-step recipe, the per-planet blocks in the other files (`landmarks.json`, `life.json`, `sound.json` with `"like"`, `songs.json`, `homeward.json`) and the checks (`tools/planet_smoke.sh <id>`, `tests/test_planet_data.gd`) are in docs/NEW_PLANET.md; its worked example is the dev planet `testworld`.

## Story arc: fuel, power and each planet's story (v7arc)

`data/story_arc.json` holds the story spine across the planets (docs/STORY_ARC.md). Home needs
`home.fuel` and `home.power`; each planet's `planets.<id>` block says what it gives (`gives`), its
one-line reason to go (`reason`), the question it leaves open (`question`), and WREN's lines on the
first rocket landing (`arrive`) and at its exit beat (`leave`). A planet gives its fuel and power
once, when its way onward opens (`leave`: Verdance's in `data/homeward.json` `planets[0]`, the others' in
`data/planets/<id>/homeward.json`; without one, at the clean share `chart_at`).

| To change | Edit |
|---|---|
| How much fuel and power home needs | `home.fuel`, `home.power` (must equal the sum of all `gives`) |
| What a planet adds to the meters | `planets.<id>.gives` `{fuel, power}` |
| The "why go" line on the map and in WREN's "next" line | `planets.<id>.reason` |
| WREN on the first rocket landing / at the exit beat | `planets.<id>.arrive` / `planets.<id>.leave` (1–2 short lines) |
| The meter and line formats | `home.meter`, `home.home_line`, `home.next`, `home.gives_text`, `home.gave_text`, `home.full` |
| The line after the last planet | `cradle.reason` |
| What the final Homeward rocket needs | `data/homeward.json` `drive` tier 7: `requires_home: true` (the meters full). `requires_relics` / `requires_system` still work as gates if you want 100% back as a must |

`from` and `answers` are notes for whoever builds the planet; they are not shown yet. A
new planet needs only its block (keyed by its id in `data/homeward.json`). After changing text, run
`python3 tools/extract_strings.py` and fill the six languages (docs/LOCALIZATION.md). Check with
`godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_story_arc.gd -gexit`.

## Verdance's film at 100% (the lights on the Wend)

Every number is in `story/finish/verdance_finish.json`; `_doc` in it says what each means.

| To change | Edit |
|---|---|
| When a shot starts, its camera | `shots`: `at`, `from`, `to` (`via` bends the move), `look_from`, `look_to`, `fov`. Keep `found` and `now` the same camera |
| When the river turns, how slowly | `turn`, `dissolve_s` |
| How fast green, windows and lamps spread from Lumi | `waves`: `[second, metres]` |
| How many windows are lit | `lit`: `front` (by the river), `back` |
| How dark it is | `hour` (0.75 = sunset); the dead river's grey: `grey` |
| Sounds and WREN's two lines | `cues`, `lines` (the words are `LINES` in `verdance_finish.gd`) |

## The opening film (v9intro, rewritten and re-shot by v11film)

The film a new game opens with is a shot table: `data/intro_shots.json`. `story/intro.gd` plays
it; nothing about timing or cameras is in code. Shots play in the order they are listed.

| To change | Edit in `data/intro_shots.json` |
|---|---|
| How long a shot lasts | its `dur` (seconds). A shot grows by itself when a language's subtitle lines need longer to read, so `dur` is the shortest it can be |
| Where the camera starts and ends, and what it looks at | `cam.from` / `cam.to` and `cam.look_from` / `cam.look_to`: `[x, y, z]` offsets from `cam.anchor` / `cam.look_anchor` (`""` the set's origin, `ark`, `pod`, `lumi`, `glim`, or a yard anchor such as `bench`, `bin`). `"frame": "pod"` turns the offsets with the landed pod (x right of the door, -z out of the door) |
| How the move feels | `cam.ease`: `linear`, `in`, `out`, `inout`, `in_cubic`, `out_cubic`, `out_quint`, `inout_cubic`, `smoother` |
| The lens | `cam.fov` `[start, end]` in degrees (a push-in is a smaller end value) |
| The light on the planet (the hour the film shows) | top-level `film_sun`: `time` is the local time the film's on-planet shots are lit at (0.28: a low golden sun after dawn; the game lands at 0.32), `ease_from` the shot from which the sun climbs to the game's own hour, reached on the last frame. Only the suns' direction moves (SkyDirector.film_sun); the clock and the save do not |
| Hand-held sway, a tilted horizon, a lagging aim | `cam.hand` (degrees), `cam.roll` `[start, end]`, `cam.look_lag` (seconds the aim trails a moving subject) |
| A cut, a dip to black, a fade to white | `fade_in` / `fade_out` seconds and `fade_col` `[r, g, b]`; none = a hard cut |
| The warm cloud deck the pod falls through (`reentry`, `sky`) | the shot's `p.cloud`: `[[second, amount], ...]` (1 = inside the cloud, nothing else shows; eased between keys), `cloud_sun` `[u, v]` where the low sun glows in it on screen, `cloud_focus` `[u, v]` the point the banks stream out of, `cloud_deck` 1 when it is seen from above (it rises up the frame). Only the film's overlay draws it (`story/film_cloud.gdshader`, its colours are uniforms there); it is gone when the film ends or is skipped |
| When a line is said | `lines`: `[[second, key]]`; the keys are `Intro.lines()` in `story/intro.gd` (the last two come from `data/objectives.json` `brief`, which is also what WREN says if the film was skipped) |
| A sound | `sfx`: `[[second, sound, pitch, dB]]`; only the built-in sounds exist (`autoload/Audio.gd`: thud, crunch, whoosh, roar, siren, groan, steam, hydraulic, clunk, servo, beep, blip, buzz, clink ...); an unknown name plays a blip |
| When something happens in a shot | `cues`: `[[second, name]]` runs `_cue_<name>` in `story/intro.gd`; a negative second counts back from the shot's end |
| Numbers a shot's code reads (speeds, start points, when the hatch opens) | the shot's `p` block (in any space shot `fill` scales the planet's warm bounce light from below, which lights the ark and the pod but not the planet: 1 is normal, `apart` looks up at the ark's belly and uses 3.2; `sun` [x, y, z] is the way the sunlight travels in that shot, the one key light (a film cheats it per shot; `planet` lights Verdance from behind its left limb for a soft terminator); `fill_dir` [x, y, z] turns that fill (the way its light travels); `motes` 0 hides the drifting specks, which only the storm and the fall need) |
| Where Lumi stops outside the door, where the game starts, and what Lumi faces there | top level `door_spot`, `end_spot` (pod frame) and `end_face` (a yard anchor; `bench` = the old workbench, the first job) |
| The letterbox | top level `letterbox_px` |

Two camera modes do more than a straight move: `"mode": "orbit"` circles `center` (`angle`
`[start, end]` in degrees from its front, 180 = behind it; `radius`, `height`, `look_up`, `ahead`),
and `"mode": "handoff"` ends exactly on the game's own camera (keep it last: it is what makes the
hand-over to play seamless). After editing, run `python3 tools/intro_table_fmt.py` to keep the
file's layout.

The story the shots tell, in order (the lines are WREN's; there is no narrator):

| Shots | What is seen | Line |
|---|---|---|
| `planet` | dead Verdance, the ark small above it, the title | none |
| `window`, `ark`, `tend` | Lumi at the garden dome's glass looking down; the ark and its lit decks; Lumi humming to the tray | WREN asks about a landing spot, explains why the families sleep and recalls the garden Lumi promised. |
| `omen`, `storm`, `hit` | a streak past the glass; meteors; the engines die; the dome breaks | WREN warns Lumi away from the glass. |
| `breach`, `seal`, `release`, `apart` | air and leaves pour out; Lumi takes the tray to the pod; the pod sinks out of the room and drops from the keel; from beside the falling pod, the ark (burning, smoking, bleeding air) sails on and shrinks away | Save the tray. WREN releases the pod, loses propulsion and promises to find Lumi. |
| `reentry`, `sky`, `impact`, `dust` | the fall and the crash, then quiet | none |
| `hatch`, `look` | eyes in the dark cabin, out of the door, 4% battery, a world of trash | none |
| `voice`, `bench`, `alone`, `handoff` | WREN gets through once and is cut off; Lumi turns to the old workbench; the camera settles behind it | the two `brief` lines |

The song (`audio/songs/fall_of_lm1.mp3`) has its loudest hits at 2.5, 41.5 and 76.5 s (measured:
level jumps in 0.1 s steps). The title comes in on the first, the dome breaks on the second and
the pod hits the ground on the third (English timings; a language with longer lines drifts by a
second or two). If you change a `dur` before one of those, take the same time off a later shot.

A new shot needs a row in the table and, in `story/intro.gd`, `_in_<id>()` (sets the shot up from
nothing) and, if things move, `_run_<id>(lt, u, delta)`. Rules the tests hold
(`tests/test_intro_film.gd`, `tests/test_v11film.gd`): every line of `Intro.lines()` is said once
and in order, and all of them are WREN's; no shot goes back off-world after the first `world` shot
(the game's own pod is placed at the crash); the last shot is the hand-off.

What is in the pictures:

- The ark: `story/cradle_ship.gd`, built in code (hull profile `PROFILE`, the dome, the ring, the
  engines). `alarm`, `thrust`, `power` (how many windows are lit) and `breach` (the hole in the
  dome) are what the storm changes; from the engine hit on, every shot of the ark calls
  `Intro._ark_wounds` (fire, grey smoke and sparks out of the engine block, the dome venting air
  and leaves). Its plates and windows are `art/shaders/ark_hull.gdshader`, the
  dome's glass and its damage `art/shaders/ark_dome.gdshader`. Look at it alone:
  `... godot --path . --rendering-driver opengl3 res://scenes/ship_preview.tscn -- --ship-view=ark --out=screenshots/v11/ship/ark`.
- The seed vault (the inside of that dome): `story/space_stage.gd` `_build_vault` (plants, lamps,
  the planter table, the pod bay; `vault_breach`, `vault_wind`, `vault_power`).
- The pod: `story/escape_pod.gd` (`PROFILE` is its outline; legs in `_build_fins`). The same model
  hangs under the ark, falls in the film and stands in the yard. Look at it alone:
  `... res://tools/yard_lineup.tscn -- --out=screenshots/v11/pod/a --shots=pod,pod_q0,pod_in0`.

Watching it again: the pause menu shows "Watch the opening again" for the first
`Intro.REWATCH_S` seconds of play (30 minutes) while Lumi is within `Intro.REWATCH_NEAR_M` metres
of the pod (120 m: the film is shot round the pod); the Codex has the same button for good. While
it plays the game is stopped (the tree is paused), a stand-in plays Lumi and the film uses a pod of
its own, so the save and the world cannot change (`tools/check_rewatch.sh`).

**The ending of Verdance** (`story/verdance_ending.gd`, class `VerdanceEnding`). There are two films in that file. With the other
planets open, as now, the "onward" one plays: Lumi looks up from the work, the yard as it was and as it is now,
Verdance from the Cradle, Lumi again and the title. Its tables are `ONWARD_LINES`, `ONWARD_TITLE` and `PARTS`.
`story/ending_watch.gd` starts it at Landing Yard once 15% is clean and WREN has said his exit lines. Then come the
numbers of this save, the credits and a card that points at Ochre.

The other film is for a game that ends on Verdance (`--close-planets`): the Cradle comes
home to Verdance. It answers the opening's last line ("I will find you"): five shots in the live
world (behind Lumi; a long lens on one moving light in the sky; the ark coming down over the town;
close on Lumi; high and wide with the title), WREN's six lines, then the credits, and the game
carries on with the ark at rest over the town. Everything is in tables at the top of the file:
`LINES` (second, text, seconds), `SHOTS` (start second, camera from/to and look from/to as offsets
from Lumi with -z toward the ark, lens), `PARK` / `FAR` (where the ark rests and comes from),
`DESCENT` (when it starts down and when it is at rest). The travel code starts it with
`VerdanceEnding.play(world)`; `VerdanceEnding.playing` is true while it owns the screen. See it:
`... godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 10 -- --fresh --orbit --no-intro --close-planets --verdance-ending=4 --quality=1 --intro-frames=screenshots/g8/end/x --intro-every=5`
(without `--close-planets` it is the onward film; headless without `--intro-frames`: `[ending]` lines). Rules held by `tests/test_verdance_ending.gd`:
lines never overlap, none names another planet or a later update, the ark is at rest before
"Welcome home, Lumi."

See it (nobody can watch it in real time in the cloud box, so it is rendered as frames):

- Off-world shots, no planet needed (about 6 minutes for all of them):
  `xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 10 res://tools/intro_preview.tscn -- --intro --quality=1 --intro-frames=screenshots/v11/intro/x --intro-every=5`
- The whole film, or from one shot on, in the real game (one render at a time, about 12 minutes):
  `... godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 10 -- --fresh --orbit --intro --intro-shot=sky --quality=1 --intro-frames=screenshots/v11/intro/x --intro-every=5`
  (`--intro-at=SECONDS` starts anywhere; `--intro-to-t=SECONDS` stops the capture; `--fixed-fps`
  makes every frame the same slice of film time however slow the renderer is.)
- A rewatch in the real game, rendered: `... -- --fresh --orbit --no-intro --rewatch-at=20 --quality=1 --intro-frames=screenshots/v11/intro/r --intro-every=5`
- Contact sheets: `python3 tools/intro_sheet.py screenshots/v11/intro/x screenshots/v11/intro/sheet --cols 5 --rows 5 --w 384`
- The shot times for the current language: any run with `--intro` prints `[intro] shot <id> <start> - <end> s`.
- Skipping must leave the same world as watching: `tools/check_intro.sh` (five headless runs:
  watched, skipped at the start, mid-fall, just before the crash, at the hatch; `--quick` runs
  two and is part of `tools/check_exit.sh`).

The film's effects (meteors, blasts, puffs, torn leaves, the re-entry fire, the drifting specks)
live in `story/space_stage.gd` and three small shaders (`art/shaders/cine_glow`, `cine_puff`,
`cine_trail`); they are additive or alpha-blended, unshaded, with no screen-space tricks, so they
look the same on Forward+ and Compatibility. The planet seen from space is
`art/shaders/space_planet.gdshader` (its trash mottle, haze and sea) with its air in
`art/shaders/space_atmosphere.gdshader`. On the planet the film darkens the picture a little and
dusts the sky (`SkyDirector.film_dust`), easing back to the game's own look over the hand-off.

## The duck convoy

`data/ducks.json` has when it opens (`from_clean`, or all main bases awake), the free play between two sights (`first_s`, `other_base_s` at a base that has had none, `same_base_s`), how far from Lumi they stand (`near_m`), the order, every line, the size and speed of the convoy (`convoy`, `convoy_mps`; Lumi's count in `chats.count` must match) and what the last one pays (`reward_cubes`). What each sight looks like is in `story/duck_props.gd`. `[ducks] no spot here` in the log says why no ground suited.

## Treasures and hidden CDs (treasures)

Each world has one person's things to find, next to the silly curiosities (`data/eggs.json`). They live in
`data/treasures.json` under `planets.<id>`:
- `owner`
- `set` (the letter that opens once the set is whole: `title`, `body`, `done`)
- `cd_sites`
- `treasures[]`

Each treasure has these fields:
- `id`
- `site`: the base it lies at.
- `kind`: the model, built in `story/treasure_props.gd`.
- `reveal`: `clean` hides it under the trash until its hex is cleaned; `open` lies in the open.
- `max_m` (optional): how far from the pad it may lie.
- `near` (optional): only with `reveal` `clean`, `[x, z]` in metres from the pad, the corner of the base where its place is looked for first.
- `by` (optional): what it lies by, chosen in `story/treasure_places.gd`: `shore` (a hex that touches the water) or `high` (one of the
  highest near the base). Always on dry, level ground of the base's own island.
- `name`, `note` (written on paper on the shelf) and `hint` (shown while it is missing).
- `lumi` or `juno` (optional): one line of small talk once it is kept (Lumi thinks it, Juno says it aloud).

What other people left at a planet's later bases stands in `data/planets/<id>/treasures.json` with the same fields and an
`owner`. New ones go to the end of the list: the order is part of where a new game hides them. Their models are in
`story/things/<id>.gd`; Ochre and Tidewell have more of them in `story/things/<id>_more.gd`.

Notes follow the story voice in docs/STORY_VERDANCE.md: one real person, plain words. Top-level knobs:
- `glint_m`: how near Lumi must be for the amber glint.
- `use_m`: the E range.
- `min_spawn_m`: the distance kept from the pad.

A spot is chosen on the first visit to a base and saved in `flags.treasure_spots`, so it never moves. On worlds
whose bases have no name in the data, the spot also keeps the town name Lumi saw there, for the shelf.

`cd_sites` lists bases that each hide one CD. They take the world's CD songs that have a file, in song order, skipping the
first CD. Every further song stays a rubble drop (`planet/cd_finds.gd` skips only the hidden ones). A new MP3
therefore lands at a base while a site is free, and in the rubble after that.

The shelf is `ui/treasure_shelf.gd`, the first tab of Pause > Keepsakes, shown from the first find. Look at it without the
globe (rendered, about 20 s):
```
res://tools/treasure_preview.tscn -- --out=/abs/prefix --found=2 [--planets=rime] [--select=mitten]
```
In the game, `--treasure-at=ID --treasure-use=S` puts Lumi by a find and presses E at S s. ID is like `tin_rocket` or
`cd:clean_sweep`. Add `--orbit-hop=SITE` or `--orbit-planet=ochre` for finds elsewhere. Checks: `tests/test_treasures.gd`
and the real-input walk `--walk-treasures` (in tools/check_exit.sh).

## Town evenings (the parties of finished towns)

`data/town_evenings.json`: when all the land of a Verdance base is clean its crew waits by the landmark with a small party (once
per town, for as long as it takes), and at `half_at` (0.5) a washing line goes up by the pad. `cubes` is what a party pays (keep it
at a curiosity's level), `robots` how many stand there at each quality preset, `dance_s` the length, `use_m` the E range, `music_db`
the music box, `flags` the bunting's colours. Each town in `towns` (by hub id) has its `layout` (`arc`, `queue`, `ring`), its food
(`table`), own prop (`extra`), what the robots wear (`hats`), the washing (`line`) and its words; the models are in
`story/town_evening_props.gd`. The spots are chosen once and saved in `flags.town_evenings`. Checks: `tests/test_fun_parties.gd`.
The later planets have theirs in `data/planets/<id>/evenings.json`: [EVENINGS.md](EVENINGS.md).

## The old town clock (after Verdance's ending)

`data/town_clock.json`: once Verdance's ending is over, a stopped street clock stands on a pavement near the Landing Yard. Its four
figures lie in the streets; put back, they make it run for good. `clock` is how near and how far from the pad it may stand, `ring`
how far from the clock each figure lies, `from` when its part of the day begins, `notes` its few notes, `cubes` what it pays, once
(keep it at a curiosity's level). The models are in `story/town_clock_props.gd`. The places are chosen once, off the race
courses and the town party's ground, and saved in `flags.town_clock`. In any save, `--town-clock=N --town-clock-use=S` shows it. Checks: `tests/test_town_clock.gd`.

## The true ending (homecoming)

`data/homecoming.json` shapes the way home past the five worlds: how long each picture is, and per world the
camera, the sun, how the globe is turned and the rocket's path (its `_doc` explains every key). The other
pictures and all lines are in `story/homecoming.gd`; what stands on the sill comes from the save
(`story/finish/homecoming_shelf.gd`). Look at it without the globe, nothing is saved:
```
res://tools/homecoming_preview.tscn -- --fresh --quality=1 --hc-frames=/abs/DIR --hc-every=20 [--hc-part=climb,worlds,dock,vault,shelf,window]
```
`--hc-stills=0.4,5` draws only the five worlds at those seconds; `--hc-treasures=none --hc-relics=0`, `--hc-no-juno`
and `--hc-awake` (launched before all five were clean) show the other saves. Checks: `tests/test_homecoming.gd` and
`--walk-homecoming --watch-homecoming`.

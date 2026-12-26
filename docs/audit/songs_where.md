# Where the music goes

**The main theme can dominate without ever repeating immediately.** With the three starter tracks, two titles account for about 69% of background starts. With the full collection, only about one start in nine on Rime or Anvil belongs to that world. No base selects a different CD by name. The opening has an explicit recorded cue. The other films largely rely on the underlying score, effects or a deliberate pause.

Source audit for G117 at `c388e5221`. The relevant files are unchanged at `a90c1c7b6`. I checked catalogue entries, repository filenames, import sidecars, unlocks, selection and film calls. Fit here means the artist, setting and intended use agree on paper. The mix, playback, timing against the images and subjective fit need a listening pass. No audio was opened or produced.

## A release check comes first

The tree has **18** files under `audio/songs/` with matching import sidecars. Matching by filename, `docs/steam/music_rights.json` marks these seven **personal use only** — `clean_sweep.mp3`, `dune_caravan.mp3`, `fall_of_lm1.mp3`, `greenfall_main.mp3`, `morning_shift.mp3`, `strip_mine_shuffle.mp3`, `sunbaked.mp3`. The other eleven are OGG files listed as **own work, not yet re-rendered to confirm**. No ledger entry says `cleared`. The seven include the title, opening and first disc. The commercial check in `tools/steam/check_release.py` requires a cleared entry and nonempty evidence for each file by digest. This ledger cannot pass that check with these files. I did not validate the bytes, run the checker or certify rights.

## Recorded catalogue

Of the 92 authored rows in `data/songs.json`, **74** lack files in this tree. `Tunes.available()` skips missing files. There are no extra unlisted audio filenames in that folder. The table shows the 18 possible recordings before per-save checks. A file in the tree still needs to import and load.

| Group | Files | Titles |
|---|---:|---|
| Story | 2 | Greenfall (Main Theme) (start), The Fall of LM-1 (opening film) |
| Verdance | 8 | Sprout Step, Clean Sweep, Neon Gutters, Morning Shift, Old Town at Rest, Verdance in Bloom (55% restored), Harbor Lights †, Pocket Orbit † |
| Ochre | 4 | Sunbaked, Strip Mine Shuffle, Dune Caravan, Glass Dunes † |
| Tidewell | 2 | Salt and Sails, Low Tide Lofi † |
| Rime | 1 | Aurora Drift |
| Anvil | 1 | Ember Market |

† The additional saved flags are `jukebox_encore` for Harbor Lights, `egg_lost_cat` for Pocket Orbit, `race_oc_chase` for Glass Dunes and `race_tw_grand` for Low Tide Lofi. A secret also needs the first disc. The Fall of LM-1 is collectible on Verdance. Its intro cue can play before collection. Other ordinary finds follow their `found_on` world, with the early grants below.

| Player action or state | Eligible starts |
|---|---|
| Title | `Tunes.setup_title` requests the main theme first on process launch. The saved pool uses start titles and found files. A new profile can have only the main theme, which can return after ending. Later choices use the main rule with equal weights among the others. Menu transitions use a 4 s crossfade. |
| New landing | Background picks stay off. The landing radio can play the main theme locally. The opening score is a separate path. |
| First find | At Verdance home after 270 eligible seconds the next suitable scoop brings Dune Caravan. There is also a fallback at twice that time if still waiting. The find grants Morning Shift too. Dune Caravan gets a direct play request before ordinary random choices. An existing Sunbaked first disc stays that save’s first disc. Migrated pre-rule saves can keep five earlier songs plus the theme. |
| Normal exploration | The ordinary picker requires the first CD. The configured delay after a load is 60–120 s, then 180–450 s between numbers. The latter starts with the outgoing 3 s fade. Voice, loading, pause and hush gates can delay a new start. There is no promise that a particular song will play in a given five-minute visit. |
| CD player | One chosen title can repeat. Shuffle uses `pick_any` on found files at equal weight, including the film and restored titles, with recent selections excluded while possible. It has no main-theme preference. Stop silences the selection. Returning to automatic playback restores the background rules. A scratched preview does not enter recent history. |
| Walking away | The first disc is portable. Juno’s Music upgrade makes other owned songs and Shuffle portable under `can_play_anywhere`. Otherwise the speaker is full to 4 m and falls to silence at 20 m. Walking out of the starter radio’s range after the first find returns it to automatic. This radius is separate from the base mood. |

See `planet/cd_finds.gd`, `systems/tunes.gd` (first CD, ownership and selection), `audio/tunes_director.gd` (drive, falloff and gaps), `systems/extras/radio.gd` (transport), `ui/tunes_picker.gd` and `ui/extras_cd_list.gd` (collections).

## All 66 bases

`audio/music_hooks.gd` samples roughly once a second. Near the home bin or a depot in this world it enters base mood below 9 m and leaves above 13 m. Base takes precedence over night. Outside, a time of day below 0.22 or above 0.80 selects night. `Tunes.fits` tests **explore** for both base and day. Ten catalogue entries have the night kind, **zero** of them have files. Thus all three moods currently give the same recorded pool at a fixed restoration level. The underlying procedural director can still distinguish them when audible.

| World | Sites sharing that rule | How specific is it? |
|---|---|---|
| Verdance (10) | Landing Yard, Garden Row, Gantry Works, Signal Heights, Fairground, Stack Works, Bus Depot, Crane Court, Tank Hill, Lake Light | Garage pop, tram, club, piano and ferry references support town life. Old Town at Rest is as eligible by day as by night. |
| Ochre (8) | Old Haul Depot, The Fallen Wheel, Spring Terraces, Bench Cut, Mirror Field, Truck Stop OH-7, Slag Dunes, Sun-Glass Flats | The convoy and strip mine have local counterparts. The fourth track depends on a race. |
| Tidewell (12) | Saltpan Landing, North Quay, Corran Rig, The Ore Barge, Coral Reach, Bell Moorings, Pim's Hill, Old Ferry Dock, Kelp Shallows, Tern Rocks, Sunk Pier, Far Rig | The two nautical tracks fit, but the second is a race unlock. No separate harbour or offshore programme. |
| Rime (16) | Drill Camp, Thaw Springs, Derrick Nine, Lantern Lake, Melt Works, The Borehole, Glasshouse Ridge, Snowcat Depot, Relay Ridge, Cold Store, Mess Hall, Ice Road Halt, North Shaft, Ferry Cut, Weather Hut, Pipe Bend | One aurora association for a lake, pump house, mess hall and the rest. There is no recorded night or indoor change. |
| Anvil (20) | Cinder Gate, Coilworks, Furnace Row, Tipple Junction, Slagback Quarry, Stillwater Towers, Barge Cut, Bucket Bend, Raincatch, Kiln Street, Switchback Yard, Roundhouse End, Blackglass Cut, Pipe Orchard, Twin Flues, Ribbon Mill, Tallstack, Lantern Court, The Pour, Old Smelt | One local market association across all 20 sites. No switch from an idle furnace to a working one. |

Most ordinary tracks remain eligible away from their own planet at weight 0.12. Verdance treats Sunbaked, Strip Mine Shuffle and Dune Caravan at full weight as guests. Verdance in Bloom joins only on Verdance at restoration ≥0.55. No other restored title has a file. The main theme has a separate first draw, so treating it as an ordinary story weight of 0.5 would understate the repeats.

## How quickly do titles come back?

A 0.60 chance when eligible is **37.5% of all ordinary starts** in the long run when there are at least two other eligible titles. The main theme is ineligible after itself. If its start share is p, then p = 0.60 × (1 − p). With the starter collection the other two titles have equal weight on Verdance. Each gets about 31.25%. That gives the top pair 68.75% by symmetry.

| Fixed pool for one run | IDs | Main % | Own planet % | Top two % | A–B–A % | A–B–A–B % |
|---|---:|---:|---:|---:|---:|---:|
| Verdance, first three | 3 | 37.60 | 31.15 | 68.85 | 51.34 | 26.63 |
| Verdance, six legacy starters | 6 | 37.60 | 24.98 | 50.14 | 22.68 | 0.00 |
| Verdance, all held below 55% | 16 | 37.60 | 40.16 | 43.41 | 22.68 | 0.00 |
| Ochre, all held | 16 | 37.60 | 36.66 | 46.79 | 22.68 | 0.00 |
| Tidewell, all held | 16 | 37.60 | 20.45 | 47.84 | 22.68 | 0.00 |
| Rime, all held | 16 | 37.60 | 10.69 | 48.29 | 22.68 | 0.00 |
| Anvil, all held | 16 | 37.60 | 10.66 | 48.27 | 22.68 | 0.00 |
| Verdance, all held from 55% | 17 | 37.60 | 42.16 | 42.94 | 22.68 | 0.00 |
| Manual Shuffle, all held on Verdance | 18 | 5.62 | 44.51 | 11.27 | 0.00 | 0.00 |

Own planet excludes the theme and guests. The top pair is the two most frequent individual IDs, even if separated by other songs. The last two columns count overlapping runs of any two alternating IDs ending on a given start. Immediate repeats were zero in these runs. With just one other song the ordinary rule forces alternation. With only the theme and its last play remembered, automatic selection can return an empty ID instead.

**Reproduction.** I modeled 200,000 successful starts per row from empty history with a 32-bit xorshift stream reset to 117 (left 13, unsigned right 17, left 5, use the unsigned result divided by 2³²). Iterate IDs in catalogue order, skipping files missing or ineligible. Follow `Tunes.pick_next → pick_main_rule → _weighted`. Roll for the main only when eligible, then one weighted draw on the rest if needed. Before that draw scan the most recent history entries up to half the non-main pool size rounded down, minimum one, stopping when one candidate remains. Even a theme entry consumes a history position. Keep the last six distinct-in-succession starts as in `audio/tunes_director.gd::_start`. With two alternatives only the last entry is inspected, so a theme in between can bring back the same other track. Manual Shuffle uses `pick_any` directly on all owned IDs. This models frequencies, with no claim to reproduce Godot’s random sequence, song durations, play time or the state of an actual player save. In play `_recall_last` can seed an empty history with the saved last ID.

## The other radio list

`data/radio.json` has 14 different **procedural IDs**. Four names overlap the recording list. The two unlock paths are independent. The recorded CD screens list only the recording catalogue and can further hide discs from closed worlds.

| World | First condition | Higher base level or separate condition |
|---|---|---|
| Verdance | Sprout Step by default | Clean Sweep at 10 cleaned hexes |
| Ochre | Sunbaked on visit | Dune Caravan at level 3, Mirage at 5 |
| Tidewell | Tradewinds on visit | Tidepools at 3, Skipping Stones at 5 |
| Rime | Hoarfrost on visit | Aurora at 5 |
| Anvil | Foundry Heart on visit | Ash Choir at 3, Red Engine at 5 |
| Story | Homecoming | `homecoming` stat at least 1 for radio access |

`Radio.play` can still call `Audio.play_track` for a legacy ID. `audio/music_director.gd::_pick_track` prefers that forced ID, then Homecoming, then planet and activity. Exploration can choose an active track. Calm Verdance uses generative moods. **Selection and audibility are separate.** During ordinary play `audio/tunes_director.gd::_wants_hush` reserves the silence before the first CD and between songs when at least one owned recording fits, usually the main theme. `autoload/Audio.gd` disables the procedural director during that hush. A restored legacy selection could be marked as playing while its director is muted. This needs a full audio-path check, beyond a direct track-selection test.

## Films and changes of scene

`story/cine.gd` sets and clears cinematic mood. In a non-explore, non-base, non-night mood the recorded director normally fades ordinary playback over two seconds. The procedural score, local sounds, ducking and explicit hush are separate. Only the opening has a matching recorded moment. No row supplies `base_restored`, `launch` or `ending`.

| Moment | What the source requests | Check in a listening pass |
|---|---|---|
| Opening and replay | `story/intro.gd` requests `intro_start`. The Fall of LM-1 is the only intro match. A busy voice can defer it. | First entrance against WREN and the cut back to the world. |
| Base fully restored, first sprout and Bloom finale | `audio/music_hooks.gd` asks for the empty `base_restored` pool at district completion. `story/first_seed.gd` and `story/bloom_finale.gd` use cinematic and event cues. | Keep the small success sounds legible. Expect no dedicated CD at the district threshold. |
| Rocket departure | `automation/rocket.gd` calls `play_moment("launch")` and sets cinematic mood. | With an empty pool, check the transition to flight effects. |
| TV visions on all five worlds | `story/vision_player.gd` explicitly hushes music, then releases it. | Silence is intentional. Check a skip restores the prior mix. |
| Verdance finish | `story/finish/verdance_finish.gd` uses Cine and ducking until `music_from`, then releases the duck for the last shot. | Check the last shot has an audible bed to reveal. |
| Ochre finish | `story/finish/ochre_finish.gd` uses Cine and shot-specific stings. | Check the timing between cue and cut. |
| Tidewell finish | `planet/planets/tidewell/finish_film.gd` ducks the music and calls stings in the wordless sequence. | Preserve the space for the pictures and their sounds. |
| Rime finish | `planet/planets/rime/rime_finish.gd` stages the lake sequence with Cine. | Check lake ambience at the transition. No named CD is tied to this shot. |
| Anvil finish and home light | `planet/planets/anvil/finish_show.gd` repeatedly ducks during Cine. `home_light.gd` separately hushes music. | Test both exits, including skip. |
| Verdance ending, Homecoming and credits | MusicHooks gives `VerdanceEnding.playing` the Homecoming mood. `story/homecoming.gd` also requests it. The empty ending CD pool leaves the procedural Homecoming path. `ui/credits_roll.gd` keeps film sound active while paused. | Check the sustained transition, then the return of ordinary music after credits. |

## Five decisions for the next sound pass

1. **Resolve commercial clearance first.** Replace or substantiate the seven restricted files and verify each owned render against its sources. Run the release check with evidence for the actual deliverables. Retest the title, intro and first find after any replacement.
2. **Test one legacy radio selection through the whole mix.** Load a legacy ID with the main theme owned. Observe the selected ID, director enabled flag and output during a song gap, then after Stop and after leaving. If that selection remains supported, give it an explicit handover and return.
3. **Compare starter repetition with one more early local choice.** Keep the signature title and first find. Measure four-start alternation again before changing global odds. Lowering the main chance alone to 0.40 in a separate full Rime simulation took the theme to 28.8% but moved local starts only to 11.2%.
4. **Give later worlds a second local voice.** Prioritise cleared alternatives for Rime and Anvil, then Tidewell before the race unlock. Audition one calm option for a depot at night and a different one offshore or outdoors. Avoid a separate permanent loop at every base.
5. **Choose the intended silence at the three empty hooks.** For district completion, launch and ending, record whether the existing sting, effects or Homecoming already carry the scene. Check entry, skip and return with the radio on and off before assigning any extra cue.

# Soundtrack

## Seven owner-made songs from Suno

Made by the owner on Suno's free plan, Nov 2026. Free-plan songs are licensed for personal, non-commercial use only. Before a commercial (Steam) release, regenerate them on a paid plan, or replace them.

| File | Song | Prompt (docs/music/suno_prompts.json) |
|---|---|---|
| greenfall_main.mp3 | Greenfall (Main Theme) | Story themes |
| fall_of_lm1.mp3 | The Fall of LM-1 | Story themes |
| clean_sweep.mp3 | Clean Sweep | Verdance |
| morning_shift.mp3 | Morning Shift | Verdance |
| sunbaked.mp3 | Sunbaked | Ochre |
| dune_caravan.mp3 | Dune Caravan | Ochre |
| strip_mine_shuffle.mp3 | Strip Mine Shuffle | Ochre |

## Adding songs

No code needed. Put the file (mp3, ogg or wav) in this folder, or in a folder inside it named after a planet (`ochre/`, `rime/`). That alone is enough: a file with no entry in `data/songs.json` plays with the defaults (title from the file name, owned from the start, on its folder's planet, or everywhere from this folder). Add an entry to `data/songs.json` to set the title, artist, planets, moments, weight, volume trim and whether it is a CD to find. Then run `python3 tools/check_songs.py` to see what the game will do with it. Full notes: `docs/ADJUSTING.md`, "Music and sound".

The catalog includes playable and planned songs. Add missing recordings under the file names shown. Songs whose file is missing are skipped automatically: no CD drops for them and they are not on the CD player. Each intact CD is found on its artist's home planet.

| File | Song | In-game artist (home) | Group | Unlock |
|---|---|---|---|---|
| greenfall_main.mp3 | Greenfall (Main Theme) | The Cradle Farewell Orchestra (Verdance) | story (title) | start |
| fall_of_lm1.mp3 | The Fall of LM-1 | The Cradle Farewell Orchestra (Verdance) | story (cinematic) | CD on Verdance |
| sprout_step.ogg | Sprout Step | The Compactors (Verdance) | verdance (playlist) | CD on Verdance |
| clean_sweep.mp3 | Clean Sweep | The Compactors (Verdance) | verdance (playlist) | start |
| little_helpers.mp3 | Little Helpers | Lil' Rustbucket (Verdance) | verdance (playlist) | CD on Verdance |
| neon_gutters.ogg | Neon Gutters | DJ Recycle Bin (Verdance) | verdance (playlist) | CD on Verdance |
| morning_shift.mp3 | Morning Shift | The Compactors (Verdance) | verdance (playlist) | start |
| bale_by_bale.mp3 | Bale by Bale | DJ Recycle Bin (Verdance) | verdance (playlist) | CD on Verdance |
| rust_and_ribbons.mp3 | Rust and Ribbons | Professor Pianissimo (Verdance) | verdance (playlist) | CD on Verdance |
| old_town_at_rest.ogg | Old Town at Rest | Professor Pianissimo (Verdance) | verdance (playlist) | CD on Verdance |
| verdance_night.mp3 | Verdance Night | Professor Pianissimo (Verdance) | verdance (night) | CD on Verdance |
| verdance_in_bloom.ogg | Verdance in Bloom | The Cradle Farewell Orchestra (Verdance) | verdance (restored) | CD on Verdance |
| sunbaked.mp3 | Sunbaked | Two Suns Tango Orchestra (Ochre) | ochre (playlist) | CD on Ochre |
| strip_mine_shuffle.mp3 | Strip Mine Shuffle | Two Suns Tango Orchestra (Ochre) | ochre (playlist) | CD on Ochre |
| dune_caravan.mp3 | Dune Caravan | Two Suns Tango Orchestra (Ochre) | ochre (playlist) | CD on Ochre |
| glass_dunes.ogg | Glass Dunes | The Mirage Brothers (Ochre) | ochre (playlist) | CD on Ochre |
| sandglass.mp3 | Sandglass | The Mirage Brothers (Ochre) | ochre (playlist) | CD on Ochre |
| twin_noon.mp3 | Twin Noon | The Mirage Brothers (Ochre) | ochre (playlist) | CD on Ochre |
| mirage_night.mp3 | Mirage Night | The Mirage Brothers (Ochre) | ochre (night) | CD on Ochre |
| oasis_terraces.mp3 | Oasis Terraces | Two Suns Tango Orchestra (Ochre) | ochre (restored) | CD on Ochre |
| tradewinds.mp3 | Tradewinds | The Salty Buoys (Tidewell) | tidewell (playlist) | CD on Tidewell |
| hover_hop.mp3 | Hover Hop | The Salty Buoys (Tidewell) | tidewell (playlist) | CD on Tidewell |
| skipping_stones.mp3 | Skipping Stones | The Salty Buoys (Tidewell) | tidewell (playlist) | CD on Tidewell |
| salt_and_sails.ogg | Salt and Sails | The Salty Buoys (Tidewell) | tidewell (playlist) | CD on Tidewell |
| low_tide_lofi.ogg | Low Tide Lofi | Barnacle Bossa Trio (Tidewell) | tidewell (playlist) | CD on Tidewell |
| glass_lagoon.mp3 | Glass Lagoon | Barnacle Bossa Trio (Tidewell) | tidewell (playlist) | CD on Tidewell |
| tidepools.mp3 | Tidepools | Barnacle Bossa Trio (Tidewell) | tidewell (night) | CD on Tidewell |
| kelp_garden.mp3 | Kelp Garden | Barnacle Bossa Trio (Tidewell) | tidewell (restored) | CD on Tidewell |
| snowplow.mp3 | Snowplow | Static & the Streetlights (Rime) | rime (playlist) | CD on Rime |
| hoarfrost.mp3 | Hoarfrost | Static & the Streetlights (Rime) | rime (playlist) | CD on Rime |
| crunch_ice.mp3 | Crunch Ice | Static & the Streetlights (Rime) | rime (playlist) | CD on Rime |
| aurora_drift.ogg | Aurora Drift | Static & the Streetlights (Rime) | rime (playlist) | CD on Rime |
| ringlight.mp3 | Ringlight | Static & the Streetlights (Rime) | rime (playlist) | CD on Rime |
| frozen_harbor.mp3 | Frozen Harbor | Mittens McKenzie (Rime) | rime (playlist) | CD on Rime |
| long_night.mp3 | Long Night | Mittens McKenzie (Rime) | rime (night) | CD on Rime |
| thaw.mp3 | Thaw | Mittens McKenzie (Rime) | rime (restored) | CD on Rime |
| red_engine.mp3 | Red Engine | Smelter Skelter (Anvil) | anvil (playlist) | CD on Anvil |
| slag_run.mp3 | Slag Run | Smelter Skelter (Anvil) | anvil (playlist) | CD on Anvil |
| foundry_heart.mp3 | Foundry Heart | Smelter Skelter (Anvil) | anvil (playlist) | CD on Anvil |
| ember_market.ogg | Ember Market | Smelter Skelter (Anvil) | anvil (playlist) | CD on Anvil |
| red_dust_waltz.mp3 | Red Dust Waltz | Smelter Skelter (Anvil) | anvil (playlist) | CD on Anvil |
| magma_crawl.mp3 | Magma Crawl | Smelter Skelter (Anvil) | anvil (playlist) | CD on Anvil |
| ash_choir.mp3 | Ash Choir | Smelter Skelter (Anvil) | anvil (night) | CD on Anvil |
| iron_bloom.mp3 | Iron Bloom | Smelter Skelter (Anvil) | anvil (restored) | CD on Anvil |

## Two original bonus records

| Game file | Artist shown in the world | Duration | Tempo | Integrated level | True peak |
|---|---|---:|---:|---:|---:|
| harbor_lights.ogg | DJ Recycle Bin | 117.63 s | 86 BPM | −14.3 LUFS | −1.3 dB |
| pocket_orbit.ogg | Lil' Rustbucket | 108.86 s | 112 BPM | −13.9 LUFS | −1.0 dB |

These pieces were composed and synthesized for Greenfall with [compose_bonus.py](../../tools/compose_bonus.py). Rebuild with Python, NumPy, SciPy and FFmpeg using `python3 tools/compose_bonus.py` from the project root. The jukebox encore and Biscuit's reunion award them after Sunbaked. Finding either clue early preserves the discovery. The game checks the audio files before offering playback. Use `python3 tools/check_songs.py` to check metadata and available audio.

## Nine original old-world recordings

[The scores](../../tools/old_world_score.py) use the pre-disaster places and song titles in the game catalog. Run `python3 tools/compose_old_world.py` from the project root with NumPy, SciPy and FFmpeg to synthesize the recordings from scratch. No third-party samples or recordings are used.

| File | Duration | Tempo | Integrated level | True peak |
|---|---:|---:|---:|---:|
| sprout_step.ogg | 106.17 s | 115 BPM | -15.5 LUFS | -3.6 dB |
| neon_gutters.ogg | 112.67 s | 108 BPM | -15.5 LUFS | -3.6 dB |
| old_town_at_rest.ogg | 108.86 s | 70 BPM | -15.5 LUFS | -3.5 dB |
| verdance_in_bloom.ogg | 102.00 s | 105 BPM | -15.5 LUFS | -4.1 dB |
| glass_dunes.ogg | 126.00 s | 96 BPM | -15.4 LUFS | -3.3 dB |
| low_tide_lofi.ogg | 123.07 s | 82 BPM | -15.5 LUFS | -3.7 dB |
| salt_and_sails.ogg | 116.77 s | 104 BPM | -15.5 LUFS | -3.3 dB |
| aurora_drift.ogg | 136.91 s | 88 BPM | -15.5 LUFS | -3.6 dB |
| ember_market.ogg | 143.14 s | 98 BPM | -15.5 LUFS | -2.8 dB |

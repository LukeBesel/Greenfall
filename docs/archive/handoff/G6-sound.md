# Track G6 "sound": hand-off (paused 9 Dec)

Branch `game/sound`. Code head `55ea3987` (this note is the commit after it). Draft PR #92 is the
open PR of the branch. Base: `origin/wt/batch5` at `e2aa9d17` (merged in, fast-forward).
The tree compiles; nothing is left uncommitted.

Nobody can listen in the cloud container. Everything below is judged by measurement
(`tools/check_audio.py`, sound logs, mix captures), never by ear. Say so in every report.

## Done, tested and already merged into wt/batch5 (up to my `a110a4d1`)
- Review of `origin/codex/greenfall-audio-2026-11-26`; the sound audit of the first 30 minutes;
  music moods wired (base, far base, homecoming / ending film, film quiet).
- Turn queue: one musical event per 4 s (`Audio.play_turn`, `play_turn_now`, `music_sting`;
  data `sting_turns`, `sting_gap_s` in `data/sound.json`).
- Robot work sounds (`audio/crew_sounds.gd`), machines positional (`Audio.play_machine`),
  rain bed, first CD as a real CD in its case, bench_on, wake stinger, hex_done, focus on the UI bus.
- `tools/check_audio.py`: 275 built-in sounds, 0 failing at the last dump.
- Heal score (PR 16) stays OFF until the owner answers. Verdance only; no work on other planets.

## Done in `55ea3987`, NOT yet merged by the integrator, only partly measured
The integrator approved three first-minutes items:
1. Step ding dropped when a coin played in the last 0.5 s (`sting_turns.coin_first_s`;
   `Audio.play` records `_coin_s` and cancels a waiting "chime" turn; `Audio.play_turn` drops it).
2. Lumi's start/stop squeak rarer, varied, quieter (`variety.chance` `lumi:squeak` 0.45,
   `sound_db` -6, `pitch_spread` 0.12; `SoundCfg.chance`).
3. Full-chest buzz once until the chest's fill changes (`variety.once_until` `chest:buzz`,
   `Audio._once_said`, `Audio.reset_once("chest")` from `MusicHooks._on_chest_changed`; level -3 dB).
   One-argument change in G9's file: `player/patch.gd`, the full-chest `Audio.play("buzz", ...)`
   call now carries the tag `"chest"`.

Tests: `tests/test_sound_variety.gd` (13 pass, three new), `test_sound_mix.gd` (11),
`test_audio_quality.gd` (14), `test_planet_audio.gd` (20). The full `tools/run_tests.sh` was NOT
run on this commit.

Measured with `--walk-opening --walk-opening-no-reload --sound-log`, then `check_audio.py --repeat`.
The "after" walk was stopped early by the pause (231 game seconds, about 3.5 min of log), so the
numbers are from a shorter run than "before":

| sound | before | after (partial run) |
|---|---|---|
| lumi:squeak | 8.9 /min, gaps 5.0-6.4 s, cv 0.24, -15.4 dB | 7.4 /min, gaps 5.1-8.1 s, cv 0.31, -21.1 dB |
| chest:buzz | 5.8 /min, -8.6 dB | 4.8 /min, -11.0 dB: STILL REPEATING |
| other buzz (untagged) | (in the line above) | 1.1 /min, -12.0 dB |
| ding | 4.9 /min, shortest gap 0.81 s | 4.8 /min, shortest gap 0.60 s |
| repeat check | 0 failing | 0 failing |

## Half done / not verified (start here)
- **Chest buzz still repeats in play** (17 plays in the partial run) although the unit test passes.
  Likely cause, unchecked: `EventBus.compartment_changed` fires with a changing fill while the
  chest is full (so `MusicHooks._on_chest_changed` re-arms it), or the sound log counts dropped
  asks. Check `audio/music_hooks.gd` `_on_chest_changed` against who emits `compartment_changed`
  in `player/patch.gd`, and what `Audio.play` logs for a dropped ask.
- **Squeak fell only from 8.9 to 7.4 a minute**: the 5 s `min_gap` was already the limiter, so a
  45% chance on asks removes less than hoped. To make it clearly rarer, lower `variety.chance`
  or raise `min_gap` `lumi:squeak` in `data/sound.json`.
- **Coin-first ding drop**: unit-tested only. Not confirmed in the walk's log (find the first-cubes
  moment: `bin_spill` + `coin`, and check no `ding` follows within 0.5 s).
- The first-minutes table for the integrator was not sent.

## Next three steps
1. Fix the chest buzz re-arm, rerun the opening walk to its end, read `--repeat` again.
2. Confirm the ding drop in that log; tune the squeak rate.
3. Full `tools/run_tests.sh`, push, hand off to the integrator with the first-minutes table
   (name the `player/patch.gd` line).

## Commands
- After any merge: `godot --headless --import --path .` (else parse errors on new class names).
- One test file: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_sound_variety.gd -gexit -glog=1`
- Built-in sounds: `godot --headless --path . res://tools/dump_audio.tscn && python3 tools/check_audio.py`
  (delete `screenshots/audio_dump` afterwards).
- Walk and repeat check: `godot --headless --path . -- --fresh --orbit --no-intro --walk-opening --walk-opening-no-reload --sound-log=/abs/log.txt --save-dir=NAME`, then
  `python3 tools/check_audio.py --repeat /abs/log.txt` (about 25 minutes).
- Planet music: `tools/check_planet_music.sh`.

## Rules and open questions I worked under
- docs/archive/HELPERS.md: own files are `audio/**`, `autoload/Audio.gd`, `data/sound.json`,
  `systems/tunes.gd`, `tools/check_audio.py`, `tools/dump_audio.*`, `planet/cd_finds.gd`;
  small named changes elsewhere. Push only to `game/sound`. Never skip or loosen a test.
- Edit `data/sound.json` with small text edits; re-serialising it reformats the whole file.
- Owner (8 Dec): one planet, calm, restrained, never busy; looks and feel first.
- Open, reported, no action taken: streak text/ring (A5), far-base bench sound timing, the ending
  tune arriving about 37 s in, what music follows the credits when a CD is found (unchecked),
  the timing-dependent lake-edge `walk_opening_spots` failure (reported to the integrator / G9).

# Rime pacing: the long climb, measured 23 December 2026

Rime is planet 4. Anvil opens at 15% of the HUD measure (about 2,030 of 13,500 tiles). The target is
about 7 hours for a person from landing to 15%, taken as **280 test-player minutes**.

**Short answer: there is now enough to do, but Rime is still too short.** On the data in this branch the
test player reaches 15% at **165 minutes**, about 60% of the target. It was 77 to 81 before the long
card. What is left is the speed of the robots, which is not set in Rime's files (see the end).

## How it was measured

```
godot --headless --path . -- --fresh --planet-start=rime --orbit-planet=rime --orbit-arrive \
  --rocket-tier=3 --no-intro --autoplay --time-scale=8 --keep-report --clarity-log \
  --game-minutes=215 --save-dir=NAME --quit-after=20000
```

- One run (run 15) on this branch's Rime data, in a scratch copy that also had Tidewell's finds code,
  `"crew_work": 0.7` for Rime (team/lead has it, this branch does not) and
  `shared_requests/climb_bot.patch`. Without that patch the test player gets stuck on the new steps.
- `--orbit-arrive`: without it `--planet-start` lands with no rocket. `--rocket-tier=3`: a real player
  arrives with that rocket or a better one.
- One run is one sample. Earlier runs gave 176 (old base keepers), 221 and 203.5 minutes. **The last two
  are too long: in both the test player stood still at one step** (62 minutes at the Recycler; 20 minutes
  at Ferry Cut's outpost). In run 15 every base woke by its own steps, with no time-out.

## The card, step by step

"Shown" and "took" are run 15. "For 280" is "shown" stretched by 1.69: plain arithmetic, a guide for
tuning the robots, not a measurement.

| # | Step | id | shown at | took | for 280 |
|---:|---|---|---:|---:|---:|
| 1 | Clean 3 hexes | `rime_camp` | 0.1 | 3.0 | 0 |
| 2 | Build the signal tower | `tower` | 3.1 | 0.0 | 5 |
| 3 | Sell 40 bales for Ice | `rime_ice` | 3.1 | 2.1 | 5 |
| 4 | Fit the Heater | `rime_heater` | 5.2 | 1.3 | 9 |
| 5 | Fly to Thaw Springs | `hub_fly_2` | 6.5 | 4.2 | 11 |
| 6 | Wake Thaw Springs (base 2) | `hub_wake_2` | 10.7 | 13.6 | 18 |
| 7 | Find a CD | `rime_cd` | already done | 0 | |
| 8 | Heater to level 2 | `rime_heater2` | 24.3 | 0.0 | 41 |
| 9 | Drill Camp to level 3 | `rime_base3` | 24.3 | 4.2 | 41 |
| 10 | Build a Frost Plow | `rime_plow` | 28.5 | 2.4 | 48 |
| 11 | Find a keepsake | `rime_keepsake` | 30.9 | 6.5 | 52 |
| 12 | Fly to Derrick Nine | `hub_fly_3` | 37.4 | 2.0 | 63 |
| 13 | Wake Derrick Nine (base 3) | `hub_wake_3` | 39.4 | 25.1 | 67 |
| 14 | Three research projects | `rime_research3` | already done | 0 | |
| 15 | Rocket to Mk II (new rockets only) | `rocket_tier_2` | already done | 0 | |
| 16 | Fly to Lantern Lake | `hub_fly_4` | already done | 0 | |
| 17 | Wake Lantern Lake (base 4) | `hub_wake_4` | 64.5 | 15.0 | 109 |
| 18 | Recycle 12 bales | `rime_recycle` | 79.5 | 9.1 | 135 |
| 19 | Clean 2% of Rime | `rime_pipes` | 88.6 | 3.9 | 150 |
| 20 | Fly to Melt Works | `hub_fly_5` | 92.5 | 1.3 | 157 |
| 21 | Wake Melt Works (base 5) | `hub_wake_5` | 93.8 | 5.6 | 159 |
| 22 | Three Frost Plows | `rime_plow2` | 99.4 | 3.4 | 168 |
| 23 | Fill three requests | `rime_requests` | 102.8 | 0.0 | 174 |
| 24 | Rocket to Mk III (new rockets only) | `rocket_tier_3` | 102.8 | 0.0 | 174 |
| 25 | Fly to The Borehole | `hub_fly_6` | 102.8 | 1.3 | 174 |
| 26 | Wake The Borehole (base 6) | `hub_wake_6` | 104.1 | 7.3 | 176 |
| 27 | All three of Tomas's things | `rime_keepsakes` | 111.4 | 10.2 | 189 |
| 28 | Drill Camp to level 4 | `rime_base4` | 121.6 | 0.0 | 206 |
| 29 | Fly to Glasshouse Ridge | `hub_fly_7` | 121.6 | 0.4 | 206 |
| 30 | Wake Glasshouse Ridge (base 7) | `hub_wake_7` | 122.0 | 5.6 | 207 |
| 31 | Eight research projects | `rime_research8` | already done | 0 | |
| 32 | Fly to Weather Hut | `hub_fly_8` | 127.6 | 0.2 | 216 |
| 33 | Wake Weather Hut (base 8) | `hub_wake_8` | 127.8 | 5.3 | 216 |
| 34 | Build the Telescope | `rime_telescope` | 133.1 | 0.1 | 225 |
| 35 | Fly to Ferry Cut | `hub_fly_9` | 133.2 | 2.0 | 225 |
| 36 | Wake Ferry Cut (base 9) | `hub_wake_9` | 135.2 | 7.2 | 229 |
| 37 | Five Frost Plows | `rime_plow5` | 142.4 | 2.7 | 241 |
| 38 | Fly to Pipe Bend | `hub_fly_10` | 145.1 | 0.8 | 246 |
| 39 | Wake Pipe Bend (base 10) | `hub_wake_10` | 145.9 | 5.6 | 247 |
| 40 | Clean 10% of Rime | `rime_pct10` | already done | 0 | |
| 41 | Drill Camp to level 5 | `rime_base5` | already done | 0 | |
| 42 | Signal tower to Mk IV | `rime_tower4` | already done | 0 | |
| 43 | Fly to Relay Ridge | `hub_fly_11` | already done | 0 | |
| 44 | Wake Relay Ridge (base 11) | `hub_wake_11` | 151.5 | 3.9 | 256 |
| 45 | Clean 15% of Rime | `rime_exit` | 155.4 | 10.0 | 263 |
| | **15% clean, Anvil opens** | | **165.4** | | **280** |

"Already done" steps were finished before the card reached them, so the test player never saw them. The
CD step was passed because the test start has no first CD. A person who does less on the side will see more
of them. The two rocket steps pass at once with a Mk III rocket.

| Game minute | 20 | 40 | 60 | 80 | 100 | 120 | 140 | 160 | 165.4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| % clean | 0.23 | 0.62 | 1.06 | 1.58 | 2.48 | 4.15 | 8.16 | 13.98 | 15.01 |

The first 100 minutes make 2.5%, the last 45 make 11%. The middle and the end are where it runs short.

## What was changed and why

- **Eleven main-path bases instead of seven**; the first seven keep their places, so old saves go on.
- **Wake prices** (`data/planets/rime/homeward.json` `far_hub`), Ice / Parts: 2,000/30, 3,600/36, 6,500/43,
  12,000/52, 21,000/62, 38,000/75, 68,000/90, 120,000/110, 220,000/130, about 400,000/150. They grow by
  1.8 a base, below the sales growth, so a price is never a wall. In run 15 the test player had each price
  from base 6 on in hand by the time it landed: late prices do not slow Rime down.
- **`sell_growth` 2.0** (was 3.5 from the shared file). At 3.5 income outran every price. A save already
  on Rime with far bases awake gets a lower sales multiplier from this.
- **`keep`** (what woken bases clean alone): 0.2 hexes a minute, 0.1 a level, 0.02 a robot, not at home. The
  shared 2.0 / 0.5 / 0.3 did about 1,230 of the 2,030 hexes to 15% and ignored `crew_work`.
- **Fewer hexes at bases 3 and 4** (4 and 3, were 6 and 5), and "Clean 2% of Rime" (was 3%): 15 to 24
  minutes of the same hand cleaning in one stretch was a chore. This makes Rime shorter, not longer.

## What would bring Rime to 280

The robots clean on the clock: 77 of them by base 11, 84 at 15%. More steps or higher prices only add
waiting. The dials are `crew_work` and `data/fabricator.json`, both owned by the planets thread.

- With the old base keepers, `crew_work` 0.35 instead of 0.7 changed little (7.15% against 7.85% at
  minute 134). **With the new `keep` values it has not been tried**, and should count for more now.
- The robots matter most after about minute 100. A lower robot limit on Rime would act there.
- When home and Derrick Nine reach 100%, their robots have no work: in one run income fell to about
  1,300 Ice a minute and the % stood at 10.2.

## UNTESTED

- A person. The step from test-player minutes to hours is an assumption.
- Any run on this branch merged with team/lead, or without `crew_work` 0.7.
- Flying back to an awake base for a keepsake: the test player waits four minutes and takes it.
- The walk to the first keepsake and to the Recycler: the test player could not walk there in a straight
  line and was set down beside them.
- Whether Ferry Cut's outpost can hold a person up. It stopped the test player once for 20 minutes at 83% of
  the 90% needed, standing on one spot; it finished normally in runs 9 and 15. Cause not found.
- Leaving Rime and coming back; anything past 15% beyond a few minutes.

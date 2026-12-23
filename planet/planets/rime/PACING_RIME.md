# Rime pacing: the long climb, measured 23 December 2026

Rime is planet 4. Anvil opens at 15% of the HUD measure (about 2,030 of 13,500 tiles). The target is
about 7 hours for a person from landing to 15%, taken as **280 test-player minutes**.

**Short answer: there is now enough to do, but Rime is still short of the target.** With today's team/lead
(5e6aaa62) plus this branch's Rime data the test player reaches 15% at **about 220 minutes**, 79% of the target,
while the card is still at base 10 of 11. On this branch's older shared code it was **165**. Before the long card
it was 77 to 81. What is left is the speed of the robots, which is not set in Rime's files (see the end).

## How it was measured

```
godot --headless --path . -- --fresh --planet-start=rime --orbit-planet=rime --orbit-arrive \
  --rocket-tier=3 --no-intro --autoplay --time-scale=8 --keep-report --clarity-log \
  --game-minutes=215 --save-dir=NAME --quit-after=20000
```

- Run 15: this branch's Rime data in a scratch copy of its own code, with `"crew_work": 0.7` for Rime
  (team/lead has it, this branch does not) and an older `climb_bot.patch`.
- **Run 16: team/lead 5e6aaa62 with this branch's Rime data and today's `shared_requests/climb_bot.patch`.** The
  one nearest to what players will get. Stopped at minute 215 and resumed from its save.
- In run 16 a far base's hex takes about 2.8 minutes by hand from base 5 on, against under one in run 15, and
  every far base first asks for a trash bin. Why the hexes take longer was not looked into. Weather Hut's
  eight hexes and its outposts took over half an hour in one stretch: worth a look by a person.
- `--orbit-arrive`: without it `--planet-start` lands with no rocket. `--rocket-tier=3`: a real player
  arrives with that rocket or a better one.
- Each is one run. Earlier ones gave 176, 221 and 203.5 minutes; **the last two were too long because the test
  player stood still at one step** (62 minutes at the Recycler, 20 at Ferry Cut's outpost). In runs 15 and 16
  every base woke by its own steps, with no time-out.

## The card, step by step

The minute each step was first shown. "For 280" is run 16 stretched by 1.27: plain arithmetic, a guide for
tuning the robots, not a measurement.

| # | Step | id | run 15 | run 16 | for 280 |
|---:|---|---|---:|---:|---:|
| 1 | Clean 3 hexes | `rime_camp` | 0.1 | 0.1 | 0 |
| 2 | Build the signal tower | `tower` | 3.1 | 3.1 | 4 |
| 3 | Sell 40 bales for Ice | `rime_ice` | 3.1 | 3.1 | 4 |
| 4 | Fit the Heater | `rime_heater` | 5.2 | 4.8 | 6 |
| 5 | Fly to Thaw Springs | `hub_fly_2` | 6.5 | 5.4 | 7 |
| 6 | Wake Thaw Springs (base 2) | `hub_wake_2` | 10.7 | 9.6 | 12 |
| 7 | Find a CD | `rime_cd` | already done | already done |  |
| 8 | Heater to level 2 | `rime_heater2` | 24.3 | 20.6 | 26 |
| 9 | Drill Camp to level 3 | `rime_base3` | 24.3 | 20.6 | 26 |
| 10 | Build a Frost Plow | `rime_plow` | 28.5 | 25.4 | 32 |
| 11 | Find a keepsake | `rime_keepsake` | 30.9 | 27.5 | 35 |
| 12 | Fly to Derrick Nine | `hub_fly_3` | 37.4 | already done |  |
| 13 | Wake Derrick Nine (base 3) | `hub_wake_3` | 39.4 | 32.5 | 41 |
| 14 | Three research projects | `rime_research3` | already done | 45.4 | 58 |
| 15 | Rocket to Mk II (new rockets only) | `rocket_tier_2` | already done | 53.2 | 68 |
| 16 | Fly to Lantern Lake | `hub_fly_4` | already done | 53.2 | 68 |
| 17 | Wake Lantern Lake (base 4) | `hub_wake_4` | 64.5 | 54.0 | 69 |
| 18 | Recycle 12 bales | `rime_recycle` | 79.5 | 69.4 | 88 |
| 19 | Clean 2% of Rime | `rime_pipes` | 88.6 | 72.3 | 92 |
| 20 | Fly to Melt Works | `hub_fly_5` | 92.5 | 91.6 | 116 |
| 21 | Wake Melt Works (base 5) | `hub_wake_5` | 93.8 | 92.9 | 118 |
| 22 | Three Frost Plows | `rime_plow2` | 99.4 | 108.6 | 138 |
| 23 | Fill three requests | `rime_requests` | 102.8 | 111.4 | 142 |
| 24 | Rocket to Mk III (new rockets only) | `rocket_tier_3` | 102.8 | 124.8 | 159 |
| 25 | Fly to The Borehole | `hub_fly_6` | 102.8 | 124.9 | 159 |
| 26 | Wake The Borehole (base 6) | `hub_wake_6` | 104.1 | 125.7 | 160 |
| 27 | All three of Tomas's things | `rime_keepsakes` | 111.4 | 154.5 | 196 |
| 28 | Drill Camp to level 4 | `rime_base4` | 121.6 | already done |  |
| 29 | Fly to Glasshouse Ridge | `hub_fly_7` | 121.6 | 155.6 | 198 |
| 30 | Wake Glasshouse Ridge (base 7) | `hub_wake_7` | 122.0 | 155.9 | 198 |
| 31 | Eight research projects | `rime_research8` | already done | already done |  |
| 32 | Fly to Weather Hut | `hub_fly_8` | 127.6 | already done |  |
| 33 | Wake Weather Hut (base 8) | `hub_wake_8` | 127.8 | 172.7 | 220 |
| 34 | Build the Telescope | `rime_telescope` | 133.1 | 205.0 | 261 |
| 35 | Fly to Ferry Cut | `hub_fly_9` | 133.2 | already done |  |
| 36 | Wake Ferry Cut (base 9) | `hub_wake_9` | 135.2 | 205.3 | 261 |
| 37 | Five Frost Plows | `rime_plow5` | 142.4 | 216.8 | 276 |
| 38 | Fly to Pipe Bend | `hub_fly_10` | 145.1 | 219.8 | 279 |
| 39 | Wake Pipe Bend (base 10) | `hub_wake_10` | 145.9 | 220.7 | 281 |
| 40 | Clean 10% of Rime | `rime_pct10` | already done | after 15% |  |
| 41 | Drill Camp to level 5 | `rime_base5` | already done | after 15% |  |
| 42 | Signal tower to Mk IV | `rime_tower4` | already done | after 15% |  |
| 43 | Fly to Relay Ridge | `hub_fly_11` | already done | after 15% |  |
| 44 | Wake Relay Ridge (base 11) | `hub_wake_11` | 151.5 | after 15% |  |
| 45 | Clean 15% of Rime | `rime_exit` | 155.4 | after 15% |  |
| | **15% clean, Anvil opens** | | **165.4** | **220** | **280** |

"Already done" steps were finished before the card reached them, so the test player never saw them. The
CD step was passed because the test start has no first CD. A person who does less on the side will see more
of them. The two rocket steps pass at once with a Mk III rocket.

| Game minute | 20 | 40 | 60 | 80 | 100 | 120 | 140 | 160 | 180 | 200 | 220 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| % clean, run 15 | 0.23 | 0.62 | 1.06 | 1.58 | 2.48 | 4.15 | 8.16 | 13.98 | 18.77 | | |
| % clean, run 16 | 0.26 | 0.66 | 1.16 | 1.66 | 2.29 | 3.35 | 5.38 | 7.37 | 9.07 | 11.41 | 14.98 |

The first 100 minutes make under 3%; the rest comes as the robots pile up.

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

The robots clean on the clock: 84 at 15% in run 15, 83 in run 16 just before it. More steps or higher prices only add
waiting. The dials are `crew_work` and `data/fabricator.json`, both owned by the planets thread.

- With the old base keepers, `crew_work` 0.35 instead of 0.7 changed little (7.15% against 7.85% at
  minute 134). **With the new `keep` values it has not been tried**, and should count for more now.
- The robots matter most after about minute 100. A lower robot limit on Rime would act there.
- When home and Derrick Nine reach 100%, their robots have no work: in one run income fell to about
  1,300 Ice a minute and the % stood at 10.2.

## UNTESTED

- A person. The step from test-player minutes to hours is an assumption.
- A real merge with team/lead (run 16 used a scratch copy), and any run without `crew_work` 0.7. In run 16
  bases 10 and 11 and the steps after them were not reached before 15%; run 15 walked them all.
- The walk to the Recycler: the test player could not walk there in a straight line and was set down on it.
- Whether Ferry Cut's outpost can hold a person up. It stopped the test player once for 20 minutes at 83% of
  the 90% needed, standing on one spot; it finished normally in runs 9, 15 and 16. Cause not found.
- Leaving Rime and coming back; anything past 15% beyond a few minutes.

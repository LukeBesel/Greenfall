# Rime pacing: measured 23 December 2026

Rime is planet 4. Anvil opens at 15% of the HUD measure (about 2,030 of 13,500 tiles). The owner's
target is 3.5 to 4 hours for a person, taken as 105 to 120 autoplay minutes.

**Short answer: Rime is too fast, and Rime's own data cannot fix that.** The bot reaches 15% at
76.6 game minutes before the tuning and 80.8 after. The planet's % is driven by the crew, not by
prices: the landing kit has 7 robots and the Bot Fabricator (open since Tidewell, bought in the
first minute for 8,000 of the 10,000 landing Ice) adds about one robot a minute up to about 120.
What the tuning does change is the shape: the 23-minute wait with an empty card is gone and the
bases wake one at a time instead of three in four minutes.

## How it was measured

One headless run each, autoplay bot, `--time-scale=8`, game minutes from the `[keep]`, `[card]` and
`[arc]` lines:

```
godot --headless --path . -- --fresh --planet-start=rime --orbit-planet=rime --orbit-arrive \
  --rocket-tier=3 --no-intro --autoplay --time-scale=8 --keep-report --clarity-log \
  --game-minutes=120 --save-dir=rimepace_N --quit-after=8000
```

Three things are needed for the run to mean anything:

- `--orbit-arrive`: without it `--planet-start` lands with no rocket, the card says "Fly to the next
  base" and no flight is possible.
- `--rocket-tier=3`: `--planet-start` gives a Mk I rocket; a real player arrives with Mk III or
  better, so no rocket steps are on Rime's card.
- The bot patch in `shared_requests/pace_bot_builds_card_robot.patch`: the bot never built a Frost
  Plow, so the card stood on "Build a Frost Plow" from minute 17 to the end.

"Before" is `team/rime-story` data. "After" is this branch, except the last wake price, which was
6.3M in the run and is 2.0M now (see below).

## Before and after

| Card step | Before: shown at | waited | After: shown at | waited |
|---|---:|---:|---:|---:|
| Clean 3 hexes | 0.1 | 2.6 | 0.1 | 2.7 |
| Signal tower, Sell three bales | 2.7 | 0.1 | 2.8 | 0.0 |
| Fit the Heater (1,200) | 2.8 | 1.5 | 2.8 | 1.6 |
| Fly to base 2 | 4.3 | 3.3 | 4.4 | 3.1 |
| Wake base 2 | 7.6 | 8.9 | 7.5 | 8.6 |
| Heater level 2 (3,600) | 16.5 | 0.0 | 16.1 | 0.0 |
| Base level 3 (6,000) | 16.5 | 1.8 | 16.1 | 2.7 |
| Build a Frost Plow (900 + 70 Parts) | 18.3 | 3.1 | 18.8 | 2.9 |
| Fly to base 3 | 21.4 | 0.6 | 21.7 | 7.0 |
| Wake base 3 | 22.0 | 13.1 | 28.7 | 15.8 |
| Wake base 4 | 35.1 | 7.9 | 44.5 | 7.6 |
| Clean 10% / 5% of Rime | 43.0 | **23.0** | 52.1 | 0.0 |
| Fly to base 5 | 66.0 | 0.4 | 52.1 | 15.5 |
| Wake base 5 | 66.4 | 1.7 | 67.6 | 2.0 |
| Fly to base 6 | 68.1 | 0.2 | 69.6 | 7.5 |
| Wake base 6 | 68.3 | 1.9 | 77.1 | 2.0 |
| Fly to base 7 | 70.2 | 0.0 | 79.1 | 9.5 |
| Wake base 7 | 70.2 | 1.8 | 88.6 | 1.8 |
| Clean 15% of Rime | 72.0 | 4.6 | (passed at 80.8) | |
| **15% clean, Anvil opens** | **76.6** | | **80.8** | |

| Game minute | Before: % clean | After: % clean | Before: far bases awake | After |
|---:|---:|---:|---:|---:|
| 10 | 0.22 | 0.23 | 0 | 0 |
| 20 | 0.83 | 0.87 | 1 | 1 |
| 30 | 1.94 | 1.91 | 1 | 1 |
| 40 | 3.38 | 3.24 | 2 | 1 |
| 50 | 5.65 | 4.85 | 3 | 2 |
| 60 | 8.25 | 7.37 | 3 | 3 |
| 70 | 11.83 | 10.39 | 5 | 4 |
| 80 | (15.0 at 76.6) | 14.6 | 6 | 5 |

Ice earned in total: 33K at minute 16, 140K at 34, 225K at 43, 1.2M at 66, 4.9M at 72 (before).
Income a minute: about 1.2K on landing, 2.7K with one far base, 5.7K with two, 9K to 47K with
three (the crew doubles in that stretch), 70K to 420K with four, 360K to 870K with five.
The 15.5 minutes before base 5 in the "after" run are not empty: the bot buys base levels 4 and 5
and ten robots in that time.

## What was changed and why

- **Wake prices** (`homeward.json` `far_hub`): 2K, 10K, 50K, 250K, 1.3M, 2.0M. They were Verdance's
  600, 2.4K, 9.6K, 38K, 200K, 610K. On Rime the bot held 86K when base 3 cost 2.4K and 152K when
  base 4 cost 9.6K, and bases 5, 6 and 7 woke inside four minutes.
- **The last wake is 2.0M, not on the curve (6.3M).** In the measured run 6.3M took 9.5 minutes and
  base 7 woke at 20%, well after Anvil opened. With 1.19M in hand and about 600K a minute at that
  point, 2.0M should be about 1.5 minutes, so base 7 wakes near 15%. **This last number is worked
  out, not re-run.**
- **"Clean 10% of Rime" is now 5%** (`route.json` `rime_pipes`). The planet is at 3.8% when base 4
  wakes, so 10% was a 23-minute wait with nothing else on the card.
- **"Clean 25 hexes" is now 400** (`rime_hex25`). The landing crew passes 25 at minute 9, a quarter
  of an hour before the step is reached. At 400 the bot had still passed it (502 by base 3); it is
  harmless, but a count step this late will always be done already.
  **Dropped later the same day** (story follow-up): the step is gone from the card and its id is
  retired, since it could never be a real step.

New English string: "Clean 5% of Rime" (translated in the six languages with the rest of Rime's card).

## The card, step by step

- Done the moment they show: the signal tower (0.1 min), "Sell three bales for Ice" (the crew's
  sales count), Heater level 2 (17K in hand against 3,600), "Clean 400 hexes", "Run two Frost
  Plows", base level 4. None of them blocks; none of them is a real step for a crew this size.
- Frost Plow: affordable when asked (900 Ice and 70 Parts against 500 to 1,200 Parts in hand); base
  level 3 just before it gives the crew slot. 3 minutes including the Bot Bay's build time.
- Heater: level 1 at minute 4, level 2 at minute 16, in a sensible order. The frost warning showed
  once in one run and never in the other; boost was never cut. With `exposure_s` 50 a player who
  stands still at noon gets the warning after about 70 seconds and loses boost for 7 seconds after
  about 115, and scooping holds the frost off. Fair, close to invisible.
- Base 3 (Derrick Nine) takes the bot 13 to 16 minutes to clean its six hexes; bases 2 and 4 take 8.
  Not looked into.
- Stuck: the bot freed itself 23 to 30 times in 90 minutes; no robot was reported stuck.

## Not measured

- A person. The 2x rule does not hold here: the crew cleans on the clock, so a slower player gets
  more robot work per card step, not less.
- The 2.0M last wake, and anything past 90 minutes.
- Leaving and coming back (robots working while the player is on another planet).
- A player who does not buy the Fabricator. Rime would be much slower and the new prices harder.

## What would bring Rime to the target

Both are outside Rime's files:

1. A smaller automatic crew on Rime (`data/fabricator.json`, a `rime` block like Verdance's, for
   example a lower `cap_per_kcell`). The crew went from 7 to 120 robots in 90 minutes.
2. Or a later leave point than 15% for Rime. At the measured 0.4 to 0.6% a minute near the end,
   25% would be about 95 bot minutes.

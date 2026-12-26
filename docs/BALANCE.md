# Balance

How the economy works, and how to tune a planet. Checked against the data on 25 December 2026.

| Looking for | Where |
|---|---|
| Where each price, gate and speed is, and its value now | [ADJUSTING.md](ADJUSTING.md), "Pacing, prices and gates" |
| How long the game takes now | [PACING.md](PACING.md) |
| Passes from November: the first round planet, the flat world, the whole-game curve, frontier districts, Cradle Mode, the move to fewer currencies | [archive/BALANCE_2026-11.md](archive/BALANCE_2026-11.md) |

If a planet plays too fast or too slow, change **one number**: `far_hub.pace` in `data/hub.json` (3.2 now). Every sale pays
1/pace, so a bigger number is slower. One planet alone: the same key under `far_hub` in `data/homeward.json` `planets[0]`
(Verdance) or in `data/planets/<id>/homeward.json`.

## The two currencies

**Cubes** come from selling bales, **Parts** from scooped trash, found robot parts and the recycler (`data/currencies.json`).
Each planet has its own balance of the first, under its own name (Ochre Glass, Tidewell Salt, Rime Ice, Anvil Ingots). Parts go with Lumi.
From 5,000 Parts on (or the price of the next rocket, if that is higher) Lumi's scoop finds only a quarter as many (`full_store` in `data/parts.json`).

## Formulas

- **Lumi's bale:** sum of (volume × the trash's `value` in `data/junk.json`) × `cube_value_mult` × 2 if it is one material × 1.5 if perfect × 0.8 if
  far too full (`data/patch.json` `cube`), but never less than × 1.3, what the same load makes when it is thrown in loose (`dump.mult`). So a mixed bale that
  is not perfect makes × 1.3. A bale from a machine or a robot gets neither the 1.5 nor the 1.3.
- **Selling it on the scale:** × (the bin's `value_mult`, 1 to 1.45 in `data/trash_bin.json`, + the base's `sell_mult`, `data/hub.json` `levels`)
  × `sell_growth` (3.5) for each far base awake ÷ `pace` (3.2).
- **A robot's bale:** volume × 0.75 × the cleaner's `efficiency` (`core/crew_rate.gd`), whatever the trash is. A Haul Bug sells it for that × `sell_growth`
  for each far base awake ÷ `pace`; bin and base level only count when it goes over the conveyor or is sold at an outpost.
  After Verdance's ending robots' sales pay less the fuller the wallet is (`Currencies.crew_pay`).
- **A workbench upgrade:** `base_cost` × `growth`^level; the first level costs `first_cost` if there is one (`data/upgrades.json`).
- **A robot:** `cost` × 1.35^n Cubes and `parts` × 1.2^n Parts, n = how many of its kind work on this planet, not counting those the Bot
  Fabricator made (`data/robots.json`).
- **A model (Mk II, III, IV) for a whole kind:** the robot's `cost` × `tiers[].cost_mult` (6, 300, 3,000) and 200, 700 or 2,000 Parts
  (`TIER_PARTS` in `robots/fleet.gd`).
- **Robots hired per crew and base:** 1 + 2 × base level (`crew_cap`).
- **Waking far base n:** 600 Cubes × 4^n and 30 Parts × 1.4^n (n from 0), with single steps replaced by `cost_override`. Tidewell, Rime and Anvil have
  prices of their own (`far_hub` in `data/planets/<id>/homeward.json`).
- **A flight between two bases:** 200 Cubes (`far_hub.flight`) × 3.5 for each far base awake ÷ `pace`: about 63 at first.

## Measuring a planet's arc

    flock /tmp/gf-autoplay.lock godot --headless --path . -- --fresh --orbit --no-intro --autoplay \
        --time-scale=8 --clarity-log --keep-report --quit-after=7000 > run.log 2>&1
    python3 tools/cadence.py screenshots/autoplay_report.json run.log

`cadence.py` prints the arc (each hub woken, rocket tier, drive, exit), cubes per minute between
hubs and the factor from one to the next, the gaps between "something new" moments (an upgrade
level, a robot, research done, a machine or station, a base level, a hub, a rocket tier, a story
step) against the targets, and the longest card waits (`*` = a price on the card; `WALL` = a priced
step up longer than 15 minutes). On this shared 4-core box 8x runs at 2-4x real time: a full
Verdance arc takes 40-70 minutes of wall time.

## Retuning for another planet

Everything below is per planet: put the key in `data/homeward.json` `planets[k].far_hub` (it is
merged over `data/hub.json` `far_hub` by `Hub.far_cfg()`); hub order, gifts and rocket pieces are
in `data/planets.json` (v6hubs), the leave gate in `leave`. **Planets 2 to 5 have files of their own:** what is said here about
`data/homeward.json` `planets[k]` and `data/planets.json` stands in `data/planets/<id>/homeward.json` and `planet.json` there.

| Knob | Verdance | What it does |
|---|---|---|
| `far_hub.pace` | 3.2 | Whole-planet speed: every sale pays 1/pace. Start here after a playtest. |
| `far_hub.cost_base`, `cost_growth` | 600 x 4.0 | The hub price ladder (600, 2.4K, 9.6K, 38K; hub 6 200K by override). A bigger planet: raise `cost_base` so its numbers start where the last planet ended. |
| `far_hub.cost_override` | hub 6: 200K | One rung of the ladder, by step number. |
| `far_hub.sell_growth` | 3.5 | Income multiplier per woken hub. Keep it below `cost_growth`, or later hubs come faster and faster. |
| `far_hub.keep` | 1.4 + 0.5 per base level above 1 + 0.6 per robot, cells a minute (others: 2 + 0.5 + 0.3; Rime far less) | How fast woken bases clean while Lumi is away: the main lever on the % at leave. |
| `far_hub.pct_over` | all_regions | What the HUD's planet % counts. |
| `leave.pct` (homeward) | 15% clean | When the drive and the system map open. On Verdance the six main bases and the rocket's repair count too (`Homeward.repair_blocker`), later the planet's story (`leave.story`). |
| `drive[k].cost` (homeward) | 1,200,000 Cubes, 300 Parts | The planet's last and biggest buy. |
| `data/rockets.json` `tiers[].hubs`, `.cost` | Mk I 3, Mk II 5 (8K), Mk III all (100K) | How many hubs each rocket reaches, so the rocket is upgraded along the arc. Global, not per planet. |
| `data/objectives.json`, `data/goals.json` | | Step order. Hub, wake and rocket steps carry no `desc`: their why is `data/story_reasons.json`. |

Order of work for a new planet: set the leave gate and the drive price, run the bot once with
`--keep-report`, then move `pace` until the leave point lands where you want it, `cost_growth` /
`sell_growth` until no step is a wall (cadence.py), and `keep` until the % at leave feels right.
`tests/test_v6pace.gd` pins Verdance's numbers and checks that every step on the card can be done
on the globe (a known stat or flag writer, no flat-world-only system).

## Lumi Level

The level shown on the bar above the hotbar (`systems/lumi_level.gd`, `data/lumi_level.json`). Everything Lumi does gives XP: a piece scooped 1,
a bale pressed 3, a bale sold on the scale 4, a hex cleaned 25, a goal 20 and more later in the chain, and so on (`xp`).
A bale a Haul Bug sells gives none; one that comes over the conveyor does. From level L to the next it takes `round(150 × L^1.5)` XP: 150, 424, 779 for the first three, 4,743 at level 10, 13,416 at level 20.

A level pays about 30 seconds of the present income: at least 5 × L Cubes, at most 8 × L^1.5 or 0.4% of all Cubes ever earned, whichever is more.
Every 5th level adds a robot part and 5 Parts (5 more for every 10 levels). Every 10th adds a keepsake, or 15 Parts once all are found.

## Crews on other planets, and the Telescope

Robots on the other planets keep working while Lumi is elsewhere **and the game is being played**. Nothing is earned while it is closed
(the owner: "They work when I am in different locations and on different planets but not when i log off").

- **Rate:** half of what the crew does with Lumi there (`remote_factor` in `data/telescope.json`). Planets 2 to 5 also follow `data/crew_pace.json`.
- **When it pays:** on landing (`RemoteProgress.arrive`): the land is really cleaned, Lumi gets the Cubes, the count goes back to 0. Under 120 s away
  nothing is paid yet: it is added to the next stay. A stay counts for at most 24 hours of play and never more trash than the crews' regions hold. On planets 2 to 5 a trip pays in full until Lumi
  owns twice the price of the next base there, then less and less (`away_pay`).
- **The planet %** on the system map and in the Telescope is the live estimate of the same number (`Homeward.planet_clean`).
- **The Telescope** costs 6,000 Cubes and 40 Parts, from base level 4 or with the research Observatory Optics. A **care package** (400 Cubes) lets one crew
  work at double speed for 5 minutes; what it adds is capped at 75% of its price, so it never makes money.

Tests: `tests/test_remote_progress.gd`, `tests/test_offline_gone.gd`.

## Requests are a bonus, never a jackpot (22 Dec 2026)

A cube Request, a world event and a Lumi level all price themselves through `WorldEvents.progress_cubes`. The income rate behind it averages a window that can be as short as 10 seconds, so one sale just before claiming a 180-second Request paid 18 times that sale. In the pace model a typical player at minute 192 sells a full stack for about 87,000 cubes, which quoted about 1.57 million: more than the 1.2 million drive.

The payment is now limited to `max(cap_min_cubes, production_earned * cap_earned_frac) * income_s / 90` (`data/events.json` `reward`, 1,000 and 0.05). A 180-second Request pays at most 10% of everything sold on that planet, about 1.3 to 3 minutes of steady income in the model from minute 144 on, more in a brief lull such as a flight. The 1,000 floor keeps the first level-ups as they were.

## Crew upgrades no longer run away (22 Dec 2026)

A robot tier multiplies both pick-up speed and bale value (Mk II 1.5 × 1.5, Mk III 2.4 × 2.4), and the crew levels multiply that again. In a full run Mk III Scoopies cost 4,500 cubes at minute 130, when one load sold for more than 200,000, and income doubled at once. The wallet went from 20,000 to 3.9 million in nine minutes.

`data/robots.json`: Scoopie pick-up speed and movement growth 1.6 → 1.75, bale quality 1.7 → 1.9, Mk III `cost_mult` 30 → 300, Mk IV 150 → 3,000. Owned tiers and levels stay. After it, the wallet at 10 to 15% moved between about 20,000 and 1.2 million and kept being spent. The Mk V drive costs 1.2 million.

`sell_growth` stays at 3.5. In the pace model 3.2, 3.0 and 2.8 moved a typical drive from 230 to 241, 263 and 294 minutes, so slower players would pay for the fast player's surplus. The model does not simulate crew tiers above Mk II, so it cannot check this change. `cost_mult` also applies on later planets, which were not run.

From the fourth far base on, a wake costs more than the Bot Fabricator's usual reserve. Once the wallet covers the wake, automatic orders keep that amount. Before that they go on, because each new robot earns.

## How fast robots are made (23 Dec 2026)

Lucas: about one robot a minute at most from a robot maker.

| Maker | Time per robot | How it is held |
|---|---|---|
| Bot Bay, any planet | 60 s | One paid order per Bay, and Lumi has to come back to release it |
| Bot Fabricator, Verdance | 120 s, 90 s or 60 s by level | One paid robot at a time; a long frame or a pause never pays out several |
| Bot Fabricator, later planets | 240 s, 150 s or 60 s by level | The same line |

Filling a planet from the Fabricator alone at its top level (one a minute), with the money always there, takes at least 98 min on
Verdance, 2 h 45 min on Tidewell, 4 h 12 min on Rime and 6 h 33 min on Anvil. All
five planets together hold up to 979 robots. The caps come from the planet's size (`cap_per_kcell`).

`--autoplay` used to skip the Bay's minute and hire on each of its once-a-second shopping passes. It
now orders, waits and releases like a player (`AutoplayBot.hire`). Autoplay timings from before this
date had faster hiring than a player can get.

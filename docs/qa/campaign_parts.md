# Campaign Parts across a restart

[GF-019](../LUCAS_PLAN.md) gives the five campaign planets one Parts
balance. Each planet keeps its own money, jobs, machinery and cargo.
Lumi takes the rocket, drive and personal tools between planets.

## Reproduce

Use Bash on Linux with Godot 4.7.2 and an imported project. Run the block
from the project root. Each run gets its own temporary data, configuration
and cache directories. Keep the two game commands together so Continue sees
the save from the first process.

```bash
(
  set -eu
  run=$(mktemp -d)
  export XDG_DATA_HOME="$run/data" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache"
  mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  printf 'QA files under %s\n' "$run"
  flags=(--save-dir=qa_campaign_parts --no-intro --no-steam --menu --quality=0)
  godot --headless --path . res://tools/qa_campaign_parts.tscn -- "${flags[@]}" --fresh
  godot --headless --path . res://tools/qa_campaign_parts.tscn -- "${flags[@]}"
  godot --headless --path . -s addons/gut/gut_cmdln.gd \
    -gtest=res://tests/test_campaign_parts.gd,res://tests/test_profiles.gd,res://tests/test_remote_progress.gd,res://tests/test_offline_gone.gd \
    -gexit -glog=1
)
```

Both [game runs](../../tools/qa_campaign_parts.gd) should print
`[parts QA] PASS` and exit with status 0. The runner stores the expected
Glass, parked time and hub in `campaign_parts.check` beside the QA saves.
It disables settings writes and requires the dedicated save directory.

## What the trip checks

The fixture stages a Mk III ship with the orbital drive, a Haul Bug
carrying a bale worth 432.125 before the trade multiplier, and a remote
Scoopie holding 0.375 units. Lumi carries a second bale worth 63.125 and
has 2.625 units of paper in the chest. The test enters the normal planet
handoff directly. The separate `--walk-planets` route checks the unlock
and rocket controls.

| Checkpoint | Local money | Whole Parts | Hidden remainder |
| --- | ---: | ---: | ---: |
| Verdance departure | 235.75 Cubes | 23 | 0.75 |
| First Ochre kit | 4,000 Glass | 423 | 0.75 |
| Chest upgrade, 420 Parts spent, half a Part earned | 3,965 Glass | 4 | 0.25 |
| Continue on Ochre | 3,965 Glass | 4 | 0.25 |

The live Telescope receives 175 simulated seconds before a background
save. Ordinary play ticks can add a few seconds. The second process checks
that no time accrued while closed, then activates Continue on the title.
It verifies the four starter workers, an empty chest and the paid size
upgrade on Ochre. Back on Verdance, Lumi must have the larger chest, the
original paper and the original bale. The level 2 auto-baler hydraulics
belong to Verdance. The test checks both crew assignments, compares the map
estimate with the actual payout and waits for exactly one delivery.
A further reload must show an empty truck, Lumi's original bale and no
landing payment due. Selecting Ochre again must preserve the upgrade
and the spent balance.

## Observed result

The December 12 rerun with carried cargo passed 37 checks. Both Godot
4.7.2 processes printed `[parts QA] PASS` and exited with status 0.
Each read 181.10 simulated seconds away from Verdance. Continue restored
3,965 Glass, four workers and the paid chest upgrade. Both visits to
Ochre after the purchase showed 4 whole Parts plus 0.25 in reserve.

| Verdance transaction | Cubes |
| --- | ---: |
| Balance before departure | 235.7500000 |
| Parked crew payment, equal to the map estimate | 17.9696475 |
| One Haul Bug delivery | 135.0390625 |
| Balance after reloading the completed landing | 388.7587100 |

The Haul Bug returned empty and the Scoopie kept its assignment at hub
143620. No second payment was due. In an earlier run, the map predicted
0.007 percentage points of restoration and the crew finished zero whole
cells.

The [forecast regression](../../tests/test_remote_progress.gd) replays
the recorded 179.30 seconds on the same two hub assignments. It
reconstructs the departure from 816 dirty cells, 8,864 surveyed hexes,
the saved pickup rate and the amount of junk left on return. The updated
forecast showed **zero** completed cells and **0%** gain with both the
old ten-sample save and the new cell budgets. The crew still earned
17.7910425 Cubes. Applying that work left 51,368.46 units of junk,
matching the original save. This replay used the small test fixture.

## Boarding with cargo

A separate 1× replay started from a copy of paid checkpoint 07 with
16 workers and the orbital drive. At the ramp, 5.41 m from the rocket,
E previously put a held bale down within pickup range. Pressing E again
picked it back up. The replay now uses Q to place the bale, E to pick
it up, and E again to open the destination list. On each flight the live
launch panel named the planet keeping the load.

The replay supplied identifiable loads and reserved one metal pickup
just before launch. It used the rocket controls, both full approaches,
Quit and Continue on each planet, then walked Lumi to each depot.
All 76 checks passed without engine errors or warnings.

| Checkpoint | Carried bale value | Chest contents |
| --- | ---: | --- |
| Verdance departure | 313.875 | 2.625 paper and 1.875 metal incoming |
| Ochre arrival and Continue | Empty | Empty |
| Ochre departure | 51.625 | 1.125 plastic |
| Verdance return and Continue | 313.875 | 2.625 paper and 1.875 metal |

Before the fix, the disabled pilot received metal during ascent and the
same pickup ran again on return. In the final replay the touchdown file
still carried the reservation. Exactly one pickup event fired after Lumi
became active on Verdance. The metal total went from 4,164.559385 to
4,166.434385 and the fractional Parts balance rose by 0.5625. Continue
kept the new total and emitted no further pickup.

The two depots each paid once. Ochre paid 12.421875 Glass for a test
bale worth 39.75 at 0.3125×. Verdance paid 77,274.8602295 Cubes for its
restored bale at 246.1962890625×. The sale counter moved from 9 to 10.
The parked Ochre file still held the 51.625 bale and 1.125 plastic.
The [interaction tests](../../tests/test_interact_priority.gd) cover
the rocket prompt, nearby stations and drop control. The
[pickup tests](../../tests/test_pickup_resume.gd) check the pending
volume, pickup rewards and full chest gauge across a disabled pilot,
loading and pause. The focused run of those two suites plus
`bale_handoff`, `far_yard` and `story_arc` passed 100 tests and 1,910
assertions.

## Migration and reset coverage

The original four focused suites passed all 55 tests and 619 assertions.
The [campaign tests](../../tests/test_campaign_parts.gd) use disposable
compressed saves. One fixture combines 12.75 Parts from a primary save,
8.5 from a version 3 backup with a damaged primary and 10.25 from a
temporary file. The backup also has an item worth 25 Parts. The result is
56 whole Parts plus 0.5 in reserve. Spending all 56 and restoring the old
slots leaves only the reserve. A late-arriving world contributes once it
becomes readable. A lone backup from an erased world contributes nothing.
Postgame worlds and other profiles stay separate.

Slot 9 belongs to a retired mode. Continue, the profile cards and the
telescope must skip that slot even if a legacy profile lists it between
Verdance and Ochre. Check the selected planet after loading. The planet
Lumi is visiting must never earn a second payout for working remotely.
The campaign tests also compare the file hashes of slot 9 and its backup
before and after a campaign reset. Both must stay unchanged.

The tests cut the first landing before and after its checkpoint, change
profiles during a background save, and obstruct the reset's temporary file.
GUT marks the resulting `Could not open save for writing` message as an
expected error. Both old worlds must survive that failure. A successful
reset preserves the profile name and replaces the primary and backup
balances. An interruption before old files are deleted must leave the new
profile pointing at an unused slot.

## Paid drive and world selection

The campaign tests also interrupt a paid drive purchase. The profile first
saves a pending order. The world then saves the price deduction, upgrade
count, tier and matching receipt together. Only then does the profile
publish the new tier. If the process stops before that last write, Continue
recognizes the matching receipt. An unpaid order, an old tier statistic or
an imported world alone cannot award a drive. The tests block each file's
temporary path in turn and verify that the player keeps the full balance,
including the fractional Parts reserve, after either write fails.

The normal previous world file remains in `.bak`. Deliberately restoring
only a world backup rolls back its local purchases and local money.
The active profile still owns its drive and, once shared across planets,
its latest Parts balance. A single-planet campaign keeps Parts in its
world file. Restoring a matching pair of older profile and world files
can roll back the whole purchase.

Selecting a world from the title uses the departing slot's weather gear,
tread upgrades, crew upgrade record and best relay. The test leaves a
different profile's stronger gear in memory and checks that none of it
crosses profiles. The mast, auto-baler hydraulics and old crew remain on
their own worlds.

An isolated replay used the funded checkpoint from run 218 with 1,311
of 8,726 cells clean. Buying Mk V changed 5,688 Parts to 5,388 and
9,343,502.75 Cubes to 8,143,502.75. After switching to an empty profile
and back without a separate save, both balances, tier 5 and one upgrade
were intact. The focused run passed 77 project tests and two local replay
checks with 966 assertions in total.

The [profile tests](../../tests/test_profiles.gd) also exercise a damaged
but readable save. Continue and the profile cards check the current file,
the temporary file and the backup in that order. The tests hash the files
before and after previewing a version 1 backup, including another profile
and an old save outside the profile folders. All files must stay unchanged.

The separate [profile rewards test](../../tests/test_profile_rewards.gd)
retries an interrupted landing with a saved Lumi outfit, a paid Juno shell
and a monogrammed cap. It checks that a spent scratched CD stays spent,
finding the master retires the last preview and deleting an outfit survives
the return to Verdance.

On a copy of run 218, the old archive returned 45 of 46 achievements
and lost a new fennec sighting. After the fix, flying home, immediately
reloading and revisiting Ochre kept all 46, the original Off-Road date
and the sighting. Older worlds contribute records when visited. The
Lantern purchase left 3,940 of 4,000 Glass on Ochre. Parts stayed at
5,837 and two scratched copies of Dune Caravan gave exactly two plays.
The seven profile reward tests and this replay passed 193 assertions.

## Whole units across five planets

The [GF-171 and GF-172](../LUCAS_PLAN.md) checks exercise the real
campaign wallet, compressed saves and Continue with staged balances.
They call the world switch directly, so they skip the flight film and
terrain load. The two-process route above covers physical travel.

Run the focused regression from the project root in a fresh data directory.

```bash
(
  set -eu
  run=$(mktemp -d)
  export XDG_DATA_HOME="$run/data" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache"
  mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  suites=(big_num economy money planet_money campaign_parts v10pace v10ui v14qa
    hub hub_builds sale_feedback profile_rewards profiles stations climate_upgrades)
  printf -v paths 'res://tests/test_%s.gd,' "${suites[@]}"
  godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest="${paths%,}" -gexit -glog=1
)
```

The test saves each local wallet 0.00001 short of its bill and reloads.
The purchase must fail without taking any Parts. The last 0.00001 then
covers the bill exactly. A separate fraction on each world must still be
there on return. These are test bills, independent of the rocket price.

| Planet | Local bill | Parts charged | Local money left for the return |
| --- | ---: | ---: | ---: |
| Verdance | 100 Cubes | 300 | 9.99999 |
| Ochre | 1,000,000 Glass | 301 | 19.99999 |
| Tidewell | 1,200,000 Salt | 302 | 29.99999 |
| Rime | 75,000,000 Ice | 303 | 39.99999 |
| Anvil | 304,176,489 Ingots | 304 | 49.99999 |

Each background save also carries 0.99999 of a Part in reserve. On a
75,000,000 Parts opening balance the four landing kits contribute 3,400
Parts, the five bills take 1,510 and ten completed fractions add 10.
After Continue on Verdance the last 0.00001 brings the total to 75,001,900 Parts.
The workbench displays exact whole amounts while the HUD keeps the
short number format. A balance of 0.99999 displays as zero.

On Ochre, the [station card test](../../tests/test_stations.gd) opens the
workbench's Bale stations panel with all three machines built. Each row
starts at level zero. With one Glass less than the full bill, Max offers
the cheaper bundle. At the exact price it buys every level, leaves zero
Glass and disables Buy and Max across all three cards.

| Upgrade | Levels | Max bill with one Glass short | Max bill fully funded |
| --- | ---: | ---: | ---: |
| Belt Drive | 10 | 50,398 | 85,975 |
| Baler Hydraulics | 10 | 100,793 | 171,946 |
| Recycler Yield | 12 | 501,799 | 878,945 |

The [single and bulk tests](../../tests/test_economy.gd) compare all 187
player and machine levels and 325 fleet levels with their existing
quotes. The [Air Scrubber test](../../tests/test_hub.gd) buys all six at
the displayed price. Matching the last three charges to 6,999, 12,598
and 22,675 raises the combined charge by 1.664 local units. Installed
Scrubbers keep their levels.

The 15 suites passed 182 tests and 4,200 assertions. One Chest Size
quote of 203 converted from BigNum as 202.999999999999972.
The card showed the correct price of 203. With 198 in the wallet it
asked for five more.
The [receipt tests](../../tests/test_sale_feedback.gd) also verified that
a 64,000,000 Salt sale on top of 10 Salt credits exactly 64,000,000 and
that spending the proceeds leaves all 10.

## Request income across a flight

The [campaign tests](../../tests/test_campaign_parts.gd) use the Requests
board and compressed slot files. Run them with
`godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_campaign_parts.gd -gexit`
from an imported project. Each test uses a temporary profile.

A completed Scoop request quoted 45,000 Cubes on a simulated 5,000 sale.
Continue used to reset the quote to 40. After backdating the save by one
year and starting a fresh play clock, the same request now pays 45,000
exactly once. No time or money accrues while the game is closed.

The travel test starts a background save, claims a Scoop order and a Parts
order, buys the Mk V drive and reloads. Continue, a trip to Ochre, a save
there and a return to Verdance preserve the original rate, both cooldowns,
one Perfect bale on the unfinished job, one livery and one kit payment.
The board and recent income belong to each planet.

At 160 credits per second, the Anvil case fits 11,216 credits in 70 seconds
into 601 samples for the most recent minute, including both endpoints.
The history takes 10,108 bytes before compression. A quote of 30,249,347,493
survives the write, reload and clock reset. The oldest sample expires on
the next simulation tick. Older saves retain the lifetime earnings floor.

### Adjacent claims

The replay completes Scoop, Perfect and Pure orders, with Continue between
two of the claims. No extra production occurs between clicks. Requests,
events and Lumi levels still credit the wallet and lifetime totals. Those
three income-based awards no longer inflate the next quote, the HUD rate
or the upgrade time estimate. Lumi's level cap still uses total earnings.

| Production and job duration | Previous payments | Current payments |
| --- | ---: | ---: |
| 5,000 in the first 10 seconds, 90 s | 45,000 → 450,000 → 4,500,000 | 45,000 each |
| 50 per second for a minute, 180 s | 9,000 → 36,000 → 144,000 | 9,000 each |
| Stack Works estimate, 180 s | 561,285 → 2,245,140 → 8,980,560 | 561,285 each |

In the original 1× walk the saved wallet went from 3,190,998 to 3,752,283
then 5,988,041. Those deltas include concurrent production. The last row
models the first increase as a 180-second request worth 561,285, equivalent
to 187,095 in the preceding minute. The former second payment is 0.42%
above the observed second wallet increase. The third order is a stress
case added by the test.

The 15 related suites passed 179 tests and 3,522 assertions. The
[Verdance departure test](../../tests/test_verdance_departure.gd) still
paid for Mk V at 162.4 simulated minutes with active play and at 168.5
with the last 40 minutes left to the crew. Both times matched the
earlier run.

### Six bases working during a trip to Ochre

The departure and return saves from run 218 both contain six working
yards and 16 robots. On return, Socket-46 sold a carried load worth
1,013.9667 before trade bonuses. Its 166,423.23-Cube receipt matches
that load times the five earned trade boosts, divided by Verdance's
pace factor. The hauler's saved forks were empty after the sale.

The campaign regression recreates those six crews on a small sphere.
Bellford and Stack Works each have two pairs, the other four towns
one each. Every pair is a Mk IV Scoopie and a Mk III Haul Bug. The
test buys Mk V, travels to Ochre, records an hour of play there, returns
to Verdance, saves the crew payment and uses Continue.

The crews earn 65,383.72 Cubes once. Previously the meter treated that
hour as a new local sale, showing 6,538 per second and offering 1,176,907
for a waiting 180-second request. With no recent local sales the offer
is now 81,882, the earnings floor including the full crew payment.
A separate case with local sales keeps the preflight rate on return.

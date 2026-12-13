# Crew scaling on Verdance and Anvil

## Reproduce

From the imported project root, use Godot 4.7.2. The first command covers six
local robots and both planets' Fabricator limits. The second adds an optional
1,000-worker stress case above the playable cap.

```sh
godot --headless --path . res://tools/crew_scaling.tscn -- --fresh --no-steam
godot --headless --path . res://tools/crew_scaling.tscn -- --fresh --no-steam --crew-stress
```

Expect exit code 0 and `[crew-scale] PASS`. The run creates no campaign save.
Godot may build the ordinary sphere grid caches on first use. For a repeat
comparison, keep the same Godot version and machine load. Compare job counts,
target order and recovery before interpreting time differences.

## What the check covers

[The harness](../../tools/crew_scaling.gd) uses seed 92413 and each planet's
actual grid, cell size, work radius and crew cap. It places one yard or six
yards on Verdance and 20 on Anvil. The terrain is flat land. Each yard starts
with a clean central pad. The Fabricator places Mk I workers in a repeating
mix of three Scoopies and one Haul Bug. The focus stays at the first yard.
Up to 48 nearby bodies move at 20 Hz. Far workers advance at 4 Hz.

Each case starts fresh. For the standing crew, deploy workers first, then
clear none, half or all of the yards before the first tick. This preserves
the original mix of working and idle crews. The harness checks that local cleaners take
jobs on their first tick and far cleaners on their first far tick. After three
simulated seconds, every cleaner with work must have a distinct target.
At an empty yard, new debris must attract a worker within 1.25 seconds.
A second target painted in Command must be claimed on the next half-second step.

The additional Verdance case marked `late` starts with the same three
of six yards clear **before** deployment. Every new delivery must go to
one of the three with work. In the 98-worker check, the standing crew had
36 active cleaners. With late deliveries all 73 cleaners took distinct
jobs. Both are staged checks. Existing workers still travel between yards
only when assigned a seat on Lumi’s rocket.

The smaller [survey tests](../../tests/test_verdance_coverage.gd) check
that dispatch leaves the last open street available until a cleaner
claims it. They also cover lake work, an unsold bale, a partial hopper and
delivery when every remaining street already has a worker.

| Output | Meaning |
| --- | --- |
| `near`, `jobs`, `order` | Visible bodies, distinct active targets and the hash of target IDs in crew order. Compare hashes across builds on the same fixture. |
| `first` | Longest of the first five ticks in milliseconds, including the first far dispatch. |
| `pockets`, `haul_map` | Cumulative milliseconds in strict route connectivity and land connected to the scale, respectively, over those five ticks. A sum can exceed the longest single tick. |
| `mean`, `peak` | Mean and maximum milliseconds per crew tick over 40 ticks after one second of warm-up. |
| `fresh_s`, `painted` | Time to claim newly available debris and whether a painted target drew a worker. |

Wall time varies with other processes. Only behavior determines pass or fail.
These measurements exclude scene loading, rendering, world streaming and
gameplay outside the crew. The first tick includes lazy routing work for a
fleet already deployed at every yard.

## Completed yards

Every idle cleaner used to search the whole yard independently, roughly once
per second. Cleaners and skimmers now share only completed searches that
found no available work, separately by yard and job. Released claims and newly
dirty cells reopen the search. A shorter route retry still takes precedence.
Painted targets and the closed Bellford bank retain their own checks.

The original headless comparison used the same fixture and sampling window
before and after sharing searches (`a661d5a9` and `f6f598a1`). The table shows
mean crew milliseconds per tick. The number of active targets stayed the same.

| Planet | Robots | Cleared yards | Active targets | Before | With shared searches |
| --- | ---: | ---: | ---: | ---: | ---: |
| Verdance | 6 | 1 of 1 | 0 | 0.88 | 0.29 |
| Verdance | 98 | 3 of 6 | 36 | 10.13 | 1.25 |
| Verdance | 98 | 6 of 6 | 0 | 21.05 | 1.17 |
| Anvil | 393 | 10 of 20 | 145 | 124.79 | 4.11 |
| Anvil | 393 | 20 of 20 | 0 | 225.79 | 4.50 |
| Anvil stress | 1,000 | 20 of 20 | 0 | 617.18 | 10.25 |

Fresh claims took 0.05–0.15 simulated seconds on both builds. All painted
targets were claimed. [The crew regressions](../../tests/test_crew_scale.gd)
also check a dropped claim, restored terrain, a timed retry, Continue and
18 cleaners competing for two targets while one Haul Bug delivers the bales.

## First dispatch

For a job two hexes away, the first cleaner at each yard could
build a map of connected land extending 1,200 metres before asking for a route.
The busy Anvil case spent 951.72 ms on such checks across its first five ticks.
The crew now tries the same A* for at most 32 expansions on a land trip under
125 metres when neither endpoint has a cached map. It tries the original
connectivity check and full search if that small search cannot finish.
A failed short search never marks a job unreachable. Both bridge ramps still
come from the Bellford crossing logic.

In a separate comparison with shared searches enabled in both builds, all
11 cases matched on the target hash, number of jobs and fresh work response.
For busy yards the first peak changed as follows. Times are milliseconds.

| Planet | Robots | Active targets | Target hash | Before | With short A* |
| --- | ---: | ---: | ---: | ---: | ---: |
| Verdance | 6 | 4 | 4195555418 | 1.45 | 2.14 |
| Verdance | 98 | 73 | 593212482 | 207.54 | 9.97 |
| Anvil | 393 | 295 | 2792120940 | 940.76 | 94.49 |
| Anvil stress | 1,000 | 750 | 4218474109 | 799.07 | 288.70 |

Across all busy cases, the revised first five ticks took no connectivity
surveys. A separate check for island debris still built a map of land
reachable from the scale when every yard started clear.

The path tests compare the resulting cells with a full A*, force a long
detour through a gate on the opposite side of a wall, exercise an isolated
island and verify reuse of the existing path buffers. The [Bellford
tests](../../tests/test_bellford_crew.gd) drive both ways across the repaired
bridge and also check the closed crossing.

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/test_crew_scale.gd,res://tests/test_bellford_crew.gd \
  -gexit -glog=1
```

## Empty yards and the first new delivery

After an unsuccessful sweep, a cleaner looks for debris on islands. It now
waits for a pickup candidate before checking which shores connect to the scale.
If every land cell in the yard is clear, the island check reuses the exact
region IDs until the next sweep. A change at another yard leaves that result
intact. Bellford keeps its separate bridge and bank checks.

The benchmark fails if any fully cleared yard in this fixture builds a haul
map before new work arrives. The regression suite adds real water, checks
that a skimmer can claim floating debris and restores junk on an isolated
island. The ground crew must point out the island, then resume normal waiting
when it is clean. A separate test drops a bale at a cleared yard and checks
that the Haul Bug can still map the route, collect the bale and earn payment.

Compared with `0f5aca8f`, the short route build, all 11 cases kept the same
deployment, target hashes and response to fresh and painted work. The first
peak in milliseconds for fully cleared yards changed as follows.

| Planet | Robots | Yards | Before | With deferred haul maps |
| --- | ---: | ---: | ---: | ---: |
| Verdance | 6 | 1 | 34.29 | 6.79 |
| Verdance | 98 | 6 | 230.86 | 38.30 |
| Anvil | 393 | 20 | 1,282.06 | 402.65 |
| Anvil stress | 1,000 | 20 | 2,730.43 | 453.20 |

The more reliable check across hosts is that all these rows kept
`haul_map=0.00` and the crew had no cached haul maps. Simultaneous first
sweeps of all 20 yards still take appreciable time on Anvil.

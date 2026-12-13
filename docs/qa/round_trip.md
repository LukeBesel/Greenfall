# Returning by rocket

Godot 4.7.2, Linux, headless, 12 December 2026. These runs cover the
[travel checklist](../LUCAS_PLAN.md) for GF-017, GF-019, GF-024, GF-026,
GF-028, GF-030, GF-043 and GF-170. They exercise the landing and crew
portions of GF-018 and GF-144. Visual quality needs a rendered review.

## Reproduce

Run from the imported project root. Each pair uses its own disposable save
directory. Keep `--fresh` on the first command only. Leave the clock at normal
speed for flight and omit `--hop-skip`. Each walkthrough must exit 0 and print
its final `PASS`. Keep both logs so failures in the shared click helpers are
visible too.

```sh
local_run=qa_return_$(date +%s)
godot --headless --path . -- --fresh --orbit --no-intro \
  --save-dir="$local_run" --walk-journey &&
godot --headless --path . -- --orbit --no-intro \
  --save-dir="$local_run" --walk-travel --walk-travel-returns

world_run=qa_planets_$(date +%s)
godot --headless --path . -- --fresh --orbit --no-intro \
  --save-dir="$world_run" --walk-planets &&
godot --headless --path . -- --orbit --no-intro \
  --save-dir="$world_run" --walk-planets --walk-planets-return
```

The measured return runs used copies of completed first runs. To repeat the
second command, start from the corresponding first run again. The local
fixture requires Garden Row active, a built rocket and Gantry unvisited.
The planetary fixture requires a return to Verdance after visiting Ochre,
before visiting Tidewell.

## Local returns

215 checks passed across Garden Row → Landing Yard → Garden Row → Gantry
Works → Garden Row → Gantry Works → Garden Row → Gantry Works. A save
already at Landing Yard reverses the first two destinations. The fixture
provides missing starter workers and gear and empties the purse. It flew
with zero travel cost and triggered one diversion, on the first Gantry trip.
Every approach had solid ground within 24 m of the pad before reveal.
Saving under cover was blocked and the previous pad remained on disk.
One skip during the destination caption still waited for safe ground.
The minimum measured clearance was 9.7 m and the lowest nose vs. travel
direction dot product was 0.94. Quit and Continue at Gantry retained the
damaged hull, workers, upgrades, chest capacity, 820 Cubes and 4 Parts.

The median of the worst process times per flight fell from 6,198 ms on
five earlier hops to 532 ms on seven hops after streaming the landing area
over multiple frames. Use the `[orbit-perf]` maximum between lift-off and
the nose-direction check for each leg. The revised `[walk-travel]   cover`
lines counted 63–138 frames under cover, lasting 5.8–14.3 seconds. A slow
build can still extend the wait.

## Planetary returns

The first two-world walk passed 70 checks. Verdance blocked departure at
14.000% and allowed it at 15.005% after six towns and the Mk V drive. The
return walk passed 125 route checks and 11 click checks. Each flight used
the rocket prompt, Other planets, selection keys and Launch. The intermediate
flight to Garden Row played in full and the second approach to Ochre used
the real skip key.

| Landing in order | Loader time | Longest loading frame | Observed result |
| --- | ---: | ---: | --- |
| Ochre | 29.27 s | 1,213 ms | Bought chest capacity with Glass. At 1,320 of 5,499 cells, Tidewell was locked. |
| Verdance | 30.14 s | 1,577 ms | All six towns and the bridge stayed open. Took a local flight to Garden Row. |
| Ochre, skipped | 15.01 s | 495 ms | Same crew, chest, Glass balance or better and cleaned cells. At 1,375 of 5,499 cells, Mk V could reach Tidewell. |
| Tidewell | 36.92 s | 1,331 ms | Five starter robots, 5,000 Salt, water travel, cleanup objective and both return routes. |
| Verdance | 14.38 s | 425 ms | Landed in the main yard without building the previous Garden Row stop. Both visited worlds were available. |

All five landings blocked saves in flight, restored the camera and controls,
and wrote the ship and pilot within interaction range on solid, unobstructed
ground. The earlier first arrival on Ochre had a 14,006 ms loading frame,
including 12,967 ms spent generating a flat mining district inside the globe.
The spherical route now skips the flat environment on each later world.
The four focused suites below passed 38 tests with 4,005 assertions. These
include the continued availability of the separate Rime and Anvil district
previews and the dedicated skies on all four later globes.

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/test_planets_gate.gd,res://tests/test_planet_anvil.gd,res://tests/test_planet_rime.gd,res://tests/test_sky_sphere.gd \
  -gexit -glog=1
```

The planet fixtures stage town rewards, drive funds, workers and eligible
clean cells on the globe. They use the actual survey denominator, wallet,
inventory, scene changes and compressed saves. They do not measure time to
earn those rewards. Other jobs shared the test host, and first visits and
revisits differ in cost. These loader readings are individual observations.
Rendered frame rate, continuous play through all five planets and offline
progress require separate checks.

## Pilot and camera

A separate 960 × 540 OpenGL compatibility check at a fixed 24 simulation
frames per second used the live `HubHop.hop_with`, `ShipModel`, `Patch` and
`SphereCam` on two bare pads. The first pass showed the camera pointing at
the empty step beside the hull before Lumi had left the seat. After the fix,
the second pass kept the canopy, pilot and both wings in view during the
opening, then followed Lumi to the ground. A nearly side-on view briefly
hid part of him behind the nose on the far side. The test omitted buildings
and used a synthetic pad orientation. Its 16 frames establish the animation
and camera handoff, independent of the cost of drawing a town.

The six suites below passed 68 tests with 4,331 assertions. They cover
immediate control, interruption by a turn or zoom, wide views, reduced
motion and the landing headings on all ten Verdance sites.

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/test_far_yard.gd,res://tests/test_sphere_lens.gd,res://tests/test_sphere_move.gd,res://tests/test_g9_feel.gd,res://tests/test_v6feel.gd,res://tests/test_base_arrival.gd \
  -gexit -glog=1
```

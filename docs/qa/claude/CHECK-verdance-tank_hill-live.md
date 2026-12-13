# CHECK-verdance-tank_hill-live

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Tank Hill (site 3), live: the base is woken with
the real E at the wake console, and the console is traced 0.3, 2 and 5 s into the wake and again
once it has settled. Headless. No game files changed.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=3 --hop-skip --check-state=live --time-scale=4
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=3 --hop-skip --faryard-reach --faryard-reach-quit
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_claude_check_tank_hill_live.gd -gexit
```

No seed flag (default world). Logs are in `CHECK-verdance-tank_hill-live_logs/`.

What was SIMULATED or forced:

- The chain was filled with `HubWalk._fill_chain`.
- The chain's "robot" step was met by one Scoopie spawned at the hub.
- The wake price was granted.
- A Haul Bug was spawned for the robot lane.
- Lumi was placed with `Patch.place_on_sphere`, and the camera was reset behind him.

## Result

- **Wake.** E at the console gave the prompt "E   Wake the Hill Tank  (600 cubes · 30 parts)". It
  woke the base to level 2, with the toast "Hill Tank is awake ... +300 Parts". After the wake the
  console has no prompt, which is by design (`HubPurpose.landmark_prompt`).
- **Reach.** The bin, Workbench, Locker, Bot Bay and pad are all on open ground that leads out.
  `--faryard-reach` gives PASS before and after the three machines are built.
- **Built bench.** It has no Interactables entry, by design. `SliceOrbit.near_bench()` is true
  1.7 m from it.
- **Bot Bay.** The prompt is "E   open the Bot Bay", but the camera arm is only 2.6 m there,
  against 6.2 m at the other stations. This is the Bot Bay wall fault Q03 already reported.
- **Robot lane.** A Scoopie and a Haul Bug cleaned 59.9 junk into 4 bales and hauled all 4 in
  120 game s, for +23.99 cubes at the woken rate. There was 0 s of stall, and one hex was cleaned
  ("Hex clean" toast).
- **Console E point.** TargetReach says "building" there. It lies inside the Tank Hill base
  character's 22.2 m keep-off square (site-local x 24.9..47.1, z -47.1..-24.9, grown 1 m). Lumi is
  put on open ground 1.5 m off and still gets the prompt, so this is a note, not a block.

## Q04's "pale slab" traced

**The slab is the roof of a bus shelter**, built by `StreetFurniture._bus_stop`
(planet/street_furniture.gd, about line 229).

The shelter is on the sidewalk 6 m behind the console. In site-local metres:

- the back wall's solid is 3.4 × 2.45 × 0.25 m at (24.50, -31.00), yaw -90;
- the roof is 3.6 × 0.1 × 1.65 m, 2.45 to 2.6 m up.

With Lumi at (23.73, -36.89), the play camera's eye rests at (24.46, -31.11), 3.16 m up. That is
straight over the shelter, about 0.6 m above its roof. The line from the eye to Lumi's chest
passes through the roof at (24.29, 2.55 up, -32.48), 0.24 of the way from the eye. It does this
at +0.3 s, +2 s and +5 s into the wake and after it has settled. No collider lies on the
head-to-eye line, so the arm stays at its full 6.2 m.

Why: SphereCam shortens its arm only for colliders (`_collide`: WORLD, then PROP from `PROP_NEAR`
out). The shelter's solids are its back wall, end wall and pole, all 2.45 m tall at most. The roof
and glass are mesh only, so the arm cannot see the roof and the camera settles just above it.
Because the eye is only 3.16 m up on this slope, the roof fills the lower half of the frame, which
is what Q04 saw.

## Regression: `tests/test_claude_check_tank_hill_live.gd`

The test builds the street furniture the way VerdanceSite does: `CityLayout.new(seed,
START_EXTENT)`, hub town radius, 6 town seeds. For every bus shelter it asks that something solid
stands at the roof's centre, 2.52 m up, so that the camera's prop sweep can see it.

**At c11b84d9 it fails: 105 of 105 shelters have no solid at the roof.** That is 1/2 asserts;
the fixture assert passes.

Suggested fix, not made. Either of these would do:

- give the shelter a thin PROP box at its roof, or
- have the camera's sweep treat furniture meshes over 2 m as props.

A third option is to keep furniture off the 8 m behind a wake console's E point. That only helps
at consoles, though: the camera can sit on any shelter roof anywhere in town.

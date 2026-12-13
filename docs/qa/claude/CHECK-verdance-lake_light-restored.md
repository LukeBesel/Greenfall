# CHECK-verdance-lake_light-restored

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Lake Light (site 6), restored: woken and set to
level 5. Headless. No game files changed. **Result: pass.** No blocker was found, so there is no
GUT regression.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=6 --hop-skip --check-state=restored --time-scale=4
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=6 --hop-skip --faryard-reach --faryard-reach-quit
```

No seed flag (default world). Logs are in `CHECK-verdance-lake_light-restored_logs/`.

Simulated, as in the other checks:

- the chain was filled, which built the Workbench and the Bot Bay;
- a Scoopie was spawned for the chain's robot step;
- the base was woken with `HubPurpose.wake`, and the toast "Lighthouse is awake ... +30K Cubes"
  showed;
- the level was set to 5;
- a Haul Bug was spawned for the robot lane.

## Result

| Station | Reach | Prompt / use | Camera |
|---|---|---|---|
| bin | solid; open ground 1.5 m off | none (by design) | clear |
| Workbench (built) | open, leads out | `near_bench()` true at 1.7 m | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay (built) | E point inside its solid; open ground 1.5 m off | "E   open the Bot Bay" | clear |
| wake console | open, leads out (the E point itself is clear, unlike Tank Hill and Stack Works) | none once woken (by design) | clear |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

- `--faryard-reach`: PASS before and after the three machines are built.
- **Console surroundings.** No town solid stands near the console apart from the lighthouse's own
  kit solids: the tower 5.54 m away, the kiosk 1.20 m away, and a 2.8 × 1.0 × 2.2 m block 5.01 m
  away.
- **Robot lane.** A Scoopie and a Haul Bug made 4 bales and hauled all 4 in 120 game s, for
  +24.03 cubes, with 0 s stalled.

## Q04's Lake Light notes, measured

These are framing notes, not blockers. The screen fractions come from the play camera's
projection in a headless run. The headless viewport is 1280 × 1280, and the camera keeps its
height, so the vertical fractions match 720p. The hub card's place on screen is only approximate
in a square viewport.

- **From the console:** the lighthouse foot is at 0.44 of the frame height. The middle is at
  -0.52 and the lamp room at -2.81, so both are above the frame. The lamp is about three frame
  heights out of view.
- **From 12 m off the pad, facing the tower:**
  - a town building and its facade instances stand between the eye and the tower's lower 3 m (at
    site-local (-10.43, -25.10), a third of the way). These are the shopfronts Q04 saw.
  - the tower's middle projects under the hub card, and its top is above the frame.

These agree with Q04's "illegible" verdict: the lamp is out of frame and the hub card covers the
tower. Nothing at Lake Light blocks play.

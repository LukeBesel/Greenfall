# CHECK-verdance-home-restored

The home landing yard (Verdance base 1, site 0), fully built and levelled to 5. Snapshot
`c11b84d9`, branch `ext/claude-check-verdance-home-restored`. Headless. No seed (default world).

**Result: pass.** Every station of the built yard is reachable on foot from the rocket, and its own
E is offered round it. The Scoopie and Haul Bug lane works and sells at the home bin. The home
Workbench is in the robots' obstacle map; the far bases' bench is not (CHECK-verdance-gantry_works-live).

## Command

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro \
  --chk-site=0 --chk-state=restored --chk-lane=120 --time-scale=4 --crew-debug
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`, as in the two earlier checks, with
two changes:
- the prompt sampler retries at 0.85 x the reach when 0.55 x lands in the station's own solid (the bin);
- moving fauna anchors are skipped. A bird's feed anchor follows the bird nearest Lumi, so it is not a station.

The log is `CHECK-verdance-home-restored_logs/restored.txt`.

**Simulated:**
- Every `YardBuilds` machine was marked built, with its `built` event: shack, generator, lamps, composter, radio, locker, camera bot, nursery, Bot Bay, shuttle.
- The lane's Scoopie and Haul Bug came from `SphereCrew.spawn`.
- The wallet was topped up.

The level is the game's own: `Hub.upgrade()` four times, paid, from 1 to 5.

## Trace

| Station | pad-local (m) | reach | own E offered | walk grid in E disc, joined to the rocket |
|---|---|---|---|---|
| CD player (radio) | 5.0, 6.0 | ok | 8/8 | 37/37 |
| Locker | 7.6, 6.7 | ok | 7/7 | 37/37 |
| Bot Bay | 6.0, 14.1 | ok | 6/6 | 55/55 |
| Trash bin (its upgrade E) | -8.0, 5.2 | ok | 7/7 | 19/19 |
| Rocket ("choose where to fly") | 0.0, 0.0 | ship is solid (by design) | 8/8 | 18/18 |
| Workbench | -8.0, 14.0 | ok | 6/6 | 57/57 |
| Water Tower foot | 14.7, -40.6 | ok | no E at home (by design) | 63/63 |

- **Walk grid:** 22 964 of 22 968 free cells within 48 m are joined to the rocket.
- **Robots' obstacle map:** the Workbench is inside it (2 circles, edge -1.17 m). The E points of the radio, Locker, Bot Bay, bin and rocket lie outside every circle.
- **Lane, 120 game s at 4x:** 1 hex worked, 3 bales cashed (5.2 cubes; home prices), unloads 0.0 m from the home depot. No robot was inside a building or parked on an E point, and there were no `[crew]` stall or no-path lines.

## Notes

- **PowerFx errors:** the four quick `Hub.upgrade()` calls print 7 `SCRIPT ERROR: Left operand of 'is' is a previously freed instance` at `planet/power_fx.gd:43`. The level rebuild frees lights while a power flicker still holds them. This is the PowerFx fault already found and fixed in Q03 (draft PR #111), not in this snapshot. Nothing else went wrong after it.
- **The Water Tower:** its foot is reachable, but it offers no E at home. `HubPurpose` shows the landmark spot only at an unwoken far base. The probe's call to `landmark_prompt()` returns "Water Tower: asleep." because it was called directly; the spot itself is hidden.
- **The bin at level 5:** it is still "Dented Bin (Lv 1)". Bin levels are their own upgrade, so this is not a fault.

No regression test: nothing failed.

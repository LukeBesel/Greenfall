# Recheck on 56b6e46e, part b: hand-off faults 8-16, VD26, VD31

Issue #98. Hand-off list: issuecomment-7666959783. Build checked: `56b6e46e` (detached worktree). This branch
(`ext/claude-recheck-56b-b`, from 56b6e46e) holds only copies of the old probes and tests, one new headless lamp
probe and the logs. No production file was changed. All runs were headless. Fault 15 (Q04, rendered) was skipped as
the brief asks. Faults 1-7 are in part a.

## Result

| # | Fault | Old branch | 56b | Measured on 56b |
|---|---|---|---|---|
| 8 | The Fabricator builds one robot past the fleet cap | vd20 | **FIXED** | GUT `test_claude_vd20`: both cap asserts pass (the crew stays at 6 / 6 in the fixture, where c11b84d9 had 7 / 6). The new `BotFabricator.refund_full_order` refunds a paid order when the bench fills the last slot, instead of delivering it. Two asserts still fail, but they test the old rule, not the fault: "delivered once" after a reload (the order is now refunded, not delivered), and "space back: one new paid order" (the test's simulated removal `crew.units.pop_back()` no longer lowers `crew.robots()` at 56b: still 6 robots). These are test artifacts, not a cap breach. |
| 9 | A failed spawn keeps the money and drops the order | vd19 | **FIXED** | GUT `test_claude_vd19`: 3/3 tests, 17/17 asserts pass. With three blocked deliveries, 140 cubes and 14 parts are spent once for one Haul Bug (c11b84d9: 299 / 47, and a Scoopie instead). The order stays as `cur` with status "Waiting for delivery." |
| 10 | A bale is sold twice if Lumi picks it up in the hauler's last ~0.3 s | vd27 | **FIXED** | `vd27_probe`: 12 trials, **1 sale each** (c11b84d9: 2 sales in 6 of 8 races, plus the carry trial). In the races where Lumi held the cube, the hauler takes nothing (`SphereBales.take` now refuses a carried or claimed cube). The probe still prints one FAULT, "carry #4: Rivet-1 took the bale 5.80 m from where it lay". That is the probe measuring from the bale's first spot: Lumi had dropped it 7 m away, and the hauler fetched it there and sold it once. This is a probe artifact. A shoved bale (trial #3) is now taken from 2.46 m (c11b84d9: 9.05 m). |
| 11 | Deliveries go to unwoken hubs | vd24 | **FIXED on Verdance** | New `BotFabricator.delivery_sites`: on Verdance, only home and hubs that are woken **and** have a Bot Bay. In the probe run, one delivery landed: a Scoopie to home (site 0, woken, the unpaired hauler's yard). c11b84d9 sent it to site 1 (unwoken). The other five probe deliveries did not happen: the 56b line paces itself on work (`work_fn`, "Next Haul Bug"), so the probe's 6-delivery script no longer fits. Woken hubs 7 and 9 have no Bot Bay in the probe, so they are not eligible. On other planets, `delivery_sites` still returns every site (code read). |
| 12 | Fabricator model 0.5 m from the bench, and a second copy at (-6, -9.6) | vd30 | **FIXED** | `vd30_probe` (`--fabricator --fabricator-build`): one FabricatorModel only, the yard's own on the `fabricator` anchor (-6.00, -9.60), 17.2 m from the bench, with the bench point outside its box. Bench walk-ins 8/8, rings 8/16 (1.5 m) and 13/16 (2.5 m), the same as the c11b84d9 control. Bot Bay 7/8, unchanged. Probe verdict: 0 faults, PASS. On the globe, `_place_model` now binds the yard's anchored model, and `MODEL_OFFSET` is a flat-world fallback only. The static GUT `test_claude_vd30` still fails 3/3 because it computes the spot from `depot * MODEL_OFFSET`. That path no longer runs on the globe, so this is a test artifact. |
| 13 | Lumi's lamp stuck at 1.0, day and night | Q12 | **STILL** | New headless `rb_lamp_probe` (time set and frozen like q12): `OrbitDay` processing false. LumiLamp energy 1.00 and visible at noon (daylight 1.0) **and** at midnight, on Verdance, Rime and Anvil. `planet/orbit_layers.gd:34` still calls `day.set_process(false)`, and nothing else sets `lamp.light_energy` (grep). |
| 14 | Long Nights does nothing on Rime and Anvil | Q12 | **STILL** | `--planet-start=rime` and `=anvil`: the WorldLookView look has `night_dark 0.55` and a 15-key grade. SkyDirector has `night_dark 0.00` and an empty grade. Night exposure 1.78 and ambient 1.28 on both, the same numbers as Q12. One difference from Q12: Anvil's SkyDirector grade was empty here too (Q12 saw its env script fill it). This was read ~4 s after the loader, so it may be timing. |
| 15 | Verdance restarts unreadable at 720p | Q04 | not checked | Rendered. Skipped per the brief. |
| 16 | Anvil pads off the ground, no ground collider after a hop | Q10, Q11 | **FIXED (headless)** | `q08_probe --orbit-planet=anvil --q08-sites=1,7,9,10,4,6,11,12,13,19` (plus home 0): **0 of 11 flagged**. Every pad has ground +0.00 m, sky clear to 40 m and clearance 7.0-11.9 m. At c11b84d9: 1 / 10 sunk 1.8 m, 7 / 9 solid over the pad, 0 / 4 / 6 / 11 / 12 / 13 / 19 with no collider for 60 s. At 56b, `anvil_sites.gd` places a landing pad from the yard frame (`_landing_pad`). Only headless was checked, as before. |
| VD26 | A far Scoopie keeps its old speed after an upgrade | vd26 | **FIXED** | GUT `test_claude_vd26`: 2/2 tests, 18/18 asserts pass. A far record now gets 2.40 m/s after the Mk upgrade (c11b84d9: 1.60). `SphereFleet.upgrade_tier` now sets `u["rec"]["speed"]`. |
| VD31 | At 8x, sales land behind the loading screen | vd31 | **STILL** | Save (ring 1), then load at `--time-scale=8`: **2 of 3 sales, 763.12 cubes, before the first playable frame** (A 194.06 + C 569.06 at f661, first playable frame f662 on 763.12, disk 0.00). These are the same numbers as on c11b84d9. Each load is still sold once and the balance adds up (probe PASS). |

## Commands (56b worktree, after `godot --headless --import --path .`)

```
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/claude/recheck_56b_b/test_claude_vd20.gd -gexit   # also vd19, vd26, vd30
godot --headless --path . -s res://tools/claude/vd27_probe.gd -- --fresh --orbit --no-intro
godot --headless --path . -s res://tools/claude/vd24_probe.gd -- --fresh --orbit --no-intro --fabricator --fabricator-build
godot --headless --path . -s res://tools/claude/vd30_probe.gd -- --fresh --orbit --no-intro --fabricator --fabricator-build
godot --headless --path . -s res://tools/claude/rb_lamp_probe.gd -- --fresh --orbit --no-intro [--planet-start=rime|anvil]
godot --headless --path . -s res://tools/claude/q08_probe.gd -- --fresh --orbit --no-intro --orbit-planet=anvil --q08-sites=1,7,9,10,4,6,11,12,13,19
godot --headless --path . -s res://tools/claude/vd31_probe.gd -- --fresh --orbit --no-intro --save-dir=rb56vd31 --vd31=save --vd31-ring=1
godot --headless --path . -s res://tools/claude/vd31_probe.gd -- --orbit --no-intro --save-dir=rb56vd31 --vd31=load --time-scale=8
```

The probe and test files are unchanged copies from their branches (vd19, vd20, vd24, vd26, vd27, vd30, vd31, q11).
The GUT copies sit in `tools/claude/recheck_56b_b/` instead of `tests/`, so they stay out of the suite.
`rb_lamp_probe.gd` and `rb_lamp_steps.gd` are new. Logs are in `recheck_56b_b_logs/`. The full `tools/run_tests.sh` was not run.

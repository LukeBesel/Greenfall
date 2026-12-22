# Track A3 art-bases: hand-off (paused 9 Dec 2026)

For a session that has never seen this work. Track: the bases, their machines and the rocket (docs/archive/HELPERS.md, A3).
Branch `art/bases` (draft PR #6, do not merge by hand; the integrator merges it into `wt/batch5`). Paused at the commit that
adds this file, on top of `7ac69939`; the tree is clean and compiles. `f55df6c9` and everything before it is already in
`wt/batch5`; `5f634407` and `7ac69939` (far bases) are NOT yet.

## Rulings I worked under
- docs/ART_DIRECTION.md (branch art/direction): Settler livery on everything the Settlers built: shell white #d9d2c4,
  graphite #2b2d30, ONE service-orange band #d9772b; old-town teal on the workbench, lean-to and street lamps only; cyan is
  Lumi's alone; amber = "your next step"; no green lamps on machines; hazard yellow is paint.
- Owner's rule (planet/street_power.gd [world3]): nothing works when you land. A light is on only on what the player fixed
  or built. The crash pod may keep its dim running lights.
- Light track's night grade: a pool reads as WARM against cool, not brighter white: #ffc98a, omni 1.2-1.8 at 4-6 m.
- Perf track's budgets: workbench 12k triangles; yard lights unshadowed, range 9 m or less, fade from 40 m; on Low a
  machine keeps one pool light. Pad textures are still 3 x 2048 (asked to shrink; not done).
- Colliders, E spots and build spots stay where they are. Yard colliders belong to track G3.

## Done
Rendered from the play camera on software GL (Low, 960x540) and looked at; nothing has been seen on a real GPU or on High.
- Livery and palette: `systems/camp/yard_art.gd` palette consts, `data/machine_art.json` (small picture signs, graphite rims),
  `data/ship_style.json` + `systems/ship_style.gd` (rocket default: shell white, service orange, amber glow; ids unchanged).
- Bases round 2 patch merged: far bases stand on the quay deck (`OutpostPad.build("generic")`); its lamp shafts and
  planters were removed. `art/models/outpost/outpost_pad.glb.import`: LODs on.
- Bot Bay (`YardArt.bot_bay`): orange shutter band, strip lamp inside, parts rack. Locker: one orange band. Bins in livery.
- Machines built new (wear 0.12) use the kit's clean state: `YardArt.state_for` threshold 0.14 (a fixed bench stays "repaired",
  tests/test_outpost_art.gd pins both). `story/signal_tower.gd`: the mast at 0.12 (one line, G1's file).
- Night lights: `YardArt.night_light / drive_night_lights` (energy follows the sun where the light stands; `YardSite._process`
  drives it). Consts `LAMP_ENERGY 5`, `LANTERN_E 1.8`, `KIT_LIGHT_X 2`, `DAY_K 0.12`, `LOW_KEEP_E 0.5`, `POOL`.
- "The base comes alive" beat: the workbench's storm lantern (`YardArt.bench_lantern`, a child of the bench body) and the bin
  bay's lamp (`YardSite.bay_power`, `_on_bench_lit`) are dark on landing and stutter on together when the bench is fixed:
  0.5 s dark (`YardArt.FIX_DARK_S`), PowerFx.STUTTER 0.65 s, steady from 1.15 s. Track G6's sound `bench_on` is baked to
  these numbers: tell G6 before changing them. Far bases: `planet/sites/far_yard.gd build(i, "bench")` does the same beat and
  lights the pad's edge lenses (`OutpostPad.power_pad`, `_pad_lights`).
- Far bases' workbench: `YardArt.field_bench` (Settler livery) replaces hub_purpose's orange stand-in, same collider box.
- `systems/camp/machine_reveal.gd`: on the globe it drew a white bar across the screen (world y = 0 maths); uses the local up
  now, amber, thinner, no sparkle.
- Triangles (`YardArt.Kit.box/cyl/bolt/pipe`: parts thinner than `THIN_M` 5 cm drawn without bevels): workbench 22.1k -> 8.4k,
  Bot Bay 31.1k -> 11.4k, lean-to 36.4k -> 12.8k, generator 13.1k -> 7.0k, Locker 6.7k -> 2.7k.
- Pad paint: bin-bay arrows smaller, dull, worn (`art/models/outpost/build_pad_maps.py`, own `arrows` layer; the script
  reproduces the committed PNGs exactly, 40 s).
- Boards: `docs/art/bases/stage1_yard.jpg`, `stage1_far.jpg`, `stage2_first_night.jpg`, `stage3_far_bases.jpg`.

## Tested
- Full `tools/run_tests.sh` passed (GUT 1330/1330, check_exit all PASS, exit 0) on `cd98336` (stage 1), 8 Dec.
- NOT fully tested since: three later full runs were each stopped by a change of brief or by this pause. On `7ac69939` only
  these ran and passed: GUT `test_outpost_art` (10/10), `test_machine_art` (12/12), `test_machines_appear` (2/2), and the
  rendered looks. The art guard (`ART_GUARD_RENDER=1 tools/art_guard.sh`) was never run to the end on any stage: run it.
- Not verified: `--city-walk`, `--target-reach`, `--site-reach`, `--hex-audit` after `5f634407`/`7ac69939` (no collider was
  moved; the field bench keeps the stand-in's box, layer 1, 1.7 x 1.0 x 0.9). Old saves. Load time and hitches.

## Half done / open
- `--faryard-look-time=T` (far_yard.gd `_dev_look`) does not give night at every base (Bus Depot, hop 5, came out as day):
  `SkyDirector.spin_for_local_time(t, pad.origin)` is probably overwritten on arrival. Stack Works (hop 4) is right.
- Air Scrubber is paid for and never drawn (`automation/hub.gd`, `visuals = false` on the globe). Proposed and agreed with
  the integrator: a bank at site-local (9.7, 0, -3.6), 1.3 x 3.9 m, on the pad's east edge between the Locker and the signal
  tower, model `YardArt.scrubber()`, count from `GameState.world["hub_scrubbers"]`. It needs a solid: G3 owns yard colliders;
  it lands only with the four walks green. Nothing of it is written yet.
- Rocket: Mk II-VII and the Locker's paints never rendered; lift fans show a striped disc from below; thin gear, no dirt
  from the ground up (`art/models/shuttle/build_shuttle.py`, `automation/ship_model.gd`). `shuttle.glb` 38.5k (budget 40k).
- `story/signal_tower.gd` tip lamp is cyan (`GLOW`); the bible says no cyan on machines (G1's file).
- Art review 2 A3-3/A3-4: the Bot Bay's corrugated side wall is flat; the Locker should stand on feet on the slab.
- `ship_model.gd` still has `const GLOW` cyan for the ship's face eyes.

## Next three steps
1. Merge `origin/wt/batch5`, run the full `tools/run_tests.sh` and `ART_GUARD_RENDER=1 tools/art_guard.sh` on the result,
   fix what they show, hand `7ac69939`'s work to the integrator (`session_01RfzdfCucsHSY2tLsWjATmX`).
2. Air Scrubber bank in `planet/sites/yard_site.gd` (visual + solid), then `--city-walk`, `--target-reach`, `--site-reach`,
   `--hex-audit`, and send G3 the spot.
3. Rocket: render Mk I-VII and each Locker paint (`scenes/ship_preview.tscn -- --ship-view=lineup --out=...`,
   `tools/shuttle_shots.sh`), fix the lift-fan disc.

## Commands
- Yard at each build stage: `tools/base_shots.sh OUT --base-shots-times=day,dusk,night [--base-shots-stages=0,1,2,5]
  [--base-shots-views=first,bench,bin,west,wide,east]`; `--base-shots-lights` / `--base-shots-glow` list lights and
  see-through meshes; the fix frame by frame: `FIXED_FPS=30 tools/base_shots.sh OUT --base-shots-times=night
  --base-shots-stages=0,1 --base-shots-fix=west`.
- Machines close up (90 s): `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution
  960x540 res://tools/yard_lineup.tscn -- --out=PREFIX --shots=botbay,botbay_in,lockerq,bench,shack,bins,tower [--night]`.
- A far base: `... -- --fresh --orbit --no-intro --no-hud --quality=0 --rocket --orbit-hop=N --hop-skip
  --faryard-look=PREFIX --faryard-look-time=0.0 --faryard-look-wait=12 --quit-after=700` (frames: rocket, pad, the same two
  `_awake`, then bench, locker, bot_bay).
- Triangles: `godot --headless --path . res://tools/machine_stats.tscn`. Numbers of a frame: `python3 tools/frame_stats.py IMG`.
- One GUT file: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit -glog=1 -gselect=test_outpost_art`.

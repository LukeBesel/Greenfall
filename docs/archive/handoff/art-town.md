# Track A2 art-town: hand-off (paused 9 Dec 2026)

For a model that has never seen this session. Track: the look of the start town on round Verdance
(buildings, streets, ground, street dressing). Rules for every track: `docs/archive/HELPERS.md`. Style bible:
`docs/ART_DIRECTION.md` on `origin/art/direction` (its "Rulings log" too). My running notes with every
finding and its state: `docs/art/TOWN_LOOK.md`. Draft PR #27 (not for merging by hand).

## Where it stands
- Branch `art/town`, head = the commit that adds this file, on top of `ce2647a7`.
  `ce2647a7` = `origin/wt/batch5` 2f925992 merged + town stages 1-3. The tree compiles and loads.
- Integrated so far by the main session: stage 1 (699f675) and stage 2 (640a22b, then 5c2a265) are in
  `origin/wt/batch5`. Stage 3 (`a5ecffb`, `ce2647a7`) is NOT integrated yet.

## Done and tested
| Head | What | Tests |
|---|---|---|
| 9f0e901 (stage 1) | streets and pavements as one dark damp surface (`planet/sites/town_road.gd`, `art/shaders/town_road.gdshader`), darker ground, mipmaps + VRAM compression on 296 vendor textures (the facade sparkle), murals and bunting faded | full `tools/run_tests.sh` exit 0: GUT 1326/1326, every walk |
| 640a22b (stage 2) | one ground ramp in `planet/sphere/sphere_ground.gdshader` (dirty = matt grime, swept `clean` = dark damp earth, then the light track's moss and grass), flower murals and billboard poster removed (one ghost sign a town), the effects track's clean trail read by TownRoad (`CleanTrail.register`) | GUT 1685/1689, walks 33/38; every red was another track's (confirmed by the main session) |
| 6b88c0b | swept strips seen in a render, swept earth's wet patches roughness 0.3 (art director's ruling) | GUT 1716/1720, walks 34/38, same reds + `test_input_feel` (a load-timing fault of the feel track) |
| a5ecffb (stage 3) | working street lamps throw a warm pool (`art/shaders/lamp_pool.gdshader`, `planet/street_power.gd`), billboard is a bare frame, bleached awnings, small enamel stop sign | GUT 1725/1725, walks 38/39 (red: `walk_input`, the goals track's). Art guard with renders: 12 pass, 4 warn, 5 fail, none town (fauna animations, skimmer triangles, hub 1 target count that moves with build timing) |

## Half done / not verified
- **`ce2647a7` has NO finished test run.** Since a5ecffb it adds: merge of batch 2f925992; ivy cards only
  on brick (factory kit) fronts (`planet/city_view.gd`, the `kit == FAC` condition by `ivy_card`); lamp
  lights by quality `OMNIS_Q = [2, 6, 12, 12]` with distance fade (`planet/street_power.gd`). It was
  imported without script errors and rendered (board `docs/art/town_stage3.jpg`); the full run was
  killed at the pause. First thing to do: `tools/run_tests.sh` on it.
- Lamp pools: seen on software GL at Low only. The pool reads whitish on pale pavement, and a real
  light near the camera throws a strong highlight on wet asphalt. The 12 / 2 light counts are the perf
  track's budget from engine limits, not measured on a Mac.
- The clean trail on streets was seen with my dev hook `--town-sweep` (removes pieces along a line),
  NOT with a real scoop pass: the effects track's `--fx-burst` never reached a frame here. Where few
  pieces lay the trail is separate round patches; the fix is not mine (effects `CleanTrail.sweep` along
  Lumi's path + the feel track's scoop, on `origin/art/fx` b3e633c3 and `origin/game/feel` 8c91102b).
- Ivy: removed from plaster fronts as a stop-gap. The real fix (leaf shapes and leaf light in
  `art/shaders/building_ivy.gdshader`) is open. My reading, not proven: dark green under the orange
  dusk sun beside a pale wall goes near black; winding and normals of `BuildingDetail.ivy_card` are right.
- Art guard `reach hub 1` and `targets` numbers move with machine and build timing (15500 / 14665 /
  12740 / 10399 seen for hub 1). Not root-caused; with the QA track.
- Nothing here has been seen on a real GPU (Metal, Forward+, High).

## Next three steps
1. `tools/run_tests.sh` and `ART_GUARD_RENDER=1 tools/art_guard.sh` on the head; hand the sha to the
   main session (stage 3 is the lamp pools, billboard frame, awnings, stop sign, ivy on brick only).
2. The art director's remaining list for the town (reviews 3 and 4): the lake hut's blot-rust panels;
   one brick scale (a brick is 21 cm; the yard's brick is a pebble-dash at a huge scale); the pink facade
   with shutters pasted at angles; the cleaned start yard on the ground ramp (it reads as a sports pitch:
   with the light track for the greens); skyline in haze at the horizon colour; ivy done properly.
3. Play-camera faults sent by other tracks: a street lamp near the camera hides Lumi south of the pad
   (`--orbit-spawn=6,18`); the "Crane Court" street sign crosses the launch and landing camera at the
   start pad (move or lower it; colliders change only with `--city-walk` and `--target-reach` still passing).

## Commands
- Import after a merge: `godot --headless --import --path .`
- A town tour from the play camera, one load: `DELAY=300 tools/shot.sh NAME --orbit --no-intro --no-hud
  --life-tour=screenshots/x/s --life-tour-start=105 --life-tour-stops="x,z,yaw,time,wait_s;..."`
  (metres from the start cell; time 0 = midnight, 0.4 morning, 0.735 dusk). Give a stop 15 s or more:
  the litter is laid again after a teleport. Add `--life-clean="rings,level,x,z"` for cleaned ground
  (level 4 powers the street lamps), `--town-sweep=x0,z0,x1,z1,width` for a swept strip.
- Numbers: `python3 tools/frame_stats.py IMG...`; boards: `tools/art_board.py OUT BEFORE_DIR AFTER_DIR name:label`.
- Materials without the globe (10 s): `tools/town/look_preview.tscn -- --out=/abs/x.png --what=ivy,road`.
- Checks that must stay green when a collider or the walk area could move: `--city-walk`,
  `--target-reach`, `--hex-audit --hex-audit-quit` (each `godot --headless --path . -- --fresh --orbit --no-intro ...`).

## Rulings and constraints I worked under
- Owner, 8 Dec: looks and feel first, one planet, "Moon Sweepers" calm, professional sci-fi, not AI-looking.
- OWNER RULE (planet/street_power.gd): street lamps start dead and come on with progress. The start
  town stays unlit by street lamps at night; only powered lamps get pools. The art director does not
  overrule this (settled with the main session, 9 Dec).
- Art director: cyan is Lumi's only; ground is dark damp asphalt, never pale sand; greens olive, never
  lime; no flower murals or posters (at most one ghost sign a town, saturation under 0.3). Ruling of
  9 Dec: my swept-earth value stays; soil's floor on the ground band is 30 at dusk and 28 at night,
  reached by the light track, not by a brighter `clean`; wet patches roughness 0.25-0.35.
- Ownership: junk and litter looks (planet/junk_looks.gd, art/models/junk, the junk and litter shaders,
  planet/sites/sphere_litter.gd) belong to the junk track, not this one. In sphere_ground.gdshader the
  `verd` (regrowth) block is the light track's, the trail block the effects track's, the beach `grain`
  the water track's; `clean`, `dirt` and the wetness block are this track's.
- Files outside my track that I touched: planet/sites/verdance_site.gd (`_roads`, `_sidewalk_material`,
  `_cell_at`), planet/sites/life_dev.gd (one line: `--town-sweep` in the tour), tools/walk_travel.gd
  (line 735, a duplicate `var`), planet/street_furniture.gd (the stop sign), .gitignore, CLAUDE.md.
- Open questions: none waiting on the owner. Whether a few lamps should be alive at the start as a
  story beat was raised with the main session as the owner's call; no answer needed to continue.

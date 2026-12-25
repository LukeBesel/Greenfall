# Verdance street repairs

A town block covers a 36 m square. Each land hex counts towards the block
containing its centre. A block with no eligible centres uses the land it
touches. Water and `F_HUB` ground never count. Keep `F_SITE` land eligible.
A repair needs at least one eligible hex and every one clean, using the
usual 5% remaining threshold. Lights can come on earlier.

## Finding the last hex

Open Lens view while standing on a street with one eligible hex left. Turn in place. The distance to the centre should hold steady and the bearing should change with the camera. When Lumi crosses into the target hex, the readout says “Here”. The tip disappears when a robot clears the target. A full chest keeps its bale prompt and an active detector keeps its own signal.

The [camera tests](../../tests/test_sphere_lens.gd) cover a tilted surface, four directions, the wallet, the radio and a running event. The [town tests](../../tests/test_town_life.gd) cover a shared crossing, a narrow shore, and a pickup before the next survey. At 720p with large UI, check that neither the wallet nor a raised radio line obscures the final number.

## Repeat the checks

Run the focused fixtures from the imported project root with Godot 4.7.2.
This Linux example isolates the run from player data.

```sh
(
  set -eu
  work=$(mktemp -d)
  export XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
  mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  godot --headless --path . -s addons/gut/gut_cmdln.gd \
    -gtest=res://tests/test_city_repairs.gd,res://tests/test_town_life.gd -gexit -glog=1
)
```

For the save comparison, keep copies of the [earned route](../archive/PACING_2026-12-13.md#earned-route-checks)
profiles at each stop. The two temporary GUT probes used seed 4471, grid
frequency 128 and shoreline version 5. They ran headless one at a time
under the shared launch and memory guards. To repeat with other saves,
use the [city fixture](../../tests/test_city_repairs.gd) with these inputs.

1. Read `slot_0.save` with `SaveManager.read_dict`. Restore the saved
   Verdance terrain, river mask and site cells in their original order.
   Apply `orbit.cells` with `SphereCells.apply_dict` and load `orbit.site_state`.
2. Use each site's transform, water test and town layout with seed
   `orbit.seed + 7919 * hub_index`. Attach
   [TownLife](../../planet/sites/town_life.gd) and wait for `settled`.
   Compare `block_counts(key)`, `is_repaired(key)` and the block texture's
   alpha. Repeat after the last clear and on a fresh attachment to a
   round-tripped cell array. Make every change in memory.
3. For the Yard, materialize the two hexes below in `SphereField` with
   its starter size limit and building footprints. Run `HexAudit.audit_hex`
   with physics disabled, remove reachable pieces until the hex flips
   clean and call `OrbitPlanet.write_cell` to update the survey.

## Results

The save and reload probe passed 3,666 assertions. Landing Yard had
37 blocks with 3–7 eligible hexes each. In the early Pilot B save the
central block was 4/6. `HexAudit` found all 200 pieces in each of its
two unfinished hexes reachable at Lift 0 using terrain and footprints.
Removing 191 from hex 100874 and 190 from 100276 triggered one
`block_repaired` event for `(0,0)`. Reload restored alpha 1 without
replaying the event. Applying the earlier cells in place reversed the
repair. Marking the whole square as hub ground gave 0/0 and alpha 0.
The separate Garden sample at 39/940 local clears had two repaired
blocks, `(0,1)` and `(1,0)`.

The seven-stop 1× route probe passed 1,943 assertions. In Landing Yard
only the centre was repaired through Fairground. Stack Works added `(3,1)`. At
[`07_Orbit`](verdance_reach.md#earned-return-from-07_orbit), six blocks
were repaired in Landing Yard. The west frontage was complete at 4/4
while the east was weathered at 2/4 and north at 3/4. The complete keys
were `(-1,0)`, `(0,0)`, `(0,1)`, `(2,-1)`, `(2,0)` and `(3,1)`.
The later ten-yard crew simulation reached all 214 town blocks.

These probes checked saved progress, repair signals and texture values.
They omitted live collision bodies, controller movement and rendering.

## In-game acceptance pass

1. In a Verdance street, hold the camera on a damaged shop. Open Lens
   with **V** and move across the intersection. The count follows the
   block under Lumi. The detector still tracks buried parts and a full
   compartment gives priority to **Bale ready**. Close Lens to hide
   the count.
2. Leave one eligible hex unfinished. Some lights can already respond to
   partial cleaning, but cracked pavement, tilted lamps, missing glass
   and a broken roofline should remain. Clear the last hex by hand or
   let a worker finish it. The same 95% rule applies to each hex.
3. Look for resurfaced concrete and crossings, fitted windows and roofs,
   upright lamps and cleared spills. The change takes about 2.4 seconds
   after detection. Reduced motion skips the sweep. Check the next
   street while it is still dirty. Unrelated pickups and machine routes
   must survive both states.
4. Approach the finished block. Gardens grow where space allows, with
   narrow verges at dense rows. Watch for an adult Mossback and its
   young. Visibility, safe ground and local population limits still apply.
   No residents need to be talked to or fed.
5. Upgrade the base, save and continue, then hop away and skip the return
   ride. The correct windows, ivy and paving should be visible on landing.
   A save from before the last hex should show the damage again. There
   is no second event or item reward for restoring a completed block.

## Visual checks

Stand behind each stop line at a four-way crossing. Check the upper signal over one lane and the lower signal beside the other. The suspension pipe should connect the housing and arm even on leaning poles. The [geometry tests](../../tests/test_city_repairs.gd) trace 48 sightlines through the built mesh across all four corners, both pole angles, both signals and all three lenses. The pole should never hide a lens from its own approach.

On a sunlit approach, inspect the crossing paint from above. The stripes should be worn white with irregular gaps. A cleared block should restore the missing stripes without a dark seam on the paired centre dash. An isolated OpenGL render with a directional light showed why repaired crossings looked black. The triangles faced down, so two-sided lighting reversed the normals. The corrected triangles now face up, and the same render with full repair shows continuous light pigment. Check the curb between sidewalk and asphalt from a low angle too. The top of the stone should clear the road without covering the paint or catching Lumi.

[Shop row before](../progress/verdance_block_before.png) ·
[Same view after](../progress/verdance_block_after.png) ·
[Restored public space](../progress/verdance_court.png) ·
[Mossbacks](../progress/verdance_mossbacks.png)

The matched frames use Godot Compatibility with Mesa software OpenGL
at 1152 × 648. A controlled scene builds Landing Yard's 37-block street
layout with seed 4471, the real street furniture, kit models, lighting,
town growth and animal code. Only blocks (-1, 0), (-1, 1) and (0, 1)
receive completed cells in this comparison. Vegetation is advanced
in memory to show early regrowth. The fixture omits the player, HUD,
collectable trash and globe terrain. The temporary base plane and
fixed camera make it easier to compare the same street. These are
render checks, separate from the earned saves and controller walk.

A separate normal-speed controller run continued from Garden Row through
Gantry Works and Signal Heights. Both new crews made and sold their own
bales. Its fourth stop ended at 64.9 simulated minutes. These checkpoints
exercise the economy and route independently of the visual captures.

The combined headless run passed 166 tests across 13 suites. An additional
OpenGL pass checked 16 TownLife cases, including actual instance positions
for the new recycling boxes. Hardware frame times, the visual result on a
moving player camera and a complete human-paced playthrough remain open.

## Vehicles, benches and outlying roofs

Parked vehicles use their original footprints for collision and trash placement.
Check an upright stripped car at wheel height. Each exposed hub should clear
the dark arch liner. The body sits level on four blocks with 21 cm under
the sill. An overturned car should have no blocks. The [vehicle
test](../../tests/test_town_life.gd) checks all three body sizes and
restores a save from before the last cleanup.

Compare the [overturned car](../progress/verdance_chassis.png) with
[the same car upright](../progress/verdance_upright.png). Check the
axles and stamped ribs between the tyres. These low-quality preset captures
use a fixed camera in Landing Yard with litter hidden and a 58 m draw
distance. The second shot stages the repair in memory. To check persistence,
finish a block in play and revisit the street after Continue.

At the same halfway point in the repair as the shop windows, stripped cars get
four tyres, overturned cars stand upright, paint is renewed and benches get
their missing boards. Returning to the same street reads that state from the
saved cells. Compare the [stripped hatchback](../progress/verdance_stripped.png) with
[its repaired wheels](../progress/verdance_refitted.png). These 1280 × 720
OpenGL captures use the same staged kerb camera and daylight, with loose
litter hidden and a 58 m draw distance. Check the wheel spokes against the
dark recess. Move past the windows and check that the sky reflection
follows the view without any speckling on the enamel. The boats stay weathered. The sunken boats are separate from the
street crews’ work.

Walk along the quay and onto each pier. A 0.5 m radius body should clear
all four entrances while the railings between decks still block passage.
The pier test also checks the solid deck beyond each threshold. In the
parked car check, use the same kerb camera at window height and above
the roof. A staged OpenGL run drew both angles before and after the
repair swap for 84 vehicles. Look for a soft sky tint in the glass, a
thin seal around each pane and an even finish on the tyres.

Before the stop line change, seed 4471 had 560 parked vehicles. The
[VD37 measurement](https://github.com/LukeBesel/Greenfall/tree/de7f2fdb749409050e0d6aae2c9afa9a73d23522/tools/claude)
found cars over 29 stop lines. The generator now leaves 40 cm around
the actual painted bar on the approach side. It reserves rejected slots
until parking finishes so later cars keep their places. The
[parking tests](../../tests/test_city_repairs.gd) check all four approaches,
the opposite kerb and the random state after placement.

A new headless hop through sites 0–9 found 530 parked vehicles and zero
overlapping pairs. VD37 measured 887 crossings and 885 stop lines with
no car bodies on either. The smallest body clearance to a stop line was
0.524 m. The crossing measurement uses the body dimensions while the
bumper gap check below adds the mirrors and number plates. The closest pair in each town
passed the six-metre sweep with Lumi’s collision cylinder. A carried
bale disables its own collision. Garden Row had the narrowest body gap
at 1.411 m, with 1.471 m between colliders. To repeat, use the
[VD36 probe](https://github.com/LukeBesel/Greenfall/tree/135be14a1d87ce9eba9e3f1fe4866073a9a4f082/tools/claude)
on this branch, adding 0.16 m to the body length and 0.085 m to the width
for the plates and mirrors. Keep the collider dimensions unchanged.

Bellford’s outer blocks share the neighbourhood’s dusk lighting. Windows
and walls follow each individual street. With two adjacent blocks in the
same 72 m tile, leave one eligible hex dirty on the second street. Look
for new glass and refitted panels on the first street while the second
still has damaged bays. Repeat on both banks and after Continue. The
[test fixture](../../tests/test_wend_skyline.gd) checks all four positions
in a tile, a neighbouring tile and reloading both the dirty and repaired
saves. The bridge uses the crossing repair itself. Check the asphalt on
the span and ramps before and after paying for the bridge.

[Both streets damaged](../progress/wend_facades_original.png) ·
[One street cleared](../progress/wend_facades_west.png) ·
[Both streets cleared](../progress/wend_facades_both.png)

These three 960 × 540 Godot OpenGL frames isolate four buildings on one
tile, facing south. The blue backdrop and empty test surface isolate the
materials from the rest of the game. The block on the right clears first.
The real crew cell update changes the glass, shelves and vines. The last
frame also applies the fixed bridge material to the test surface. This
checks shader behaviour, not the full approach to the bridge.

Beyond the detailed town, a 72 m tile can group several roofs. Only blocks
that actually contributed damaged roof geometry count for that tile. When the
last eligible street is clear, loose rubble and jagged roof pieces disappear.
The original flight clearance is retained even when the debris is gone.
Check both an adjacent dirty tile and a return to a saved town.

The [TownLife checks](../../tests/test_town_life.gd) cover a stripped vehicle
in each of two neighbouring blocks, one upside down, including a last hex,
both repaired and a reload with just one repaired. The [Wend checks](../../tests/test_wend_skyline.gd)
cover tile boundaries, crew clears, save replacement and flight clearance.

[Signal Heights before repairs](../progress/signal_heights_parked.png) ·
[Vehicle repairs only](../progress/signal_heights_refit.png)

These two 1440 × 810 Godot frames use the same earned save, Low preset,
Mesa OpenGL and a fixed time of day. The first shows an automatic purchase
after advancing the last part of a paid order. For the second frame only,
the capture applies the repaired pose to the vehicles in memory. The litter
and buildings deliberately remain unchanged to isolate the comparison.
The capture does not award survey credit or write a player save.

## Camera under the bus shelter

At Stack Works, stand three metres in front of the bus shelter nearest
the Tall Stack console. Face the street. Hold S and hop a quarter second
later, release under the roof, then wait 2.5 seconds. Walk out with W
and let the view settle. Repeat facing the other way. The camera should
stay clear of the back panel, keep Lumi in sight and return to its normal
distance outside. The shelter still has a roof and the hop still fits.

The [follow camera test](../../tests/test_g9_feel.gd) checks clearance
at 30 frames per second. The December 13 VD41 comparison used the
[helper probe at 51f8d774](https://github.com/LukeBesel/Greenfall/blob/51f8d774/tools/claude/vd41_steps.gd)
on a fresh isolated save with a forced trip to hub 4 and staged starting
positions. It used movement inputs for the crossings. The closest shelter
was 44.1 m from the console approach. Both headless runs used the same
30 fps setting. The measurements describe collision and visibility.

| Backing in and standing | Before | After |
| --- | ---: | ---: |
| Frames inside solid geometry out of 97 | 2 | 0 |
| Frames within 15 cm of a solid | 11 | 0 |
| Frames with the roof between camera and chest | 72 | 0 |
| Obstructing meshes while standing | 1 | 0 |

On the corrected crossing the camera stayed at least 0.99 m from the
head reference. The exit had no clipping in 226 frames. After five
seconds at rest the camera was 7.17 m away, compared with 7.22 m on a
fresh reset. Facing in, the live and reset readings both measured
5.02 m. The console stayed clear. The full rendered Stack Works replay
exhausted the test machine's memory.

For a visual check, the test scene used the actual street shelter, Lumi
and the gameplay camera on an empty floor. At 864 × 486 on the low preset
the [close view](../progress/verdance_shelter_inside.png) shows Lumi
between the panels. The [exit view](../progress/verdance_shelter_exit.png)
shows the canopy below the player. The full starting yard also exceeded
renderer memory. Check the moving view and input feel in a desktop build.

## Landing Yard water tower

The starting tower has a concrete trough between its front supports.
Test both gaps before and after lighting the tower. Walk along the pipe,
turn on the spot and leave towards Garden Row. A loaded game must allow
the same movement without a hop, reset or loss of the carried load.

An earned 1× keyboard opening continued at 4× through the bridge. On
the last west-bank cleanup, Lumi lodged beside the left support at yard
coordinates (9.1, −50.7). A direct trip towards Garden Row gained just
0.21 m in 39 game seconds. A separate test at the same position tried
each of four headings for a second. None moved Lumi more than 0.3 mm.

The old collision gap measured 0.988 m across for Lumi’s 1 m body.
The tower now uses 1 m square feet and a 1.65 m trough, with the water
inset and collision boxes sized to match. Each side has 1.363 m of
clearance. The [tower tests](../../tests/test_landmarks_wake.gd) check
both corridors at three levels and clearance at the old save position.

Repeating the four-heading test from the old position gave 6.22 m and
6.32 m in the two directions along the passage. Moving across the gap
still meets the sides after 0.13 m and 0.34 m.

After the geometry change the same save loaded at 31 of 32 west-bank
blocks. With no repositioning or balance edits, the keyboard walk made
six bales during the next 32.5 game seconds, finished the bank and
arrived at Garden Row on foot in 301 game seconds with zero stalls.
The local Scoopie and Haul Bug completed their first sale within 50
game seconds. The run recorded five local sales and nine home sales
by the Windpump wake at 55.8 game minutes. These are scripted inputs
at 4× following a normal-speed opening. This replay began after the
east-bank cleanup.

The earlier east-bank trace also recorded stretches where the walker
could not see a liftable piece. It logged the distant marker only.
On a stall the walker now checks Juno’s local sweep and looks for a
visible alternative on the active bank. The guide in play is unchanged.

A second keyboard replay started at the Workshop at 15.3 game minutes.
It logged one search with no visible piece and recovered. Both banks
finished at 41.8 minutes with 32 west and 10 east. The 1,625 m trip
to the Garden Row arrival trigger took 297.6 game seconds without boost
or stalls. Five more home sales came in during the trip. WREN spoke
halfway and again near the sea. Juno asked for the first local clear
on arrival. This rerun used 4× simulation and scripted 520 ms reactions.

The second replay saved the Windpump at 52.6 game minutes with the
shuttle objective active, five Garden Row sales and 42 home sales since
the Workshop save. All 220 timed presses scored Perfect with no guide
faults. The run predates the new second-yard preview and the check for
an unfunded Windpump. It reached the wake with both currencies covered.

## The Fairground sign

Stand in front of the fallen sign as the yard reaches level 2. The
opening should become a valid crew route when the repair starts, even
while the old board is fading. The new poles should block the crew
as soon as they rise. Save, continue and check the same opening.

The [crew test](../../tests/test_sphere_crew.gd) builds the Fairground
sign and poles between two permanent obstacles. It checks the nearby
steering map and compares the distant crew’s obstacle list with a yard
built directly at level 2. Asking for the same level twice should leave
the cached map alone.

## Gantry Works

Before the repair, pass the dropped cassette on either side and keep
going past the console. The old right passage was 0.77 m across at the
cargo and 0.90 m by the console. Moving both slightly inwards leaves
1.42 m by the cassette and 1.46 m by the console on the 12 m gantry.
The box follows the width of the skewed load.

Once the crane wakes, walk underneath. The [physics test](../../tests/test_street_dressing.gd)
checks the rotated site before and after the lift, after another
upgrade and after returning to the broken model. Only the dropped
cassette should block the middle lane. The console and both rails
remain solid. Also check the repaired yard after saving and continuing.

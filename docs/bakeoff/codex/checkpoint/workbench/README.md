# Settlers’ landing workbench

Original model study for slot 46. Authoring units are metres, +Y up, +Z toward the operator. All five near parts are named after their current roles in `systems/camp/yard_art.gd`. No outside geometry used. This is the workshop on the landing yard, distinct from the stock 1.7 m wide white field bench at other hubs.

## Assembly

Keep the site’s Workbench root and the MeshInstance3D already at child index 0. Use the Body mesh there and retain yard_bench metadata. The other four meshes are children of child 0, exactly as YardArt.dress_bench builds them. Do not add new MeshInstance3D children of Workbench itself. Camp treats all such children after index 0 as loose tools. At high detail, the complete assembly takes five near meshes while broken, four after repair.

| Mesh | Repaired local translation | Broken state / socket |
|---|---|---|
| Body | (0,0,0) | Inherits Camp.BROKEN_DELTA through Workbench. Its vertex positions use bench-local coordinates. |
| Upper | (0,0,0) | Pegboard, spanners, pliers, hammer, parts trays, desk lamp, jars and scope. Use YardArt.bench_state’s existing up_xf and its repair tween. Keep Upper as the camera’s bench_board and parent for the sign. |
| Drawer | (−.65,.54,0) | The hanging middle drawer with its short tray and two tools, pivot for YardArt.bench_state's dr_xf. This translation is required once, avoid double application if loaded as a scene. |
| Lantern | (0,0,0) | Root for the lantern’s flicker_on sequence and point light. The mesh itself stands at (−.98,.95,.22) in bench coordinates. |
| Scraps | (0,0,0) | Visible only while broken. Plates, spring and ground cable compensate for Camp.BROKEN_DELTA. Two bent wires hang from the body. |

All repaired bases are identity rotation and unit scale. Keep metal_toolbox, clipboard and oil_tin created by SliceOrbit under Workbench untouched. The wooden top remains at .95 m, the wear plate meets the clipboard at .955 m. The apex of the scope is 2.151 m. Shelf top (0,1.84,−.32), half-span 1.06 m for SphereCam._bench_tilt. Keep YardSite's sign shoe centred on Upper at (−.35,1.84,−.32). Five jars leave the shoe clear. Production sign remains the game’s own. Existing ground contact points at x={−1.04,−.26,.32,1.04}, z=±.32 m match QuaySalvage. Keep the current Props box 2.2 × .95 × .8 m centred at (0,.47,0) in bench space. No second collider for the vice, cables or the moving top.

## Power

The atlas replaces the old Kit colour sources. Hooks in YardArt.set_powered and set_wear normally call _finish and KitMat.apply. Use the new atlas directly on these meshes and retain those hooks, overriding the legacy material assignment for these surfaces. Map Camp’s broken .72 to dirtier, dark paint and all lenses unpowered, repaired .15 to lightly worn green, with light stutter only on Lantern. Body has the power cell indicators and narrow under-apron strip. Upper has a warm desk shade and an amber scope trace. Lantern has the fluted warm globe. Keep the two original light sockets in bench coordinates. Reuse the light nodes or create them as YardArt normally does so Low quality and night scaling still work. Avoid duplicate lights.

* Lantern light under Lantern at (−.68,1.51,.67), POOL = (1,.79,.54), range 5, energy LANTERN_E / KIT_LIGHT_X before Kit’s scaling.
* Desk lamp under Upper at (.62,1.35,.2), WARM, range 1.8, energy .7 before scaling.

## Surface note

Custom tool stencil location for the shared yard atlas. On Body's patched cupboard plate, select faces with +Z normal and all three vertices lying at z=.4135, material steel:596067. Plate centre = (.646,.643,.4135), size .319×.193 m, corners clipped .013 m. Undo the +.047 rad Z rotation around the plate centre before mapping normalised coordinates. Four rivets at (±.134,±.075). Keep artwork inside ±.118×.062 m. Suggested worn dark crossed spanner and hammer stamp with two service bars and a small orange witness dot. No brand.


## Far meshes

Swap the five matching Far meshes into their named near nodes to keep all socket transforms including Upper/Sign, Drawer and the power flicker. Avoid duplicate geometry. Far uses simple cabinets with a recognisable hand wheel, screen pulse, lamp silhouette and needle-small braces. ScrapsFar retains only the four holding links. No detached debris is needed at distance. If switching at runtime, keep the near tier through the 0.6 s pegboard and drawer lift. Instantiating children under both sets at once would duplicate the lamps. Swapping only the mesh resources on existing nodes is sufficient.

## Geometry constraints

The original broken Workbench frame is pitched, yawed and rolled around its grounded origin with a global vertical offset of −.16 m. Consequently the loaded bench appears to have a collapsed leg. About .40 m of the extreme right corner hides below grade while broken. The actual exposed surface depends on the nearby pavement and support slab. This is the existing camp pose. Keeping that transform also keeps the ground stamps and loose tools lined up. The near floor pieces carry the inverse transform only for this specific pose. If changing the broken origin, update them too. Repaired geometry is grounded at all eight pads. The clasped drawer rests in its slide rails in the repaired state. When broken, two bent carriers connect its tray to the cabinet, with two loose brackets between the fallen pegboard and the deck.

## Repair checks

The broken bench has 9,778 triangles near and 648 far. Hiding Scraps after repair leaves 9,134 and 600. Check the collapsed right side in the existing tilted pose. Keep the moving tray and pegboard pivots intact.

The three loose props currently intersect the cabinet on return. A trial with conservative bounds kept the .25 + .12 × i delay and .4 s duration. For each tool let u run from 0 to 1 over the animation and use f = u²(3 − 2u). Interpolate the two local transforms with f. Add 4f(1 − f) times the bench-local offset below.

| Prop | Offset in metres |
|---|---|
| Toolbox | (0, 1.09, .38) |
| Clipboard | (0, .64, .27) |
| Oil tin | (.205, .53, .34) |

The oil tin still touches its seat by less than 1 mm just before landing. Verify with the game props. No gameplay changes made.

## Low study

See the [editable Low study](low/README.md) for geometry, placement and comparison renders. These sources are separate from the approved game model.

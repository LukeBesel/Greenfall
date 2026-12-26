# Camera clearance above the walkways

**Start at the Warm House stair on Rime.** The broad beam over the climb clears only 2.67 m where the player passes beneath its centre. Then try the overhead crosses at Anvil's Lantern Court and Engine Nine shed, the Verdance yard hologram as it replaces the painted sign, and the tilted fuel roof at OH-7 before repairs. On Tidewell the restored deck lights hang low. The white sail above them clears the band.

This is a static check of the **2.50–5.50 m** band on `f80f017f90`. It identifies places to put the camera. It does not establish that a rendered frame is blocked. No level, asset or camera was changed.

## Reading the measurements

- Site numbers are zero-based, local to each planet. I followed the 66 entries in `data/planets.json` (Verdance) and the four `data/planets/<planet>/planet.json` files into their builders, including variant dispatch and late additions. Coordinates are local (X, Z), before yaw or mirroring. All sizes are metres. Check both travel directions and both sides of a repair when a piece moves.
- Height means the clearance under the indicated part. For a level box use centre Y minus half its height minus the walking surface. For pitch A, subtract half the thickness times |cos A| plus half the depth times |sin A|. Use width instead of depth for roll. Bevels can shave the extreme corner. For curved ropes with parabolic sag subtract 4 × sag × t × (1 − t) at fraction t along the line, then any flag or lantern depth. For sampled cloth use the builder's vertices.
- Width is the span of the overhead object or the run of a line. Where the opening differs, the notes give the gap or obstructions. Values for the ground, tilted pieces and fabric are approximate. Measurements over a moving lift or sloped walk use its own floor. Seeded dressing, culling, clutter, ground relief, cloth animation and camera pose can alter the encounter.
- **Yes** means there is a plausible foot route under some of the piece. **Edge** means a projection near an obstacle. **Approach** ends at a wall or control. Ride-only paths and useful exclusions are labelled. These are inferences from geometry and collision definitions. A few entries outside the band explain why a similar-looking roof is unlikely to be the same problem.
- For kit geometry see `art/kit/kit_mesh.gd:193–201,318–323`. Ordinary boxes are centred. Check the prefab's own bodies first. Otherwise eligible visible meshes can have triangle collision (`planet/sites/site_prefab.gd:9–21,262–275,372–389`). A camera panel is a separate check. `planet/street_dressing.gd:2994–3004` registers boxes and `planet/sphere/sphere_cam.gd:1100–1149` checks the sightline. A panel can shorten the view even when the mesh has no body.

**Common race check.** The chequered start and finish cloth spans twice the course's half-width. The bottom of its second row clears at least 6.45 on land and 9.05 afloat, relative to its own base. Subtract 0.18, 0.50, up to 0.22 sag and another 0.25 half-height from 7.6 or 10.2 (`planet/races/race_props.gd:146–166`). The custom Ice Run uses its own geometry.

## Rime

**First check the covered stairs at the Warm House.** The lower walk's second beam is 4.14 m above the bottom landing. At the beam centre the ramp has already climbed 1.475 m, leaving only **2.665 m**. Across the beam's 0.24 m depth, clearance ranges from 2.605 to 2.725 m. Its neighbour over the upper landing is 2.94 m clear.

### Warm House and Ice Run

Both are late projects at Rime base 0 (`data/late_works.json:137–149`). Positions here are local to each work. Warm House references are in `planet/late/rime/bath_house_build.gd` unless marked otherwise. Its step 1 hall, step 2 terraces and step 3 upper house persist after construction (`bath_house_build.gd:26–29` and `bath_house.gd:45–47`). Floor Y in the three spaces is 0, 1.8 and 4.6 respectively. Subtracting an extra 0.7 m for the foundation would count the same change twice.

| Where | Builder lines | Clear height | Width | Does Lumi go under it? |
| --- | --- | ---: | ---: | --- |
| Porch, across the top step at Z 15.35 | 265–277, 365–382 | 3.47 | 8.20 | Yes. A 5.4 m stair enters between the posts. The front beam and the 6.9 m soffit behind it have the same underside. Side beams start at 3.54. |
| Front and east doors | 288, 291, 390 | 2.83 | 2.10 / 2.37 | Yes. A 2.10 m cloth rod also crosses the front at 2.77. The short orange cloth itself dips below the band. |
| Pool hall, four lines of posts at X −11, −6.7, −2.3, 2 | 321–341 | 3.60 / 5.29 | 2.50 / 11.20 | Yes. Eight short ends reach out past the posts over the perimeter and four long beams cross the room. Posts have solids. The 16.8 m ties sit higher at 5.75. |
| Covered walk at X 13.75, lower pair at Z 8.4 and 4.15 | 476–482, 514–528 | 4.14 / 2.67 | 3.60 each | Yes. Both span the 2.50 m climb. The smooth ramp rises 1.8 over 3.6 from Z 7.1 to 3.5. |
| Covered walk, second pair at Z 3.3 and −2.2 | 481–482, 514–528 | 2.94 | 3.60 each | Yes. Both cross the level upper path. |
| Shelter at the end of the walk | 545–565 | 4.63 | 3.24 | Yes at the front. The side tie is 3.85 long. A wall closes the far end in step 2. |
| Upper house, south and east doors | 657–668 | 2.68 | 2.20 / 2.10 | Yes. Both doorway bays omit the wall solid. |
| Upper house, two interior crossbeams at local Z ±3 | 701–708 | 3.82 | 14.80 | Yes. Above the path between the walls and the central seating. |

`bath_house_geo.gd:59–72,145–190` uses the beam's second dimension vertically. A doorway leaves one bay minus 0.30 m of post width and puts a 0.24 m beam at head + 0.10. `bath_house_plan.gd:25–33` and `bath_house_geo.gd:468–482` supply the two upper levels and the stair's collision ramp.

| Where | Builder under `planet/late/rime/` | Clear height | Width | Does Lumi go under it? |
| --- | --- | ---: | ---: | --- |
| Ice Run, top of the lift | `ice_run_house.gd:243,259–261` | 5.05 | 2.70 | Ride only. The outer crosspiece is at deck + 5.2 with a 0.30 section. The lift rises beside it. |
| Start house, three transverse ties | `ice_run_house.gd:21–29,99–117,524–536` | 3.12 | 6.80 each | Ride and gangway. The sled leaves through the front. The walking collider closes that exit. Ties at Z 12.8, 16.6 and 20.7 use 33.5 − 0.18 − 30.2. The last is at the back wall. |
| Stage 2 spectator awning | `ice_run_fest.gd:12–17,137–182,332–337` | 3.49 at front-row level | 11.40 | Edge only. Scallop Y 4.84 relative to the front seat floor at 1.35. The hem projects beyond the stand. The three solid rows and solid back make this seating, outside the race lane. |
| Finish board, comparison after repair | `ice_run_house.gd:31–33,470–473,484–496` | **5.97** | 4.20 | Ride. 8.20 − 0.88 − 0.35 − 1.00. The old 5.60 gate gave 3.37. The new board clears the search band. |

`ice_run_root.gd:6–9,51–63` gives deck level 30.2 and the sequence of lift, gangway and sled. In `ice_run_mesh.gd:114–126` the start ties use the back axis as their side, leaving the 0.36 dimension vertical. Do not apply the finish camera's 3.7 m estimate to the entire ride.

### Yards, work and routes

Paths in this table start at `planet/planets/rime/`. Sites 9–15 have their own feature layouts despite sharing old prefab keys. The yard can be mirrored and turned by 32°, while the new feature uses plain coordinates (`rime_site.gd:66–74`, `rime_bases.gd:24–37,79–94,170–176`).

| Site and piece | Builder | Clear height | Width | Does Lumi go under it? |
| --- | --- | ---: | ---: | --- |
| 2 Derrick Nine, sledge winch roof | `jobs/sledges_props.gd:65–83` | 2.73 | 4.90 | Edge only. A 4.4 × 2.3 solid fills the middle of the 3.1-deep roof. The pitch is 7°. |
| 5 The Borehole, winder arm | `jobs/shaft.gd:135–160` | 2.53 | 5.00 long × 0.16 | Edge at the lever. A cantilever back over the rail and shaft, so most of the length is off the walkway. |
| 7 Snowcat Depot, fuel island (−16, 5) | `rime_bases.gd:1370–1386` | 3.60 | 5.60 | Edge. A central 5.0 × 1.2 solid leaves 0.8 of roof beyond each long side. |
| 9 Cold Store, loading dock (−1, −17.15) | `rime_more_bases.gd:210–221,256–276` | 4.34 | 24.40 | Yes. Dock top 1.0, canopy centre 5.55, depth 3.3, thickness 0.2, pitch 4°. Steps at both ends. Five posts leave 5.60 between collision edges. Allow for stacks. |
| 9 Cold Store, dock fringe | same file 47–51, 81–87, 264–265 | 2.83–3.93 ruined, 3.83–4.13 always | 24.00 run | Edge. The icicles start at 5.33 above the origin. Individual lengths vary. The middle post also holds the scales list (`jobs/scales.gd:20`). |
| 10 Mess Hall, central porch | `rime_more_bases.gd:126–131,355–364,383–396,435–437` | 2.90 | 3.60 | Approach only. The roof starts at 3.5, the solid step ends at 0.6 and the hall body blocks entry. The visible tread gives 3.00. |
| 11 Ice Road Halt, fuel roof and number panel (−1, −16.2) | `rime_more_bases.gd:561–603` | 4.50 / 5.15 | 11.60 / 4.40 | Yes along the margins. The 5.6-deep roof projects 2.0 past each side of the 1.6-deep solid. Lights beneath it reach 4.42. |
| 11 Ice Road Halt, torn red fascia | same file 596–600 | 3.21 | 3.00 | Yes at the ruined front edge. Centre at island offset (4.2, 2.9), Y 4.0, roll −24°. Front icicles can reach 2.8. |
| 12 North Shaft, repaired winder shed (−12.5, −22.8) | `rime_more_bases.gd:781,829–836` | 3.50 | 6.20 | Edge. Pitch 12.5° over a 4.6-deep sheet. The machine box and back wall block the middle. |
| 12 North Shaft, bell beam | `jobs/bells_props.gd:74–84`, `jobs/bells.gd:22,128–134` | 4.40 | 4.10 | No straight crossing. The back wall stands under it. Lumi rings at Z 1.75 in front of the beam at Z 0.22. |
| 15 Pipe Bend, new run beyond the yard | `jobs/pulse.gd:24–30,299–305,430–440`, `jobs/pulse_props.gd:10,183–196` | ~2.78 bare | 7, 5, 5 and a 4 + 6 corner | Yes. The 3.2 high sections omit the low wall. The 0.42 radius, flanges, bends and frost reduce the opening. Widths are template legs between turns, before rounding. |
| Between the Rime bases, dry pipeline trestles | `rime_outskirts.gd:7–8,49,412–454,846–861` | ~3.04 | 3.50 | Yes. The centre is nominally 3.7 high, the bar is 0.56 lower and 0.20 thick. Solids on the two legs leave 2.64. The smoothed height can drop by 0.4 or rise over a hollow. Exclude piers and valves. |

The Drill Camp exit is a useful low comparison. The 2.85 m in `rime_site.gd:1305,1325–1337` is the **centre** of the duct. Its nominal underside is 2.35, or 2.30 at collars, before terrain variation. The original large Pipe Bend main also starts below the band at 3.1 − 0.8 (`rime_more_bases.gd:1406–1410,1445`).

## Verdance

### Yards and streets

The kit yards still build the old street fronts (`planet/sites/verdance_site.gd:23,378–384`). At sites 0–9 check the layout actually rolled. Crane Court (1), Tank Hill (3), Stack Works (4) and Gantry Works (7) share these possibilities with the six sites below. Shops require built facades, and bare lots cannot produce a line across two walls. Builder lines in this table refer to `planet/street_dressing.gd`.

| Where | Builder lines | Clear height | Width | Does Lumi go under it? |
| --- | --- | ---: | ---: | --- |
| Level 3–5 north yard hologram | 152–153, 201–203, 249–253, 289–290, 462, 2186, 3010–3054 | **2.88–3.12** | 5.00 | Yes. Centre 3.7 ±0.12 less half of 1.35 and a 0.025 rim. At Landing Yard look north of the pad at (0, −12.4). At the others use Z −8.95 and the rolled sign X. The panel has a camera helper. |
| Level 2–5 yard pennants, across the back and sometimes the left | 235–246, 287–288, 1321–1335, 1432–1457, 2025–2035 | ~3.51 / 3.56 | 19.00 at 0, else 17.70 | Yes. Back run starts at 4.95 with sag 1.1, side at 4.9 with sag 1.0. The side is optional off the starter yard. The front stays open. |
| Street pennants between opposing fronts | 24, 594, 1321–1335, 1383–1415, 2025–2035 | ~3.60 minimum | 8–18 across | Yes on the road. At two or more storeys use 4.6 to 4.9, sag 0.8, tip 0.34. With a single storey the cap is 2.20 and the line falls below the band. |
| Shop marquee over pavement | 635–639, 699–718, 789–810, 864–881 | ~2.70 sheet, 2.47 lip | 1.20–8.60 | Yes at the perimeter. From Y 2.95 down 0.19 over 1.25–1.50, then the 0.074 sheet. The fascia is wider by 0.06. |
| Hood and scallop shop awnings | 705–718, 789–859 | 2.93 at wall to 2.23–2.43 at nose | 1.20–8.60 | Yes. Part of the surface crosses the band. Add the hanging fabric below it toward the street. The full projection is 1.47–1.77. |
| BAR and 24h two-sided blades | 52–53, 719–732, 930–938, 960–976 | 3.57 board, 3.42 box | 1.51 | Yes. Both project into the pavement. Centre 0.95 out from the facade, 3.90 above the sign base, with framed height 2.05 × 0.42. |
| Other neon boards and the painted sign above an awning | 734–739, 890–908, 930–976 | 3.14–3.23 neon, 3.12 painted | 2.08–3.48 neon, painted up to exposed width − 0.60 plus trim | Edge only. They project 0.42 or 0.36 off the wall, sometimes over a door. Painted boards without an awning clear only 2.37. |

Widths of shop shades come from one to three 3 m bays, trimmed 0.40 and clipped to the exposed wall. The awning sets Y directly. Globe sites set flush walks at 0.02 (`planet/sites/verdance_site.gd:289–297`, `planet/city_view.gd:175–176,529`). The shop signs alone retain a 0.12 base offset (`planet/city_layout.gd:13`, `street_dressing.gd:702`). Heights above use the visible pavement for the shops. Check unpowered neon again under the low corner, since some wall signs rotate 0.35–0.60 radians with up to 0.12 radians of twist (`street_dressing.gd:1013–1023`). `planet/shop_bay.gd:83–91` shifts the sign along the wall. The plain 4.8 m town board is below the band at 2.20. Its broken variant topples and gains collision (`street_dressing.gd:2833–2848`). The large billboard starts above it at 6.0 (`street_dressing.gd:1144–1165`).

Beyond the inner ring, `planet/city_view.gd:392–408` can also build **individual shop bay shades** (`planet/building_detail.gd:386,500–506,816–844`). They start at 2.93 over the pavement and project 1.35 at 18–28° with a flap. Width 2.60 each. Walk along the facade to cross the pitched sheet, whose nose is below the band. At a house seam check the washing line too, a temporary 5.40 run at 4.78, projecting 0.95, with the sheet hanging to ~3.83 (`planet/bellford/street_wakes.gd:208`, `street_scene.gd:579–619`).

At the finished-town gathering for **9 Garden Row, 4 Stack Works, 3 Tank Hill or 6 Lake Light**, check the rail behind the party. Width 6.73 with **2.855** clearance at Z −1.645, above lower flags. The span is open between end posts, but the nearby gathering and decorations can obscure it. The rail appears while the party waits and disappears with it (`data/town_evenings.json`, `story/evening_act.gd:30–45`, `story/town_evening_props.gd:8–10,78–105`, `planet/planets/verdance/evenings.gd:29–39,78–84`).

### Individual blocks and outlying stops

File names without a directory here start in `planet/sites/character/`. Lantern hooks in `town_look.gd:449–450,484–511` sit **1.05 below** nominal height. Allow 0.01 for the attachment and 0.55 for a flag. Broken strings can lose flags. The table uses the full hanging depth.

| Site and piece | Builder | Clear height | Width | Does Lumi go under it? |
| --- | --- | ---: | ---: | --- |
| 0 Landing Yard, main road at Z ±28 and ±42 | `landing_yard.gd:63–77` | ~5.04 / 5.39 | 24.60 / 11.60 | Yes. Between the inner pair and from each inner post to its outer neighbour. The post finder may shift Z by 1.5 or omit a post. |
| 0 Landing Yard, west and east markets | `landing_yard.gd:44–60` | ~5.04 and ≥4.84 | 4.20 across, up to 16 outward | Yes between the lanterns, and under lines to nearby shops where a wall exists. The latter can also shift 7 in Z. |
| 2 Fairground lanterns and carousel | `fairground.gd:65–78,86–105,126–127` | ~4.99 between posts, ~4.94 toward crown, 3.85 valance | under 26 between posts, ~10.7 canopy diameter | Yes under the strings. Edge only at the carousel. Crown endpoint is 5.788 with sag 0.45 toward 6.15. A solid 8 × 8 core keeps Lumi out. |
| 5 Bus Depot, garage apron | `bus_depot.gd:139–140,258–277` | 4.60 | 4.60 | Yes beside the pumps. The 7.6-deep canopy projects 1.5 past both sides of the narrow 1.6 × 6 solid. |
| 5 Last Bus, shelter and stop plate | `planet/sites/hub_landmarks.gd:1243–1265` | 2.72 / 2.65 | 3.80 / 0.80 | Yes in front of the shelter's solid back. Roof pitch 5°, depth 2.1. The slab is visual, 0.16 high. Edge only at the plate. Its broken lean gives ~2.55. |
| 6 Lake Light, restored jetty pennants | `lake_light.gd:152–157,176–191` | ~3.07 down to 1.87 | 24.00 run | Along the edge, 1.4 from centre. Sine drop 1.2 plus 0.20 and the rotated 0.30 × 0.34 diamond. The middle dips below the band. |
| 8 Signal Heights, star-chart house portico | `signal_heights.gd:131–142,172–173` | 3.25 | 6.20 | Yes on approach, ending at the house. Roof bottom 3.75 over the 0.50 solid step. The rendered slab top alone would give 3.50. |
| 9 Garden Row, seed store doors | `garden_row.gd:184–213,218–242` | **2.66** | 6.04 | Yes up to the wall, between supplies. Drip edge at 2.91 − 0.09 cos 10° − 0.935 sin 10°. The doors themselves are solid. |
| 9 Garden Row, restored waterfront | `garden_row.gd:297–307,313–326` | ~3.16–4.06 | ≤20 per string | Along the walk. Tops at 4.50 minus sine drop up to 0.90, hanger 0.20 and a 45° diamond. |
| Hinterland filling station, when placed | `planet/sites/hinter_landmarks.gd:15,257–284`, `planet/sites/hinterland.gd:982–989` | 4.30 roof, 4.80 sign | 5.60 / 1.90 | Yes under the 5.4-deep roof around a 3.6 × 1 pump island. Edge only at the separate post. The plate rolls 0.05 radians. |

Check also the ordinary bus shelters (`bus_depot.gd:280–292`), just outside the band at 2.49 under the roof and 2.40 under the fascia. Market stalls slope from 2.80 to 2.15 across a default 3.0 width, with the higher half above a solid counter (`town_look.gd:516–563`). The Gantry Works lintel is 7 m across at exactly 5.50 but faces a closed shutter (`gantry_works.gd:417–422`). These are different from the open route through the holo posts.

## Ochre

Paths here start at `planet/planets/ochre/` except for the Palm House. **Check OH-7 before fixing the pumps.** The falling bay moves continuously through the height band even though its lowest corner ends close to the sand.

| Site and piece | Builder | Clear height | Width | Does Lumi go under it? |
| --- | --- | ---: | ---: | --- |
| 0 Old Haul Depot, Palm House entry | `planet/late/ochre/palm_house_frame.gd:18–19,368–389,596–627` | 3.60 to 5.60 | 4.00 opening | Yes at both shoulders. A semicircle of radius 2 rises from 3.6 over the ramp landing. Only roughly the middle 1.25 clears 5.5, with the central keystone down to 5.52. Leaves swing outward 80°. |
| 0 Old Haul Depot at 50%, suggestion box | `marks/suggestion_box.gd:7,36–37,130–134` | 2.49 to 2.60 | 3.30 | Edge only. The rain cover pitches −9° over a solid notice board. At the low end it is just outside the band. |
| 2 Spring Terraces and 7 Sun-Glass Flats after stage 1 | `sites.gd:1360,1411–1429,1437–1447`, `props.gd:668–684` | ~3.59–5.00 before sand | 6.00 × 5.00 envelope each | Yes around the beds, where clear. Three shade sails on the radius 24 ring, starting at angle 0.5 radians in 120° steps. Both sites get them. The variant skips palms and replaces the greenhouse. |
| 5 Truck Stop OH-7, fuel lanes | `hubs.gd:248–249,289–310,455–509` | through 5.50–2.50 ruined | 10.00 × 9.20 per bay | Yes near the hinge. At mid-depth on the fallen half, 5.9 − distance × sin 33.5° puts roughly local 0.73–6.16 along the sheet in band. Walk beside the narrow pump island. A 1.5° pitch, sand and ribs change the edge. |
| 5 OH-7, diner | `hubs.gd:310,543–557,565–567,579–603` | 2.30–2.72 over footing, ~2.58–3.00 over level sand | 4.40 | Approach. Two posts 4.0 apart. Repaired nose at 2.75 − 2.2 sin 11° − 0.035 cos 11°. The ruined canopy folds to 68° with 3° roll, losing most of the opening. The 3.70 number board sits on the roof, 3.64 over the footing when straight. |
| 5 OH-7, Sam's photo display (27, −21.9) | `moments/ochre_moment_photos.gd:13,24,203–207,457–466` | 2.66 | 6.10 | Edge. A 9° tin roof over a 5.70 × 0.40 solid, so no passage through the middle. |
| 5 OH-7 at 30%, B shift's goal near (−1, 31) | `marks/lost_ball.gd:6–12,21–31,102–114` | 3.01 crossbar, 2.90 rafters | 5.20 | Yes at the back edge, only a narrow projection on the pitch side. At 8° the front crossbar reaches 3.29 − 0.14 cos 8° − 0.88 sin 8°. The goal is painted on a solid wall. |
| 4 Mirror Field, evening mirror ball | `evenings.gd:20–21,66–88,351–358`, `closing_time.gd:21–23,43–50,90–91` | 2.98 / 3.11 / 4.13 | 5.00 / 4.89 / 3.87 | Yes beside the ball, which hangs at centre Y 2.3. The post colliders leave the middle free. All three lines run at the back of the gathering. |
| 5 OH-7, outdoor film screen | `evenings.gd:28,452–464`, `closing_time.gd:24–26,43–50` | 3.31 / 3.42 | 4.80 / 4.99 | No. The sheet and its 4.9-wide collider close the gap. |
| Outlying headframe, loading bin and dump body | `ochre_hinter_works.gd:161–164,299–313,353–368`, `ochre_hinter_props.gd:60–65`, `ochre_hinter.gd:1467–1479` | 2.93 / 5.30 / 2.88 upright | 5.10 / 4.64 / 4.60 | No through route. The first two have full footprint collision. The free end of the last projects past its 8.0-deep box. Check the edge of the visor in the tidy state. |

- At site 5 the stop frame is at (17, −17), yaw −45°. The upright sheet clears 5.9 above the origin, ribs 5.65 and cross-heads 5.59. A 1.2° tilt on the surviving ruined half can bring its outside rib down to ~5.47. Ground drifts also eat into the margin. The apron follows the sand at +0.035. The diner has its own footing at max(0, highest sampled ground) + 0.28 (`sites.gd:436–444,466–481,607–614`, `hubs.gd:545–550`).
- The triangular shade uses corners at 4.2, 5.0 and 3.6. The last corner is repeated. On the 7 × 7 vertex grid the minimum is at (3, 5), with 0.35 sine sag. The capped airlock at 2 is a closed box. Scale 1.45 puts the 3.4-wide roof at width 4.93, bottom 4.28 (`sites.gd:930–935,1447`).
- OH-7 replaces the toppled excavator at 5. Do not copy its numbers to 1 The Fallen Wheel (`sites.gd:154–159`). At 3 Bench Cut the evening rail starts at 1.81, and at 6 Slag Dunes it starts at 2.494 (`closing_time.gd:17–28,43–46`). `env.gd:120–122,160–163,817–880` skips the old flat pit sails on the globe.

## Tidewell

Use `planet/planets/tidewell/` below. `sites.gd:128–165,188–204,293–297` and `site_variants.gd:18–34,263–276` select the active builder and stage. The berth and main raft each have their own 0.75 top. Never add that again to measurements taken relative to the deck.

| Site and piece | Builder | Clear height | Width | Does Lumi go under it? |
| --- | --- | ---: | ---: | --- |
| 1 North Quay and 7 Old Ferry Dock, strings across the restored main deck | `tide_props.gd:818–824,950–951,967–981` | **2.51** lowest bulb, 2.69 wire | 9 + 9 and 15.30 | Yes under the two runs at Z 6. The third heads diagonally to (12, −9) over the edge and adjoining deck. Sockets start at 3.3, sag 0.6. Lowest bulbs at 0.45 and 0.55 of each span drop another 0.20. Thin lights, unlike a broad sign. |
| All named berths, rain cap on the way out | `site_variants.gd:30–34,289–321` | 2.59 | 3.10–4.90 | No open passage. The name board itself starts at 1.67 between posts, and a view panel covers both. Width depends on translated name. The reef and rig fallback uses site Y 0 when there is no berth. |
| 0 Saltpan Landing, wind chart | `wind_board.gd:5,63–82`, `wind_board_props.gd:95–120` | 2.78 ridge, 2.44 eave | 2.92 / 2.86 | Edge only. The two pitched halves overhang a 2.50 × 0.30 solid. |
| 11 Far Rig, weather mast platform at (−27, 20) | `site_variants.gd:834–853` | 2.64 over site zero, 2.50 over nominal sea | 4.20 | No walk. Tripod in the water. Water Y 0.14 from `env.gd:55` and `planet/hex_field.gd:42`. |

**The repaired main deck sail is above the band.** At 1 and 7 check the future stage using `tide_props.gd:952–959,986–1038`. Mast positions span 12 × 9.53. The inset corners are at 6.72, 5.81 and 5.81 over the deck. Evaluating the builder's triangular grid with N = 14, including the edge pulls and the 12 × product-of-weights drop, gives a minimum **5.623** at grid (6, 5) and (5, 6). The old `sites.gd:708` canopy is bypassed at line 138.

Other variants to rule out on foot:

- At 2 Corran Rig and 11 Far Rig the 7.4 square plate at 2.75 caps a 7.0 square block that is 2.8 tall (`env.gd:1234–1235`, `tide_props.gd:517–521`). The 3.2 crossbar on the Ore Barge wreck at 3 is a mast on a 6 m wheelhouse (`env.gd:1248–1249`, `tide_props.gd:345–348,430–431`).
- At 10 Sunk Pier, the “bunting” comment introduces two lamps. The net rail is at 1.95 (`site_variants.gd:768–774,790–797`). The finished band's own strings start below the band at 2.33 (`tide_band.gd:590–597`, `tide_band_props.gd:23,184–201`).
- The shared name-board check covers the home and hill stilt yards (0, 6), reef and kelp (4, 8) and both buoy layouts (5, 9). Those sites do not use the raft sail.

## Anvil

Use `planet/planets/anvil/` in this section, except the late work. The IDs matter. In `anvil_sites.gd:31–60,91–124` and `anvil_hubs.gd:50–146` a matching hub ID selects a new design before the generic prefab. Only orientation varies here, with alt fixed to 0. Site 19 is a courtyard, even though it shares the furnace-row key. Site 15 uses a vault. Site 1 has teeth and shutters. Measure in each yard's own axes.

For the main table, builder lines are in `anvil_hubs.gd` unless marked. Use Y 0 for local grade and the actual slab where present. Subtract the change in ground height on site, particularly by the edge of the pad (`anvil_sites.gd:177–207` has a noise term, flattening around the yard and a falling rim). Allow for the rails, stacks and litter under a span.

| Site and piece | Builder lines | Clear height | Width | Does Lumi go under it? |
| --- | --- | ---: | ---: | --- |
| 1 Coilworks, mill doors, X −17 and 9 | 487–493, 501–522, 640–648 | **4.60** | 6.60 | Yes at the opening, particularly the west one. Half-up shutter 7.5 − 1.2 − 1.1 above a 0.6 slab. The fallen shutter lies across the approach in the broken yard. A roller bed occupies the other approach. |
| 2 Furnace Row, canteen facing west at (26, 2) | 1636–1658, 1747 | **3.18 broken / 3.57 upright** | 13.10 | Yes along the front of the hall. Use 4.28 − 0.12 cos A − 2.445 sin A with A = 24° or 14°. Four stays at X ±1.5, ±4.5 start at Y 2.84 against the wall. The large name board is high on the roof. |
| 2 Furnace Row and 12 Kiln Street, washing | 1759–1768, 2721–2729 | 2.58 cable, ~1.75 lowest cloth | 16.00 | Yes. At 2 follow Z −31, at 12 follow X 38.5. Seven panels, 0.70 each. The cable is in band while most fabric hangs lower. |
| 3 Tipple Junction and 17 Roundhouse End, stall entrances | 1176–1179, 1189–1197, 1207–1226, 1324–1329, 2203–2209 | **4.80 / 4.70** | 3.55 / 3.40 per bay before piers | Yes into stalls. Four bays at 3 and eight at 17. Centre-to-centre chord 2r sin 8.5° with r = 12 or 11.5. Subtract the 1.2 piers and allow for folded or fallen doors. The 10.5 signal gantry at 3 is higher (1315). |
| 4 Slagback Quarry, open winding tower (−24, −5) | 704, 837–857, 970–972 | **4.25** | 5.92 each side | Yes under the first set of four bars. Centre Y 1 + 17/5, radius 0.15. The legs taper from half-width 3.3 to 1.9 over 18. Bracing starts above that bay. The winch-house beam at 4.5 covers a closed door (802–808). |
| 5 Stillwater Towers, east tower feed | 1508–1509, 1526–1543 | ~4.40 high section | ~10.84 run | Yes. From the intermediate elbow near (19.24, −16.4) to (8.4, −16.4). Radius 0.8. The other feeds reach only 3.2 − 0.8 = 2.4 underneath, as does the 3.0 high outflow of radius 0.6. |
| 5 Stillwater Towers, transformer leads | 1545–1559 | ~3.66 between units | 5.00 × 2 spans | Yes in the gaps. Centre at 4.3, sag 0.6, radius 0.04. The last wire goes up toward the pump house. The flat caps at 3.0 cover the machines. |
| 7 The Pour, tap side of the furnace at (−6, −18) | `anvil_sites.gd:943–953`, `anvil_kit.gd:268–272,298–304` | 4.88 | 6.00 | Edge only. Work deck projects over the tap, Y 1 + 4 − 0.125. The steps, furnace and channel constrain the walk. |
| 12 Kiln Street, open drying shed (−27, 5) | 2628–2658, 2708 | **3.81** ties, 3.95 roof | 6.80 / 7.80 | Yes. Six ties 4.4 apart run across the 22 m shed. The middle aisle between stack bases is 1.10. Side aisles are wider where stacks are absent. The broken roof leaves most ties exposed. A 2.0 lintel at the kilns covers a closed door (2616–2617). |
| 15 Ribbon Mill, vaulted shed, X −11 | 3134–3149, 3172, 3230–3237 | **3.75** lintel | 7.00 | Yes. 4.6 − 0.1 − 0.25 − 0.5. The portal between the 0.40 posts leaves 6.0. Trim at Y 4.15 gives 3.63 above the slab when present. |
| 15 Ribbon Mill, strip at tension rollers and coiler | 3122–3129, 3232–3233, 3253–3271 | ~4.40 down to 2.98 | 2.30 strip, 4.30 run | Yes in the gap from X 28 toward 32.3 at Z −29, when repaired. At the rollers a 2.0 long cylinder has a 3.6 underside. Broken strip crosses the band on its way down to the ground. |
| 16 Blackglass Cut, wire saw (−27, 6) | 3548–3556 | **4.10** beam, 2.78 wire | 6.60 / 6.00 | Yes across the 0.4 base between posts, if mounted. At grade 4.50 and 3.18. The wire is 0.42 to the side and absent while broken. |
| 18 Pipe Orchard, north header | 2482, 2520–2528, 2538–2551 | **3.40 ties, 3.65 / 3.92 pipes** | 3.80 ties, 31.08 per run | Yes. From X ±6 to ±37, Z −39.2 to −37. Five trestles each side, leaving 2.50 between concrete feet. Measure the 0.30 tie at 3.55 as well as the pipes. The row-top trellis starts higher, on 7.4–9.4 stands. |
| 19 Lantern Court, south gate Z 23 | 2748–2752, 2867–2880 | **4.24 straight tie, 5.39 lantern** | 10.40 | Yes. Between piers at X ±5.2, with 9.1 clear between brick faces. The arch rises to 6.5 but its straight chord at 4.3 has radius 0.06. Centre lantern 6.45 − 0.53 × 2. |
| 19 Lantern Court, seven strings | 2748–2752, 2838–2866 | **~4.20** inner lamps, 5.38 cable | 13.01 each | Yes between posts, except for benches. Radius 17 and 45° steps. At fractions 0.4 and 0.6 the lanterns drop 0.864 + 0.02 + 0.53 × 2.3 from 6.3. The south span is skipped and three strings break in ruins. |

### Anvil jobs, lift and outskirts

| Site and piece | Builder | Clear height | Width | Does Lumi go under it? |
| --- | --- | ---: | ---: | --- |
| 0 Cinder Gate, Long Wire lift car rear | `planet/late/anvil/long_wire.gd:571–593`, `long_wire_mesh.gd:55–63` | 2.58 | 2.48 | Ride. The rear tie is at Z −1.12, Y 2.7 above the moving floor. The side rails border the platform. |
| 2 Furnace Row outskirts, night shift substation | `night_props.gd:15–16,151–173`, `night_shift.gd:442–455` | 2.72 over driver's boards, 2.89 over alcove floor | 4.50 / 3.90 | Approach and board view. Bottom flange 3.0175 over planks with visible top 0.30. The solid hut starts behind the opening. No through route. |
| 17 Roundhouse End, Engine Nine shed | `rail_yard_props.gd:713–742,756–761`, `rail_land.gd:40–44,70,619–623,639` | **4.11** lintel, 4.22 trusses | 4.30 / 6.20 | Yes and by rail with doors open. Main track metre 5.6 at shed centre. Door piers leave 3.90. Five trusses at 2.84 intervals. Rail top +0.32 gives 3.79 / 3.90 from the rails. |
| 9 Tallstack, logbook hoist | `foundry_job_props.gd:68–76,265–280`, `data/planets/anvil/planet.json:216` | 4.07 | 1.90 | No through route. The beam at 4.35 sits over a 0.18 plinth, rungs, wires and tray. The separate gate at 7 The Pour starts at 2.48 (331). |
| 12 Kiln Street loop, potters' loader | `rail_land.gd:15,72–75,461,626,642–645`, `rail_yard_props.gd:19–20,1014–1023,1051–1054` | ~3.60–4.37 upper arm above platform | 3.00 reach | Moving. Cross the outer end when swung over the line. Lower diagonal starts below the band at the post. Hook origin 3.50 above the 1.12 platform when raised. |
| Between 12 and 4, water crane | `rail_land.gd:462,627,646`, `rail_yard_props.gd:21,1079–1088` | ~4.29–4.49 pipe, 4.00 mouth | 2.60 reach | Moving. The post alone has a solid. Cross the main line under the spout when turned in. The small pull ring hangs at 2.84. |
| Between yards, pump shed and tank | `anvil_outskirts.gd:184,1247–1264,1280–1294,1627` | **2.63** near mesh | 3.00 run | Yes. Centre Y 2.75 from X 2 to −1, radius 0.12. Collider edges X −0.8 and 2 leave 2.8. The far mesh substitutes a lower diagonal. The tank stand itself is solid. |

Do not transfer the east tower pipe to 11 Raincatch, the stalls at 3 to 10 Switchback Yard or the canteen to 12 or 19. For 0 Cinder Gate the service arm is high at 12.6 (`anvil_sites.gd:684–690`). I found no additional low crossing to assign to the ship loaders at 6 Barge Cut or 13 Bucket Bend, the broken plant at 8 Old Smelt, the tower at 9 Tallstack or the high bridge at 14 Twin Flues. The yards' jobs and the pieces between them are separate from these fixed landmarks.

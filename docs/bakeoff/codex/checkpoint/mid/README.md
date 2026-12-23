# Worker middle detail

These are original mesh reductions of the approved Greenfall crew. The files in assets/helpers are part libraries. Take mesh resources by name. Instancing an entire file would overlap finishes, both drives and several expressions. Keep the original animation, collision proxy, placement, paint, Near and Far. The choice of switching distance and crew limit remains with the lead.

The NPZ beside this note holds local arrays keyed by mesh name plus POSITION, NORMAL, TEXCOORD_0, TANGENT, COLOR_0, indices, material and translation. Read without pickle. Translations describe the library pose. Apply the game socket transform just once. Units are metres, +Y up and −Z forward. Retain the existing material substitutions, shadow flags, light overrides and textured Forge surface. All workers use the same crew colour, normal and ORM images.

## Counting

Count each visible mesh instance in the working rig, including all selected drive pieces, job gear, lights and both open eyes. Exclude cargo, effects cards, beams, placement proxies and inactive choices. Library triangle totals cannot be compared directly with an active robot because tyres repeat and options switch. Values in the log come from the private game-camera test. This measures geometry only. The same moving parts still require draws.

## Face and eyes

Use worker_faces_mid for the land jobs. The bare assembly is one r3_neck and one set of four face pieces, 400 triangles combined. The 520 mm head is shared by Scoopie, Seedling, Drip, Parts Finder and Multibot. Haul Bug uses 560 mm. For each width, match r3_face_0.520_0_vc, _1, _3_vc and _4, replacing 0.520 with 0.560 where appropriate. Godot can sanitize the decimal point into an underscore.

- Keep the existing helmet parent, `_eye.get_parent()`. The light rim is its child at zero offset. Swap that child’s mesh to `_4` and preserve its glow override. Mounting the rim under `_head` would lose 175 mm in height for the 520 mm set and 170 mm for the 560 mm set.
- Only bare `EarGuards` take `_3_vc`. On any job, including Skimmer, leave a merged `ThemeFitting` in place with its enamel override and transform. Its mesh already includes the guards. Build that fitting once on the original head. The theme cache key uses the theme ID, width and height, so it cannot keep separate versions for different distances.
- When returning to the Near level, restore the original mesh and eye choices on the same nodes. Keep the existing hat or theme selection. Do not reroll the look during the switch.

[Eye keys](bindings.json) map each existing cache key to one of 21 named meshes in worker_eyes_mid. Use the eye_0520_, eye_0560_ or eye_0500_ prefix. The 500 mm set is for Skimmer. Select open on both sides or happy, focus and sleepy with suffix _l for negative local X and _r for positive local X. Save the original shapes dictionary. Change the shapes metadata per eye instance and set its mesh to the current state when switching in either direction. Leave the global arc cache and the other characters alone. Preserve the material override, yaw, roll, gaze, blink and expression state. Both land sizes use 128 / 112 / 128 / 96 triangles per pair for open / happy / focus / sleepy.

## Scoopie

The 19 sc_ keys in scoopie_mid store 1,778 triangles. The original socket names, local origins, material order, scales and overrides carry across. The body carries the lamps, ring, status, optional patch, guts and body glow. Keep the base on its unsprung pivot with four rolling tyres or use the four body pods with their glow. Wheels have separate hub lighting on Modern. Keep the antenna and beacon on the animated whip. The head guard is specific to Scoopie. The boom and bucket articulate separately with the original cylinder and rod on each side. Preserve the shovel shader and culling margin. Other land cleaners reuse these moving parts with their own body and tools.

## Haul Bug

Use the 19 hb_ keys in haulbug_mid, 1,580 stored triangles. Preserve the six unsprung rolling pivots and six Modern light strips. Hover uses the six pairs of pod and pod glow under the sprung body. Keep the powered state, beacon and meter overrides, both feelers and the moving head guard. Keep the existing bed anchor on the vehicle.

The load check keeps the game’s wheel-line drop limit of 63 mm including pitch and roll contributions at 520 mm fore and aft and 440 mm either side. Keep cargo with the moving body. The 5 mm vertical offset clears the seat. These are the same constraints as Near. The comparison uses the live rig with these placements also enforced for the loaded poses. No second clamp is needed.

## Seedling

Use sc_body_seedling in place of sc_body on this worker. The 770-triangle body contains the common chassis. Place the remaining seven meshes on the existing individual job mounts with their live overrides. The seedling_ suffixes in order are drum, rim, lid, stem, leaf_l, leaf_r and chute. Keep the existing leaf rotations and scales, the live SEEDS marking, the gauge, the lamp and the five-sided lower rod. All eight together store 916 triangles.

The four specialist land workers use the 520 mm face set and Scoopie’s common drive, boom, arm, bucket, lights, whip and beacon. Omit Scoopie’s own head guard. On Seedling, Drip, Parts Finder and Multibot only, set the complete antenna parent once to local **(0.110, 0.328, 0.080) m** under the moving head with **uniform scale 1.25**. This is 20 mm down and 40 mm back from the original. Keep the animated roll. The earlier shifted position alone still put the lamp in the bucket on several frames. Leave Scoopie’s separate folding antenna alone.

The [camera comparison](../../production/crew53_arm.jpg) holds the four workers in the chosen level while the bucket moves. Left is Near and right is Mid. The rows are idle, lift, swing and tip. The [side view](../../production/crew53_travel.jpg) shows the cap and raised bucket. The [crowd comparison](../../production/crew53_cap.jpg) shows the game’s two-worker Low limit above the same four workers staged at Mid. The upper row uses the game’s distance selection. The lower row and clearance views use a local test rig.

I sampled 7,568 poses over 80 first-scoop cycles at 10, 15, 30 and 60 Hz across all four workers and finishes. A second pass sampled 6,816 poses over 72 cycles with six helmet fittings. At the revised placement I found no whip or beacon intersections with the bucket in the recorded geometry, including the Mid bucket substitution. The playtest still needs to check varied loads and continuous operation.

Keep separate lookup tables for full and middle meshes. Both libraries contain the same shared part names. Loading them into a single dictionary loses the original form. Keep the far pieces and painted overrides with the live rig.

## Drip

Use sc_body_drip_ followed by the finish in place of sc_body, then the matching drip_ finish and suffix on each original fitting. These 42 library meshes store 3,470 triangles across alternatives. Preserve instance overrides, the level pivot, live H2O marking, Hover floater and spray effect. The small pressure dial needle is fixed.

| Finish | Mesh suffixes in rig order | Level axis |
|---|---|---|
| restored | tank, strap_l, strap_r, track, level, hose_0 through hose_3, bar, jet_l, jet_c, jet_r | X |
| salvage | drum, strap_l, strap_r, cap, jar, level, hose_0 through hose_3, nozzle | Y |
| modern | tank, strap_l, strap_r, track, level, hose_0 through hose_3, nozzle, rim | X |
| hover | orb, level, halo | Y |

The proof uses the clearance route from the approved Drip. Keep the start on the tank, the live quadratic cable rotations and the hose sections numbered from the tank. Apply the displacement to the entire outlet assembly and its spray origin once on Near and Mid.

| Finish | Hose control (m) | Hose end (m) | Outlet displacement (m) | Final spray origin (m) |
|---|---|---|---|---|
| Restored | (0.30, 0.60, 0.10) | (0.24, 0.49, −0.41) | (0, −0.13, 0.03) | (0, 0.47, −0.47) |
| Salvage | (−0.30, 0.50, 0.10) | (−0.24, 0.49, −0.41) | (0.07, −0.11, −0.05) | (−0.24, 0.49, −0.49) |
| Modern | (0.30, 0.60, 0.10) | (0.24, 0.49, −0.41) | (−0.05, −0.15, −0.07) | (0.24, 0.49, −0.50) |

Leave the hover outlet as built. The antenna clearance is the one described under Seedling.

## Parts Finder

Swap sc_body_finder for the common body on the individual worker. The shell includes the 702-triangle chassis and sensor mounting. Keep the three active scanner meshes at X 0 and Z 0.320 m. This includes the approved +0.080 m move from the original socket. Use the existing orientations, scales, metal and light overrides. The finder_mast, finder_dish and finder_ring centres are at Y 0.915, 1.090 and 1.140 m. Their 16, 36 and 60 triangles bring the library to 814. The amber shield stays attached to the deck while the live rim glows. The scanner cleared the head and arm sweeps across 425 sampled poses per finish with the earlier whip adjustment.

## Multibot

Use sc_body_multibot instead of sc_body. The 734-triangle casting includes 312 triangles in the tool rack. The seven job pieces add 148. Use the multibot_ keys post_l, post_r, tray, seed, water, tooth and strip on their original mounts. Preserve the capsule rotation, stencil offset, live glow and green, blue and yellow borrowed tool colours. The deck, cartridges and moving head are distinct. Maintain the whip clearance from the Seedling entry on both levels.

## Skimmer

The 4,628 stored triangles cover the different hulls and equipment. Use skimmer_mid with the 500 mm eye set from worker_eyes_mid. The other parts, including the four face pieces, are in the boat library. Preserve the existing materials, light overrides, parent nodes, local transforms, pilot motion, float height and water effects. Do the assembly after building the live Far proxy. Limit the active gear to one set per worker.

### Trim on the original pivots

The current Skimmer builder mounts these four pieces through its own fittings call. Rebind the existing sockets to the Mid meshes when changing levels. A second set over the originals adds 4,046 triangles on the Salvage finish.

Use four trim pieces at zero local offset with the shared Forge surface, shadows off and the existing near visibility range. Select sk_salvage, sk_restored (also Modern) or sk_hover below the body. Attach sk_head to the head, sk_lift to the lift pivot and sk_hoop to the hoop. These are separate from the hull, face and net surfaces below.

### Hull choices

The mesh keys below use the skp_ prefix. The order follows direct body meshes before the catch. The live hover pool stays between line and deck.

| Finish | Suffixes |
|---|---|
| Restored | pontoon, keel, band, deck, chest, walls, frame, body |
| Salvage | pontoon_one, keel_one, band_one, drum, lashings, patch, deck, chest, crate, frame_crate, body |
| Modern | pontoon, keel, band, deck, chest, walls, lights, frame, body |
| Hover | skirt, cushion, piping, line, original pool, deck, chest, walls_high, duct, frame_high, body_high |

### Motion

- Use r3_face_0.500_0_vc, _1, _3_vc and _4 on the head with the usual decimal point normalization. Retain an existing merged ThemeFitting in place of _3_vc when present. Keep skp_aerial, skp_lamp and the Salvage skp_crown at their own mounts. Use the same per-instance shape switch described above.
- Keep skp_paddle under the drive wheel or skp_fan under the hover ring. Use skp_turret on yaw. The lift carries skp_spindle and skp_sleeve. The sliding pole uses skp_slide. Attach skp_rim, skp_corks and skp_bag to the hoop. Salvage uses skp_rim_oval and skp_corks_oval. The existing net texture remains live.
- Use skp_wet on the catch, skp_drip per drop and skp_pile0 / 1 / 2 on the loaded pile at positive fill below 23%, from 23% to under 57% and from 57% upward. Reapply after WorkerLoad syncs and on any loaded switch. Preserve the existing height normalization using the active pile mesh’s own bounds.
- For the reviewed motion the turret slides out along body X up to 70 mm as the arm dips from 3° to 35° below horizontal. The neck moves from Z −0.250 m to −0.325 m as the lift rises from 70° to 100°. Ease both with smoothstep. Use the shifted shoulder when computing the hoop and carrying the catch. On release aim the visible bundle at deck height plus 110 mm over the basket centre. Retain reduced motion and the actual hopper record. In the Hover replay at phase 0.125 the sleeve and slide touched the cushion at shoulder X 0.310 m and cleared it at 0.380 m. This concerns the staged skp_ meshes. The current game builds the underlying arm separately. These are proposed attachment and animation settings for the lead.

## Scrap beetle

This separate family uses the original beetle maps. Source arrays use the same convention as above without vertex colour. Body, ShellL, ShellR, Leg1 to Leg6, FeelerL and FeelerR match the existing rig. Keep the live Body pivot at zero. The model’s 0.57 m ride height is already applied by the pose. Preserve the existing foot support points and recovery, gait and notice logic.

Choose only one mesh at each pivot. The Middle option can replace Near at the lead’s chosen setting or range before Far. A third entry in the current loader would overlap Far. The test swapped the visible mesh at the existing pivot, keeping all its surface overrides. Use Bonnet_and_Motor on surface 0. Preserve the body’s per-instance AmberEyes override and the two FeelerLights overrides at 0.4 on surface 1. Keep feeler shadows off.

Body uses 632 triangles, the two hinged lids 424 and 348, each leg 140 and each feeler 128. The near stripe, patch, arch and vent edges, the approved far sole and the feeler tips and eyes retain their established atlas placement.

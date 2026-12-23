# Worker middle detail

These are original mesh reductions of the approved Greenfall crew. The files in assets/helpers are part libraries. Take mesh resources by name. Instancing an entire file would overlap finishes, both drives and several expressions. Keep the original animation, collision proxy, placement, paint, Near and Far. The choice of switching distance and crew limit remains with the lead.

The NPZ beside this note holds local arrays keyed by mesh name plus POSITION, NORMAL, TEXCOORD_0, TANGENT, COLOR_0, indices, material and translation. Read without pickle. Translations describe the library pose. Apply the game socket transform just once. Units are metres, +Y up and −Z forward. Retain the existing material substitutions, shadow flags, light overrides and textured Forge surface. All workers use the same crew colour, normal and ORM images.

## Counting

Count each visible mesh instance in the working rig, including all selected drive pieces, job gear, lights and both open eyes. Exclude cargo, effects cards, beams, placement proxies and inactive choices. Library triangle totals cannot be compared directly with an active robot because tyres repeat and options switch. Values in the log come from the private game-camera test. This measures geometry only. The same moving parts still require draws.

## Face and eyes

Use worker_faces_mid for the land jobs. Keep one r3_neck and one set of four face pieces, 400 triangles combined. The 520 mm head is shared by Scoopie, Seedling, Drip, Parts Finder and Multibot. Haul Bug uses 560 mm. For each width, match r3_face_0.520_0_vc, _1, _3_vc and _4, replacing 0.520 with 0.560 where appropriate. Godot can sanitize the decimal point into an underscore. Assign the _4 ear light mesh directly on the head. The live combined ArrayMesh can bypass a cache lookup. Retain its material override.

[Eye keys](bindings.json) map each existing cache key to one of 21 named meshes in worker_eyes_mid. Use the eye_0520_, eye_0560_ or eye_0500_ prefix. The 500 mm set is for Skimmer. Select open on both sides or happy, focus and sleepy with suffix _l for negative local X and _r for positive local X. Save the original shapes dictionary. Change the shapes metadata per eye instance and set its mesh to the current state when switching in either direction. Leave the global arc cache and the other characters alone. Preserve the material override, yaw, roll, gaze, blink and expression state. Both land sizes use 128 / 112 / 128 / 96 triangles per pair for open / happy / focus / sleepy.

## Scoopie

The 19 sc_ keys in scoopie_mid store 1,778 triangles. The original socket names, local origins, material order, scales and overrides carry across. The body carries the lamps, ring, status, optional patch, guts and body glow. Keep the base on its unsprung pivot with four rolling tyres or use the four body pods with their glow. Wheels have separate hub lighting on Modern. Keep the antenna and beacon on the animated whip. The head guard is specific to Scoopie. The boom and bucket articulate separately with the original cylinder and rod on each side. Preserve the shovel shader and culling margin. Other land cleaners reuse these moving parts with their own body and tools.

## Haul Bug

Use the 19 hb_ keys in haulbug_mid, 1,580 stored triangles. Preserve the six unsprung rolling pivots and six Modern light strips. Hover uses the six pairs of pod and pod glow under the sprung body. Keep the powered state, beacon and meter overrides, both feelers and the moving head guard. Keep the existing bed anchor on the vehicle.

The load check keeps the game’s wheel-line drop limit of 63 mm including pitch and roll contributions at 520 mm fore and aft and 440 mm either side. Keep cargo with the moving body. The 5 mm vertical offset clears the seat. These are the same constraints as Near. The comparison uses the live rig with these placements also enforced for the loaded poses. No second clamp is needed.

## Seedling

Use sc_body_seedling in place of sc_body on this worker. The 770-triangle body contains the common chassis. Place the remaining seven meshes on the existing individual job mounts with their live overrides. The seedling_ suffixes in order are drum, rim, lid, stem, leaf_l, leaf_r and chute. Keep the existing leaf rotations and scales, the live SEEDS marking, the gauge, the lamp and the five-sided lower rod. All eight together store 916 triangles.

The four specialist land workers use the 520 mm face set and Scoopie’s common drive, boom, arm, bucket, lights, whip and beacon. Omit Scoopie’s own head guard. To avoid the original antenna crossing the bucket, the proof uses a single additional (0, −0.020, +0.040) m translation of the complete whip under the moving head at assembly on Near and Mid. Keep the animated roll. These are visual test placements for the lead. There are no game logic changes.

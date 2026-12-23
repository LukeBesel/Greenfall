# Recharge station

This is the live level 3 outpost charger. It also fits a standalone yard socket. All nine local-space mesh sources are original. Surfaces use the yard colour, normal and packed ORM sheet. Keep one `ChargerDeck`, `ChargerPost` and `ChargerTip` at a time. The matching `Low` and `Far` pieces share their pivots. When mounted into `Outpost`, keep its gameplay colliders and omit the `Coil` proxy.

## Assembly

Attach all three pieces under one charger root with unit scale and identity rotation. Right-handed Y up, metres, +Z toward the hub. Positions here are relative to the charger root. For the Low preset use the same names with suffix `Low`, including the live light overrides. For distant use select `Far`, which folds light colours into the opaque material.

| Piece | Offset in metres | Near triangles | Low triangles | Far triangles |
| --- | --- | ---: | ---: | ---: |
| ChargerDeck | (0, 0, 0) | 2748 | 608 | 424 |
| ChargerPost | (1.4, 0, -0.3) | 1040 | 340 | 172 |
| ChargerTip | (1.4, 1.6, -0.3) | 204 | 108 | 44 |
| Total | | 3992 | 1056 | 640 |

The deck is a low circular platform with eight white extraction panels, slotted shunts, six traction sectors, dark label glass and a two-piece high-voltage inlay. Two copper feeds connect it to the post. The post has a manual disconnect, vented service doors, insulated rear ties, four wound collars and a caged amber beacon. This is freshly restored gear. Keep the white service enamel distinct from the dark traction sectors and orange high voltage mark. No labels or text are baked in.

## Interaction and lights

- In `Outpost._build_fixed`, keep `lv >= 3`, `cp.position = CHARGER` at (3.4, 0, 2.7), and `_part(cp, 3)`. Replace only the two pad cylinders, two floor tori, post shaft, its four rings and beacon sphere. Existing `_conform(_fixed)` and `_drop_in` move the entire cp for terrain and upgrade effects. No linkage or joints move independently. The live animation is the pulse, light and shared landing sequence.
- Use the same per-station `_charge_mat` on both `Flux` surfaces (originally `glow:4dd9ff`). The footprint tracks centre on radii 1.00 and .385 at y=.14. The four post lenses centre on y=.60, .85, 1.10 and 1.35. Keep the current 1.4–3.6 energy modulation. Bind the steady `Element` beacon (originally `glow:ff8026`) to `orange_glow`. Keep the remaining surfaces on the yard atlas.
- Keep the translucent 1 m radius, 1.2 m tall field centred at (0, .75, 0) and `_charge_light` at (0, .6, 0) with range 4 and energy .6–1.5. The localized RECHARGE label stays at (0, .14, .7), rotation (−90°, 0°, 0°). Its near backing plate top is y=.132. The dark strip is intentionally blank in static renders.
- Keep the logical origin used by `charger_world()`. In `data/outposts.json` the trigger radius is 2.4 m and the boost is ×1.4 for 25 s. `automation/outposts.gd` owns the robot-relative sparkle and chime. The GLB includes a standalone proxy for the post. The game owns all triggers, live lights and scripts.

## Footprint and collision

- Near limits x [−1.295, 1.5708], y [−0.130, 1.72], z [−1.32, 1.32]. Far limits x [−1.295, 1.5437] with the same Y and Z limits. The emitters sit 0.14 m above the datum, with a 0.13 m skirt below it. A 25 mm relief at the left edge of the rim leaves 10 mm clearance from the adjacent scale plate. There is .58 m from the back ramp edge to the kiosk interaction point along Z.
- Keep separate mesh instances. In `planet/prop_colliders.gd`, `fit` examines each mesh individually. Joining deck and post creates a solid obstacle across the walking surface. With the current split on level ground, the .24 × 1.5 × .24 post yields one sliding cylinder at (1.4, .75, −.3), nominal radius .1104 and height 1.38 before shape caching. The cached cylinder measures 0.10 m in radius and 1.40 m high in the game. The proxy follows this cached size. The deck and tip both stay below the .35 m minimum mesh height. The post is clear of the active tracks. Use one mesh set at a time or swap the resource in place since `fit` also walks hidden child meshes.
- For the game proof, check the approach from +Z, then from the scale past the left tread. Check the label and flare at peak pulse. At the far cutoff, all four lenses, both track bands and the lightning mark remain present.

## Ground and playtest

The origin stays on the terrain datum. At 5 cm spacing I sampled the game terrain at all three Verdance charger pads. Within 1.27 m of centre, 2,025 samples per site give 6,075 deck points. Another 10 per site cover the narrow post terminal. On the first version terrain breached the near tread at 68 points and the far surface at 76. The new deck extends a dark skirt to −0.13 m and brings the perimeter up to the tread while preserving the active area. All three meshes now contain the terrain vertically at every sampled point. The sampled minimum cover was 11 mm close and 14 mm on Low and far. This is a terrain test. Nearby movable rubbish can still obscure part of the station.

At outpost 0 a level 2 to 3 change created the original field, light and label. I mounted the new meshes on the resulting node in a temporary game session. All three sets gave the same one post among the outpost’s ten fitted shapes. The live charge animation ranged from 1.4 to 3.6 on the luminous surfaces and 0.6 to 1.5 on the light. The game-camera series checks Lumi at the edge and on the centre mark. The old and new models at this socket both leave the floor free of collision.

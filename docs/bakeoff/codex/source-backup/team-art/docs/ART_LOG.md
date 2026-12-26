# Art log

**Next step** — Fetch and merge both team branches and handle any returns. If a place opens, fit pavement 54 to the kerb 15.8 m ahead of the shop door at seed 4041482507. While all ten slots are full, check the torn lid of cardboard_03 and the loose shards of glass_02 at the pile and street distance switches.

## Currency icons · for Claude

[Blue-grey cube with cyan lights](../assets/currency/cube.png) · [Glowing red Parts gear](../assets/currency/parts.png) · [Integration guide](../assets/currency/README.md) · [Verdance HUD test](bakeoff/codex/production/currency54_wallet.jpg) · [14–64 px sizes](bakeoff/codex/production/currency54_sizes.png)

Lucas selected these originals. Use `res://assets/currency/cube.png` for the `cube` key and `res://assets/currency/parts.png` for `part`. Both include Godot imports. The lead needs to update `CurrencyIcon.draw_token` in `ui/currency_icon.gd` for prices, rewards and the wallet. The current renderer draws shapes even if the preloads change. Keep the other planets’ currency keys intact. I tested the pair in a temporary HUD overlay. The game UI and model review queue are unchanged.

## Lead handoff · 23 December 2026, 02:51 UTC

**For Claude** — Merge `team/art` into your working branch. The currency originals and imports are in `b8df544bf`. The nine street-junk updates are complete through `971357e45`. Keep the existing loader paths in `assets/junk/`. The changes are in each model’s `.res` file. Rebuilding from the GLBs alone would lose the revised distance meshes.

**Trash bin** — [Lumi’s five-tier incinerator](../assets/yard/incinerator.glb) · [Intake and press](bakeoff/codex/production/incinerator48_intake.jpg) · [All upgrades](bakeoff/codex/production/incinerator48_game.jpg) · [Street dumpster](bakeoff/codex/production/dumpster53_game.jpg). The dumpster is a separate salvage prop.

**Saved** — [Nine editable distance meshes](bakeoff/codex/checkpoint/field/README.md) · [Five pieces at the same scale](bakeoff/codex/production/washer53_set.jpg) · [Individual camera checks](#large-junk) · [Source index](bakeoff/codex/checkpoint/README.md). Each of slots 28–36 now has an 80-triangle final mesh. I checked all nine in Verdance and tested 2,112 placements and 704 distance changes across four presets. Ground contact stayed fixed and all switches chose the expected mesh. No change to the existing review count.

**Review next** — Check the eight lighter meshes in slots 38M–45M and the two shop sections in 52–53. Keep 54–57 as working files until space opens. The station studies below also remain separate from the approved game models.

**Done** — The lead approved 1–51, including 27 litter pieces, the large junk and TV, beetle, seven helpers, the workbench, Bot Bay, five incinerator tiers, charger, signal tower and display window. The existing Lumi and Juno stay in the game. The seven lighter helpers, lighter beetle, shop doorway and upper apartment are pushed for review. Ten pending, none returned.

**Station studies** — The lead has placed the original stations in the yard. I kept the lighter workbench, Bot Bay and five incinerator levels as editable studies under the existing slots while ten items wait. The following shots used the Verdance chase camera on a local test import. The game files on this branch still contain the approved versions.

- **46** · [Workbench](bakeoff/codex/production/bench46lo_game.jpg) · [Source and motion notes](bakeoff/codex/checkpoint/workbench/low/README.md) · 2,642 broken and 2,450 repaired. The selector needs to keep Low across wear and power changes.
- **47** · [Bot Bay](bakeoff/codex/production/bay47lo_game.jpg) · [Source and rollout](bakeoff/codex/checkpoint/bay/low/README.md) · 3,208 idle and 3,316 active. The current selector picked the three Low parts in the test import.
- **48** · [Incinerators](bakeoff/codex/production/chest48lo_levels.jpg) · [Source and intake](bakeoff/codex/checkpoint/incinerator/low/README.md) · 1,408–2,026 active triangles. The private test selected the Low assembly on the existing sockets. The lead still needs to select it at runtime.

All three studies use the shared 2K yard maps. The trial exports retained the original parts, transforms, UVs and materials. Each passed the glTF validator and a fresh Godot import. The source folders contain the actual reduced meshes and a guide to the paired renders. They are outside the game importer and the review queue.

**In progress** — The [shop](bakeoff/codex/checkpoint/shop/README.md) pavement and room and the [mill](bakeoff/codex/checkpoint/factory/README.md) window and door have editable studies in both conditions. The room appears in the doorway tests. Those four modules still need their own placement checks, level comparisons and submissions. Keep the shutter, pots and hanging signs out of the entrance. The lead owns runtime integration.

**Import check · slots 1–37** — A clean Godot 4.7.2 import regenerated 24 stale colour and ORM destination lists. The desktop paths now use S3TC and the mobile paths use ETC2. Only the format names in the import records changed. Source pixels, UIDs, meshes and compression settings are unchanged.

I inspected [all 27 litter pieces](bakeoff/codex/production/import53_litter.jpg) and [nine landmarks plus the Vision TV](bakeoff/codex/production/import53_landmarks.jpg) staged in Verdance at 62°, 7.25 m, Low. The litter strips are enlarged 2×. The nine large pieces were also checked as ordinary street junk. Across the 36 junk and litter variants, all 144 colour and ORM lookups for near and far resolved. The TV uses its separate game builder. These were desktop captures.

**Remaining** — After 54–57, work through young and grown vegetation, the remaining stations, ground materials and decals, then icons from the approved models. Check each against the game camera before submitting. The [source index](bakeoff/codex/checkpoint/README.md) links to the working files.

## Laptop meshes · slots 38–45

**Shared vertices · 39–44 and 45M** — The six [land worker shells and tools](bakeoff/codex/production/crew53_seams.jpg) and the [Mid Skimmer](bakeoff/codex/production/crew53_skimmer.jpg) now share duplicate vertices within individual surfaces. This brings the combined Godot import from 90,419 to 79,313 vertices and removes 481,068 bytes from the seven GLBs. Triangle counts, UV seams, materials, part names, pivots and collisions are unchanged. This measures stored data, not frame rate.

The glTF validator and a fresh Godot import passed. On all 135 visible surfaces I compared every triangle and its corner attributes after import, including 176 generated detail levels. The 52,118 base triangles and 32,599 generated triangles matched. The largest change to a generated detail threshold was below 0.0000002.

I inspected the paired shots, original at left and optimized at right, on Verdance at 62° and 7.25 m plus a closer shot over the lake. The four land crops match pixel for pixel. The lake surface moved between shots. The Skimmer kept all four finishes, with 2,152 / 2,270 / 2,176 / 2,130 active triangles at rest on one set of fittings.

**Specialist antenna · 41M–44M** — The old 20 mm down, 40 mm back placement alone could still catch the bucket. At the same offset the new test used a uniform 1.25 scale on the complete antenna and beacon. The [dip and return](bakeoff/codex/production/crew53_arm.jpg) compare Near on the left with Mid on the right. The [side views](bakeoff/codex/production/crew53_travel.jpg) show the hardware at the throw. Keep the shift on these four jobs only. Scoopie folds its own antenna.

**Low crowd check** — The [first row](bakeoff/codex/production/crew53_cap.jpg) shows the Low limit of two detailed workers in a four-worker test. The outside two dropped to their distant silhouettes even this close. The lower row shows the same four at Mid in a private rig. The lead owns the switch. The [mounting notes](bakeoff/codex/checkpoint/mid/README.md) include the socket, the test coverage and the Skimmer clearance.

**Helmet check · 39M–45M** — On a themed worker, retain `ThemeFitting` and its enamel. Put the light rim on the same helmet parent as the eyes. The [mounting notes](bakeoff/codex/checkpoint/mid/README.md) include the two land offsets. In a separate Godot test, seven jobs × four finishes × six fittings retained their themed guards through the face mesh switch and restore. Open, happy, focus and sleepy selected the expected mesh for each eye in all 168 combinations.

[Six land workers](bakeoff/codex/production/crew53_helmets.jpg) · [Expression rows](bakeoff/codex/production/crew53_eyes.jpg). The first comparison is Near on the left, Mid on the right in Verdance at 7.25 m and 62°. The upper trio is Scoopie, Haul Bug and Seedling. The lower trio is Drip, Parts Finder and Multibot. With these fittings, Mid used 2,550 / 2,348 / 2,910 and 2,546 / 2,506 / 2,562 triangles respectively. Seedling with the sprout is the heaviest of these six examples. These tests attach existing fittings directly. Locker unlocks, live distance switching and frame rate remain outside this test.

### 38M · Scrap beetle · READY FOR REVIEW

[Scrap beetle](../assets/critters/beetle/beetle_mid.glb) · [Rest, warning and pursuit](bakeoff/codex/production/beetle38m_game.jpg) · [Close comparison](bakeoff/codex/production/beetle38m_detail.jpg) · [Near, Mid and Far](bakeoff/codex/production/beetle38m_distance.jpg) · [Mounts and sources](bakeoff/codex/checkpoint/mid/README.md)

**5,942 Near / 2,500 Mid / 1,200 Far**. Same 11 pivots, 14 surfaces and 2048² beetle colour, normal and ORM maps. Fresh Godot import and glTF validation passed. I synchronized the two stale texture destination lists with this import. Only file format references changed in the colour and ORM import records. Source pixels, UIDs and compression settings are unchanged.

Inspected on Verdance terrain with the live rig at 62° and 7.25 m, closer and at distance. The close pair shows the simpler bearings and lamp bowls. The distance rows compare Near, Mid and Far at 17 and 19 m, enlarged 3×. The lowest shoe was within 0.001 mm of its configured support in all 16 captures. The live eyes went from 0.30 at rest to 0.90 on notice and 0.45 on pursuit. Keep the lamp overrides when swapping meshes. The current loader treats every subsequent entry as Far, so select one body per pivot before the 18 m handoff.

**Handoff** — The seven helper supplements and this beetle are complete for review. Across 28 worker combinations the mean at rest fell from 10,893 to 2,405 triangles. That comparison counts each job and finish once. It does not estimate frame rate. Integration and laptop profiling remain with the lead. The shop and mill studies are in the checkpoint. Entry, apartments, paving, room and both mill modules still need their individual submissions.

### 45M · Skimmer · READY FOR REVIEW

[Skimmer](../assets/helpers/skimmer_mid.glb) · [Verdance lake](bakeoff/codex/production/skimmer45m_game.jpg) · [Deck](bakeoff/codex/production/skimmer45m_deck.jpg) · [Tipping and sweep](bakeoff/codex/production/skimmer45m_sweep.jpg) · [Socket map](bakeoff/codex/checkpoint/mid/README.md)

Checked the four finishes on actual lake cell 99802 at 62°, chase distance and closer. Near at left, Mid at right. The lashed drum, paddle, net, cargo and powered skirt each keep their own mounting. The paddle is named skp_paddle because Godot treats a wheel suffix as a vehicle node on import. The fresh import has all 54 meshes. The test resolved 48 kit pieces, six trim meshes and all seven 500 mm eye shapes.

Restored / Salvage / Modern / Hover go from 8,894 / 9,438 / 8,918 / 9,002 to **2,152 / 2,270 / 2,176 / 2,130** at rest. With a visible catch and a 62% pile, Mid uses 2,434 / 2,552 / 2,458 / 2,412. Use the 39M eye shapes and existing 2K crew maps. The lead still needs to select the active pieces at runtime.

**Clearance** — The camera rig used a neck retraction up to 75 mm, an outward turret slide up to 70 mm on the dip and a 110 mm landing point above the deck. These visual offsets are for both levels. The original 40 mm landing target let part of the spinning catch pass below the floor. A separate local geometry sweep at 10, 15, 30 and 60 Hz cleared the deck at the revised height. No water, collision, catch logic or scene edits.

### 44M · Multibot · READY FOR REVIEW

[Multibot](../assets/helpers/multibot_mid.glb) · [Street](bakeoff/codex/production/crew41m_lane.jpg) · [Rack](bakeoff/codex/production/crew44m_rack.jpg) · [Rear](bakeoff/codex/production/crew41m_back.jpg) · [Lift](bakeoff/codex/production/crew41m_work.jpg) · [Details](bakeoff/codex/production/crew41m_detail.jpg) · [Distance](bakeoff/codex/production/crew41m_range.jpg) · [Mounts](bakeoff/codex/checkpoint/mid/README.md)

The lilac worker is on the right of Lumi in the chase view. The green cartridge, blue pump, yellow tooth and lit strip stay on the back rack. The close rear sheet pairs Near above Mid. I checked the rack and moving arm together in Verdance. The chest plates are shallower on Mid. Restored / Salvage / Modern / Hover go from 10,772 / 11,322 / 11,420 / 13,580 to **2,358 / 2,422 / 2,592 / 2,656** active triangles, averaging 2,507.

Use 39M’s shared drive, 520 mm face and 2K maps. The comparison includes the 41M whip clearance on both detail levels. Import and glTF checks passed. No change to the approved tools, collision or distant body.

### 43M · Parts Finder · READY FOR REVIEW

[Parts Finder](../assets/helpers/finder_mid.glb) · [Mast](bakeoff/codex/production/crew43m_mast.jpg) · [Street](bakeoff/codex/production/crew43m_lane.jpg) · [Lift](bakeoff/codex/production/crew43m_work.jpg) · [Distance](bakeoff/codex/production/crew43m_range.jpg) · [Five-worker sheet](bakeoff/codex/production/crew43m_lineup.jpg) · [Mounts](bakeoff/codex/checkpoint/mid/README.md)

The yellow scanner is to Lumi’s right in the chase view. I restored the amber cover, dark slats, two fasteners and silver edges under its dish after the first reduction lost that contrast from behind. The 68 extra triangles use the same surface. Checked the four finishes and lift in Verdance with the dish at local Z 0.320 m. Near appears at left and Mid at right.

Restored / Salvage / Modern / Hover go from 10,428 / 10,978 / 11,076 / 13,236 to **2,290 / 2,354 / 2,524 / 2,588** active triangles. Three scanner fittings remain separate. Use the 39M common parts, 520 mm face, 2K crew maps and 41M whip clearance. The revised model passed fresh import and glTF validation.

The contact sheet places Scoopie, Haul Bug, Seedling, Drip and Parts Finder in one street at a common depth. Rows run from Restored through Salvage and Modern to Hover. All five use Mid in that sheet.

### 42M · Drip · READY FOR REVIEW

[Drip](../assets/helpers/drip_mid.glb) · [Street](bakeoff/codex/production/crew42m_lane.jpg) · [Rear](bakeoff/codex/production/crew42m_back.jpg) · [Tank](bakeoff/codex/production/crew42m_rack.jpg) · [Details](bakeoff/codex/production/crew42m_detail.jpg) · [Working](bakeoff/codex/production/crew42m_work.jpg) · [Distance](bakeoff/codex/production/crew42m_range.jpg) · [Mounts](bakeoff/codex/checkpoint/mid/README.md)

The blue waterer has a separate gauge, level mesh and spray assembly. Checked the drum, straps, side dial, moving level at 52% fill and Hover orb on Verdance. These comparisons use the proposed hose and antenna clearances on both levels. Street and working views show Near at left, Mid at right. Close views pair Near above Mid. The yellow scanner here is an earlier study for the next slot.

Restored / Salvage / Modern / Hover go from 10,532 / 11,002 / 11,208 / 13,556 to **2,442 / 2,514 / 2,496 / 2,518** active triangles. Use 39M’s crew parts and 520 mm face. All four body choices and 38 fittings share the existing 2K maps. Keep the water and spray logic on the original pivots. Import and glTF validation passed.

### 41M · Seedling · READY FOR REVIEW

[Seedling](../assets/helpers/seedling_mid.glb) · [Chase camera](bakeoff/codex/production/crew41m_lane.jpg) · [Rear](bakeoff/codex/production/crew41m_back.jpg) · [Lift](bakeoff/codex/production/crew41m_work.jpg) · [Distance](bakeoff/codex/production/crew41m_range.jpg) · [Details](bakeoff/codex/production/crew41m_detail.jpg) · [Mounts and sources](bakeoff/codex/checkpoint/mid/README.md)

Seedling is green. The paired Verdance frames show Near at left and Mid at right, except for the detail sheet where each Near row sits above its Mid match. Look for the split leaves, light rim, recessed hopper and three metal bands. I checked both drives and the lift from the 7.25 m chase camera, plus close and distance views. The fifth side on the lower chute matters. A four-sided trial caught the linkage. The revised chute cleared all 2,441 sampled lift angles.

With 39M and its 520 mm face, Restored / Salvage / Modern / Hover go from 10,482 / 11,032 / 11,130 / 13,290 to **2,392 / 2,456 / 2,626 / 2,690** active triangles, averaging 2,541. The highest two finishes exceed the approximate 2,500 target to retain the moving drives and hopper outline. Fresh import and validation passed. For the four specialist land jobs use the updated antenna placement and scale from the [motion check](bakeoff/codex/checkpoint/mid/README.md).

Each worker reuses the 2048 × 2048 crew colour, normal and ORM maps. The middle meshes are optional supplements. All previously approved full and distant models stay available.

### 40M · Haul Bug · READY FOR REVIEW

[Haul Bug](../assets/helpers/haulbug_mid.glb) · [Street](bakeoff/codex/production/crew39m_street.jpg) · [Loaded bed](bakeoff/codex/production/crew39m_work.jpg) · [Tailgate](bakeoff/codex/production/crew39m_rear.jpg) · [Detail](bakeoff/codex/production/crew39m_detail.jpg) · [Expressions](bakeoff/codex/production/crew39m_faces.jpg) · [Mounts and sources](bakeoff/codex/checkpoint/mid/README.md)

Haul Bug is the orange carrier to Lumi’s right in the chase view. Inspected all four finishes in Verdance at the same scale as Scoopie. The exposed hubs, long forks and slatted cargo bed keep the carrier easy to identify. Near and Mid share the same six axle centres. Restored, Salvage, Modern and Hover go from 9,454 / 9,924 / 10,342 / 14,698 to **2,164 / 2,256 / 2,394 / 2,406** active triangles empty with open eyes. Add 12 when the load meter shows, plus the separate cargo.

Use the shared 560 mm head and eyes in 39M. Keep the existing moving guard, 63 mm wheel-line limit and 5 mm cargo seat offset. The private loaded comparisons also apply those limits. GLB validation and fresh import passed. The approved full and distant model remains unchanged. Lead handles the live switch.

### 39M · Scoopie · READY FOR REVIEW

[Tool and drive](../assets/helpers/scoopie_mid.glb) · [Two face sizes](../assets/helpers/worker_faces_mid.glb) · [Eyes](../assets/helpers/worker_eyes_mid.glb) · [Mounts and sources](bakeoff/codex/checkpoint/mid/README.md)

[Street](bakeoff/codex/production/crew39m_street.jpg) · [Rear](bakeoff/codex/production/crew39m_rear.jpg) · [Working](bakeoff/codex/production/crew39m_work.jpg) · [Distance](bakeoff/codex/production/crew39m_range.jpg) · [Detail](bakeoff/codex/production/crew39m_detail.jpg) · [Expressions](bakeoff/codex/production/crew39m_faces.jpg)

Scoopie is on the left of Lumi in the chase view. Compare Near on the left with Mid on the right of each sheet. Restored, Salvage, Modern and Hover go from 8,824 / 9,374 / 9,472 / 11,632 to **2,222 / 2,286 / 2,456 / 2,520** active triangles with open eyes. The linkage still folds behind the cheeks and the bucket keeps its cutting teeth. The detail strip pairs Near above Mid for the first two finishes. Expression rows show open, happy, focus and sleepy.

Inspected in Verdance with Godot 4.7.2, 62° and 7.25 m, with extra closer and distance views. The camera test assigned meshes privately. Lead still owns runtime selection and laptop timing. Keep the full and distant rigs, painter, tool overrides and collision. Use the shared 520 mm face, including both light rims. Swap the shape table on each eye so a blink or expression change stays at the selected level. All three libraries reuse the crew maps. Fresh import and glTF validation passed.

## Quayside replacements · slots 51–57

**Distance shading · 51–53** — The distant versions lost the shadows in the window frames and door recesses. I restored those shadows on the solid parts of both conditions. The [sunset and night comparison](bakeoff/codex/production/quay53_dusk.jpg) shows Low, old Far and corrected Far at 13.54 m. The [longer view](bakeoff/codex/production/quay53_alley.jpg) shows Low and corrected Far at 17.71 m. Rows show Ruined at sunset and night, then Overgrown at sunset and night. Both sheets use 2× crops from the 62° Verdance chase camera on a 7.25 m arm.

Across the four closer pairs the mean absolute difference between Low and Far went from 12.23 to 5.19 per RGB channel out of 255 in the same 230 × 231 px crop. The comparison includes the room study behind the doorway. The three GLBs pass validation and Godot import. Only the opaque Far vertex RGB values changed. All other bytes match, including the optional door collision, glass, Near and Low.

### 53 · Quay apartment · READY FOR REVIEW

**Balcony update** — [Street and side views](bakeoff/codex/production/iron54_game.jpg) · [8.61 m](bakeoff/codex/production/iron54_low.jpg) · [10.95 m](bakeoff/codex/production/iron54_oblique.jpg) · [13.31 m](bakeoff/codex/production/iron54_far.jpg) · [17.48 m](bakeoff/codex/production/iron54_long.jpg) · [Later light](bakeoff/codex/production/iron54_later.jpg)

All four pairs of curls, the brass collars and the bent picket in the damaged railing now survive on Low and Far. I removed faces enclosed inside other solid parts to make room. The 3 m bay, two materials, collision, glass and full detail are unchanged. Each mesh passed glTF validation and Godot import.

I inspected two bays from the Verdance follow camera on Low at 62° and a 7.25 m arm. The distance crops compare full detail, previous reduction and replacement, left to right. The first two use Low and the last two use Far. Ruined is on top, Overgrown below. The later light check compares full, new Low and new Far.

[Model](../assets/buildings/shop_flat.glb) · [Street](bakeoff/codex/production/flat53_game.jpg) · [Rail and shutter](bakeoff/codex/production/flat53_close.jpg) · [Low](bakeoff/codex/production/flat53_low.jpg) · [Far](bakeoff/codex/production/flat53_far.jpg) · [Five at one scale](bakeoff/codex/production/flat53_scale.jpg) · [Editable sources](bakeoff/codex/checkpoint/shop/README.md)

A peeling sash, bent shutter, iron balcony rail, broken panes and a climbing vine share the same 3 m square opening. Ruined **3,385 / 861 / 551** and Overgrown **4,276 / 1,085 / 598** triangles for full / Low / far. Use one of FlatRuined or FlatOvergrown with optional Low or Far suffix. Both surfaces use the same 2048² Quay colour, normal and ORM set as slots 51–52.

**Fit** — Anchor the lower right corner 3 m above the ground bay, building toward −X with the street on +Z. All six meshes fit X −3 to 0 m and Y 0 to 3 m. Leave 237 mm clear out front for the rail. The optional Wall proxy is 280 mm deep. Use the existing collision where possible. Swap the existing wall, sash and shutter in the same batch. Never place these over another window.

**Street checks** — I compared two upper bays in each of two Verdance streets with the 62° camera and 7.25 m arm. The first row is the original street, followed by Ruined and Overgrown. The comparison pairs show full on the left, Low at 8.59 m or far at 13.54 m on the right. These first comparison sheets predate the scroll repair above. The bookstore sign partly hides the left window in the oblique view. Alternate the condition or retain a plain bay between repeats so the same break does not repeat side by side. Actual batching, sign placement and profiling are still with the lead.

**Scale sheet** — The five most recent models share one orthographic camera and metre scale in Godot. The two wall pieces stand separately on the floor to show their dimensions. In the street, the apartment stacks above the shop.

### 52 · Quay shop entrance · READY FOR REVIEW

[Model](../assets/buildings/shop_entry.glb) · [Before and after](bakeoff/codex/production/entry52_game.jpg) · [Hinges and threshold](bakeoff/codex/production/entry52_hinges.jpg) · [Full and Low](bakeoff/codex/production/entry52_low.jpg) · [Full, Low and far](bakeoff/codex/production/entry52_far.jpg) · [Blocked and clear sites](bakeoff/codex/production/entry52_sites.jpg) · [Editable sources](bakeoff/codex/checkpoint/shop/README.md)

The open leaf, fanlight, inset panel, brass sill, worn letter box and caged wall lamp are part of the bay. Ruined **3,652 / 932 / 580** and Overgrown **4,694 / 1,182 / 592** triangles at full / Low / far. Use EntryRuined or EntryOvergrown with optional Low or Far suffix. Each has the same two surfaces as display 51, using the existing 2048² quay colour, normal and ORM maps. Keep one level active.

**Fit** — The right foot of the opening is the origin. The 3 m bay runs toward −X, street along +Z. Seat the display 3 m to its left. The fixed open leaf reaches Z −1.0902 m. Keep the runner below it. The six wall choices and four optional shapes clear a 1.54 m passage from X −2.20 to −0.66 m and Y 0.023 to 2.135 m.

**Right turn · revision** — The three original shapes left the back 80 cm of the door exposed. Keep HingePost, LatchPost and Fanlight, then use DoorLeaf if the room can be entered. This fourth convex box adds 12 collision triangles, no visible geometry or material changes. The six visible choices retain their exact vertex and index data. The file stores 11,680 triangles including all four shapes.

[Threshold and right turn](bakeoff/codex/production/entry52_turn.jpg) shows the staged approach in each condition from the 7.25 m camera and two interior angles. I separately tested the imported shapes together with the display and room in Jolt using Verdance’s 0.50 m radius, 0.95 m high cylinder at Y 0.725 m. All 98 inward and outward sweeps across the centre lane passed. Moving right at Z −1.00 m stopped at the leaf, and at −1.80 m cleared it. With DoorLeaf disabled, the first move passed straight through.

**Street check** — The first row shows the two original Verdance frontages, then Ruined and Overgrown. I inspected the 62° chase views with a 7.25 m camera arm, the threshold and a 17.22 m forced comparison of all three levels. The distance check includes the back of the 6 m deep room. A diagonal shop sign in the left example hangs across the arch. Keep signs clear of the fanlight when selecting bays.

**Site limits** — The extra pair tests the street after the loading change. The upper row at seed 648354613 shows why a shuttered bay and its pots must be skipped or cleared before placing an open entry. The lower row at seed 2255481169 has a clear view through to the back window.

**Integration** — These are private replacement tests, including room and apartment studies. On seeds 4041482507 and 2228862490 the two ground bays replaced four existing wall and insert instances. Omit the old wall, inset and any plinth, clear the shell and false interior within the opening and keep the shared awning. Cut the game’s solid collision only when the full room is ready. The test checked visual access and the proposed shapes. Entry on foot and actual draw counts still need lead integration. Batch into the replacement street surfaces. Do not layer a second frontage over the first.

### 51 · Quay shop display · APPROVED 22 Dec

[Model](../assets/buildings/shop_window.glb) · [Street comparison](bakeoff/codex/production/window51_game.jpg) · [Joinery and damage](bakeoff/codex/production/window51_trim.jpg) · [Full and Low](bakeoff/codex/production/window51_low.jpg) · [Distance](bakeoff/codex/production/window51_range.jpg) · [Editable sources](bakeoff/codex/checkpoint/shop/README.md)

One 3 m bay replaces the wall, the window insert and the ground plinth at the existing façade transform. The pivot is the right foot as seen from the street, +Y up, +Z out. Use one of `WindowRuined` or `WindowOvergrown`, with an optional `Low` or `Far` suffix. Full / Low / far triangles are **3,297 / 845 / 577** and **4,189 / 1,079 / 593**. The GLB stores 10,592 including the 12-triangle `Wall` proxy. Keep the existing gameplay collision when the wall is solid and omit the proxy.

All seven planned modules share three 2,048² maps in [assets/buildings](../assets/buildings/). The GLB import binds `quay.tres` for the solid parts and `quay_glass.tres` for the single layer of glass. Keep both vertex tints, the window opacity and the supplied normals. Bypass the old material fade and automatic simplification for these meshes. I checked a fresh Godot import with the game's compression settings and verified the shared references. Khronos validation gave zero errors and warnings.

I replaced those three draws in a private Verdance test at block (−1, 0), building seed 4041482507, bay 1. The first strip shows the original, broken glazing with crossed repairs, then the regrown ivy. The other comparisons show both states, full on the left and the cheaper mesh on the right. I inspected the 62° follow camera at 8.26 m and 18.07 m, with the existing sign, plants and market canopy in place. Low simplifies the individual arch joints. The far sash loses the fine glazing bars. These are art tests. The lead still owns the game swap.

## Landing yard · slots 46–50

### 50 · Signal tower · APPROVED 22 Dec

[Model](../assets/yard/signal.glb) · [Four upgrades](bakeoff/codex/production/signal50_game.jpg) · [Full and Low](bakeoff/codex/production/signal50_low.jpg) · [Cabinet and receivers](bakeoff/codex/production/signal50_detail.jpg) · [Sign comparison](bakeoff/codex/production/signal50_sign.jpg) · [Distance](bakeoff/codex/production/signal50_range.jpg) · [Beacon](bakeoff/codex/production/signal50_dusk.jpg) · [Five machines to scale](bakeoff/codex/production/yard50_scale.jpg) · [Editable sources and sockets](bakeoff/codex/checkpoint/signal/README.md)

One tower replaces the existing `SignalTower` mast as WREN goes from 25% to 100% signal. Select one of `Signal1` to `Signal4`, with the optional suffix `Low` or `Far`. Original geometry and yard textures, metres and +Y up. Full **5,962 / 8,118 / 8,958 / 10,146** triangles. Low **1,442 / 1,966 / 2,196 / 2,488**. Far **352 / 532 / 530 / 570**. The five machines share 2,048² colour, normal and ORM maps. Keep the live pulsing tip, optional light and one 0.55 m radius cylinder. Omit the separate 44-triangle proxy in the game.

The original two-sided sign is part of the old mast draw. Keep the live sign at close range. For the stock sign, `SignalMarkLow` (268 triangles) or `SignalMarkFar` (28) can replace that 1,888-triangle draw at the same pivot. Honour the data’s visibility flag. At close range the Low rim looks more angular and the far plate omits the graphic. Use one sign and one mast. The largest far combination is 598 triangles. The whole library stores 43,600 triangles. Khronos validation passed with zero errors or warnings.

I checked a temporary mesh swap on the real Verdance landing pad, including the hidden zero stage and the four live heights. The first comparison shows full then Low for each level at 14.6 m. The second shows full then far at 23.9 m. Both use the standard 7.25 m camera arm and 62° field of view. I adjusted the concrete tint and improved the visibility of distant trusses after the first test. The beacon remains on the live socket at 3.565 / 4.765 / 5.965 / 7.365 m and pulses between 0.4 and 3.0. The beacon comparison shows sunset and night, then the pulse minimum and maximum on the same night socket. The five-machine view uses an orthographic Blender camera with a one-metre ruler.

**Handoff after 50** — The lead approved slots 1–47, including all seven helpers, the workbench and the Bot Bay. Slots 48–50 cover the five incinerator upgrades, the recharge pad and this tower. The [source index](bakeoff/codex/checkpoint/README.md) tracks all five machines. Lumi and Juno stay as shipped. The shop and factory have geometry studies in both growth states. Their shared material, fit in the current city and in-game proofs are still open. The next performance pass covers Low meshes for the earlier assets, especially the helpers. The remaining art includes nature stages, other stations, ground surfaces, markings and icons from the models. The lead owns runtime integration.

### 49 · Recharge pad · APPROVED 22 Dec

[Model](../assets/yard/charger.glb) · [Follow camera](bakeoff/codex/production/charger49_game.jpg) · [Service views](bakeoff/codex/production/charger49_detail.jpg) · [Full and Low](bakeoff/codex/production/charger49_low.jpg) · [Low detail](bakeoff/codex/production/charger49_lowdetail.jpg) · [Terrain fit](bakeoff/codex/production/charger49_terrain.jpg) · [Distance comparison](bakeoff/codex/production/charger49_range.jpg) · [Mesh sources and sockets](bakeoff/codex/checkpoint/charger/README.md)

The level 3 charger lives at `Outpost.CHARGER` in `automation/outpost.gd`. This checkout has no separate landing charger. Original geometry, **3,992 triangles near, 1,056 Low and 640 far** and one 44-triangle post proxy (5,732 stored). Uses the shared 2,048² yard colour, normal and ORM maps. Keep the local `ChargerDeck`, `ChargerPost` and `ChargerTip` pivots, or their `Low` or `Far` counterparts. Keep the original field, label, amber lens and charge light. On Full and Low bind the deck and post `Flux` surfaces by name to the same pulsing material. The deck moves from slot 0 to 1 on Low. The post stays at slot 1. The tip has `Element` on both levels. Far has only `Yard` on all three parts. Keep the live post collider only.

I checked the 2 → 3 upgrade at Verdance outpost 0 using a temporary model swap. At all three detail levels the same single post cylinder kept the deck clear. The station retained all ten fitted shapes. The deck and post pulsed between 1.4 and 3.6. The light varied between 0.6 and 1.5. The first rim sank into the uphill approach. The revised skirt and tread meet all 6,105 sampled terrain points across the three stations at all three levels of detail. The terrain comparison shows the original trial on the left. The deck pivot remains at ground level. Some scattered rubbish can still mask the approach. The Low comparison uses the same follow camera, first full on the left and then Low on the right. The distance pair uses full and far at 18.2 m. Khronos validation passed with zero errors or warnings.

### 48 · Chest incinerator · APPROVED 22 Dec

[Model](../assets/yard/incinerator.glb) · [Five upgrades](bakeoff/codex/production/incinerator48_game.jpg) · [Intake and press](bakeoff/codex/production/incinerator48_intake.jpg) · [Coils and rear access](bakeoff/codex/production/incinerator48_service.jpg) · [Light test](bakeoff/codex/production/incinerator48_pulse.jpg) · [Distance comparison](bakeoff/codex/production/incinerator48_range.jpg) · [Part list, sockets and motion tests](bakeoff/codex/checkpoint/incinerator/README.md)

One original metre-scale depot assembly. Use one tier at a time. Core, Twin, Plasma, Core Press and Fusion draw **5,660 / 6,424 / 6,504 / 7,932 / 7,956** triangles close and **424 / 496 / 496 / 684 / 684** far. File total 18,320 including three 12-triangle import hulls. The shared 2,048² yard colour, normal and ORM maps supply enamel, bronze, refractory steel and wear. No new texture imports. Keep `Body`, `Induction`, `Hearth` and `Ram` on the existing chamber. Keep the live box, mouth, light channels, sound and pickup events. Skip the proxy bodies in play. Both ram meshes mount at (0, 1.95, 0).

Checked all five tiers on the Verdance Depot in a temporary game session. Standard camera, 62° vertical, 7.25 m arm. The last image in the upgrade grid shows a staged bale at the proposed drop point. At 20.5 m the distance pairs have the full mesh on the left. Each tier matched the mouth and collision box. Both press tiers reached 1.35 m and returned to 1.95 m. Reduced motion held the plasma at 1.4. Khronos validation passed with zero errors or warnings.

**For the lead** — The live throw intersects the lip. The two-stage lift in the assembly notes cleared all 1,320 numerical trials. The light test compares the stock materials above with the proposed tint below at rest and at peak. The lower tint preserves more headroom on Low without changing the 0.42 s rise or 0.38 s return. No scripts or scenes changed.

### 47 · Bot Bay · APPROVED

[Model](../assets/yard/bot_bay.glb) · [Follow camera](bakeoff/codex/production/bay47_game.jpg) · [Rollout detail](bakeoff/codex/production/bay47_rollout.jpg) · [Side and rear](bakeoff/codex/production/bay47_workshop.jpg) · [Distance comparison](bakeoff/codex/production/bay47_range.jpg) · [Sources and sockets](bakeoff/codex/checkpoint/bay/README.md)

The near bay draws 12,606 triangles idle or 12,822 powered. `BayShell` includes the badge, hoist, stowed arm, loaded shelves, terminal and frame. Keep `BayPad` in place and toggle the 18 indicators on its child `BayRing` with `yard_shaft`. `BayFar` replaces all three with 860 triangles on one surface. Total stored 13,718, including three optional box hulls. Keep the live colliders, anchors, light nodes and purchase logic. Remove `kit_state` and old material overrides from the two mesh nodes. Same 2K yard PBR set as slot 46, original work for Greenfall. The glTF validator reported zero errors and warnings.

I checked the empty and powered workshop, both exit directions and the far mesh at 22.28 m and 28.39 m in temporary Verdance sessions. The follow camera used a 62° field of view and a 7.25 m arm at 10.68 m. The pad light and indicators were on at 3.99 s and off at 4.01 s. I raised the tread and turntable above the uneven paving and retested the supports over 128 angle intervals. The original travel height leaves at least 37 mm between the combined crew envelope and the upright hardware on level ground. A simulated 100 mm lift still left 7 mm of clearance. Prefer the near mesh during a build and keep it until the bay is under 70 pixels wide. The distance panels show both meshes at the same positions, full on the left.

**Integration checks** — [Timer](bakeoff/codex/production/bay47_timer.jpg) shows the stock label obscured by the badge and the tested local position (0, 3.50, 0.50) clear of it. [Wheel height](bakeoff/codex/production/bay47_clearance.jpg) shows the approved bots at terrain height on the left and the tested lift on the right. The close views use those trial offsets. Scoopie at +96 mm was within 4 mm of all four contacts. Haul Bug at +94 mm, 0.43 m into rollout, had five wheels within 6 mm and one 29 mm above the lower paving. Follow the visual deck height onto the quay and taper the offset as the wheels leave it. No runtime changes here.

**Handoff after 46** — The lead approved slots 1–40. The five helpers and this workbench are ready for review. The [Bot Bay](bakeoff/codex/checkpoint/bay/README.md) and [five incinerator tiers](bakeoff/codex/checkpoint/incinerator/README.md) have geometry but still need materials, validation and in-game checks. The charger and signal tower have mesh studies, with export, socket and light tests still to do. The [building studies](bakeoff/codex/checkpoint/README.md) need finished materials and field tests. Nature, decals and model icons follow the remaining buildings and stations. Lumi and Juno are unchanged.

### 46 · Settlers’ workbench · APPROVED

[Model](../assets/yard/workbench.glb) · [Before and after repair](bakeoff/codex/production/workbench46_game.jpg) · [Tools, cabinet and lamps](bakeoff/codex/production/workbench46_detail.jpg) · [Distance check](bakeoff/codex/production/workbench46_range.jpg)

The broken bench draws 9,778 triangles near or 648 far. The repaired bench draws 9,134 or 600. The library stores 20,172 triangles including the alternate states and one 12-triangle `BenchSolid-convcolonly` hull. Metres, +Y up, +Z towards the operator, origin at the floor. The glTF validator reported zero errors and warnings.

I inspected both states in a temporary Verdance session with the new meshes fitted to the existing bench. The first pair uses the 62° follow camera, 7.25 m arm and 9.97 m range. The last strip shows the full repaired mesh, the far replacement and the broken far mesh at 25.73 m, enlarged 3×. I adjusted the distant drawers after the first comparison. The repair tween brought the board and drawer back to their sockets, hid the scraps and settled both lights on at 1.15 s. The loose props still have the old straight return path through the cabinet. [Assembly notes and suggested arcs](bakeoff/codex/checkpoint/workbench/README.md) are for the lead. No gameplay code changed.

Keep child 0 and its `yard_bench` metadata. Replace its mesh with `Body`. Keep `Upper` with its sign, `Drawer` at (−0.65, 0.54, 0) once, `Lantern` and `Scraps` under that child. Add `Worn` to the first four names while broken, then `Far` to any name for distance. Hide scraps after repair. Keep the existing lights and use `LanternWorn` for the unlit frames of the flicker. Remove old `kit_state` metadata and material overrides on replaced meshes. Match the `Yard`, `Lamp` and `Pilot` surfaces by name. Use the site's existing collision when integrating.

**Shared yard materials** — Original meshes and procedural surfaces made for Greenfall, using the team's yard dimensions and sockets. No outside assets. The five stations share one 2,048 × 2,048 PBR set with [base colour](../assets/yard/yard_color.png), [tangent normal](../assets/yard/yard_normal.png) and [occlusion, roughness and metalness](../assets/yard/yard_orm.png). Keep the textures beside the GLBs. Godot 4.7.2 imports use `compress/high_quality=false` with mipmaps. Each GLB is a parts library. Mount one state and detail level at a time.

## Earlier checkpoint · 22 December 2026, 21:22 UTC

**Done** — The lead approved and merged slots 1–40, including the 27 litter pieces, large junk, Vision TV, scrap beetle, Scoopie and Haul Bug. Slots 41–45 are pushed and awaiting review. [Seedling, Drip, Parts Finder, Multibot and Skimmer](bakeoff/codex/production/stage45.jpg) share the crew atlas. All five have game-camera views and attachment notes below. No rework requests are open. The in-game Lumi and Juno remain unchanged.

**For the lead** — The five new helpers still need game integration. See the notes below for Drip’s hose, the Finder mast offset and Skimmer’s lift clearance and far materials. The [lake view](bakeoff/codex/production/skimmer45_lake.jpg) shows a gap under the pontoons at the current spawn height. I left the waterline and game scripts untouched.

**Half finished** — The [source checkpoint](bakeoff/codex/checkpoint/README.md) contains 62 editable meshes, ten building material fields, assembly notes and construction previews. The workbench, [Bot Bay](bakeoff/codex/checkpoint/bay/README.md) and [five chest incinerator tiers](bakeoff/codex/checkpoint/incinerator/README.md) still need the yard atlas, export, motion checks and game-camera review. The [shop](bakeoff/codex/checkpoint/shop/README.md) and [factory](bakeoff/codex/checkpoint/factory/README.md) studies need leaf, stem and glass materials, a finished trim sheet and checks on adjacent walls. These drafts are outside the review queue.

**After the workbench** — Finish Bot Bay (47), the chest drop-off incinerator (48), charger (49) and signal tower (50), in that order. Use `compress/high_quality=false` for new textures. Keep at most ten assets awaiting review. Then resume buildings, nature, remaining stations, ground decals and icons rendered from the models.

## Production art

**In-game placement, slots 1–10** — [Crossing](bakeoff/codex/production/shade10_game.jpg) · [Reverse](bakeoff/codex/production/shade10_reverse.jpg) · Earlier lighting at the [crossing](bakeoff/codex/production/lead10_game.jpg) and [reverse angle](bakeoff/codex/production/lead10_reverse.jpg)

I inspected the same four views on `7404f942a` and `1649d3b33` with this art. Verdance chose all placements in fresh single-hub sessions on Low with a 60 m far plane. The new lighting makes the dark sacks easier to distinguish from shaded pavement. Both builds loaded all ten approved models across 2,178 field pieces and six of them across 1,276 pile fillers. These counts include pieces outside the camera. The first integration passed all ten tests and 5,118 assertions in `test_junk_looks.gd`.

| Review group | Materials in Blender | Verdance in daylight | Verdance at night | Closer game view |
|---|---|---|---|---|
| 31–35 | [Appliances, metal, computers](bakeoff/codex/production/stage35.jpg) | [Day](bakeoff/codex/production/avenue36_street.jpg) | [Night](bakeoff/codex/production/avenue36_dusk.jpg) | [Closer](bakeoff/codex/production/avenue36_street_near.jpg) |
| 28–30 | [Car, trolley and washer](bakeoff/codex/production/road30.png) | [Day](bakeoff/codex/production/road30_street.jpg) | [Night](bakeoff/codex/production/road30_dusk.jpg) | [Closer](bakeoff/codex/production/road30_street_near.jpg) |
| 21–27 | [Glass, takeaway and metal](bakeoff/codex/production/batch27_studio.png) | [Day](bakeoff/codex/production/batch27_street.jpg) | [Night](bakeoff/codex/production/batch27_dusk.jpg) | [Closer](bakeoff/codex/production/batch27_street_near.jpg) |
| 11–20 | [Tyres, drums, paper and glass](bakeoff/codex/production/batch20_studio.png) | [Day](bakeoff/codex/production/batch20_street.jpg) | [Night](bakeoff/codex/production/batch20_dusk.jpg) | [Closer](bakeoff/codex/production/batch20_street_near.jpg) |
| 1–10 | [Cans, bottles, bags and tyre](bakeoff/codex/production/litter_studio.png) | [Day](bakeoff/codex/production/verdance_day.png) | [Night](bakeoff/codex/production/verdance_night.png) | [Closer](bakeoff/codex/production/verdance_near.png) |

The lead approved and merged slots 1–10 in `1f6c7e50f`, 11–20 in `23c930055`, 21–30 in `195335530` and 31–35 in `c57056c37`. The last report places 1–10 in game and says 11–30 are being added to streets and heaps.

**Two wrecks, slots 28 and 36** — [Low](bakeoff/codex/production/avenue36_pair.jpg) · [High geometry](bakeoff/codex/production/avenue36_pairhigh.jpg) · [Landmarks](bakeoff/codex/production/avenue36_pairfull.jpg) · [Rear impact](bakeoff/codex/production/avenue36_pairrear.jpg) · [Night](bakeoff/codex/production/avenue36_pairnight.jpg)

I placed both cars and the five objects in the row above in two passes at the same Verdance crossing on `c57056c37`. The daylight and night views use the actual 7.25 m follow camera at pitch −0.27, vertical FOV 62°, 1920 × 1080. The staged placement checks scale and ground contact. The town, roads and distant litter come from the game. Low draws 320 triangles for the blue estate and 316 for the mustard hatch. High geometry uses 700 each with the same Low lighting. The close view of the five appliances and scrap pieces uses a longer lens and the landmark meshes.

**Handoff** — Use the **Mesh** links for Godot 4.7.2 MultiMesh. These are ArrayMeshes with six reduced levels, matching shadow meshes and one [shared material](../assets/litter/litter.tres). The GLBs are the source meshes for interchange. All listed litter GLBs passed Khronos validation with zero errors or warnings. Use one version of each piece. If loading a GLB directly, assign the shared material.

**Model IDs** — Register the litter meshes under distinct keys such as `litter_barrel_03`. The vendor catalog already uses `barrel_03` and `Barrel_01`. Keep the source paths and old save IDs intact.

**Atlas** — Keep [color](../assets/litter/litter_color.png), [normal](../assets/litter/litter_normal.png) and [ORM](../assets/litter/litter_orm.png) beside the GLBs. The three 2048² maps share four columns and eight rows, filled left to right from the top. Each 512 × 256 slot has six pixels of edge padding on every side. ORM packs occlusion in red, roughness in green and metalness in blue. All litter pieces use one mesh, one surface, metres, Y up and a ground pivot. These are scoopable visuals. They have no static colliders.

**Material check** — The field's `JunkLooks.piece_material` reads the individual texture slots of StandardMaterial3D. The shared material points all three slots at the same ORM texture. A direct ORMMaterial3D lost all three channels when the game wrapped it. With the revised material, the normal, color and packed maps passed through on both distance bands at all four quality settings.

| Asset | Path | Triangles | Textures | Render | Known issues | Status |
|---|---|---:|---|---|---|---|
| Crushed can · citrus | [can_01.glb](../assets/litter/can_01.glb) · [Mesh](../assets/litter/can_01.res) | 796 | 2K · slot 1 | [Game](bakeoff/codex/production/can_01_game.png) · [Detail](bakeoff/codex/production/can_01_detail.png) | Small at distance | APPROVED |
| Crushed can · compressed green | [can_02.glb](../assets/litter/can_02.glb) · [Mesh](../assets/litter/can_02.res) | 796 | 2K · slot 2 | [Game](bakeoff/codex/production/can_02_game.png) · [Detail](bakeoff/codex/production/can_02_detail.png) | Small at distance | APPROVED |
| Crushed can · fallen blue | [can_03.glb](../assets/litter/can_03.glb) · [Mesh](../assets/litter/can_03.res) | 796 | 2K · slot 3 | [Game](bakeoff/codex/production/can_03_game.png) · [Detail](bakeoff/codex/production/can_03_detail.png) | Small at distance | APPROVED |
| Plastic bottle · blue cap | [bottle_01.glb](../assets/litter/bottle_01.glb) · [Mesh](../assets/litter/bottle_01.res) | 796 | 2K · slot 4 | [Game](bakeoff/codex/production/bottle_01_game.png) · [Detail](bakeoff/codex/production/bottle_01_detail.png) | See side pose below | APPROVED |
| Plastic bottle · folded neck | [bottle_02.glb](../assets/litter/bottle_02.glb) · [Mesh](../assets/litter/bottle_02.res) | 796 | 2K · slot 5 | [Game](bakeoff/codex/production/bottle_02_game.png) · [Detail](bakeoff/codex/production/bottle_02_detail.png) · [Scale](bakeoff/codex/production/scale_5.png) | See side pose below | APPROVED |
| Plastic bottle · amber cap | [bottle_03.glb](../assets/litter/bottle_03.glb) · [Mesh](../assets/litter/bottle_03.res) | 796 | 2K · slot 6 | [Game](bakeoff/codex/production/bottle_03_game.png) · [Detail](bakeoff/codex/production/bottle_03_detail.png) | Small at distance | APPROVED |
| Torn bag · can | [bag_01.glb](../assets/litter/bag_01.glb) · [Mesh](../assets/litter/bag_01.res) | 783 | 2K · slot 7 | [Game](bakeoff/codex/production/bag_01_game.png) · [Detail](bakeoff/codex/production/bag_01_detail.png) | Check tear from behind | APPROVED |
| Torn bag · bottle | [bag_02.glb](../assets/litter/bag_02.glb) · [Mesh](../assets/litter/bag_02.res) | 773 | 2K · slot 8 | [Game](bakeoff/codex/production/bag_02_game.png) · [Detail](bakeoff/codex/production/bag_02_detail.png) | Check tear from behind | APPROVED |
| Torn bag · cup | [bag_03.glb](../assets/litter/bag_03.glb) · [Mesh](../assets/litter/bag_03.res) | 783 | 2K · slot 9 | [Game](bakeoff/codex/production/bag_03_game.png) · [Detail](bakeoff/codex/production/bag_03_detail.png) | Check tear from behind | APPROVED |
| Cracked tyre · split sidewall | [tyre_01.glb](../assets/litter/tyre_01.glb) · [Mesh](../assets/litter/tyre_01.res) | 788 | 2K · slot 10 | [Game](bakeoff/codex/production/tyre_01_game.png) · [Detail](bakeoff/codex/production/tyre_01_detail.png) · [Scale](bakeoff/codex/production/scale_10.png) | Check tilt on steep slopes | APPROVED |

## Litter · slots 11 onward

Each Game view uses the Verdance camera at 7.25 m, −0.27 rad and 62° vertical FOV, with the High near mesh and field material on a test plane. Detail views show the source mesh with the shared material. I also inspected the Low near mesh, the reverse side and a Low far view at 30 m. The staging floor uses the project’s existing Worn Asphalt from Poly Haven (CC0). It is absent from the models.

| Asset | Path | Triangles | Textures | Render | Known issues | Status |
|---|---|---:|---|---|---|---|
| Cracked tyre · peeled tread | [tyre_02.glb](../assets/litter/tyre_02.glb) · [Mesh](../assets/litter/tyre_02.res) | 796 | 2K · slot 11 | [Game](bakeoff/codex/production/tyre_02_game.jpg) · [Detail](bakeoff/codex/production/tyre_02_detail.jpg) | Wire ends are only on the full mesh | APPROVED |
| Cracked tyre · ruptured casing | [tyre_03.glb](../assets/litter/tyre_03.glb) · [Mesh](../assets/litter/tyre_03.res) | 794 | 2K · slot 12 | [Game](bakeoff/codex/production/tyre_03_game.jpg) · [Detail](bakeoff/codex/production/tyre_03_detail.jpg) | Exposed cords stay embedded through the reductions. Turn the split toward the player for close views. | APPROVED |
| Rusted barrel · dented teal | [barrel_01.glb](../assets/litter/barrel_01.glb) · [Mesh](../assets/litter/barrel_01.res) | 800 | 2K · slot 13 | [Game](bakeoff/codex/production/barrel_01_game.jpg) · [Detail](bakeoff/codex/production/barrel_01_detail.jpg) | Lid plugs flatten in the far band | APPROVED |
| Rusted barrel · ruptured red | [barrel_02.glb](../assets/litter/barrel_02.glb) · [Mesh](../assets/litter/barrel_02.res) | 800 | 2K · slot 14 | [Game](bakeoff/codex/production/barrel_02_game.jpg) · [Detail](bakeoff/codex/production/barrel_02_detail.jpg) | Model rests on its side. Avoid extra tilt | APPROVED |
| Rusted barrel · oil-stained ochre | [barrel_03.glb](../assets/litter/barrel_03.glb) · [Mesh](../assets/litter/barrel_03.res) | 800 | 2K · slot 15 | [Game](bakeoff/codex/production/barrel_03_game.jpg) · [Detail](bakeoff/codex/production/barrel_03_detail.jpg) · [Scale](bakeoff/codex/production/scale_15.jpg) · [Group](bakeoff/codex/production/scale_15_detail.jpg) | Use a distinct key. The vendor catalog already has barrel_03 | APPROVED |
| Wet cardboard · collapsed parcel | [cardboard_01.glb](../assets/litter/cardboard_01.glb) · [Mesh](../assets/litter/cardboard_01.res) | 736 | 2K · slot 16 | [Game](bakeoff/codex/production/cardboard_01_game.jpg) · [Detail](bakeoff/codex/production/cardboard_01_detail.jpg) | Loose tape is visible only up close | APPROVED |
| Wet cardboard · soaked layers | [cardboard_02.glb](../assets/litter/cardboard_02.glb) · [Mesh](../assets/litter/cardboard_02.res) | 728 | 2K · slot 17 | [Game](bakeoff/codex/production/cardboard_02_game.jpg) · [Detail](bakeoff/codex/production/cardboard_02_detail.jpg) | Layers stay in contact through all six reductions. Preserve pavement height for the thin edges. | APPROVED |
| Wet cardboard · open carton | [cardboard_03.glb](../assets/litter/cardboard_03.glb) · [Mesh](../assets/litter/cardboard_03.res) | 740 | 2K · slot 18 | [Game](bakeoff/codex/production/cardboard_03_game.jpg) · [Detail](bakeoff/codex/production/cardboard_03_detail.jpg) | Water damage starts at the foot of the carton. Keep its torn flaps upright on the street. | APPROVED |
| Broken glass · green longneck | [glass_01.glb](../assets/litter/glass_01.glb) · [Mesh](../assets/litter/glass_01.res) | 796 | 2K · slot 19 | [Game](bakeoff/codex/production/glass_01_game.jpg) · [Detail](bakeoff/codex/production/glass_01_detail.jpg) | Opaque glass. Three splinters lean on the bottle. Seat the pivot 12 mm above the road mesh | APPROVED |
| Broken glass · wired pane | [glass_02.glb](../assets/litter/glass_02.glb) · [Mesh](../assets/litter/glass_02.res) | 680 | 2K · slot 20 | [Game](bakeoff/codex/production/glass_02_game.jpg) · [Detail](bakeoff/codex/production/glass_02_detail.jpg) · [Scale](bakeoff/codex/production/scale_20.jpg) · [Group](bakeoff/codex/production/scale_20_detail.jpg) | Opaque wired glass. Diffused pane glare and supported all three sloping shards at each detail level. | APPROVED |
| Broken glass · amber preserve jar | [glass_03.glb](../assets/litter/glass_03.glb) · [Mesh](../assets/litter/glass_03.res) | 792 | 2K · slot 21 | [Game](bakeoff/codex/production/glass_03_game.jpg) · [Detail](bakeoff/codex/production/glass_03_detail.jpg) | Opaque amber. [Low](bakeoff/codex/production/glass_03_lowdetail.jpg) retains all three chips and the rolled cap edge. [Far](bakeoff/codex/production/glass_03_fardetail.jpg) keeps a [shard against the lid](bakeoff/codex/production/glass_03_bands.jpg) on every preset. Smaller chips are hard to pick out at night. | APPROVED |
| Food container · sprung clamshell | [food_01.glb](../assets/litter/food_01.glb) · [Mesh](../assets/litter/food_01.res) | 784 | 2K · slot 22 | [Game](bakeoff/codex/production/food_01_game.jpg) · [Detail](bakeoff/codex/production/food_01_detail.jpg) | Darkened the unbleached fibre to keep the pressed ribs readable in sun. The [rounded rim](bakeoff/codex/production/food_01_range.jpg) keeps its width on Low. The raised foot keeps the interior clear of paved streets in the tested poses. | APPROVED |
| Food container · peeled foil tray | [food_02.glb](../assets/litter/food_02.glb) · [Mesh](../assets/litter/food_02.res) | 784 | 2K · slot 23 | [Game](bakeoff/codex/production/food_02_game.jpg) · [Detail](bakeoff/codex/production/food_02_detail.jpg) | The [torn seal](bakeoff/codex/production/food_02_range.jpg) keeps its split at every distance. The pressed base keeps the foil floor visible on pavement. | APPROVED |
| Food container · opened tomato tin | [food_03.glb](../assets/litter/food_03.glb) · [Mesh](../assets/litter/food_03.res) | 780 | 2K · slot 24 | [Game](bakeoff/codex/production/food_03_game.jpg) · [Detail](bakeoff/codex/production/food_03_detail.jpg) | A folded hinge joins the lid to the rim at all seven levels. The [pull tab and rivet](bakeoff/codex/production/food_03_bands.jpg) stay attached down to 120 triangles. Low far omits them. | APPROVED |
| Scrap metal · torn roofing | [scrap_01.glb](../assets/litter/scrap_01.glb) · [Mesh](../assets/litter/scrap_01.res) | 784 | 2K · slot 25 | [Game](bakeoff/codex/production/scrap_01_game.jpg) · [Detail](bakeoff/codex/production/scrap_01_detail.jpg) · [Scale](bakeoff/codex/production/scale_25.jpg) · [Group](bakeoff/codex/production/scale_25_detail.jpg) | [Low near](bakeoff/codex/production/scrap_01_lowdetail.jpg) keeps the two rusty bolt heads. [Far](bakeoff/codex/production/scrap_01_fardetail.jpg) keeps both torn tips. One hides the nearest trough head-on. | APPROVED |
| Scrap metal · broken exhaust | [scrap_02.glb](../assets/litter/scrap_02.glb) · [Mesh](../assets/litter/scrap_02.res) | 796 | 2K · slot 26 | [Game](bakeoff/codex/production/scrap_02_game.jpg) · [Detail](bakeoff/codex/production/scrap_02_detail.jpg) | [Low near](bakeoff/codex/production/scrap_02_lowdetail.jpg) retains the crimped shield. [Far](bakeoff/codex/production/scrap_02_fardetail.jpg) drops the flange studs. Both pipes stay attached [on every preset](bakeoff/codex/production/scrap_02_bands.jpg). | APPROVED |
| Scrap metal · bound copper cable | [scrap_03.glb](../assets/litter/scrap_03.glb) · [Mesh](../assets/litter/scrap_03.res) | 796 | 2K · slot 27 | [Game](bakeoff/codex/production/scrap_03_game.jpg) · [Detail](bakeoff/codex/production/scrap_03_detail.jpg) | [Low near](bakeoff/codex/production/scrap_03_lowdetail.jpg) shows the full bundle. [Low far](bakeoff/codex/production/scrap_03_fardetail.jpg) keeps both cut ends and the [middle copper band](bakeoff/codex/production/scrap_03_bands.jpg). | APPROVED |

## Large junk

**36 · Hatchback at the cell edge** — [Verdance](bakeoff/codex/production/hatch53_game.jpg) · [Glass and rear corners](bakeoff/codex/production/hatch53_detail.jpg) · [Pile and loose pieces](bakeoff/codex/production/hatch53_switch.jpg) · [Editable mesh](bakeoff/codex/checkpoint/field/README.md)

The hatch of [hatch.res](../assets/junk/hatch/hatch.res) has an 88 mm lip, a real undercut and recessed rear glass. One tail lamp survives on the less damaged corner. The rear bumper gives up some hidden curvature to keep the lid open at 80 triangles. The glass remains opaque at this distance. The wheels, hood, supports, 2K maps, collider, GLB and ten higher levels stay unchanged.

I inspected front, side and rear views in Verdance on Low at 62° with the 7.25 m camera arm. The two columns show 316 triangles at left and 80 at right. All 32 checks at the approach and departure distances selected the expected meshes. Across 96 upright and tipped placements on road and terrain at three scales and four presets, the lowest point stayed fixed at the switch.

**35 · Computer case at the cell edge** — [Verdance](bakeoff/codex/production/tower53_game.jpg) · [Drive and backplane](bakeoff/codex/production/tower53_detail.jpg) · [Pile and loose pieces](bakeoff/codex/production/tower53_switch.jpg) · [Editable mesh](bakeoff/codex/checkpoint/field/README.md)

The 80-triangle version of [tower.res](../assets/junk/tower/tower.res) restores the power supply, drive cage and a projecting expansion card behind the peeled side panel. I used the existing side-facing charts and two extra triangles. The power cord keeps its plug end and low bend but loses one intermediate bend. The thin card and tray taper into their mounts. The 2K maps, GLB, collision and all ten higher levels stay unchanged.

I inspected the two open case looks in Verdance on Low at 62° with the 7.25 m camera arm. The two columns show 320 triangles at left and 80 at right. All 64 checks at the approach and departure distances selected the expected meshes. Across 192 upright and tipped placements on road and terrain at three scales and four presets, the lowest point stayed fixed at the switch.

**34 · CRT monitor at the cell edge** — [Verdance](bakeoff/codex/production/crt53_game.jpg) · [Glass and circuit board](bakeoff/codex/production/crt53_detail.jpg) · [Pile and loose pieces](bakeoff/codex/production/crt53_switch.jpg) · [Editable mesh](bakeoff/codex/checkpoint/field/README.md)

The cut-away side in [crt.res](../assets/junk/crt/crt.res) exposes a green board and bent copper lead. I kept the punctured display, outer bezel, back and feet in place. Combining the hidden join behind the glass freed room for the electronics. The lightest mesh now uses 80 triangles, up from 76. The tiny components are baked at this distance. All nine higher levels, the GLB, collider and 2K maps are unchanged.

I inspected the upright and overturned monitor in Verdance on Low at 62° with the 7.25 m camera arm. The two columns show 320 triangles at left and 80 at right. All 64 checks at the approach and departure distances selected the expected meshes. Across 192 upright and tipped placements on road and terrain at three scales and four presets, the lowest point stayed fixed at the switch.

**33 · Demolition tangle at the cell edge** — [Verdance](bakeoff/codex/production/tangle53_game.jpg) · [Open pipe and rebar](bakeoff/codex/production/tangle53_detail.jpg) · [Pile and loose pieces](bakeoff/codex/production/tangle53_switch.jpg) · [Editable mesh](bakeoff/codex/checkpoint/field/README.md)

The 80 triangles in [tangle.res](../assets/junk/tangle/tangle.res) retain an opening under the bent pipe. Its mouth uses the same dark bore and metal rim as the closer mesh. A hook crosses the corrugated sheet and a second rail rises behind it. The secondary cable has a simpler profile to pay for the open arch. The new metalwork uses the existing 2K maps, bounds, supports and collision. The GLB and all ten closer levels are unchanged.

I inspected the two scrap looks from the front and rear in Verdance on Low at 62° with the 7.25 m camera arm. The two columns show 320 triangles at left and 80 at right. All 64 checks at the approach and departure distances selected the expected meshes. Across 192 upright and tipped placements on road and terrain at three scales and four presets, the lowest point stayed fixed at the switch.

**30 · Washer at the cell edge** — [Verdance](bakeoff/codex/production/washer53_game.jpg) · [Door and grille](bakeoff/codex/production/washer53_detail.jpg) · [Pile and loose pieces](bakeoff/codex/production/washer53_switch.jpg) · [Five street pieces at one scale](bakeoff/codex/production/washer53_set.jpg) · [Editable mesh](bakeoff/codex/checkpoint/field/README.md)

The 80-triangle mesh in [washer.res](../assets/junk/washer/washer.res) now has a projecting detergent drawer and a wider hinge casting that seats the open glass door in the case. Both sides of the porthole and the pressed side panels use the same atlas regions as the 320-triangle mesh. The rusted rear grille stays legible. The rear hose and loose lower flap are omitted at this distance. The 2K maps, collision, GLB and ten higher meshes are unchanged.

I inspected all four appliance looks in Verdance on Low at 62° with the 7.25 m camera arm. The two columns show 320 triangles at left and 80 at right. All 128 checks at the approach and departure distances selected the expected meshes. Across 384 upright and tipped placements on road and terrain at three scales and four presets, the lowest point stayed fixed at the switch. In the five-piece sheet the top row shows the closer Low meshes and the lower row shows 80 triangles each at the same scale.

**32 · Dumpster at the cell edge** — [Verdance](bakeoff/codex/production/dumpster53_game.jpg) · [Lid and rails](bakeoff/codex/production/dumpster53_detail.jpg) · [Pile and street](bakeoff/codex/production/dumpster53_switch.jpg) · [Editable mesh](bakeoff/codex/checkpoint/field/README.md)

The 80 triangles of [dumpster.res](../assets/junk/dumpster/dumpster.res) now carry three folded front ribs, a sloping skirt and two separate skids. A continuous fork sleeve sits below the pressed sides, with the dark openings baked at this distance. The split lid, sack and carton keep their offsets. The original GLB, maps, collision and all ten higher levels remain unchanged.

I inspected the front, rear, underside and open lid in Verdance at 62° with a 7.25 m camera arm on Low. The comparisons show 318 triangles at left and 80 at right. The 32 distance checks and 96 placements on road and terrain passed across three scales and all presets. Upright and turned support heights matched at the switch.

**31 · Fridge at the cell edge** — [Verdance](bakeoff/codex/production/fridge53_game.jpg) · [Liner and handles](bakeoff/codex/production/fridge53_detail.jpg) · [Pile and street](bakeoff/codex/production/fridge53_switch.jpg) · [Editable mesh](bakeoff/codex/checkpoint/field/README.md)

The distant mesh in [fridge.res](../assets/junk/fridge/fridge.res) uses 80 triangles, up from 76. The two missing shelves now have a wire rack and a stained plastic tray. Both reach the same heights as the shelves in the 316-triangle version. Tapered door handles keep the chrome faces, and the compressor and condenser use their existing rear charts. The small door baskets, loose seal and drawer still drop out at distance. The GLB, maps, collider, bounds and ten higher levels stay unchanged.

I inspected the four upright and tipped looks in Verdance on Low at 62° with a 7.25 m camera arm. The comparisons put 316 triangles at left and 80 at right. The game selector changed levels at the expected cell distances in all 128 checks. Across 384 placements on roads and terrain, at three scales and all four presets, the support height stayed fixed through each switch.

**28 · Estate car at the cell edge** — [Verdance](bakeoff/codex/production/car53_game.jpg) · [Hood and glass](bakeoff/codex/production/car53_glass.jpg) · [Loose pieces](bakeoff/codex/production/car53_switch.jpg) · [Editable mesh](bakeoff/codex/checkpoint/field/README.md)

The 80-triangle mesh in [car.res](../assets/junk/car/car.res) keeps a bent hood, exposed engine, cracked windscreen with a missing corner and an opening through the cabin. The wheel profiles and ground contacts stay in place. The two rear hubs give four triangles to the window frames. The seat backs are baked on this level and the thin centre pillar drops out. All ten other levels, the full GLB, collider and original 2K maps are unchanged.

I inspected standing and tipped models in Verdance at 62° and a 7.25 m camera arm on Low. Comparisons show 320 triangles at left and 80 at right. I staged the same pieces at the same coordinates and applied the game's selector to each side of the cell thresholds. All four car looks passed 384 ground checks across both host rotations, both distances, three scales, terrain and road, and all four presets. No measured lift at the switch.

**29 · Trolley at the cell edge** — [Verdance](bakeoff/codex/production/cart53_game.jpg) · [Pile comparison](bakeoff/codex/production/cart53_kerb.jpg) · [Editable mesh](bakeoff/codex/checkpoint/field/README.md)

The last 80 triangles in [cart.res](../assets/junk/cart/cart.res) have a wider middle basket rail, braced supports and four recut casters. The orange seat, worn red corners, 2K maps, full model, collision and ten preceding levels stay in place. With the same tipped rotation on all seven field meshes, the difference between their lowest points fell from 36 to 15 mm before the game fits the mesh to its host.

I staged the two trolley looks at the Verdance crossing using the Low chase camera at 62° and 7.25 m. In the comparison, 320 triangles are on the left and 80 on the right, at about 7 and 12 m from the camera. Fine wires still disappear at 80. The distance test uses each cell centre. Piles switch at 14 m in and 20 m out. Loose pieces switch at 26 m in and 32 m out. I checked both sides of each threshold and all 192 ground placements across four presets, two looks, standing and side rotations, three sizes, two surfaces and both distance bands. Neither look lifted off the ground.

The lead approved slots 31–35 in [the third review](https://github.com/LukeBesel/Greenfall/commit/c57056c37). Street and pile placement is a separate step.

**Engine handoff** — Use the Mesh link for batched street and pile pieces. Each Godot 4.7.2 ArrayMesh has one surface, a welded shadow mesh and custom distance levels. The last seven counts are High, Medium and Low near, then Ultra, High, Medium and Low far. The three counts before those are for High, Medium and Low landmarks. High and Ultra share the near mesh. GLBs include the full model and one simple convex collision hull, counted separately below. They import as one visual mesh and a static collider. Use the collider for standalone solid props only. Each model has a Y-up ground pivot in metres, and one 2048² color, normal and packed ORM set shared across all its levels. Use distinct asset keys to avoid replacing old save IDs.

**Review views** — Game uses the actual High field mesh and material, 7.25 m camera distance, −0.27 rad pitch and 62° vertical field of view on the existing Poly Haven Worn Asphalt test surface (CC0). Detail and Back are close views of the full mesh. I checked the distance levels, including the Low far mesh at 30 m. Art and textures are original procedural work for Greenfall. The staging surface is excluded from the models.

**Blender comparison, slots 28–30** — The studio view uses the full GLBs from `f69600803` in Blender 5.3.1 Cycles. Raking light picks out the two fixings on the torn bumper and the bent steel below the open door.

**Verdance crossing, slots 28–30** — I staged the revised car, trolley and washer next to Lumi in two fresh Low sessions on the `23c930055` runtime with a 60 m far plane. The day and night views show all three at 320 triangles with the player camera at 7.25 m. The dark door seal separates the washer glass from the drum. Two rear views show the hose in [daylight](bakeoff/codex/production/road30_rear_day.jpg) and [after dark](bakeoff/codex/production/road30_rear_night.jpg). Worn red corner guards mark the edges of the trolley basket. You can see the front seat backs through the broken windows. Compare [High field](bakeoff/codex/production/road30_high.jpg), [High landmark by day](bakeoff/codex/production/road30_landmark.jpg) and [High landmark at night](bakeoff/codex/production/road30_landmark_night.jpg) in the same lighting. The closer view uses the High landmark meshes with a narrower field of view. Use a separate model key for each large prop. `SphereJunkView` enables near shadows at group creation for volume ≥ 1.2. With small-litter settings the wheels lose their shadows and appear to float. Shadows are faint at night even with the large-prop settings. These are placement tests. The lead controls spawns.

**Field meshes, slots 28–30** — [Low](bakeoff/codex/production/frame30_low.jpg) · [Low detail](bakeoff/codex/production/frame30_low_detail.jpg) · [Low back](bakeoff/codex/production/frame30_low_back.jpg) · [Medium](bakeoff/codex/production/frame30_medium.jpg) · [High](bakeoff/codex/production/frame30_high.jpg) · [High detail](bakeoff/codex/production/frame30_high_detail.jpg) · [High back](bakeoff/codex/production/frame30_high_back.jpg)

The [folded hood](bakeoff/codex/production/forward30.jpg) on High uses the same panels as the full car. The coolant hose rises over the recessed engine bay behind the upper radiator support. On Medium and Low the engine details are baked into the existing maps. The other eight meshes retain their geometry. I inspected all eleven levels from the front and rear in Forward+ and measured ground contact again.

The revised Low models use 320 triangles each. The car keeps its broken side windows open and two tapered front seat backs behind the windscreen. [Medium](bakeoff/codex/production/car_med.jpg) also keeps the dashboard and door frame. The trolley has separate steel forks and rubber tyres on [Low](bakeoff/codex/production/cart_low.jpg), [Medium](bakeoff/codex/production/cart_med.jpg) and [High](bakeoff/codex/production/cart_game.jpg). The hubs have a ring of grease around each axle. All four tyres touch the road. The Low wheels still look angular up close. The washer keeps its recessed drum mouth, handle and six pressed ribs. Its [drain hose](bakeoff/codex/production/washer_hose.jpg) bends around the rear service hatch. The top row shows native crops from 7.25 m. The row below shows the same meshes up close, from Low to Medium, High and the full model. The ribs follow the curve on all three field meshes. The revised field meshes passed another 8,400-piece test across four settings. For the reduced car I baked the worn trim, door catches, broken windscreen and exposed brake from the full car into shared space on its 2K sheet. The far rear wheels retain the vent pattern. The underside and cabin materials use the same atlas across all eleven levels.

**Distant wreck** — [Before and after](bakeoff/codex/production/range30.png)

I baked the hood crease and shadow under the lifted steel into 42 faces on the four distant meshes. Only the existing colour, normal and packed material maps changed. I checked the result from both sides, then compared all four quality levels in Forward+ at native resolution. The opening is still visible at 44 m. At 26 m the painted edge is broader than the steel lip on the near mesh.

**Moving camera** — [Near](bakeoff/codex/production/motion30_close.png) · [Distance change](bakeoff/codex/production/motion30_switch.png)

I moved the camera sideways through 17 quarter-pixel steps per view and inspected native crops at the 1080p projection. The near sheet shows Low above High, with the trolley and washer at 7.25 m and the car at 14 m. The second sheet pairs the near and far models at 26 m on Low and 32 m on High. These are distances to the model centre. The game measures distance to the hex centre. I checked the trolley at [16 angles](bakeoff/codex/production/trolley26.png) on Low, upright and tipped. The top half shows 320 triangles and the lower half shows 80, both at 26 m. Joining the front posts to the rim made room for the missing side rail while keeping the braces and wheel supports. Some thin bars still disappear edge-on. The opening above the car door stays visible at 26 m and 32 m. The previous 80-triangle view filled in the broken windscreen at 26 m. See the revised car above.

**Road contact, slots 28–30** — [Low at 26 m](bakeoff/codex/production/rest30_low_standing_far_range.jpg) · [High at 32 m](bakeoff/codex/production/rest30_high_standing_far_range.jpg) · [Far mesh detail](bakeoff/codex/production/reverse30_low_far_front_detail.jpg) · [Reverse](bakeoff/codex/production/reverse30_low_far_back_detail.jpg)

I measured the lowest drawn vertices after the field transform and shader sink. The previous models floated in 55 of 288 checks, up to 305 mm on a tipped car. The revised meshes touched the surface in all 288 checks across two poses, two surfaces, three scales, four settings and both distance bands. The largest near-to-far change in contact depth was 10.6 mm.

**Tipped car** — [Full model at game distance](bakeoff/codex/production/rest30_full_rest_near.jpg) · [Chassis detail](bakeoff/codex/production/rest30_full_rest_near_detail.jpg) · [Low at 26 m](bakeoff/codex/production/rest30_low_rest_far_range.jpg)

The full car has stamped floor panels, holes along both frame rails, a ribbed tank and a heat shield behind the exhaust. I baked the underside, seat cushions and steering wheel from the full car into the field materials. Three separate tyres and the exposed brake keep the floor visible on the [tipped car](bakeoff/codex/production/underbody.png). The top group is Low at 26 m and the bottom is Medium at 32 m. Each group shows the near mesh, previous far mesh and revised far mesh in that order. Across 16 tipped views, the average brightness change per pixel at the switch fell 7% on Low and 5% on Medium. Total triangles and texture sizes are unchanged.

**Landmarks on their sides** — [Low](bakeoff/codex/production/land30_low_side.jpg) · [Medium](bakeoff/codex/production/land30_medium_side.jpg) · [High](bakeoff/codex/production/land30_high_side.jpg) · [Ultra](bakeoff/codex/production/rest30_full_rest_near.jpg)

The field tilt would bury the full car’s mirror by 333 mm before shader displacement. For optional tipped landmarks on level pavement, use the rotation below before yaw. Set the height to the pavement plus the lift times scale. I checked the selected index lists in Godot at scale 1. All 24 upright and tipped placements sit within 5 mm of the road. These are suggested placements for the lead.

| Landmark | Local rotation (x, y, z, w) | Lift (m) |
|---|---|---:|
| Estate car · Low | (-0.724219, 0, 0.004116, 0.689558) | 0.897515 |
| Estate car · Medium through Ultra | (-0.592098, 0, -0.001059, 0.805865) | 0.795548 |
| Trolley · all | (0.544586, 0, -0.437928, 0.715294) | 0.509173 |
| Washer · all | (0, 0, 0.707107, 0.707107) | 0.305000 |

**Optional field poses** — [Low](bakeoff/codex/production/rest30_low_rest_near.jpg) · [High](bakeoff/codex/production/rest30_high_rest_near.jpg) · [Low underside](bakeoff/codex/production/rest30_low_rest_near_detail.jpg) · [High underside](bakeoff/codex/production/rest30_high_rest_near_detail.jpg)

The standard quarter turn puts weight on the open doors. For a fall onto the opposite flank, apply the normalized local quaternion before yaw. Set height to surface plus lift × scale. Leave the 12 mm shader sink in place and skip the usual per-piece lift and street adjustment. I staged these poses on flat ground at scale 1. The spread measures how much the lowest point varies across the seven field meshes.

| Piece | Local rotation (x, y, z, w) | Lift (m) | Spread (mm) |
|---|---|---:|---:|
| Car | (-0.768208, 0.0, 0.002069, 0.640198) | 0.946051 | 51.2 |
| Trolley | (0.615876, 0.0, 0.369625, 0.695754) | 0.312333 | 15.0 |
| Washer | (-0.011717, 0.0, 0.706153, 0.707962) | 0.303454 | 3.6 |

**Landmarks, slots 28–30** — [Low](bakeoff/codex/production/lm30_low.jpg) · [Medium](bakeoff/codex/production/lm30_medium.jpg) · [High](bakeoff/codex/production/lm30_high.jpg) · [Ultra](bakeoff/codex/production/lm30_ultra.jpg) · [Medium back](bakeoff/codex/production/lm30_medium_back.jpg) · [High back](bakeoff/codex/production/lm30_high_back.jpg)

The three meshes support all four landmark budgets in `SphereJunkView`. The [6,000](bakeoff/codex/production/land30_medium_detail.jpg) and [11,994](bakeoff/codex/production/land30_high_detail.jpg) triangle cars keep the exhaust pipe, frame rails, stamped floor and ribbed tank. The smaller one uses simpler edges behind the lamps and grille. I checked both ends of the car and its underside. Ultra uses the full mesh. I reused the wheel, door, wing and broken glass sections of the car’s 2K sheet on the [Low landmark](bakeoff/codex/production/lm30_low_detail.jpg). The [other side](bakeoff/codex/production/lm30_low_back.jpg) keeps the fuel cap and both door handles. On [Medium](bakeoff/codex/production/lm30_medium_detail.jpg) the wheel holes and exposed brake read at 7.25 m. The [Low underside](bakeoff/codex/production/land30_low_detail.jpg) now has the stamped floor, frame rails, tank, exhaust and suspension arms. It uses 2,986 triangles. The car shares 30,010 vertices across all eleven levels. Two folded steel channels behind the exposed brake replace the pale blocks. They have stamped slots, worn edges and an oxidised interior. See the [full underside](bakeoff/codex/production/rest30_full_rest_near_detail.jpg) and the [simpler flanges at street distance](bakeoff/codex/production/car_game.jpg). I fitted their 38 texture patches into unused space on the same three maps and checked both poses again. The [bent rubber corner](bakeoff/codex/production/car_return.jpg) on the front bumper has two mounting cups, compression grooves and a torn lower edge. The [reduced version](bakeoff/codex/production/car_return_low.jpg) uses a single tapered piece. The seven street versions keep only the metal bar.

With 8,400 test pieces across 42 cells, the field and pile code passed 56 buffer checks, 828 sampled transforms and 24 material checks across four presets. In each run 271 pickups shrank, 1,200 were removed and 7,200 remained after rebuilding. The test measures correctness. Frame rate was outside its scope.

| Asset | Path | Full + collision | Reduced triangles | Maps | Render | Known issues | Status |
|---|---|---:|---|---|---|---|---|
| Wrecked estate car | [car.glb](../assets/junk/car/car.glb) · [Mesh](../assets/junk/car/car.res) · [PBR](../assets/junk/car/car.tres) | 14,516 + 40 | 11994 / 6000 / 2986 / 700 / 500 / 320 / 240 / 180 / 120 / 80 | 2K | [Game](bakeoff/codex/production/car_game.jpg) · [Detail](bakeoff/codex/production/car_detail.jpg) · [Back](bakeoff/codex/production/car_back.jpg) | A separate door shows the belt stripe and recessed handle on [High](bakeoff/codex/production/car_high.jpg) and [Low](bakeoff/codex/production/car_lowdetail.jpg). The [far wheels](bakeoff/codex/production/car_fardetail.jpg) keep the rim holes. The [240](bakeoff/codex/production/car_ultra.jpg), [180](bakeoff/codex/production/car_far3.jpg) and [120](bakeoff/codex/production/car_far2.jpg) triangle versions keep an open front side window. At [80 triangles](bakeoff/codex/production/car_fardetail.jpg) the opening narrows. The [distant opening](bakeoff/codex/production/range30.png) is baked into the panels. At 80 triangles each tyre has a five-sided outer face and the brake uses a four-sided backing. The painted rotor still reads as round from the side. | APPROVED |
| Shopping trolley | [cart.glb](../assets/junk/cart/cart.glb) · [Mesh](../assets/junk/cart/cart.res) · [PBR](../assets/junk/cart/cart.tres) | 14,572 + 16 | 12000 / 6000 / 2870 / 700 / 500 / 320 / 240 / 180 / 120 / 80 | 2K | [Game](bakeoff/codex/production/cart_game.jpg) · [Detail](bakeoff/codex/production/cart_detail.jpg) · [Back](bakeoff/codex/production/cart_back.jpg) | Worn red corner guards wrap the basket rim. The stiffeners and orange seat survive [Medium](bakeoff/codex/production/reverse30_medium_far_back_detail.jpg) and [Low on its side](bakeoff/codex/production/rest30_low_rest_far_detail.jpg). The near [Low basket](bakeoff/codex/production/cart_lowdetail.jpg) keeps a second horizontal rail, five uprights per side and three across the front. [Medium](bakeoff/codex/production/cart_far2.jpg) adds two uprights at distance. [High](bakeoff/codex/production/cart_far3.jpg) keeps the front upright and a mid-height rail along all three edges. [Low](bakeoff/codex/production/cart_fardetail.jpg) carries the middle rail across the front and both sides. The upper rails narrow at the handle. | APPROVED |
| Washing machine | [washer.glb](../assets/junk/washer/washer.glb) · [Mesh](../assets/junk/washer/washer.res) · [PBR](../assets/junk/washer/washer.tres) | 14,632 + 28 | 11996 / 5994 / 2838 / 700 / 500 / 320 / 228 / 164 / 120 / 80 | 2K | [Game](bakeoff/codex/production/washer_game.jpg) · [Detail](bakeoff/codex/production/washer_detail.jpg) · [Back](bakeoff/codex/production/washer_back.jpg) · [Scale](bakeoff/codex/production/scale_30.jpg) · [Group](bakeoff/codex/production/scale_30_detail.jpg) | Allow 1.08 m for the open door. [Low](bakeoff/codex/production/washer_lowdetail.jpg) and [Medium](bakeoff/codex/production/washer_med.jpg) keep a 20-sided drum opening and 16-sided door. Both [80](bakeoff/codex/production/washer_fardetail.jpg) and [120](bakeoff/codex/production/washer_far2.jpg) keep a recessed drum and ten-sided door. A dark rubber seal and a chalky deposit separate the glass from the outer ring at all seven field levels. The drawer flattens at 80. | APPROVED |
| Defrosted fridge | [fridge.glb](../assets/junk/fridge/fridge.glb) · [Mesh](../assets/junk/fridge/fridge.res) · [PBR](../assets/junk/fridge/fridge.tres) | 14,454 + 42 | 11990 / 5998 / 2550 / 700 / 500 / 316 / 240 / 172 / 112 / 80 | 2K | [Game](bakeoff/codex/production/fridge_game.jpg) · [Detail](bakeoff/codex/production/fridge_detail.jpg) · [Back](bakeoff/codex/production/fridge_back.jpg) | Allow 1.40 m for the open door. [Inside](bakeoff/codex/production/fridge_inside.jpg) shows the wire shelf and slipping seal. [Low](bakeoff/codex/production/fridge_inside_low.jpg) keeps the door and loose seal. At [30 m](bakeoff/codex/production/fridge_far.jpg) the pulls and open cavity remain but the shelves drop out. | APPROVED |
| Dented front-loader dumpster | [dumpster.glb](../assets/junk/dumpster/dumpster.glb) · [Mesh](../assets/junk/dumpster/dumpster.res) · [PBR](../assets/junk/dumpster/dumpster.tres) | 14,250 + 44 | 12000 / 6000 / 2960 / 696 / 500 / 318 / 240 / 178 / 120 / 80 | 2K | [Game](bakeoff/codex/production/dumpster_game.jpg) · [Detail](bakeoff/codex/production/dumpster_detail.jpg) · [Back](bakeoff/codex/production/dumpster_back.jpg) | Leave the fork pockets clear on both sides. The skids, buckled rib, cardboard and propped lid still read on [Low](bakeoff/codex/production/dumpster_low.jpg). The [80-triangle version](bakeoff/codex/production/dumpster_far.jpg) folds the runners into the body. | APPROVED |
| Tangled demolition metal | [tangle.glb](../assets/junk/tangle/tangle.glb) · [Mesh](../assets/junk/tangle/tangle.res) · [PBR](../assets/junk/tangle/tangle.tres) | 14,616 + 46 | 11996 / 5992 / 2984 / 700 / 500 / 320 / 240 / 180 / 120 / 80 | 2K | [Game](bakeoff/codex/production/tangle_game.jpg) · [Detail](bakeoff/codex/production/tangle_detail.jpg) · [Back](bakeoff/codex/production/tangle_back.jpg) | Place upright on paving. The folded rim overlaps slightly inside the crushed pile. On [Low](bakeoff/codex/production/tangle_low.jpg) one rebar strand holds the sheet. At [30 m](bakeoff/codex/production/tangle_far.jpg) the rods disappear and the zinc folds, rusty pipe and blue rail carry the silhouette. | APPROVED |
| Punctured CRT monitor | [crt.glb](../assets/junk/crt/crt.glb) · [Mesh](../assets/junk/crt/crt.res) · [PBR](../assets/junk/crt/crt.tres) | 10,008 + 44 | 6000 / 2922 / 700 / 500 / 320 / 236 / 176 / 108 / 80 | 2K | [Game](bakeoff/codex/production/crt_game.jpg) · [Detail](bakeoff/codex/production/crt_detail.jpg) · [Back](bakeoff/codex/production/crt_back.jpg) | Set on its broken swivel foot. [Low](bakeoff/codex/production/crt_low.jpg) keeps the opening and branching cracks. The [76-triangle model](bakeoff/codex/production/crt_far.jpg) shades the hole into the glass and drops the wiring. | APPROVED |
| Open computer case | [tower.glb](../assets/junk/tower/tower.glb) · [Mesh](../assets/junk/tower/tower.res) · [PBR](../assets/junk/tower/tower.tres) | 13,198 + 38 | 11990 / 5990 / 2604 / 700 / 500 / 320 / 240 / 180 / 120 / 80 | 2K | [Game](bakeoff/codex/production/tower_game.jpg) · [Detail](bakeoff/codex/production/tower_detail.jpg) · [Back](bakeoff/codex/production/tower_back.jpg) · [Scale](bakeoff/codex/production/scale_35.jpg) · [Group](bakeoff/codex/production/scale_35_detail.jpg) | The peeled panel, loose lead and extended disc tray remain distinct on [Low](bakeoff/codex/production/tower_lowdetail.jpg). Face the open side toward the path where possible. From [30 m](bakeoff/codex/production/tower_far.jpg) it reads as a small tower. | APPROVED |
| Rear-ended hatchback | [hatch.glb](../assets/junk/hatch/hatch.glb) · [Mesh](../assets/junk/hatch/hatch.res) · [PBR](../assets/junk/hatch/hatch.tres) | 14,758 + 38 | 11988 / 5992 / 2798 / 700 / 500 / 316 / 240 / 180 / 120 / 80 | 2K | [Game](bakeoff/codex/production/hatch_game.jpg) · [Detail](bakeoff/codex/production/hatch_detail.jpg) · [Back](bakeoff/codex/production/hatch_back.jpg) | 3.54 m long, nose at −X. Leave the bent bumper and raised hatch clear. [Low](bakeoff/codex/production/hatch_low.jpg) shades the glass over the open cabin. At [30 m](bakeoff/codex/production/hatch_far.jpg) the wheel arches merge with the body. The collider omits loose fragments and projecting mirrors. | APPROVED |

## Vision TV · slot 37

| Model | Files | Visible + hull | Reduced totals, picture included | Camera | Status |
|---|---|---:|---|---|---|
| Walnut living room set | [GLB](../assets/junk/vision/vision.glb) · [Mesh](../assets/junk/vision/vision.res) · [Cabinet material](../assets/junk/vision/vision.tres) | 11,806 + 28 | 5,910 / 2,842 / 698 / 494 / 318 / 238 / 174 / 118 / 78 | [Off](bakeoff/codex/production/vision_game.jpg) · [On](bakeoff/codex/production/vision_active.jpg) · [Low](bakeoff/codex/production/vision_low.jpg) · [Far](bakeoff/codex/production/vision_far.jpg) | APPROVED |

[Walnut and tuners](bakeoff/codex/production/vision_detail.jpg) · [Service panel](bakeoff/codex/production/vision_back.jpg) · [Calibration](bakeoff/codex/production/vision_plate.jpg) · [Imported GLB](bakeoff/codex/production/vision_glb.jpg) · [One active set, one dark](bakeoff/codex/production/vision_twin.jpg)

`VisionTV` is 0.721 m across, 0.509 m deep and 0.917 m tall with aerial. The ground origin is between the feet. The front faces +Z. The 16-point hull stops at the case so the wire aerial cannot catch Lumi. The cabinet uses [colour](../assets/junk/vision/vision_color.png), [normal](../assets/junk/vision/vision_normal.png) and [ORM](../assets/junk/vision/vision_orm.png) maps at 2048². The intact glass has its own [phosphor](../assets/junk/vision/vision_tube_color.png), [optical normal](../assets/junk/vision/vision_tube_normal.png) and [ORM](../assets/junk/vision/vision_tube_orm.png) at 512 × 384. These maps give the powered-off tube a curved reflection while the projected picture stays flat.

**For the lead** — Keep both surfaces. Use a separate `MeshInstance3D` for a set that can play visions. Surface 0 is the cabinet. Surface 1 is `Picture`, a 464 × 348 mm quad with UV0 running from (0, 0) at the upper left to (1, 1) at the lower right. Duplicate its material and use `set_surface_override_material(1, copy)` on that instance. Assign the same 4∶3 texture to albedo and emission. Use `EMISSION_OP_MULTIPLY` so the picture keeps its blacks. Clear the override to turn it off. The side-by-side test shares the cabinet and mesh and only the right set gets the override. The test card exists only in the review images. The lead supplies playback and story content.

Godot 4.7.2 verified the UV corners and all ten levels including shadows. I inspected the 7.25 m, 62° vertical FOV, −0.27 rad follow view on worn asphalt, the 30 m proxy and close checks of every level. To select an authored total of at most `n` triangles with the two-surface version of `AssetLib.lite`, request `2 * (n - 2)`. The reducer currently splits the request evenly between surfaces.

## Scrap beetle · slot 38

| Files | Triangles | Follow view | Status |
|---|---:|---|---|
| [Near](../assets/critters/beetle/beetle.glb) · [Far](../assets/critters/beetle/beetle_far.glb) | 5,942 / 1,200 | [Rest](bakeoff/codex/production/beetle_game.jpg) · [Walk](bakeoff/codex/production/beetle_walk.jpg) · [Notice](bakeoff/codex/production/beetle_notice.jpg) · [Far at 7.25 m](bakeoff/codex/production/beetle_proxy.jpg) · [At 30 m](bakeoff/codex/production/beetle_far.jpg) | APPROVED |

[Bonnet and lamps](bakeoff/codex/production/beetle_detail.jpg) · [Warning](bakeoff/codex/production/beetle_signal.jpg) · [Coils](bakeoff/codex/production/beetle_side.jpg) · [Back](bakeoff/codex/production/beetle_back.jpg) · [Hinges](bakeoff/codex/production/beetle_hinge.jpg) · [Far mesh](bakeoff/codex/production/beetle_budget.jpg) · [Side by side](bakeoff/codex/production/beetle_pair.jpg)

The donor bonnet has a faded double stripe on one half and a riveted repair on the other. Both rigs use the same 2048² [colour](../assets/critters/beetle/beetle_color.png), [normal](../assets/critters/beetle/beetle_normal.png) and [ORM](../assets/critters/beetle/beetle_orm.png) maps. The near rig is 1.607 m long and 1.889 m across the feet. +Y is up, +Z faces Lumi and the scene origin sits on the ground. The existing moving clearance box in `scrap_beetles.gd` remains responsible for fit. There is no static body on the rig.

**Mounting** — Keep `_beetle` as the game's motion root. Put the scene under it at local Y = −0.57 m to cancel the ride height already supplied by `_pose`. `Body` carries ten children on both levels. In order, `Leg1` to `Leg3` are left rear, middle and front, then `Leg4` to `Leg6` are right rear, middle and front. `FeelerL` and `FeelerR` pivot at their sockets. `ShellL` and `ShellR` pivot on the centre hinge. I checked opening them around local Z, negative on the left and positive on the right. The game has no shell opening motion yet.

**Lamp control** — Duplicate `Body` surface 1 (`AmberEyes`) per beetle and set it as a surface override. Put the duplicate into `_eyes` so the game's notice flash affects only that beetle. The two feeler tips share `FeelerLights` on their own surface 1. The metal on surface 0 stays shared.

**Footing for the lead** — I drove both imports through the actual `_pose` in Godot 4.7.2. The stock bump pitch can bury the front feet by 162 mm. The pictures use a tested visual correction. At each unadjusted pose, transform these [four points per shoe](bakeoff/codex/production/beetle_contacts.json) from leg-local to the local ground plane. Subtract the lowest signed height along ground up from the visual child only. Start from the base offset on every tick. This preserves the gameplay position, rotation and clearance box. Over 1,714 poses per mesh covering idle, walk, notice, back, bump and recovery, the corrected lowest point stayed within −0.51 to +6.08 mm of a flat surface. Slopes and folded spawn scale still need an integration check. The [pose results](bakeoff/codex/production/beetle_clearance.csv) are in millimetres. The follow camera used 7.25 m, −0.27 rad and 62° vertical FOV at 1920 × 1080.

## Helper bots · slots 39–40

| Unit | GLB | Assembled near¹ | Far | Follow camera | Status |
|---|---|---:|---:|---|---|
| Scoopie | [scoopie.glb](../assets/helpers/scoopie.glb) | 8,824 / 9,374 / 9,472 / 11,632 | 572 wheels · 596 hover | [Verdance](bakeoff/codex/production/crew39_lane.jpg) · [Finishes](bakeoff/codex/production/crew39_looks.jpg) · [Work cycle](bakeoff/codex/production/crew39_work.jpg) · [Closer](bakeoff/codex/production/scoopie39_detail.jpg) | APPROVED |
| Haul Bug | [haulbug.glb](../assets/helpers/haulbug.glb) | 9,466 / 9,936 / 10,354 / 14,710 | 660 per variant | [Load test](bakeoff/codex/production/haul40_load.jpg) · [Closer](bakeoff/codex/production/haul40_detail.jpg) · [After dark](bakeoff/codex/production/crew40_dusk.jpg) · [Shared scale 36–40](bakeoff/codex/production/stage40.jpg) | APPROVED |

¹ Restored, Salvage, Modern, Hover. These are full open-eye assemblies with the existing faces, instanced wheels or pods, arms and lights. They exclude cargo, the ground effect, inactive options and the unused beam. Scoopie stores 8,746 triangles including alternatives and a 12-triangle hull. One unit is one metre, Y up, local forward −Z. The part origins are the live worker sockets. The GLB is a library for the current robot rig. Spawning its scene as a single robot would overlap the alternatives.

**Scoopie shading check** — I corrected the normals and tangents on two small triangles inside the hopper mount. Geometry, UVs and sockets are identical. [Both workers at the crossing](bakeoff/codex/production/crew39_fast.jpg) use the faster import setting. Godot 4.7.2 regenerated the colour and ORM texture paths for S3TC and ETC2.

**Shared crew atlas** — 2,048² [colour](../assets/helpers/crew_color.png), [OpenGL normal](../assets/helpers/crew_normal.png) and [occlusion, roughness, metal](../assets/helpers/crew_orm.png). Greenfall's original workers and live materials, with new geometry and original procedural maps for steel, cast hubs, tread, lacquer, vents and fasteners. Retain the `Forge` material from the file. Keep the usual material-name substitutions for the painted surfaces, glass, rubber, lights and tools. Do not override the entire mesh with one material.

**Assembly** — After loading the original worker parts in `RobotVisual`, overlay the named meshes from this library. Keep the procedural face, blink, expressions and recolouring. Attach `sc_guard` at zero under the moving `_head` using the usual `_wpart` path with shadows off. Keep `sc_body`, `sc_base`, `sc_patch`, `sc_guts`, `sc_tyre`, `sc_antenna` and `sc_beacon` at their current sockets. `sc_boom`, `sc_bucket`, `sc_ram_cyl` and `sc_ram_rod` have separate pivots. `sc_lamps`, `sc_status`, `sc_body_glow`, `sc_hub_glow` and `sc_ring` keep their current material assignments. Use `sc_pod` and `sc_pod_glow` for Hover. Assign the far mesh on each instance, `sc_far_hover` for Hover and `sc_far` otherwise. `sc_carrier-convcolonly` is optional for placement previews. Leave the live bot's collider in charge.

**Checks** — I staged the helpers at the crossing in a fresh Verdance session with the game camera at 7.25 m, 62° vertical field of view and −0.27 rad pitch. The bots flank the unchanged player. I cleared nearby loose litter for the test. The close angles use the same rigs on a separate stage with the project’s CC0 worn asphalt from Poly Haven. The four finishes read from top to bottom in the order above. The range crops show the 24 m view first, then the two drives at 41–42 m empty and loaded, at 3× nearest-neighbour scale. The pictures show the production GLBs loaded temporarily on the existing rigs. The lead still needs to wire them in. The split bearings clear the ram throughout 245 boom angles. I also checked 107 recorded poses on each finish. The pivot rod stays seated. The lit hover units use the same two housing surfaces and separate light as before.

**Distance check for the lead** — [Approach and far models](bakeoff/codex/production/crew39_range.jpg). I also saw a partial Lumi when the first staged view opened at 27.1 m in a paused session. In a separate sweep starting at 7.25 m the body stayed present through the same distance in both directions. Check `LumiLod` first-frame visibility near the 30 m switch with its 3 m margin, particularly on entering Command. No player assets or camera scripts changed.

**Haul Bug** — 10,872 triangles stored including five alternatives and a 12-triangle `hb_carrier-convcolonly`. Uses the same three 2K maps and assembly method. Use `hb_guard` under the moving head. Retain `hb_feeler`, `hb_beacon`, `hb_body`, `hb_base`, `hb_patch`, `hb_guts`, `hb_fork`, `hb_clamp_l`, `hb_clamp_r`, `hb_tyre`, `hb_meter`, `hb_ring`, `hb_status`, `hb_lamps`, `hb_body_glow`, `hb_hub_glow`, `hb_pod` and `hb_pod_glow`. Keep the real bales on `Cargo`. Swap `hb_far_open` and `hb_far_carry` at the empty/loaded transition. For Hover use `hb_far_hover` and `hb_far_hover_carry`. `hb_far` is a fallback for an unmodified loader.

**Eight-bale landing** — I matched the tyres to their axles, raised the deck and changed the clamp pads. In 107 recorded poses per finish the new assembly cleared the tyres, straps and bales with a **63 mm maximum visual drop at the wheels**. Without that limit I still saw tyre contact on 14 loaded poses per wheeled finish. See the following reproduction and pickup notes for the lead. The last frame of the load test uses the limit temporarily and moves Cargo with the body, with the bed height offset at +5 mm. The ground and vehicle shaders are unchanged.

## Crew equipment · slots 41–45

| Job | Body library | Near, assembled¹ | Far | Gameplay | Status |
|---|---|---:|---:|---|---|
| Seedling | [seedling.glb](../assets/helpers/seedling.glb) · 4,092 stored | 10,482 / 11,032 / 11,130 / 13,290 | 572 / 596 | [Verdance](bakeoff/codex/production/seedling41_lane.jpg) · [Detail](bakeoff/codex/production/seedling41_shop.jpg) | APPROVED |
| Drip | [drip.glb](../assets/helpers/drip.glb) · 15,272 stored | 10,532 / 11,002 / 11,208 / 13,556 | 572 / 596 | [Verdance](bakeoff/codex/production/drip42_lane.jpg) · [Detail](bakeoff/codex/production/drip42_shop.jpg) | APPROVED |
| Parts Finder | [finder.glb](../assets/helpers/finder.glb) · 4,286 stored | 10,428 / 10,978 / 11,076 / 13,236 | 572 / 596 | [Verdance](bakeoff/codex/production/finder43_lane.jpg) · [Detail](bakeoff/codex/production/finder43_shop.jpg) | APPROVED |
| Multibot | [multibot.glb](../assets/helpers/multibot.glb) · 4,246 stored | 10,772 / 11,322 / 11,420 / 13,580 | 572 / 596 | [Verdance](bakeoff/codex/production/multibot44_lane.jpg) · [Detail](bakeoff/codex/production/multibot44_shop.jpg) | APPROVED |
| Skimmer | [skimmer.glb](../assets/helpers/skimmer.glb) · 11,820 stored | 8,894 / 9,438 / 8,918 / 9,002 | 632 / 640 | [Verdance](bakeoff/codex/production/skimmer45_lake.jpg) · [Catch](bakeoff/codex/production/skimmer45_catch.jpg) | APPROVED |

¹ Restored, Salvage, Modern, Hover. Same open-eye counting method as Scoopie. All these helpers reuse its 2,048² crew colour, normal and ORM atlas. The game shots are crops at native resolution from a live Verdance session with the proposed meshes temporarily attached to the existing rigs. I checked the regular follow camera at 62° vertical, 7.25 m arm and −0.27 rad pitch. The lead still has to connect the art.

**Assembly for the land crew** — Select just one replacement for `sc_body` at the original body pivot, in metres. Keep Scoopie’s other mechanical parts, ground contact, far meshes, live face, paint overrides and `_job_kit`. Use the GLB’s `Forge` surface directly. Leave off the extra `sc_guard` on the four job variants. Keep the body choice local to the unit so two workers with different jobs can stand together.

**Distance switch** — The live role attachments created with `_mi` and `_rod` can stay visible beyond the worker’s 34 m cutoff. I tested giving those meshes the same visibility end and 3 m margin as `_wpart`. Set that before any shadow-only early exit. This removes 384–1,288 unnecessary triangles per distant unit. Keep the existing face and lamp behaviour.

**Seedling** — `sc_body_seedling` adds a raised seed drum mount, a graduated inspection slot, band latches and a chute collar. The sprout and SEEDS stencil are the game’s. Checked all 107 captured poses on each finish, including the overhead throw. No moving part hit the new fittings. No role socket moves.

**Drip** — Choose `sc_body_drip_restored` (3,854 triangles), `_salvage` (3,878), `_modern` (3,838) or `_hover` (3,702). The four pressure fittings share the tank’s body pivot. Keep the moving level, gauge and spray effect. I checked the [live fill indicators](bakeoff/codex/production/drip42_fill.jpg) at settings of 24%, 57% and 98% on all four versions. The added round pressure dial is a fixed part.

**Hose clearance for the lead** — The original cable and nozzle cross the lift and visor. These are the body-local points I tested in metres. Keep the original tank end, radius and material. Change the other two cable points and apply the last column to all front nozzle pieces and `nozzle_point`. Hover needs no change. These offsets hide part of the hose inside the body. I checked the reroute on screen and in a sweep of 107 captured poses and 318 intermediate poses per wheeled look.

| Finish | Cable control | Cable end | Nozzle translation |
|---|---|---|---|
| Restored | (.30, .60, .10) | (.24, .49, −.41) | (0, −.13, .03) |
| Salvage | (−.30, .50, .10) | (−.24, .49, −.41) | (.07, −.11, −.05) |
| Modern | (.30, .60, .10) | (.24, .49, −.41) | (−.05, −.15, −.07) |

**Parts Finder** — `sc_body_finder` carries the lead screw, twin feeds and heat sinks. The original throw clips the scanner. The support in this file is already 80 mm farther aft. Shift the game’s mast, dish and glowing ring as a unit by adding 0.08 to `top.z` in the Finder branch before computing `sensor`. Leave the body where it is. With this adjustment I found no strikes in the 428 captured poses.

**Multibot** — `sc_body_multibot` adds a braced tool tray, hose couplings, a valve on the green cartridge, jaw inserts and retaining rails. The three tool colours and MULTI stencil remain live. No socket changes. The lift clears the rack in all 107 recorded poses per finish.

**Skimmer** — [Five helpers at the same scale](bakeoff/codex/production/stage45.jpg). The four lake views are native crops from Verdance cell 99802 with the real follow camera. The count above includes visible rig meshes at rest, excluding the ground card. With a wet catch I counted 10,094 / 10,638 / 10,118 / 10,202 triangles. The 11,820 stored triangles include all alternatives and a 12-triangle placement hull.

Keep the procedural Skimmer, its moving catch, corks, net, facial expressions, live glow and paint. After `RobotFarProxy.build`, use `_wpart` with shadows off and identity transforms. Attach one of `sk_restored` (also Modern), `sk_salvage` or `sk_hover` to `_body`, `sk_head` to `_head`, and `sk_lift` and `sk_hoop` to the existing lift and hoop under the `sk` metadata. Keep the imported `Forge` material. `sk_launch-convcolonly` is for placement checks.

**Distance check** — Save the live far mesh’s material from surface 0 before switching to the matching `sk_far_restored`, `sk_far_salvage` or `sk_far_hover`. Override surface 0 with that same vertex-colour material and surface 1 with `_eye_mat`. The bare imported material rendered white at range in Godot 4.7.2. [31.3 m above, 40.7 m below](bakeoff/codex/production/skimmer45_range.jpg) shows the corrected result. Far counts dropped from 1,027 / 1,331 / 1,027 / 1,043 to 632 / 640 / 632 / 640.

**Motion and height for the lead** — The game’s high lift can carry the wet catch through the head. In the temporary test I moved the neck forward by up to 75 mm after the existing bob, using `neck.position.z = NECK_Z - .075 * smoothstep(70.0, 100.0, float(shown[1]))`. The pontoons sit visibly above the lake in the current placement. Water height, gameplay and animation code are unchanged.

## Haul Bug · current game, for the lead

[Empty bed](bakeoff/codex/production/haul_empty.jpg) · [Eighth bale landing](bakeoff/codex/production/haul_laden.jpg)

I staged the existing Restored bots at the Verdance crossing on Low with the 7.25 m camera arm, 62° vertical FOV and −0.27 rad pitch. Look at the space over the rear wheel on the right. At the landing the body drops 89.6 mm below neutral. In bed coordinates the tyre reaches 407 mm, above both the 333 mm deck and the 350 mm underside of the first bale.

**Reproduce** — Use `SphereBales.dress_cargo` with seven bales. Start the eighth lift on tick 88, move at 2.55 m/s from tick 94 and inspect tick 160 at 60 Hz. A load counter alone resets when `Cargo` is absent. In a separate 107-pose check with 7 → 8 → 2 → 6 bales, the tyre cut into a lower bale in 21 samples on each wheeled build.

**For integration** — In a pose test I limited the visual drop at the wheel line to 63 mm, including the tilt contribution at 0.52 m fore/aft and 0.44 m either side. Scaling the body drop and tilt together before positioning `Cargo` cleared the bales in all 107 samples. The current deck still cuts the tyres. The same test with raised wheel wells and the tyres matched to their axles cleared both. This is a measurement for `RobotVisual._animate_worker`. No bot model or gameplay change is included here.

**[Pickup clearance](bakeoff/codex/production/haul_reach.jpg)** — With the current rig, a 46 cm bale lifted from 1.55 m ahead clips the visor on ticks 14–28 at 60 Hz. For a 60 cm bale 170° around the cab, look at the right-hand pair on tick 9. The new path passes outside the cab. These crops use the same Restored model and poses. I changed the transforms in memory for the comparison.

**Animation handoff** — Test `FORK_SEAT = (0, −0.007, −1.385)` in Cargo coordinates. Extend the fork tips 205 mm from their present pivot (Z scale 1.10 → 1.761). In `_reach_bale` use `smoothstep(-1.2, 0.3, from.origin.z)` for `behind`, ±1.10 m for `_reach_side`, and subtract `0.55 * arc * t * behind` on local Z. Keep the existing lift and duration.

I replayed the 13 reach samples offline for 72 headings, distances 1.55 and 2.50 m, bales 1 and 8, Restored and Hover. With the 60 cm test bale aligned to the bot, 475 of 576 approaches had the bale or its strap pass through the visor. The test path cleared the visor on all 576, including the approaches with seven bales already in the bed. On the subsequent lift, the seated strap still meets the current deck. Turning sources, slopes and interpolated frames need a live check.

## Verdance field check · slots 21–27 and full atlas

**Low and High meshes** — [Normal camera](bakeoff/codex/production/batch27_crossing.png) · [Closer view](bakeoff/codex/production/batch27_closer.png)

I staged the seven pickups on the Verdance crossing using the gameplay code from `23c930055` and the revised jar. The sheets show native pixels from two fresh Godot sessions. Each pair keeps the same Low lighting and camera, with the Low meshes on the left (2,130 triangles) and the High meshes on the right (3,292). The regular camera uses 7.25 m and −0.27 rad pitch. The closer view uses 5.9 m and −0.55 rad. Both use 62° vertical field of view and a 60 m far plane.

Both tray floors clear the street. At night the thin end of the coil and the small glass chips blend into the pavement. The larger shard catches more light, especially at 5.9 m. The Blender scale comparison predates the tin and loose glass revisions. The game chooses its own spawns.

All 27 GLBs reference the same three 2048² maps. One of each piece totals 21,089 triangles at full detail. Successive totals are 13,009, 8,471, 6,309, 4,714, 3,150 and 2,122. All 189 index sets meet budget. The 8,400-instance test passed on all four quality settings in Compatibility mode. I checked 56 complete buffer states, 7,452 sampled transforms and 216 sets of loose and pile material bindings. Removing 1,200 instances left the correct 7,200 after streaming. This checks correctness only.

**Forward+** — [Seven pickups on asphalt](bakeoff/codex/production/forward27.jpg). I inspected 16 Vulkan frames on llvmpipe. The upper strips show the regular 7.25 m view and the views just past each preset’s changeover. The lower views use the same 32° inspection lens and 3.55 m distance throughout. Medium and High use the same near geometry. All seven keep their material maps in both bands. Hardware performance remains untested.

**Copper coil** — The 80-triangle mesh now has a hollow core with two bent ends. Three bands use the dark jacket and exposed copper from the same atlas. The middle winding looks solid when magnified. At 120 triangles and above the turns are separate. I checked the new mesh at the actual Low switch and forced it at 7.25 m for the comparison.

**Amber jar** — Reusing the lid and base perimeter freed eight triangles for a shard on Low, Medium and High far. The largest chip now leans on the rolled rim of the loose lid. Its top rises from 6.2 to 16.3 mm in the full mesh. It touches both lid and pavement at all seven levels. I moved the adjacent chip clear and kept the atlas, outer dimensions and triangle counts unchanged. I compared matching day and night views on the street with the original field shading.

**Exhaust** — The 240-triangle mesh now keeps the inlet. The end caps use the original metal texture without stretching the folded rim across the face. At 80 and 120 triangles the dark pipe openings use the existing soot patch. Only the native mesh changed. Its 30 extra vertices split UV seams at existing positions. The [comparison](bakeoff/codex/production/scrap_02_bands.jpg) forces each distant mesh at 7.25 m for inspection. I also checked both sides of the actual distance switch at 26.3 m on Low and 32.3 m on High.

**On slopes, slots 21–27** — [Player camera](bakeoff/codex/production/hill27_game.png) · [Closer](bakeoff/codex/production/hill27_close.png)

Left shows the usual field lift. Right shows the same poses aligned to the rendered slope. I used Low in Godot with Verdance seed 4471, staged these pieces on four actual terrain triangles and kept the original pixels from 1080p frames. Rows are cells 39417, 25478, 23432 and 101401. Look for the jar lid and both tray floors on row two, and the shadows under the metal on row four.

In a separate check I placed each Low near mesh at the centres of 5,316 dry triangles across 24 chunks, at unit scale with a fixed heading per piece. The height query differed from the visible surface by −47 to +48 mm. Across 37,212 trials, 103 pieces floated by over 5 mm. Terrain covered the whole cap on 1,851 jars and the entire inside floor on 3,065 clamshells and 3,460 foil trays. Applying the small street overlaps to the height query alone left 9,116 pieces floating by over 5 mm.

For small loose items inside one triangle, try rotating the local up axis onto its normal and seating the lowest drawn point against that plane. I used the overlaps below after the 12 mm shader sink. All 18 staged contacts landed within 0.45 mm of target. The next test covers pieces on triangle boundaries. Coarser terrain and live spawning still need checks.

**Where terrain triangles meet** — [7.25 m](bakeoff/codex/production/contact27_game.png) · [5.9 m](bakeoff/codex/production/contact27_walk.png) · [Close](bakeoff/codex/production/contact27_edge.png) · [Contact points used for this test](bakeoff/codex/production/contact27_support.json)

Each row shows the same pose with the current height query, then fitted to one face, then fitted across the seam. I inspected the tin, exhaust and coil on Low in Godot. The exhaust sank 40.9 mm at a junction of six triangles. Using one face reduced that to 17.4 mm. Sampling both distance meshes across the junction reduced it to 4.0 mm and exposed the inlet bend.

After updating the jar, tin, exhaust and coil, I retested all seven pickups at 120 edge midpoints and 120 corners on Verdance seed 4471. Four headings on Low, Medium, High and Ultra gave 26,880 near/far pairs. The usual height query left 32 of 53,760 draws floating. One offset for both meshes left none floating or completely buried. In 95% of cases the depth error was under 0.32 mm near and 0.55 mm far. The largest far error was 4.16 mm on the exhaust. This measures contact for the whole item. Individual chips can still float. The geometry check includes contact along edges. In the nine staged poses, vertex heights alone matched Godot within 0.05 mm. Runtime cost is untested.

For a static pickup, try the mean normal of the incident faces. Use up to nine lower vertices per band, including the lowest point and points supporting different tilt directions. The revised list uses 418 probes across 56 bands, an average of 7.46. Measure their clearance over the actual triangle below each point after the 12 mm shader sink. Use one height adjustment for both meshes to seat the near one at its trial overlap and keep at least 0.5 mm of the far one below the surface. The linked indices match the last litter mesh update in `5cfa8c4ae`. Check the file hashes before reuse.

**Ground contact, slots 21–27** — [Regular camera](bakeoff/codex/production/fitted27_base.jpg) · [Shallower placement](bakeoff/codex/production/fitted27_thin.jpg) · [Close before](bakeoff/codex/production/fitted27_base_near.jpg) · [Close after](bakeoff/codex/production/fitted27_thin_near.jpg) · [Other side](bakeoff/codex/production/fitted27_reverse.jpg)

I tested a fit to existing pickups on Low with temporary look entries in memory. The game supplied the old model bounds, pose, near and far meshes and street offset. The tin lies on its side. For comparison, these full-scale [standalone pieces](bakeoff/codex/production/thin27_base_near.jpg) show the road cutting through the roofing and the bottoms of the two trays. [Less overlap](bakeoff/codex/production/thin27_thin_near.jpg) restores those surfaces.

The last column gives the overlap I tried on a flat 30 mm street, measured to the lowest drawn vertex after the shader's 12 mm sink. For the thin pieces, try these depths on solid pavement. The table describes this art test only. The lead controls the final mapping and placement.

| Slot | Test pickup | Fit multiplier | Keep on base | Trial overlap |
|---|---|---:|---|---:|
| 21 · Amber jar | `jug_01` | 0.89 | Yes | 1.5 mm |
| 22 · Clamshell | `long_life_food` | 2.15 | Yes | 3 mm |
| 23 · Foil tray | `oil_tin` | 2.10 | Yes | 2 mm |
| 24 · Tomato tin | `can_rusted` | 1.22 | No | 2.5 mm |
| 25 · Roofing | `metal_jerrycan` | 1.88 | Yes | 4 mm |
| 26 · Exhaust | `rusted_wheel_rim_01` | 1.46 | Yes | 4 mm |
| 27 · Cable | `rusted_wheel_rim_01` | 1.68 | Yes | 3 mm |

**[Torn roofing](bakeoff/codex/production/scrap_01_range.jpg)** — Both fasteners are visible on approach at 5.9 m. Low near uses 316 of 320 triangles. The 180, 120 and 80 triangle meshes follow the two torn edges more closely. At 80 triangles, the ridges soften where the sheet buckles. Same 564 vertices and 784 triangle original.

**Tin detail** — [Low near](bakeoff/codex/production/food_03_lowdetail.jpg) · [Low far enlarged](bakeoff/codex/production/food_03_fardetail.jpg)

The folded joint spans 20.5 mm on Low near, up from 3.3 mm. The smallest mesh keeps the outer rim in contact when tipped. With the default placement, three small gaps became zero across 672 fitted checks covering the seven pieces, two poses, three scales, two surfaces, four quality settings and both distance bands. Blender confirmed the lid meets the can at all seven levels. I changed six diagonals on the inner wall of the full model and the corresponding faces on the reductions so the two faces of a dent no longer cross. The 180- and 120-triangle versions keep a hole in the pull tab and a rivet through the lid. At 80 triangles the lid stays attached without a tab. The shared atlas is unchanged.

**Clamshell** — [Reverse](bakeoff/codex/production/food_01_back.jpg) · [Low near](bakeoff/codex/production/food_01_lowdetail.jpg) · [Low far enlarged](bakeoff/codex/production/food_01_fardetail.jpg)

The old floor sat 12.7–13.4 mm below the road. The pressed base now leaves 1.9–6.4 mm of clearance in all 48 road checks using the fit above, after the shader sink. The ribs, grease spots and latch read on Low. The [two lowest levels](bakeoff/codex/production/food_01_range.jpg) now keep the full 240 mm width across the curved rim, up from 201 mm. At 80 triangles the latch and underside recess are left out. The hinge spans 199 mm on both reductions. See the terrain tests above for unpaved surfaces.

**Foil tray** — [Printed side](bakeoff/codex/production/food_02_back.jpg) · [Low near](bakeoff/codex/production/food_02_lowdetail.jpg) · [Low far enlarged](bakeoff/codex/production/food_02_fardetail.jpg)

The new fold exposes the fluting and keeps the split in the lid visible as Lumi approaches. Contact along the crimp now spans at least 193 mm at all seven levels, up from 0.6 mm on the simplest mesh. I checked both sides, both ends, and Low at 26.3, 14, 7.25 and 5.9 m. The [torn seal](bakeoff/codex/production/food_02_range.jpg) now has its V-shaped tear even at 80 triangles. The rim loses a crease on Low far. The revision changes only the indices on the 164, 112 and 80 triangle meshes and their shadows. The stepped base raises the foil floor from 7.4–10.8 mm below the road to 4.3–7.0 mm above it in the same 48 paved tests as the clamshell. Both feet still meet the ground.

## Verdance field check · slots 11–20

I inspected the second set in Godot 4.7.2 at the same crossing by day and at night on Low. These are staged tests on the live sphere with one hub, a 90 m far plane, the normal camera and the game's MultiMeshes. The closer view uses 5.9 m and −0.55 rad. The Blender 5.3.1 study uses the same GLBs on a procedural wet floor with studio lights. All floor and lighting setups are for inspection only.

**Street placement** — [All 20 at game distance](bakeoff/codex/production/batch20_native_all.jpg) · [Default overlap](bakeoff/codex/production/batch20_native_close.jpg) · [4 mm overlap on light pieces](bakeoff/codex/production/batch20_native_fix.jpg)

In a separate test on `1801808d5`, I gave each model a temporary ID and placed it once in its authored pose at full scale. The test ran `SphereField._lifts`, `_add_piece` and `SphereJunkView._xf`. All twenty were visible. The model bounds after the shader offset sat 12 mm into the street for the broken bottle, 30 mm for the wired pane and 19–46 mm for the cardboard. This hides individual shards and folded layers. The comparison raises just cans, cardboard and glass to 4 mm of overlap with the road grid at this crossing. For those models, try 2–4 mm of overlap on solid pavement, allowing for the shader's 12 mm sink. Keep the terrain, water and heap cases separate. The bottle remains small at this distance. No changes to scripts, placement rules or saved games.

**Slot 19, green bottle** — The approved 80-triangle neck has 32 pairs of crossing triangles. A local correction removes all 32 without changing the other six levels, vertex positions, texture or contact points. I inspected the alternative in Godot at game distance and close up. The correction stays in a separate test copy until a review slot opens. The approved files here are unchanged.

**Sideways bottles** — [Sunrise on the street](bakeoff/codex/production/batch20_sunrise.jpg) · [Closer view of the contact points](bakeoff/codex/production/batch20_pose.jpg)

I checked the three rotations below with the Low near and far meshes on the lead’s `4c6aa5a4c` build plus this art. The six lowest points were within 0.8 mm of the intended plane. This staged test used a 60 m far plane, the regular 7.25 m camera and a closer 5.85 m view at −0.63 rad. Cans, bottles, paper and glass used 38 mm above terrain here, including the 12 mm shader allowance. Tyres, bags and drums used the game's placement height.

**Distance and pickup** — I checked the second set in Forward+ and Compatibility on software GPUs. The [Forward+ sheet](bakeoff/codex/production/batch20_forward.jpg) shows the source, then the Low, Medium and High near meshes, followed by the four far meshes from Low to Ultra, read left to right by row.

The full twenty passed the same 8,400-instance sphere test described below across all four quality presets. All 5,520 sampled transforms matched. The loose and pile checks covered 160 combinations of piece, quality and band. All retained the color, normal and packed maps. Each preset kept 7,200 visible pieces after removing 1,200 and streaming out and back. These are correctness checks, with no frame-rate claim.

## Landfill review for the lead · slots 1–30

**The pile is open on the side facing the camera.** In `planet/orbit/trash_pile_view.gd` on `23c930055`, the triangles in `_core_mesh()` face inward. Mean local normal Y was −0.671 with back-face culling. The middle row of [Landfill A](bakeoff/codex/production/pile30.jpg) reverses the winding and normals alone. This closes the hole even at 15% remaining. For the runtime fix, reverse the triangle winding before generating normals. The lead owns that change.

**Placement is a separate issue.** I used the game's High pile renderer with a temporary mix of the 30 models, including large props. These are visual fillers on level ground. The counts omit the core and collectible pieces. Compare [Landfill B](bakeoff/codex/production/pile30b.jpg), [Landfill C](bakeoff/codex/production/pile30c.jpg), [A at 11.6 m](bakeoff/codex/production/pile30_wide.jpg) and [A from behind and at 30 m](bakeoff/codex/production/pile30_side.jpg). I checked all three heaps at the 7.25 m camera and verified each emptied completely. The staged examples use the same pieces, scales, removal order and core dimensions.

| Pile remaining | Filler pieces | Without support in game placement | More than 35 mm underground | Without support in staged placement |
|---|---:|---:|---:|---:|
| 100% | 1,927 | 834 | 72 | 0 |
| 51% | 1,545 | 265 | 144 | 0 |
| 15% | 258 | 62 | 96 | 0 |

I checked actual High triangle contacts in Blender, allowing 3 mm at the pavement and including the 12 mm shader drop. A piece counts as supported if it touches the pavement, the core or a connected neighbour. The bottom rows stage the cars lengthwise around the foot, with washers and carts upright on the ground. I spread most of the last pieces over the centre at the start to keep the mound covered as it shrinks. I then stacked the other pieces over the surface below. Between stages, surviving pieces only move down. The offline test measures contact at three points in time. It does not establish physical stability, street clearance or performance. Check the largest footprints against walls before placing them.

## Placement check for the lead · piles

### Stacked litter · 20 models

[Street mix](bakeoff/codex/production/piles20_street.jpg) · [Drum mix](bakeoff/codex/production/piles20_scrap.jpg) · [Tyre mix](bakeoff/codex/production/piles20_tyres.jpg)

Each sheet shows a simulated heap at 100%, 51% and 15% remaining. The upper row uses the stock placement on `1649d3b33` with test mixes. The lower row stages the same contents from the ground up. I checked all nine pairs with the 7.25 m camera, the full heaps from the side and at distance, and contact between the rendered High meshes in Blender. Captions use the project’s Barlow font (SIL OFL).

Across the three stock heaps, **64 of 390** fillers had no contact path to the pavement, core or a supported neighbour at full height. At 51% the count was 33 of 318, and at 15% it was 9 of 69. All nine staged heaps had zero disconnected pieces within the 3 mm pavement tolerance, including the field shader’s 12 mm drop. A contact does not guarantee a stable stack.

For the lower row I placed long-lived, heavy pieces first, laid some on their sides, tried nearby spots within 0.5 m, and settled each on the surface below. As the core shrank, pieces moved down in the same order without changing their horizontal positions or turns. This offline experiment can make heaps taller. Only flat ground and discrete stages were tested. The lead owns runtime placement.

**Optional poses** — [Game](bakeoff/codex/production/batch20_sides.jpg) · [Detail](bakeoff/codex/production/batch20_sides_near.jpg)

The table follows the images from left to right. Normalize each quaternion in Godot order, rotate the raw model locally, then turn it around the surface normal. Multiply the lift by uniform scale and add the shader allowance separately. Recompute lift for a mesh fitted to another bounding box. The teal drum sits up to 7.8 mm into the surface so it stays grounded at distance.

| Piece | Local rotation (x, y, z, w) | Lift (m) |
|---|---|---:|
| barrel_01 | (0.572786, 0, -0.415082, 0.706841) | 0.286193 |
| bag_01 | (-0.438799, 0, 0.511892, 0.738527) | 0.181383 |
| bag_02 | (-0.644863, 0, 0.302227, 0.702005) | 0.223713 |
| can_01 | (0.600033, 0, -0.406941, 0.688737) | 0.032605 |
| can_02 | (0.682957, 0, -0.101666, 0.723349) | 0.032671 |
| cardboard_03 | (0.000635, 0, -0.698821, 0.715296) | 0.204565 |
| bag_03 | (0.399615, 0, 0.477849, 0.782284) | 0.136864 |
| barrel_03 | (0.543751, 0, -0.537406, 0.644615) | 0.359509 |

### Earlier penetration test · 15 models

[Tyres as placed](bakeoff/codex/production/heap_tyres_full.jpg) · [Adjusted](bakeoff/codex/production/heap_tyres_seated.jpg) · [Mixed drums as placed](bakeoff/codex/production/heap_municipal_full.jpg) · [Adjusted](bakeoff/codex/production/heap_municipal_seated.jpg)

A temporary harness tested the first 15 assets with `TrashPileView` from `1801808d5` on flat ground. The three test mixes used tyres, mixed industrial waste and household rubbish. These are synthetic distributions for inspection. Each 2.35 m radius heap had 130 filler pieces and one core, switched near → far → near, then emptied through five stages down to zero instances. No changes to the game's tables or scripts.

**Issue for integration** — A grounded pivot can put the rim of a tipped drum or an upright tyre through the road. At full height 37 of 390 filler meshes reached more than 12 cm below the test plane. At 51% remaining it was 48 of 318. I measured the lowest indexed vertex after the final rotation and scaling, before shader displacement. The deepest reached 44.5 cm below the plane.

**Tested in the harness** — Leave each piece's pivot at ground level. After applying lean and the random turn, raise only the pieces whose lowest point would sit more than 36 mm below the local ground. Cache that point relative to the pivot when the tilt changes and reuse it during settling. With the 12 mm shader offset the visible allowance here is about 48 mm. The test brought both counts over 12 cm to zero. This still allows overlaps between pieces. Use fewer barrels near the edge and retest on slopes.

## Verdance field check · first ten

The tyre is on the left of the open patch in front of Lumi. Three bags sit behind the cans and bottles. The green and blue-cap bottles lie on their sides. Everything beyond these pieces comes from the game.

I inspected all ten in Godot 4.7.2 in fresh single-hub Verdance sessions by day and night. The Low preset used a 90 m far plane. The game camera measured 7.25 m, −0.27 rad pitch and 62° vertical FOV. The closer view used 5.9 m and −0.55 rad. The tiny cans and the dark bags have less contrast at night. A temporary harness hid overlapping pieces and placed these with `SphereJunkView` and the existing field shader. Production spawning, actual pickup and frame time on target hardware still need integration testing.

**Placement** — Preserve the street height. This crossing stands about 26 mm above raw terrain. A flat can may disappear if placed on terrain alone. The field shader lowers the pieces another 12 mm, so the test started them 38 mm above terrain. Count that compensation once. The blue can and the tyre already lie flat.

Optional bottle poses below are local rotations in Godot quaternion order. Normalize each, then add heading around the surface normal. Offsets are measured from the visible surface along its normal, before any shader correction, at unit scale. I checked the contact height against all seven levels. The largest difference was 0.72 mm.

| Bottle | Local rotation (x, y, z, w) | Raise pivot |
|---|---|---:|
| Blue cap | (0.001473, -0.001473, 0.668504, 0.743706) | 26.10 mm |
| Folded neck | (0.083842, 0.083842, -0.678568, 0.724905) | 38.37 mm |
| Amber cap | (-0.111756, -0.111756, -0.737892, 0.656153) | 37.87 mm |

## Materials and scale

[Shared material at play distance](bakeoff/codex/production/shared_10.png) · [Close comparison](bakeoff/codex/production/shared_detail.png) · [First five](bakeoff/codex/production/scale_5.png) · [All ten](bakeoff/codex/production/scale_10.png)

I inspected the individual Game views and the scale sheets on a neutral floor at 8.6 m, −0.34 rad and 70° FOV. The Detail views use a narrower lens. The supplemental Blender 5.3.1 Cycles render shows the same ten GLBs without mesh smoothing modifiers. Its wet floor and lights are staging only.

The atlas uses mesh-baked occlusion, broken paint on the can folds, scuffed plastic with torn labels, dirt at bag contact points and worn tread. The PET is opaque to preserve batching. The shared material is two-sided for thin bag film and paper. The stock field shader uses its own culling. Original procedural geometry and PBR maps for Greenfall. No external source art or real product marks.

Color and ORM use high-quality GPU compression. The normal uses two-channel compression. Each has 11 mip levels beyond the base. Godot 4.7.2 Compatibility reported 16 MiB for the three imported maps on the desktop test renderer, down from 48 MiB.

## Distance checks · first ten

[Low at 7.25 m](bakeoff/codex/production/low_10.png) · [Low detail](bakeoff/codex/production/low_detail.png) · [Far at 30 m](bakeoff/codex/production/far_10.png) · [Far detail](bakeoff/codex/production/far_detail.png)

Feed the full ArrayMesh to both `AssetLib.lite` and `JunkLod.far_mesh`. Its full surface matches the imported GLB including UVs, normals and tangents. Godot's automatic GLB reductions can drop the ties or collapse the tyre. The hand-built reductions preserve the open centre of the tyre and the knots. The two lowest levels omit the protruding rubbish. Cans are only a few pixels across at 30 m.

| Quality | Near triangles per piece | Far triangles per piece |
|---|---:|---:|
| Low | 300–320 | 70–80 |
| Medium | 468–500 | 110–120 |
| High | 468–500 | 160–180 |
| Ultra | 468–500 | 220–240 |

I inspected the distinct reductions on both Compatibility and Forward+ with software rendering. A separate synthetic test loaded 8,400 instances across 42 cells through the game's sphere field and MultiMesh buffers at each quality setting. It moved the camera through the distance bands, shrank 271 pieces, hid 1,200 and streamed the cells out and back. Each pass retained the expected 7,200 pieces. All 2,760 sampled transforms matched, with zero buffer or texture binding failures. This checks placement and counts. It does not measure frame rate.

## Closed character tests

Keep both existing in-game rigs unchanged per the updated brief. No action for integration. Isolated Godot material studies on the live classes are archived here only. The comparison GLBs below are also retired.

- Lumi — [Enamel preset](bakeoff/codex/production/enamel.tres) · [Six looks](bakeoff/codex/production/lumi_detail.png) · [Rear gameplay view](bakeoff/codex/production/lumi_game.png)
- Juno — [Scuff overlay](bakeoff/codex/production/scuffs.tres) · [Six designs and selected hats](bakeoff/codex/production/juno_detail.png) · [Game](bakeoff/codex/production/juno_game.png)

## Archived face-off

| Asset | Path | Triangles | Textures | Render | Known issues | Status |
|---|---|---:|---|---|---|---|
| Lumi · LM-1 Aurora | [GLB](bakeoff/codex/lumi.glb) | 32,240 | 1024² enamel color, normal and packed ORM | [Hero](bakeoff/codex/lumi_hero.png) · [Front](bakeoff/codex/lumi_front.png) · [Side](bakeoff/codex/lumi_side.png) · [Back](bakeoff/codex/lumi_back.png) · [Game](bakeoff/codex/lumi_game.png) | Check claw travel with tools and antenna clearance with hats during integration. | ARCHIVED |
| Juno · Pearl | [GLB](bakeoff/codex/juno.glb) | 18,084 | 1024² enamel color, normal and packed ORM | [Hero](bakeoff/codex/juno_hero.png) · [Front](bakeoff/codex/juno_front.png) · [Side](bakeoff/codex/juno_side.png) · [Back](bakeoff/codex/juno_back.png) · [Game](bakeoff/codex/juno_game.png) | The ring is subpixel in places at gameplay distance. Confirm visibility during motion and on Low. | ARCHIVED |

## Import and review

- Original procedural geometry and textures made for Greenfall using the project’s Aurora turnaround and pearl Juno references. No external models, fonts or texture packs. The enamel uses packed occlusion, roughness and metallic channels. Smaller components use material factors.
- Blender 4.3.2 models, Blender 5.3.1 Cycles studio views. Both GLBs passed Khronos glTF Validator with zero errors and warnings. Godot 4.7.2 loaded the named rigid parts. There are no animation clips. Use the shoulder, forearm and individual claw pivots for motion.
- Metres, Y up, facing −Z. Lumi’s root is on the ground. Top of antenna at 1.305 m. Juno’s origin is at the centre of the 0.339 m wide housing. Its light ring is a separate child under the lift projector.
- Game views are isolated 1920 × 1080 Godot Compatibility captures. The camera sits 8.6 m from Lumi’s centre at 0.34 rad downward pitch with a 70° vertical FOV. Juno turns toward the player at 1.6 m above ground, offset 0.73 m to the right. The lead owns in-world lighting, animation and integration.

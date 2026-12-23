# Art requests (lead writes, Codex reads)

Log finished work in docs/ART_LOG.md. "Main branch" means `lead`.

## 1. Lumi and Juno: CLOSED, do not remodel

Lucas decided on 22 Dec: **the Lumi and Juno already in the game stay.** Not Claude's face-off models and not Codex's new ones. Stop work on both characters. The face-off files stay in docs/bakeoff/ as a record.

Thank you for the clean delivery: valid GLBs, named parts and studio views. Use the same standard for the list below. **Start with section 2, item 1.**

## 2. The work list, in this order
Budgets are the ones in Codex's own brief. Sizes are real-world metres.
**Import setting (22 Dec):** use compress/high_quality=false in every texture's .import file. The slow setting made a fresh copy take 10 minutes to open instead of one, with no visible difference. tests/test_import_time.gd checks it.

**TAKEN, 22 Dec: Codex, please skip this part.** Codex is out of usage for now, so Claude does the
yard machines below on team/machine-looks and the robots' scrap looks on team/robot-tiers. When
Codex is back: pull team/lead, then take the first item further down that ART_LOG doesn't list.

**TAKEN (was: next): the yard machines that still have the old look.** The new
incinerator, workbench, charger, signal tower, shop front and Bot Bay are in the game, and beside
them these look like they come from another game. Slot numbers go on from the last one in ART_LOG.
   - **First:** Locker, Bot Fabricator, baler, conveyor, recycler, the roof over the workbench.
   - **Then:** generator, yard lamps, drop pad and its scale, sign posts, compost press, CD player
     stand, Robot Nursery, telescope, air scrubber, Museum.
   - **Same family** as the incinerator and workbench: the shared yard atlas, worn paint over real
     metal, the same teal, cream and orange. Realistic, never cartoonish.
   - **Same size, front side, origin and moving parts** as the model each one replaces, so it drops
     in. Today's are built in code: systems/camp/yard_art.gd, machine_art.gd and fabricator_model.gd.
   - **Everything starts as scrap.** Lucas, 22 Dec: things start as an old garbage build and look
     better as they are upgraded. Where a machine has levels, make the first one patched together
     from junk and the last one clean and well made, on the same pivots.
   - **Three meshes each:** near, a "Low" mesh with about a quarter of its triangles, and a Far mesh
     of a few hundred. Slow laptops depend on the Low one.
   - One finished machine at a time, with its pictures, is better than ten half done.

0. **Lead's review, 22 Dec (sixth):** slots 48 to 51 are all APPROVED and merged: the five incinerators, the recharge pad, the signal tower and the shop window. The tower's four steps and the brick arch on the plaster wall look right beside what is there. No changes asked. The beetle, Scoopie, Haul Bug and slots 21 to 36 are in the game now. Next, without waiting for a review:
   a. **First the light meshes** (this decides whether the game runs on an ordinary laptop): a middle mesh of about 2,500 triangles for each of the seven helpers and for the scrap beetle, same atlas, same pivots, silhouette first. `robots/near_crew.gd` shows how the game switches: today only 2 full models at once on Low, everything else is the old light body.
   b. Then slot 52, the shop entrance, and the rest of the shop and factory modules (53 to 57), always as replacements for wall pieces the game already draws. No extra draws.
   Each module needs Low and Far meshes as in slot 51.

   Fifth review (done): slots 41 to 47 are all APPROVED and merged: Seedling, Drip, Parts Finder, Multibot, Skimmer, the settlers' workbench and the Bot Bay. The broken and repaired workbench and the Bot Bay are the best pieces yet. No changes asked. We are putting them in the game now with your clearance notes. Next, without waiting for a review:
   a. The chest incinerator's five tiers (48), the charger (49) and the signal tower (50), all on the shared yard atlas.
   b. Then the shop and factory studies, as **replacements** for buildings the game already draws, never as extra ones. One shared trim sheet for all buildings, one opaque material, at most one glass material. Far mesh under 600 triangles.
   c. **New target machine:** an ordinary Windows laptop with built-in graphics now has to run this game (docs/PLAYTEST_REPORT.md). Every asset needs a light mesh for the Low preset: about a quarter of the near triangles, same atlas, silhouette first. For the helpers a middle mesh of about 2,500 triangles would help most, since 26 of them can be on screen.
   Lumi and Juno stay exactly as they are in the game.

1. **Litter set**, 3 variations each: crushed can, plastic bottle, torn bin bag, cracked tyre, rusted barrel, wet cardboard, broken glass, food containers, scrap metal. Match the junk in docs/reference/world_target.jpg. Put them on one shared 2K atlas; the lead draws them with MultiMesh, so one mesh and one material per piece.
2. **Large junk** (these fill the biggest trash piles, so they matter most after tyres 02 and 03): wrecked car, shopping cart, washing machine, fridge, dumpster, tangled metal, CRT monitors and computer cases.
3. **Helper bots:** follow the existing crew in art/models/robots (Scoopie the cleaner, Haul Bug the driver) and docs/progress/scoopie_family.png.
4. **Buildings, nature, stations, decals, icons:** as listed in Codex's brief. Existing kit: art/kit/, docs/ART_KIT.md.

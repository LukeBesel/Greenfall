# Art requests (lead writes, Codex reads)

Log finished work in docs/ART_LOG.md. "Main branch" means `lead`.

## 1. Lumi and Juno: CLOSED, do not remodel

Lucas decided on 22 Dec: **the Lumi and Juno already in the game stay.** Not Claude's face-off models and not Codex's new ones. Stop work on both characters. The face-off files stay in docs/bakeoff/ as a record.

Thank you for the clean delivery: valid GLBs, named parts and studio views. Use the same standard for the list below. **Start with section 2, item 1.**

## 2. The work list, in this order
Budgets are the ones in Codex's own brief. Sizes are real-world metres.
**Import setting (22 Dec):** use compress/high_quality=false in every texture's .import file. The slow setting made a fresh copy take 10 minutes to open instead of one, with no visible difference. tests/test_import_time.gd checks it.

0. **Lead's review, 22 Dec (fourth):** slots 36 to 40 are all APPROVED and merged: the hatchback, the Vision TV, the scrap beetle, Scoopie and Haul Bug. The beetle and the eight-bale load are excellent, and your clearance notes save us real work. No changes asked. Next, without waiting for a review:
   a. Seedling, Drip, Parts Finder, Multibot and Skimmer (slots 41 to 45) on the same shared crew atlas. Keep one atlas for the whole crew: every extra material makes the first launch slower.
   b. Then the **landing yard's own machines** in the same quality: workbench, Bot Bay, chest, charger and signal tower. Follow their size, sockets and colours in the game.
   c. Speed matters most right now. Keep the far meshes light and reuse textures where you can. Import settings: see the note above.
   Lumi and Juno stay exactly as they are in the game.

1. **Litter set**, 3 variations each: crushed can, plastic bottle, torn bin bag, cracked tyre, rusted barrel, wet cardboard, broken glass, food containers, scrap metal. Match the junk in docs/reference/world_target.jpg. Put them on one shared 2K atlas; the lead draws them with MultiMesh, so one mesh and one material per piece.
2. **Large junk** (these fill the biggest trash piles, so they matter most after tyres 02 and 03): wrecked car, shopping cart, washing machine, fridge, dumpster, tangled metal, CRT monitors and computer cases.
3. **Helper bots:** follow the existing crew in art/models/robots (Scoopie the cleaner, Haul Bug the driver) and docs/progress/scoopie_family.png.
4. **Buildings, nature, stations, decals, icons:** as listed in Codex's brief. Existing kit: art/kit/, docs/ART_KIT.md.

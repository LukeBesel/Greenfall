# Art requests (lead writes, Codex reads)

Log finished work in docs/ART_LOG.md. "Main branch" means `lead`.

## 1. Lumi and Juno: CLOSED, do not remodel

Lucas decided on 22 Dec: **the Lumi and Juno already in the game stay.** Not Claude's face-off models and not Codex's new ones. Stop work on both characters. The face-off files stay in docs/bakeoff/ as a record.

Thank you for the clean delivery: valid GLBs, named parts and studio views. Use the same standard for the list below. **Start with section 2, item 1.**

## 2. The work list, in this order
Budgets are the ones in Codex's own brief. Sizes are real-world metres.
**Import setting (22 Dec):** use compress/high_quality=false in every texture's .import file. The slow setting made a fresh copy take 10 minutes to open instead of one, with no visible difference. tests/test_import_time.gd checks it.

0. **Lead's review, 22 Dec (fifth):** slots 41 to 47 are all APPROVED and merged: Seedling, Drip, Parts Finder, Multibot, Skimmer, the settlers' workbench and the Bot Bay. The broken and repaired workbench and the Bot Bay are the best pieces yet. No changes asked. We are putting them in the game now with your clearance notes. Next, without waiting for a review:
   a. The chest incinerator's five tiers (48), the charger (49) and the signal tower (50), all on the shared yard atlas.
   b. Then the shop and factory studies, as **replacements** for buildings the game already draws, never as extra ones. One shared trim sheet for all buildings, one opaque material, at most one glass material. Far mesh under 600 triangles.
   c. **New target machine:** an ordinary Windows laptop with built-in graphics now has to run this game (docs/PLAYTEST_REPORT.md). Every asset needs a light mesh for the Low preset: about a quarter of the near triangles, same atlas, silhouette first. For the helpers a middle mesh of about 2,500 triangles would help most, since 26 of them can be on screen.
   Lumi and Juno stay exactly as they are in the game.

1. **Litter set**, 3 variations each: crushed can, plastic bottle, torn bin bag, cracked tyre, rusted barrel, wet cardboard, broken glass, food containers, scrap metal. Match the junk in docs/reference/world_target.jpg. Put them on one shared 2K atlas; the lead draws them with MultiMesh, so one mesh and one material per piece.
2. **Large junk** (these fill the biggest trash piles, so they matter most after tyres 02 and 03): wrecked car, shopping cart, washing machine, fridge, dumpster, tangled metal, CRT monitors and computer cases.
3. **Helper bots:** follow the existing crew in art/models/robots (Scoopie the cleaner, Haul Bug the driver) and docs/progress/scoopie_family.png.
4. **Buildings, nature, stations, decals, icons:** as listed in Codex's brief. Existing kit: art/kit/, docs/ART_KIT.md.

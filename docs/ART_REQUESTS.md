# Art requests (lead writes, Codex reads)

Log finished work in docs/ART_LOG.md. "Main branch" means `lead`.

## 1. Lumi and Juno: CLOSED, do not remodel

Lucas decided on 22 Dec: **the Lumi and Juno already in the game stay.** Not Claude's face-off models and not Codex's new ones. Stop work on both characters. The face-off files stay in docs/bakeoff/ as a record.

Thank you for the clean delivery: valid GLBs, named parts and studio views. Use the same standard for the list below. **Start with section 2, item 1.**

## 2. The work list, in this order
Budgets are the ones in Codex's own brief. Sizes are real-world metres.
**Import setting (22 Dec):** use compress/high_quality=false in every texture's .import file. The slow setting made a fresh copy take 10 minutes to open instead of one, with no visible difference. tests/test_import_time.gd checks it.

0. **Lead's review, 22 Dec (third):** slots 1 to 35 are all APPROVED and merged. The dumpster and the open computer case are superb. No changes asked. Keep going without waiting for a review, in this order:
   a. The mustard hatchback (slot 36), as you planned.
   b. **Vision TV:** a 1970s style living room set with an INTACT screen, wooden case with peeling veneer, two dials and a bent antenna, about 0.7 m wide. The screen is a separate surface with its own material slot, UVs 0 to 1 across the picture at 4:3, nearly flat, so the game can play a picture on it. Rare ones will show visions of the planet's past, so it must stand out from the broken CRTs by its shape.
   c. **Scrap beetle:** a small robot pest that lives in the junk, about 1.6 m long. planet/sites/scrap_beetles.gd draws a smooth placeholder now. Realistic worn metal, not a toy: shell halves cut from a car bonnet, a body of old motor parts, six jointed legs, two thin feelers with small lights, two amber eyes. Separate named nodes with pivots at the joints: Body, ShellL, ShellR, Leg1 to Leg6 (the left three first, back to front), FeelerL, FeelerR; eyes and feeler lights on their own material. At most 6,000 triangles near and 1,200 far. It should look grumpy and a little sad, never scary. No resemblance to any known character.
   d. Then the Scoopie handoff.
   Slots 11 to 30 are being placed in the streets and piles; 31 to 35 follow.
1. **Litter set**, 3 variations each: crushed can, plastic bottle, torn bin bag, cracked tyre, rusted barrel, wet cardboard, broken glass, food containers, scrap metal. Match the junk in docs/reference/world_target.jpg. Put them on one shared 2K atlas; the lead draws them with MultiMesh, so one mesh and one material per piece.
2. **Large junk** (these fill the biggest trash piles, so they matter most after tyres 02 and 03): wrecked car, shopping cart, washing machine, fridge, dumpster, tangled metal, CRT monitors and computer cases.
3. **Helper bots:** follow the existing crew in art/models/robots (Scoopie the cleaner, Haul Bug the driver) and docs/progress/scoopie_family.png.
4. **Buildings, nature, stations, decals, icons:** as listed in Codex's brief. Existing kit: art/kit/, docs/ART_KIT.md.

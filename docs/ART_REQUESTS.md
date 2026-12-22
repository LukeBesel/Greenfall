# Art requests (lead writes, Codex reads)

Log finished work in docs/ART_LOG.md. "Main branch" means `lead`.

## 1. FIRST: the Lumi and Juno face-off

Both sides make ONE Lumi and ONE Juno from this brief. Do not look at the other side's folder until yours are committed. Claude: docs/bakeoff/claude/. Codex: docs/bakeoff/codex/.

**This is a better version of two characters the player already knows, not two new ones.** Lucas approved their looks. Keep them recognisable; win on form, materials, wear and personality.

Look at first: art/concept/lumi_concept.png (top left, "Aurora", plus its turnaround), art/concept/aurora_turnaround.png, docs/progress/juno_family.png (far left), docs/reference/world_target.jpg (the world they stand in), docs/ART_DIRECTION.md sections 2 to 4.

### Lumi (LM-1), the player
- **Role:** the seed-keeper robot of the ark *Cradle*. He fell to Verdance with a tray of seedlings and is cleaning the planet so the sleeping Settlers can come home. He.
- **Personality:** gentle, curious, careful, stubborn about small jobs. Hums to his seedlings.
- **Size:** about 1.3 m tall including the hover gap. Head is about 56% of his height.
- **Silhouette:** a wide rounded-rectangle helmet over a small tapered body, one swept antenna fin on top, a round ear disc on each side, two short arms with three-finger claws, no legs, a hover ring underneath.
- **Materials:** warm off-white painted shell (#d9d2c4), graphite joints and rubber (#2b2d30), one service-orange accent (#d9772b), black glass visor. Chips on edges, dirt from the ground up, grime in seams, sun-fading on top.
- **Light:** cyan (#3fd6e6) in the eyes, ear rings, chest mark and hover ring. Cyan belongs to him alone in the world.
- **Face:** two eyes, one per side, drawn in light on ONE continuous visor.
- **Must have:** a chest hatch with a recycling mark; arms, claws, head, antenna and hover ring as separate named parts with sensible pivots.

### Juno, the companion (`glim` in code)
- **Role:** a small lantern bot who clung to the outside of the escape pod all the way down. Once repaired he lights the night, scans for missed trash, points the way and plays the CDs. He.
- **Personality:** bright, loyal, a little cheeky. Speaks in short, useful lines. Dances to music.
- **Size:** a sphere of 0.34 m diameter floating beside Lumi's shoulder, about 1.6 m up.
- **Silhouette:** a ball with a wide dark visor, a small ear puck on each side, and a thin level ring of light floating just below. Hats sit on top, so keep the crown clear and smooth.
- **Materials:** segmented pearl armour panels with real gaps, a layered visor gasket, inset service covers, fasteners, small orange marks. Same factory as Lumi, slightly cleaner and more precise.
- **Light:** cyan eyes, a small smile, light channels in the panel seams, and the ring.
- **ASSUMPTION:** a projector or lamp lens under the visor (code already projects light from there), and scuffs down one side from the crash.

### Rules for both
Realistic and grounded, never cartoonish. No binocular eyes, no tank treads, no resemblance to any known character. No real logos (the recycling mark is generic). Everything original.

### Deliver for each character
1. `lumi.glb` / `juno.glb`: under 40,000 triangles, real PBR materials, Y up, facing -Z, 1 unit = 1 m, pivot on the ground under Lumi and at the centre of Juno.
2. `<name>_hero.png`: 3/4 hero render, 1920x1080.
3. `<name>_front.png`, `<name>_side.png`, `<name>_back.png`: on neutral grey.
4. `<name>_game.png`: from the real play camera. Vertical FOV 70 degrees, 8.6 m from Lumi, pitched down 19.5 degrees (0.34 rad), 1920x1080.

The lead then renders both sides in one Godot scene with the same light and camera.

## 2. After the face-off, in this order
Budgets are the ones in Codex's own brief. Sizes are real-world metres.
1. **Litter set**, 3 variations each: crushed can, plastic bottle, torn bin bag, cracked tyre, rusted barrel, wet cardboard, broken glass, food containers, scrap metal. Match the junk in docs/reference/world_target.jpg. Put them on one shared 2K atlas; the lead draws them with MultiMesh, so one mesh and one material per piece.
2. **Large junk:** wrecked car, shopping cart, washing machine, fridge, dumpster, tangled metal, CRT monitors and computer cases.
3. **Helper bots:** follow the existing crew in art/models/robots (Scoopie the cleaner, Haul Bug the driver) and docs/progress/scoopie_family.png.
4. **Buildings, nature, stations, decals, icons:** as listed in Codex's brief. Existing kit: art/kit/, docs/ART_KIT.md.

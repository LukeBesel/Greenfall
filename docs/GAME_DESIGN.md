# Greenfall design brief

Use [the December 11 plan](LUCAS_PLAN.md) and its later revisions for the active design. Lumi restores a trashed river city, builds crews, repairs the rocket and earns the trip home across five worlds. Natural recovery replaces planting. The text below preserves the original design for reference.

**What is different in the game today:** the robot is called Lumi, not Patch. The planets are round globes, five of them, and all are open. Clean ground
turns green by itself: no planting, watering, seeds or Life Points. There are two currencies, Cubes and Parts. The Ledger, Haggle's stall,
the Allocation Board and digging are gone; robots are sent from Juno's map (J, Robots). Why: [DECISIONS.md](DECISIONS.md) and [OWNER_FEEDBACK.md](OWNER_FEEDBACK.md).

## 1. The game
- A small, old, rusty cleanup robot named Patch (serial P-47CH) wakes up on a polluted, Earth-like planet. It cleans trash by hand, builds helper robots to automate the work, then regrows the planet by planting and watering. The world visibly heals as you play.
- Genre: incremental with real hands-on grind. Feel target: addictive, professional, easy to pick up, fast-moving, with a satisfying grind that stays fresh through new mechanics, visible progress, and layered goals. Not just passive upgrades.
- Steam first (Windows and Linux). The codebase must stay mobile-compatible: input-agnostic controls including touch, a UI that scales to any screen, and a low-quality preset on Godot's Mobile renderer. No ads, energy timers, or monetization.
- Scope for now: finish Planet 1 to a fully playable, glitch-free, polished state with a guided tutorial. Everything must be built so future planets reuse it.

## 2. Originality rules (non-negotiable)
- Moon Sweepers and Potato Please are feel and quality references ONLY. Every HUD, UI layout, mechanic, item name, number, price, and art asset must be original. Never copy their layouts, names, tool ladders, or prices.
- Patch must not resemble WALL-E, EVE, or any existing character. Specifically avoid binocular eyes on a boxy body on tank treads. Also avoid these story beats: a found plant in a boot or container that kicks off the story, and humans returning on a ship as the ending.
- "Greenfall" is a working title and close to an existing game name (GreedFall). Keep the title in one constant/resource so it can be renamed in one place.

## 3. Art direction (match the two dream-state reference images)
- The two reference images are attached / in docs/reference/. They are the visual target. If they are not in the repo, add them to docs/reference/.
- Grounded realism, not cartoon or childish. PBR materials everywhere (albedo, roughness, metallic, normal, AO). No toon shading, outlines, or cel shading. Bright and colorful the way real nature in good sunlight is, never grim or gray.
- Fixed overhead 3/4 camera like the references. Warm sunset lighting, wet reflective pavement, puddles with a real water shader, volumetric light beams, glowing beacons, fog, and tuned SSR/SSAO/SDFGI/glow.
- Real-world scale. Real trash: dented cans, faded bottles, torn bags, tires, rusted appliances, barrels, soggy cardboard, car wrecks, with dirt, sun-fading, and grime. Draw large amounts of litter with MultiMesh so it stays fast.
- CC0 assets and HDRIs (e.g. Poly Haven) are fine. Record every source in docs/ASSET_SOURCES.md. Nothing with an unclear license.

## 4. Characters and robots
- Patch: keep the current in-game design direction but make it clearly rusty, worn, loved, and original: chipped sun-faded paint, rust bloom, dents, a welded patch plate, mismatched bolts. Reads clearly from the overhead camera. An expressive single lens or visor eye (shutters or aperture for emotion). Animations: idle, move, scoop, compact, damaged, happy, sad, sleepy.
- Helper bots, each with a distinct silhouette, for example: Scoopie (cleaner), Drip (waterer), Skimmer (water/lake cleanup), Multibots (can do any job and visibly swap tools), and specialists that are better at one job but locked to it.
- WREN: a companion AI whose memory returns as the planet heals (story told through short lines and Memory Shards).
- The Ledger: an antagonist system that tracks and resists the cleanup.
- Haggle: an old one-wheeled vending-machine robot who runs the Parts Trade Depot in a ruined swap meet. Chatty collector, the Makers' former repair-shop clerk, keeps his own trade ledger (which annoys the Ledger).

## 5. Core systems (build properly, data-driven)
- Cleaning: manual scoop and compact with great feedback (sound hooks, particles, small camera kick, number ticks). Trash is finite, so cleaning slowly runs out.
- Workforce allocation: an Allocation Board at each hub where the player assigns bots between Clean, Plant, and Water. Planting is never automatic or free. Cleaned land earns nothing until planted. Planted land needs water. Unwatered plants pause, they do not die. Money gradually shifts from Cubes to Life Points as trash runs out, which pulls bots toward gardening. Later research unlocks rules like "when junk drops below 25%, move 2 cleaners to planting". A Workforce Shift graph tracks the split over the run.
- Currencies: Cubes (from cleaning), Bolts, Life Points (from living land), Memory Shards (story/research).
- Parts and blueprints: each bot blueprint shows part slots. Fillable slots glow, missing ones show dashed outlines with "where it usually drops" hints. When the last part is found, a "Ready to build!" toast. Fleet-wide upgrade tracks per bot type (Speed, Capacity, Range, Efficiency, Battery, Job Bonus, unique perks like Double Scoop, Mist Spray, Net Sweep). Mk I -> Mk II -> Mk III tier jumps need rare parts. Upgrades visibly change bots in the world.
- Parts Trade Depot (Haggle): swap duplicates for the part you need, buy outright at a premium, rotating rare stock, a "Wanted" quest list, bulk scrap selling with a big counting animation, and pity protection so nobody gets stuck. Later hubs unlock Haggle kiosks.
- Research tree: a beautiful radial tree (Cleaning, Robotics, Growing, Water, Logistics, Rocketry, Lore) with hidden easter-egg nodes.
- Upgrade UI: tabs (Patch, Bots, Hub, Research, Rockets, Cosmetics), chunky cards with exact before -> after numbers, affordability progress bars, a "Best value" tag, time-to-afford estimates, buy x1/x10/x25/Max, a satisfying buy animation, a stat source breakdown on hover/focus, pinnable missing-part goals on the HUD, and no notification spam.
- The Locker: Patch's home base storage where collected parts, trinkets, cosmetics, and easter-egg finds live and can be browsed. It should feel like a personal collection, with a satisfying layout and completion tracking.
- Character Design Station: customize Patch (and later the bots) with paint colors (faded mint, school-bus yellow, sky blue, oxidized red, dusty lavender, navy with stripe, and more), decals, and visible parts, with wear and rust always kept. Live 3D preview with rotation. Unlocks come from play, never purchases.
- Hubs: buildable stations (Workshop, Hub Board, Allocation Board, Depot, Locker, Design Station) that upgrade visually.
- Rockets: the long-term goal that unlocks travel to the next planet (stub it cleanly for Planet 1).
- Ending for each planet: every area cleaned, planted, and watered. Patch plants the last seed by hand.
- Saves: robust save/load with versioned migrations and offline progress.

## 6. World, map, and buildings
- Planet 1: an Earth-like planet with biomes, ruined real-world city blocks, storefronts, a shopping sprawl, factory ruins, Haggle's swap meet, lakes, and hidden easter eggs. Overgrowth spreads as areas heal. Cleaned vs polluted must look dramatically different and satisfying.
- Map view: a clean, readable planet/region map (hex-based if that is the current structure) showing cleaned, planted, watered, and polluted areas, objectives, hubs, and progress, in the same realistic style.
- Building designs: varied, believable, weathered, built from modular pieces so new planets can reskin them.

## 7. HUD, UI, and UX
- Design an original, minimal, professional HUD: currencies, current objective, pinned goals, workforce summary, and contextual prompts. Clear hierarchy, consistent fonts and colors, smooth transitions, readable at 1080p and on small screens.
- Every table (bots, parts, inventory, stats, research) must be sortable, filterable where useful, and easy to scan.
- Menus: title screen with Patch, settings (graphics quality tiers, audio, controls, accessibility), licenses (inside settings).
- Guided tutorial: the first 5 to 10 minutes teach the core loop by doing, not walls of text, with optional skip.

## 8. Built to scale to every planet
- All planet content lives in a data-driven PlanetDefinition resource (biomes, trash tables, bot unlocks, part drop tables, hubs, story beats, visuals, music). Planet 2+ should mostly be new data and assets, not new code.
- Organize the content folders per planet. Keep shared systems planet-agnostic.
- Record every lesson, pipeline step, and gotcha in docs/archive/PLANET_PLAYBOOK.md so building the next planet is a checklist.


## Acceptance scenarios
- A fresh save teaches pickup, conversion, spending and delegation in the world. Each prompt should disappear on successful action. Skipping guidance must preserve rewards and progression.
- A nearly exhausted region can still finance planting. Test with all bots cleaning, no inventory and one remaining patch. An empty water supply pauses growth and preserves prior investment.
- Reopen a save with the last tile ready. A helper or offline simulation must never take the final interaction away from Patch.
- Compare an untouched block and the same block after recovery at identical exposure and camera scale. The difference should read with the HUD hidden and color perception reduced.

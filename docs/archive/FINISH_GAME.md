# Greenfall · Full game completion plan

Lucas's latest direction applies throughout the five existing worlds. Start with Verdance. Keep [the 75 Mac observations](ROADMAP.md#walkthrough-checklist), [owner decisions](../LUCAS_PLAN.md), [story](../STORY_ARC.md) and [release checks](RELEASE_CHECK.md) linked to each build. Earlier Verdance-only notes describe the order of work. Each example is a game-wide test. Preserve existing saves, paid builds, names, music, equipment and progress. Keep weekly challenges out.

## Release requirement — cinematic sci-fi realism and better graphics on every planet

- Give each world a distinct skyline, geology, weather and changing night sky. Make buildings and vehicles look engineered at human scale. Show how metal, glass, rubber, ice, soil and water respond differently to light with physically based materials, contact shadows, reflections and atmospheric depth.
- Replace blocky silhouettes and toy-like proportions across scenery, pets, bots, Lumi, Juno, ships and pods. Check ground contact, moving joints, hats and attachments throughout motion. Stage arrivals so the player can see Lumi and the way forward on both first landing and Continue.
- Show the repair in the world. Remove junk, blend restored surfaces into the surroundings and let vegetation recover naturally. Watch player and bot completions from ground level and Juno. Keep effects readable without hiding the terrain.
- For each planet, compare matched gameplay stills and motion before and after changes at player height and in Juno, dirty and restored, day and night, on low and target presets. Record the save, camera, build, settings, performance and unresolved defects. Review these alongside the native Windows and macOS playthroughs before release.

## Performance and cleanup across all five worlds

Measure cold start, Continue, travel, save time and the longest frame on Mac and Windows. Compare identical routes before and after changes, including a busy late save, idle bases and Juno at maximum zoom. Record CPU and GPU frame times, memory, storage and load stalls on low-end hardware. Prioritize measured bottlenecks. Remove duplicate processing, dead code and unused assets after checking scene references, dynamic loads, exports and old saves. Keep gameplay and accessibility tests green. A headless accelerated run cannot certify native performance.

## Next playable milestones

1. **Find the way without help.** Start with a name before the film. Explain what Lumi carried, what happened to the Cradle and why healing a street brings home closer. Give one short active goal with a reason, a world target and an action. Demonstrate pickup, bale, incinerator, first useful self-upgrade and parts through junk. Only Lumi and the dedicated Parts Finder find Parts. Verify Lift I within 80 m. Teach Juno, flags, music, Codex, Locker and crew at first use. Let the player replay a missed hint. A new player should be able to explain what to do after stepping away.
2. **Build outward from home.** Clear nearby blocks, unlock more Bay capacity, finish one bank, repair the bridge, then cross. Follow the same place names and borders on foot and in Juno. Play Landing Yard → Garden Row → Gantry Works → Signal Heights → Fairground → Stack Works on earned saves with no debug skips. Record where the prompt was lost, a turn required guessing, or income forced idle waiting. Include the return home, both bridge states and old saves. Measure normal active time to 15% against 3½–5 hours separately from accelerated tests.
3. **Make automation a reward.** Check paid timed builds, returning to release, one paid overflow per Bay, the Fabricator's upgradeable builder and safe budgets on reload. Follow assigned cleaners around new equipment. Finish each connected order independently, notify once and continue next door. Keep haulers useful without replacing cleaners. Test nearby-water skimmers, rescue calls, trade multipliers and short away trips. Later worlds earn the magnetizer and automatic tools.
4. **Give each trip a reason.** Link a clue, a visible landmark, a physical find and a Codex memory. Vary short detours among relics, CDs, paints, friends, lost bots and optional beetles. Keep incidental signals off the compass. Teach first CD playback and a broken disc's limits. Verify random playback only uses unlocked tracks. Keep receiver playback separate from Locker styles. A robot must leave a placed paint for Lumi. Show the next unlock and its small benefit. No required rare rolls or real-time deadlines.
5. **Finish each chapter.** Play arrival, first local upgrade, midpoint, departure, return and the final remaining hex. Verify the 15% travel rule, next destination, persistent progress and one reason to return. Save before and after transitions. Return to 100% on all five planets, including outliers. Check the last seed, the Mk VII at Landing Yard, homecoming and credits with earned fuel and power. Return to free play without losing achievements, replayable films or album photos.

## Story and visual checks at the play camera

These are targets to verify or build. A screenshot alone cannot pass a chapter.

Compare identical gameplay views before and after each art pass. At Lumi height check for boxy vegetation, abrupt lawn edges, blank facades, repeated junk and missing contact shadows. Check midday, dusk and the lowest supported preset alongside the target preset. Record draw calls, triangle counts and frame time. Keep fixture captures for debugging only.

| World | What Lumi learns and does | Visual review and discovery target |
|---|---|---|
| Verdance | Rescue the seed cargo, meet WREN and Juno, rebuild the route home. Who left five buried worlds? | Repair entire streets, pavement, windows, signs and gardens. Remove stranded appliances. Return wildlife only after a district heals. Follow a ferry keepsake to music from before the collapse. |
| Ochre | Discover what the miners abandoned. Recover power at the mirrors and hear a call over the sea. | Wind-scoured stone, fine sand and sun-bleached metal. Break up tiled sand and visibly ground heavy equipment. Trace a maintenance log to a mirror. |
| Tidewell | Trace the unanswered call to the living mangroves and restart fuel production. | Check pier supports, shore setbacks, floating junk, waterline, foam and skimmer deliveries. Restore the roots around an old radio. |
| Rime | Discover where the heat went. Recover fuel and trace the mining orders. | Inspect the sharp dark streaks and mirror-bright blue ground in the landing capture. Check ice normals, depth and specular response in motion. Reveal warm springs and a record beneath the frost. |
| Anvil | Find the counting robot, restore the reactor and choose to bring the Cradle home. | Separate rust, slag, soot and warm practical lights. Check repeating plates and orange haze. Give the final ledger and reopening foundry a quiet payoff before launch. |

## Visual and interaction standards

- Review paired dirty, partly clean and restored shots at identical camera, time and quality. Inspect close, normal, Juno and skyline views in motion. Check contact shadows, scale, tire clearance, debris grounding, collisions, silhouette repetition, texture seams and transitions across chunk boundaries. Use roughness, shadows, reflections, atmospheric depth and subtle light bounce within measured frame budgets. Keep the Mac-compatible renderer usable.
- Replace mascot proportions with anatomical bodies, articulated feet, restrained eyes, believable fur and fitted hardware. Inspect every hat while sitting, running and turning. Check paws against slopes and the preview floor. Compare animal encounters, Locker and follower views.
- Use concise typography on smoky glass. Reserve amber for goals, cyan for chosen flags and distinct icons for home and crew. Space labels by actual width. Use compact selectors, visible previous and next arrows and checked toggles with large enough hit areas. No emoji. Keep the game legible behind menus, prevent HUD bleed, and test keyboard, mouse and controller at small sizes and large text.
- Profile startup, progress feedback, crash film, camera turns, Juno pan, dense cleanup and build completion on actual hardware. Test both quiet and loud playback, reduced motion, frame pacing and readable prompts.

## Evidence required before release

For each open item record commit, platform, world, starting save, input path, result, remaining risk and linked capture or test. Mark simulated, rendered and native results separately. Recheck previous failures on the final integrated build. Run fresh and upgraded saves, interruption during payment, Continue, accessibility, Steam offline and controller tests on native macOS and Windows. Keep a reversible installer and prove a clean installation. Leave release status open until the walkthrough, blind playtests, story, optional completion, visual defects and platform checks are resolved. Do not publish automatically.

## Realism review for each world

- Photograph from player height at dawn, noon and night. On Rime separate soft snow, crust, blue ice and buried steel. Check the ground under the player on arrival and after circling the camp. Test the existing flurries before adding more. Try short wind-driven dust fronts on Ochre. Preserve the route, visibility, reduced motion and low-end frame budget.
- Inspect every human-made family up close, including streets, stations, windows, vehicles, bridges and small props. Use wear where feet, wheels, sun, salt and gravity would leave it. Check supports, scale, contact shadows and repeated textures. Compare the repaired state from exactly the same camera.
- Review Juno with every shell, hat, initial, light and moving accessory during flight and celebration. Photograph pet hats from both sides in motion. Reject floating seams, obscured eyes, spherical cheeks and plastic coats. Use real animal proportions and species-specific silhouettes.
- Keep the map, world and compass consistent. Review against snow, sky and dark streets with overlapping destinations and large text. Keep motion behind the Locker subject and honor reduced motion.

## Night skies and reasons to explore

Keep the sky grounded in the current world and its suns. A rare sky should be memorable without a pop-up or a task. Keep some nights quiet. Check a clean and a dusty night, reduced motion, a reload, dawn, a flight, and cloud and moon occlusion. Compare night screenshots with the same camera on consecutive rotations. Keep the path, scale, tools, and companion visible in play.

| World | Sky direction | Landmark and reward to test or build |
|---|---|---|
| Verdance | Emerald curtains over the city's silhouette on active nights. Bring out the galaxy as the air clears. | A rooftop observatory overlooking the restored lights. Recover a recording of the last clear night. |
| Ochre | Copper twilight and occasional windblown dust. Give the twin suns space. | A wind-carved mountain pass through the mirrors, marked by old maintenance lights and a paint cache. |
| Tidewell | Turquoise sky, moonlit shallows and luminous plankton that trace the shoreline. | Follow exposed pools to a tidal vent, with a sheltered route to a field log. |
| Rime | Violet flares, the ringed giant and intermittent gusts of snow. | Build on the thermal springs with mineral terraces, steam, geysers and snow shadows. Time a plume with a recovered heat pump. |
| Anvil | Ember skies with occasional meteor trails and silhouetted orbital debris. | A volcanic caldera with a safe rim route to a foundry lookout. Let cooling slag reveal the final ledger. |

These are design options. Check existing places before adding geometry. Favor recognisable silhouettes, credible materials, short optional discoveries and a clear path back to work. No mandatory waiting for night or a rare event. Do not attach a gameplay reward to every visual effect.

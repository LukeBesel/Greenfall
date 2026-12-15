# Greenfall art direction (track A0)

The owner, 8 Dec: "Perfect the vibe and feel / looks. Moon sweeper vibes but don't make it feel like AI. Like a professional
sci-fi game to clean up this planet." Every art, screens and film track follows this page. If your work and this page disagree,
this page wins; if this page is wrong, tell the main session and it is changed here, not worked around.
Rulings since the first issue are marked in place; the log is at the end.

Targets the owner approved: `art/concept/world_target.jpg` (the world), `art/concept/lumi_concept.png` (Lumi).
Frames of the game as it is (8 Dec tour, software GL, Low, 960x540): `docs/art/review/base/`. Re-render the same tour on any
branch with `tools/art_shots.sh OUT play lake_day lake_dusk lake_night far title film`.

## 1. The one-line look
**A quiet, wet, worn harbour town at low sun, a small clean robot, and a tidy patch that grows.** Real materials in real light.
Almost everything is a muted neutral; colour is spent on four things only (section 4).

What we take from *Moon Sweepers* (a 2026 co-op game about cleaning the Moon; reviewers call it "wonderfully relaxed",
"peaceful", its land "mostly empty ... and that works in its favor", its reward "watching a dusty patch of ground become
completely clean", its growth from a toothbrush to rovers and robot vacuums): the **mood and the job**, none of its assets.
1. Emptiness is good. Calm frames, long sight lines, few things moving.
2. The clean patch is the reward. Dirty and clean ground must differ at a glance, from far away, at every hour.
3. Honest machines. Each one visibly does one job, and bigger ones do it visibly better.
4. No hurry, no shouting. No bursts of toasts, no jokes on signs, no rainbow.

## 2. Palette (sRGB; measured from the target picture)
| Role | Value | Notes |
|---|---|---|
| Asphalt, lit / shade | `#55453d` / `#3b3634` | the main ground of the dirty town: dark, damp, warm grey |
| Paving slab, concrete | `#8c7671` | pads and quays; never lighter than `#a09088` in sun |
| Brick, stone | `#6b4a40` to `#433939` | low saturation; no orange or pink walls |
| Cardboard, paper, old plastic | `#6c5033`, `#a8875f`, `#b8a98c` | junk is beige, grey and brown first; a few faded reds and blues |
| Rust, wet wood | `#8a4a2a`, `#4a3c30` | |
| Water on screen, day / dusk / night | `#656866` / `#3c4658` / `#1c2a44` | cold grey-green, never brown or khaki; always shows the sky |
| Water body colour, noon: dirty / half / clean | `#4a5350` / `#3f5a5e` / `#2f5f6c` | the shader's own colour before the sky is mirrored; dusk: `#333a40` / `#2c3d4a` / `#263f52` |
| Scum (dirty water only) | `#7a7868` film | a thin matt surface film in patches by the shore: 35% opacity at most, 15% of the water at most when dirty, 5% half clean, none clean. Never a body colour |
| Living green: shade / mid / lit | `#3d5a2a` / `#5c7a3a` / `#8fa24e` | olive and moss, never lime; flowers are small and few |
| Hardware shell (Settler white) | `#d9d2c4` | warm off-white; never pure white; stained from the ground up |
| Hardware dark (graphite) | `#2b2d30` | frames, joints, rubber, visor surrounds |
| Hardware band (service orange) | `#d9772b` | ONE band or panel per machine; the ark, pod and shuttle already have it |
| Old-town enamel (teal) | `#6f8f84` | the Settlers' street furniture and bench only, chipped and rusted |
| Sky warm / cool | `#cda287` / `#7f8ea6` | the horizon is the brightest band at every hour |

Numbers every play frame must meet (`tools/frame_stats.py`): day mean 85-125, saturation 0.25-0.38, ground band 55-100;
dusk mean 60-95, ground 40 or more; night mean 40-65, p5 10 or more, ground 35 or more; crushed and clipped under 0.5% each.
The ground numbers are for hard ground (paving, asphalt, pads). Soil and plants are darker by nature: cleaned ground reads 30 or more at
dusk and 28 or more at night, and gets there from the damp earth mirroring the sky and the low sun raking it, not from a brighter fill.
The sky is not exempt from the saturation limit: zenith at noon about `#5880ba`, never a cobalt `#1f72cc`.
Nothing in the world is more saturated than S 0.6 except the accents of section 4, small flowers and lit lamps.

## 3. Materials: eight, used everywhere
1. **Painted metal** (shell white, teal enamel): roughness 0.45-0.6, chips at edges show dark primer then steel, dirt climbs from the ground.
2. **Bare and dark metal** (graphite, steel): roughness 0.35-0.5, the only place for sharp highlights.
3. **Rubber and soft seals**: roughness 0.9, value under 40. Tyres, treads, bumpers, joint boots.
4. **Glass and visor**: dark, glossy, shows the sky. Lit only where something is on.
5. **Concrete and asphalt**: dark, damp, with puddles; cracks and painted marks carry the detail, not a noise texture.
6. **Brick and stone**: real size (a brick is 21 cm), mortar depth, staining under sills. One texture scale per wall.
7. **Wood, cardboard, paper, cloth**: matt, warm, sagging and torn. The only soft things.
8. **Leaf and grass**: lit by the sun like everything else (no unlit or glowing leaves), darker underneath, moves a little.

A surface that is none of these (holo fence, neon, glowing noise, flat untextured colour) needs a reason written in its commit.
Texel size is one: about 256 px per metre near the camera. A sharp prop on a blurred wall, or a tiling speckle, reads as fake.

## 4. Accent colours: four, each with one meaning
| Colour | Value | Means | Allowed on |
|---|---|---|---|
| **Cyan** | `#3fd6e6` | **Lumi** | Lumi's eyes, ear rings, hover glow, her scoop beam. Nothing else in the world: not workers, not fences, not plumes, not UI chrome. |
| **Amber** | `#ffb342` (UI gold) | **Your next step / you can use this** | the ONE guide beam, its ground ring and arrows, the prompt key, the goal card's mark, the selected button, WREN. Worker robots' running lamps. |
| **Signal red** | `#e2472f` | **No / danger / too heavy / low power** | warnings only. Hazard stripes are paint (dull yellow `#b89a3a` and black), not an accent. |
| **Living green** | section 2 | **Clean** | plants, and the "clean" number and bar. No green lamps on machines. |

Violet and magenta are retired from the world and the interface (the guide arrows on the ground are violet today: they turn
amber). The Locker's colour designs (Bolt, Sprout, Pixel, Nova, Patch) recolour Lumi only, never the world's signals.
One guide at a time: one beam, one ring, one trail. A second beam, a white beam or a boxed-in holo wall is a fault.

## 5. Light
One warm key, a cool fill from the sky, and warm bounce from the ground. Never a flat grey ambient. See `studio/BARS.md`.
- **Day** (the default hour is mid-morning, not noon): sun about 35 degrees up, key `#fff0d8`, shade `#8fa0b8` at 35-45% of the key.
  Shadows are long enough to model the junk. Haze takes the far town to the horizon colour by 400 m.
- **Dusk** (the game's best hour: the target picture): sun under 12 degrees, behind the scene where the camera allows; key
  `#ffb070`, shade `#4a5a78`; puddles mirror the sky; lamps and windows come on and are warm (`#ffc98a`).
- **Night**: a moon key `#9fb4d8` strong enough that the ground reads (hard ground 35 or more), Lumi's own cyan and the pod. Owner rule
  ([world3], planet/street_power.gd): nothing in a town works when Lumi lands. Street lamps, neon and string lights start dead and come on when
  their hex reaches level 4 or the hub level 3. So warm light at night comes ONLY from what the player has fixed or built: the mended workbench's
  lamp, a built machine, a powered lamp throwing a real pool. The picture to aim for is a dark moonlit town with one warm fixed thing in it, then
  more as the player works. Black water and black ground are still faults; an unlit lamp is not.
- A light that is on has a fixture you can see. Emissive strips are thin and few: at most three lit things per machine.
- The camera is never pointed at 40% pure black or pure white (`play_field_dusk` is: 44% crushed).

## 6. Shapes
**Machines** (Lumi, workers, bench, bin, Bot Bay, Locker, shuttle, pod, ark): chunky rounded boxes on visible running gear.
- Three masses at most, big-medium-small. 2-4 cm chamfers and a panel gap you could get a fingernail in. No spikes, fins or greebles.
- You can see how it works: the wheel or pad on the ground, the hinge of the lid, the ram that lifts, the hose that feeds, the
  hatch that is serviced. If a part does nothing, remove it.
- Livery is the same on everything the Settlers built: shell white, graphite, one orange band, one stencil number or name in
  graphite (a plain condensed sans, all capitals). Wear at edges, dirt from the ground up.
- Size says tier: a better machine is bigger and has a bigger working end, not more lights.
- Lumi matches `lumi_concept.png` ("Aurora"): round helmet, black visor, two cyan eyes, small body. She is the cleanest thing on
  the planet and always reads against the ground (rim light or her own glow at night).

**Town**: a low brick-and-stone harbour town that people lived in.
- Near buildings are 2-5 floors, floors 3.2 m, windows set in 15-25 cm with sills and lintels, ground floors with doors, awnings
  and shop fronts. Towers stand only in the far haze. No texture stretched or rotated across a wall, no window pasted at an angle.
- History, not decoration: stains, ivy, pilings, railings, plain painted signs with real words. No murals of flowers and
  rainbows, no bunting in six colours, no billboards that look like stickers.
- Junk is things you can name (monitor, case, crate, bottle, cable, tyre, bag) in heaps with clear ground between them, sunk a
  little into the dirt. Not an even carpet of pale squares to the horizon.
- Clean ground is a different material from dirty ground: after the sweep, dark damp earth with first moss; then low
  grass in drifts with bare soil showing; then shrubs and a few trees. Growth is in clumps, never an even lawn of spikes.

## 7. Interface
- **Lucas, 15 Dec 2026:** smoky glass + cyan is THE interface look (it replaces MachineKit painted steel). The "no cyan in interface chrome" line below is out of date and is being reworked with the machine-screens restyle; until then, follow the smoky-glass panels ChatGPT built.
- One language: graphite glass panels (`UITheme.PLUM`), a hairline border, cream text (`CREAM`), amber for the one thing to do.
  No cyan in interface chrome (it is Lumi's), no blue subtitle labels, no gradients, no glow, no rounded-toy buttons.
- In play: the cube count (top left), ONE goal card (top right, two short lines at most), the hotbar, one prompt at Lumi's feet.
  WREN speaks one line, 60 characters or fewer, said once. Never two messages at once; a toast and a WREN line never overlap.
- Text is always whole words. Scrambled or "decoding" glyphs on a line (`play_yard_dusk`: "so we can 1$/k a0%") read as a bug.
- World labels (a base's name, "HEX THRIVING") appear once, small, and leave; they never sit over the prompt or Lumi.
- Icons: one stroke weight, one grid, drawn as the real object's outline. Numbers use the same font as text.
- Screens (workbench, Bot Bay, Locker, map): the object is the hero, lit like the world, on the left; choices on the right;
  one amber button. A child should need the picture, not the words.

## 8. Effects and motion
- Fewer and heavier. One effect answers one action. Nothing loops in view unless it is a machine working.
- Dust is warm grey and low; water spray is white and short. No sparkles, stars, confetti, rings of light or screen flashes.
- The sweep leaves a trail: the strip Lumi cleaned is visibly darker and cleaner than the ground beside it. This is the game's
  main feedback and gets the effort; pick-up pops and number flights get almost none.
- Engines burn warm (white core, orange edge, grey smoke). No cyan cones.
- Beams: thin, soft, amber, one at a time, fading as Lumi gets within 30 m. Rings on the ground are painted light, not tubes.
- Motion has weight: ease in, overshoot a little, settle. Nothing pops in, slides or snaps. Animals and robots keep still often.

## 9. Do not (each is in the game today; frames in `docs/art/review/base/`)
| # | Do not | Seen in |
|---|---|---|
| 1 | Rainbow flower murals, billboards and six-colour bunting: the loudest things in every town view, and off the palette | `play_yard_noon`, `far_locker`, `far_bot_bay` |
| 2 | Junk as an even confetti of pale squares to the horizon, on pale sand | `play_street_b_day`, `lake_day`, `far_pad` |
| 3 | Four signal colours at once: white beam and ring, yellow beam, violet arrows, cyan holo fence | `play_yard_dusk`, `play_yard_night` |
| 4 | Speckle-noise textures that tile (pad slabs, far-base paving, the lake hut's rust) | `play_yard_noon`, `far_rocket`, `lake_day` |
| 5 | Neon lime grass in even spikes; leaves that glow white at night | `play_green_day`, `play_green_night`, `play_green_wide` |
| 6 | Crushed dusk and night: black water, black ground, blue-only streets | `play_field_dusk`, `play_street_c_dusk`, `play_yard_night` |
| 7 | Walls with stretched or rotated textures and windows pasted at angles | `play_street_a_day`, `play_street_b_day` |
| 8 | Toy-clean, flat-shaded sets beside realistic ones (the ark's dome room against the town) | `film_ark_002590`, `film_ark_004750` |
| 9 | Text over text, scrambled subtitle glyphs, labels on top of the prompt | `far_rocket`, `far_bot_bay`, `play_yard_dusk` |
| 10 | Signs as props without sense: a rusted round sign as large as Lumi in the camera's way | `far_rocket` |

## 10. How work is judged
Render the tour on your branch, put your frame beside the same view in `docs/art/review/base/` and beside
`docs/art/review/target_world.jpg`, and ask: is it calmer, is the palette tighter, can I name every object, does it meet the
numbers of section 2, is every accent used for its one meaning? A0 reviews each push and sends numbered findings, worst first.
Nothing here has been seen on a real GPU (Metal, Forward+, High): colours and values are judged on software GL at Low.

## Rulings log
- 9 Dec: cleaned ground at dusk (asked by the integrator for A2 and A4). A2's dark damp earth stays as it is; the dusk fill is not raised
  (the yard would over-lift); the bible's floor for soil and plants is 30 at dusk, 28 at night (section 2). A4 reaches it with sky
  reflection on the damp earth and puddles and a raking warm key, as in the target picture.
- 9 Dec: polluted water is cold grey-green with scum only as a thin surface film; it clears to a blue-grey teal as the land round it is
  cleaned. Values in section 2. Brown-olive body colours are out.
- 9 Dec: the noon sky's zenith is inside the saturation limit (section 2).
- 9 Dec: the guide's colour is NOT settled. The owner calls it "the purple beam"; the integrator has asked the owner (violet or amber). Until the
  answer, the guide stays violet, one constant, and section 4's amber row applies to the interface only. Its shape rules stand whatever the
  colour: one guide at a time, thin, soft, fading 25 m up and as Lumi comes near; no white beam, no flat arrows stuck to the screen edge.
- 9 Dec (integrator, an owner rule): the start town is unlit by lamps at night by design; warm light is earned (section 5, Night). Review 4's
  item 3 is judged on that basis: the fault is that the fixed workbench and the built machines throw no warm pool, not that the lamps are dark.

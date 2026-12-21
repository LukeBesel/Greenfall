# Greenfall opening: shared brief for the Blender helpers

(Copied from the lead session's scratch on handover, 8 Dec 2026. The "/tmp/claude-0/..." scratch paths it names no longer exist on a new machine: use any scratch dir. Helper output folders are as named in docs/ext/opening_handover.md.)

Repo: /home/user/Greenfall (Godot 4.7 game). DO NOT run any git command that changes state (no commit, checkout, stash, push,
branch). The lead session commits. Write ONLY inside the folders your prompt gives you. Never edit existing repo files.

## The game, the mood
Lumi, a small robot, lands on Verdance, a polluted planet, and cleans it up with robot crews. Calm, lonely, satisfying,
professional sci-fi ("Moon Sweepers" mood: quiet emptiness, honest machines, the clean patch is the reward).
The owner wants: polished, professional, original; NOTHING that looks AI-made. Calm: no busy effects, no gold rings, no
sparkles, no lens-flare spam, no god-ray overload, no purple/magenta, no neon, no rainbow. Empty space left empty.
The start town has NO lake in its middle. It is a harbour town on the ocean.

Approved targets (look at them with the Read tool): art/concept/world_target.jpg (the world; ignore its purple beam and
bunting: those are banned), art/concept/lumi_concept.png (Lumi = "AURORA", top-left), art/concept/aurora_portrait.png.

## Art bible (binding; full text: `git show origin/art/direction:docs/ART_DIRECTION.md`)
Palette (sRGB): asphalt lit/shade #55453d/#3b3634; paving #8c7671; brick #6b4a40..#433939; cardboard/paper/old plastic
#6c5033 #a8875f #b8a98c; rust #8a4a2a; wet wood #4a3c30; water day/dusk/night #656866/#3c4658/#1c2a44 (grey-green,
always reflects the sky); living green #3d5a2a/#5c7a3a/#8fa24e (olive/moss, never lime); hardware shell #d9d2c4 (never pure
white); graphite #2b2d30; service orange band #d9772b (ONE band per machine); sky warm/cool #cda287/#7f8ea6 (the horizon is
the brightest band).
Accents, each with ONE meaning: cyan #3fd6e6 = Lumi ONLY (eyes, ear rings, hover glow, scoop beam); amber #ffb342 = the one
next step; red #e2472f = danger only; green = clean/plants. Nothing else in the world is cyan.
Light: one warm key, cool sky fill, warm ground bounce; never flat grey ambient. Dusk (the game's best hour): sun under 12
degrees, key #ffb070, shade #4a5a78, puddles mirror the sky, a few warm lamps #ffc98a. No crushed blacks (<0.5% pixels at 0),
no clipped whites (<0.5% at 255).
Machines: chunky rounded boxes, 3 masses max, chamfers, visible running gear, livery = warm white + graphite + one orange
band + a plain stencil. Wear at edges, dirt climbs from the ground.
Junk: nameable things (monitor, crate, bottle, cable, tyre, bag, cardboard) in heaps with clear ground between them, sunk a
little into the dirt. Not an even confetti carpet.
Effects: few and heavy. Dust warm grey and low. Engines burn warm (white core, orange edge, grey smoke). No cyan cones.

## Reusable game assets (import with bpy.ops.import_scene.gltf)
- art/models/aurora/aurora.glb: Lumi (the in-game model; use it so the art matches the game). Check its scale/orientation.
- art/models/ship/ark.glb (the ark, the big colony ship in orbit; build script build_ark.py describes it; keel with the
  escape-pod rack underneath), art/models/ship/ship.glb (+ ship_points.json, build_ship.py: the rocket/pod family).
- art/models/junk/junk_kit.glb; art/vendor/polyhaven/models/* (CC0 props: crates, bottles, cables, jerrycan, microwave,
  street lamp...); art/vendor/polyhaven/textures/* (CC0: asphalt_02, worn_asphalt, road_damaged, red_brick, brick_wall_02,
  concrete_*, rusty_metal_*, corrugated_iron, damp_sand, dirt, ...). Look inside each for the map files.
Modelling your own geometry procedurally in bpy is expected; reuse is a shortcut, not a rule.

## Tooling
- `python3 script.py` with `import bpy` (Blender 5.3.1 as a Python module, already installed). Blender 5 API: EEVEE does not
  run here; use CYCLES on CPU. The machine has 4 cores and ANOTHER helper is rendering at the same time: set
  `scene.render.threads_mode='FIXED'; scene.render.threads=2`. Use the OpenImageDenoise denoiser
  (scene.cycles.use_denoising=True) and modest samples (stills 128-256 at final size; animation 24-48 at 640x360).
- Colour management: AgX (Blender default) or Filmic-like look, "Medium Contrast"/"Base Contrast"; keep values inside the
  bible's numbers. Check every image you make: open it with the Read tool and LOOK at it critically, like an art director.
  Iterate until it is genuinely good. Compute stats (mean, crushed %, clipped %) with PIL/numpy.
- ffmpeg is on PATH. Clips: MP4 H.264, yuv420p, crf 23, `-movflags +faststart`, 24 fps, <= 2.5 MB each; plus a GIF of the same
  clip at 480 px wide, 12 fps, palettegen/paletteuse, <= 4 MB.
- PIL and numpy are available in python3.
- Keep every Blender script you write in your `source/` folder so everything can be rebuilt (no .blend files in the repo).
  Scratch renders and frames go in your own scratch dir under /tmp/claude-0/s/546101069151/scratchpad/<your-name>/.
- Size budget: your committed outputs in total <= 25 MB. Paintings/key art as high-quality JPG (q 90-92); things that need
  alpha as PNG; HDR sky as EXR (half float, zip/dwaa) plus a small JPG preview.

## The opening (the lead is writing the full storyboard; these are the shots your images illustrate)
"Landfall", about 55 s. Calm. Music: slow, sparse piano and a soft pad; no drums. Sound: wind, water, metal ticking.
S1 0:00-0:04 Black. One low note.
S2 0:04-0:12 LIMB. Verdance from high orbit at sunrise: the sun breaks over the planet's limb; the atmosphere is a thin
   dirty amber-brown band (polluted haze), not blue; continents grey-brown and ochre with scarred towns and dark ocean; thin
   cloud. The ark, small and dark against the planet, drifts across. Very slow push-in. Title card fades in 0:06, out 0:11.
S3 0:12-0:18 KEEL. Under the ark's keel: a clamp releases; the pod (warm white, graphite, one orange band) drops away in
   silence, turning slightly; the planet fills the frame below.
S4 0:18-0:25 DESCENT. Beside the pod as it falls into the upper cloud deck: a soft orange heat bloom on the shield, a thin
   grey smoke trail, clouds parting to show a coastline with grey-brown towns and the ocean.
S5 0:25-0:31 HARBOUR. Below the cloud: wide aerial of the harbour town at low sun. Brick and stone town on a curved quay,
   pale drifts of trash on the quays and streets, the ocean on one side, a breakwater, cranes. The pod small, under a
   drogue chute, retro thrust (warm) for the last metres.
S6 0:31-0:35 TOUCHDOWN. Ground level on the quay. The pod settles on its legs; warm grey dust rolls out low; steam ticks.
S7 0:35-0:39 EYES. Dark cabin. Two cyan eyes open. (The only cyan so far.)
S8 0:39-0:47 FIRST LOOK. Lumi rolls out of the hatch. Over the shoulder, then a slow crane up: wet asphalt quay, heaps of
   nameable trash, the ocean on the left, the town in dusk haze, the old workbench far off.
S9 0:47-0:53 FIRST STEPS. Low, close: Lumi glides to a crushed can, a thin cyan scoop beam lifts it; under it a small
   rectangle of clean, dark, wet asphalt. That is the game's reward in one image.
S10 0:53-0:57 HANDOFF. The camera glides to the play camera behind Lumi; the single amber guide marks the workbench.

## Added later (helpers 3-5)
- Five helpers now share 4 cores. Helpers 3-5: `scene.render.threads_mode='FIXED'; scene.render.threads=1`, and keep test
  renders small (480x270) until the composition is right.
- Read-only git is fine (`git show origin/art/direction:docs/art/review/base/play_yard_dusk.jpg > /tmp/.../x.jpg`,
  `git ls-tree`), nothing that changes the repo.
- The owner's two references (the vibe to match): art/concept/world_target.jpg (golden low sun through broken cloud, wet dark
  asphalt with sky-mirroring puddles, nameable trash in heaps, brick harbour town with ivy, the ocean right beside the quay,
  one warm guide light) and art/concept/lumi_concept.png (AURORA: chunky, cute, stained warm-white shell, glossy black visor,
  big cyan crescent eyes, cyan ear rings and hover ring, warm rim light, floating dust). Match that mood and finish quality,
  minus the banned items (purple beam and ring, bunting, rainbow flowers; amber is the only guide colour).

# Opening round 2: make it genuinely good (9 Dec 2026)

The owner looked at round 1 and said: "Lumi won't look like this though, right? Really focus on improving the starting
animation. Go crazy and make it good." Round 1 gave stills and rough previz. Round 2 makes the 57 s "Landfall" opening as
real, rendered, moving shots, with the real Lumi in every one.

Read first: `docs/ext/opening_brief.md` (palette, rules, tooling), `docs/ext/opening_storyboard.md` (shots S1-S10; section 8
corrects camera numbers), `art/ext/opening/README.md` (what exists). Look (Read tool) at `art/concept/world_target.jpg` and
`art/concept/lumi_concept.png`: the finish the owner wants.

## Non-negotiables for round 2
1. **The real Lumi everywhere.** Every shot with Lumi uses `art/ext/opening/lumi/build_lumi.py` (the film model built from
   the game mesh, shaded to the concept; see its README and `renders/hero_studio.png`). Import its functions or append from
   `lumi_film.blend`. No stand-ins, no simple spheres, no other Lumi.
2. **One pod.** `art/ext/opening/source/shared/pod.py` (owned by the ground helper) builds THE pod after
   `story/escape_pod.gd` (`PROFILE`, `_build_fins`): warm white `#d9d2c4`, graphite heat shield, one orange band, a hatch that
   opens. Everyone uses it. Until it exists, use a placeholder and swap it in.
3. **Motion, not slideshows.** Shots are rendered frame by frame (no ffmpeg frame interpolation): 960x540, 24 fps, Cycles CPU,
   low samples (16-32) + OpenImageDenoise, `threads=1` (4 cores shared by three helpers). Use simplified scenes, instancing,
   culling, and camera-only animation where possible so a frame renders in under ~20 s. Moving things have weight: eased
   starts and stops, small overshoot, nothing linear.
4. **Look.** Golden low sun through broken cloud, wet dark asphalt with puddles that mirror the sky, nameable trash in heaps
   with clear ground between (not dunes, not a sand-coloured carpet), brick harbour town, the ocean beside the quay.
   Values: no crushed blacks or clipped whites (<0.5%). Not monochrome brown: cool sky fill vs warm key. Calm. No banned
   items (purple, rainbow, bunting, lens flares, gold rings, neon).
5. **Critique your own frames hard** (Read tool, like a film art director) and iterate. Round-1 faults to fix: trash reads
   as sand dunes; S4 descent has flat layered clouds and a cartoon hole shadow; night ground looks like snow; frames too warm
   and monochrome; buildings plain up close.

## Output layout
- Final shot clips: `art/ext/opening/film/sNN_<name>.mp4` (H.264, yuv420p, crf 20, 24 fps, 960x540, exact shot duration from
  the storyboard), plus a poster frame `sNN_<name>.jpg`. Frames themselves stay in scratch (`/tmp/gf2/<helper>/`), not git.
- Scripts in `art/ext/opening/source/<helper>/` (or `source/shared/`). No new .blend files.
- A `README_<helper>.md` in `art/ext/opening/film/` listing your shots, render settings, frame time, and honest weak points.
- Never run git commands that change state; the lead commits. Write only inside your own folders.

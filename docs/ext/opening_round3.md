# Opening round 3: the real story, landing in the real start (9 Dec 2026)

The owner watched round 2's `landfall_v2.mp4`: "The animation looked much better, but it doesn't follow the story of him
leaving because they were attacked. Also they should land in the starting space: the animation landed by a river, then on
the starting pad he just teleported there. Make sure the animation follows the story but the quality is great."

So round 3 drops the 57 s "Landfall" story and films **the game's own story**, shot for shot, from the shot table the game
already plays (`data/intro_shots.json`, `story/intro.gd`, docs/ADJUSTING.md "The opening film"). It ends where the game
starts: the pod crashes in the start yard (`story/crash_site.gd`: a scorched furrow, a ring of thrown dirt, the pod sunk in
and leaning back, thin smoke, sparking panels), and the last shot hands off to the game camera in that same yard. There is
no harbour and no river in this film.

Binding: `docs/ext/opening_round2.md` (real film Lumi from `art/ext/opening/lumi/build_lumi.py` in every shot at
`gset.LUMI_SCALE`-style consistent scale; THE pod from `art/ext/opening/source/shared/pod.py`; frame-by-frame rendering, no
interpolation; 960x540, 24 fps; look rules; critique your own frames), plus `docs/ext/opening_brief.md` (palette, rules).
Plate tricks are welcome where they look as good (render a static plate once, move the camera in 2.5D, composite moving
elements per frame): round 2's S2 did this.

## Music and timing
`audio/songs/fall_of_lm1.mp3` from film 0.0 s. Its three hits are at **2.5 s** (the title comes in), **41.5 s** (the dome
breaks) and **76.5 s** (the pod hits the ground). Shot lengths below are the game table's; keep them exact so the hits land.

## The shots (film time, length, what we see, WREN's line as a subtitle)
| # | id | start | len | Picture | Line |
|---|---|---|---|---|---|
| 1 | planet | 0.0 | 7.4 | Dead Verdance from orbit, the ark small above it. Title wordmark in on the 2.5 s hit. | |
| 2 | window | 7.4 | 6.5 | Inside the ark's garden dome (the seed vault): Lumi at the curved glass looking down at the brown planet. | "Still no green down there, Lumi." |
| 3 | ark | 13.9 | 7.6 | The ark from outside, its decks lit, sailing slowly above the planet. | "Nothing can grow in all that trash. So the people sleep up here, and we wait." |
| 4 | tend | 21.5 | 8.2 | Lumi tending a tray of seedlings under grow lamps: calm, warm, careful. | "Three hundred years. And you have kept the last plants alive." |
| 5 | omen | 29.7 | 5.5 | A bright streak past the glass; Lumi looks up. | "Lumi. Come away from the glass." |
| 6 | storm | 35.2 | 5.8 | Outside: meteors streak in; the ark's alarm lights come on. | |
| 7 | hit | 41.0 | 2.9 | A strike at the engines; they die (lights out, a flare of fire then smoke). The dome breaks on 41.5. | |
| 8 | breach | 43.9 | 5.6 | Inside: the glass cracks open, air and leaves pour out past Lumi; Lumi grabs the tray. | "The glass is breaking! Take the tray. Get to the pod!" |
| 9 | seal | 49.5 | 5.5 | Lumi carries the tray into the pod; the door seals; the pod sinks out of the room. | "I can't keep you safe here. I have to let you go." |
| 10 | release | 55.0 | 5.8 | Under the keel: the pod drops from the ark (burning, venting). | "My engines are gone. I can't come after you." |
| 11 | apart | 60.8 | 5.0 | From beside the falling pod: the ark, burning and bleeding air, sails on and shrinks away. | "Lumi— I will find you— I will find—" |
| 12 | reentry | 65.8 | 4.5 | The pod burning into the atmosphere. | |
| 13 | sky | 70.3 | 4.0 | Low over the dead town at dusk, the pod streaks down trailing smoke toward the start yard. | |
| 14 | impact | 74.3 | 4.8 | It hits the start yard on the 76.5 s hit: ploughs a furrow, dirt and trash thrown up, a dust wave. | |
| 15 | dust | 79.1 | 4.2 | Quiet: dust settles round the half-sunk pod; smoke; a panel sparks. | |
| 16 | hatch | 83.3 | 5.6 | Dark cabin: Lumi's eyes open (cyan); a low-battery glow; the tray beside her. | |
| 17 | look | 88.9 | 5.6 | The hatch opens; Lumi looks out at the start yard: trash, the town, the old workbench. | |
| 18 | voice | 94.5 | 6.3 | Lumi outside the pod, WREN's broken voice; Lumi looks up at the sky. | "Lumi... it's WREN. Can you hear me? I can hardly reach you down there." |
| 19 | bench | 100.8 | 8.0 | Lumi turns to the old workbench across the yard and floats toward it. | "Fix the old workbench. Pick up trash, find parts, and build a signal tower so we can talk ag—" |
| 20 | alone | 108.8 | 2.6 | Wide: small Lumi alone in the yard. | |
| 21 | handoff | 111.4 | 3.4 | The camera settles behind Lumi into the game camera; the one amber guide at the bench. | |
Total 114.8 s.

## Who does what (three Fable helpers)
- **vault**: shots 2, 4, 5, 8, 9 (inside the ark's dome). Design after `story/space_stage.gd` `_build_vault`/`_build_garden`
  and the round-1 board frames; make it look like a real, beautiful, slightly worn garden dome. The tray after
  `story/crash_site.gd` `_build_tray`.
- **space**: shots 1, 3, 6, 7, 10, 11, 12 (reuse round 2's limb plates, keel, descent, `art/models/ship/ark.glb`; the ark's
  damage after `Intro._ark_wounds` and `story/cradle_ship.gd`).
- **landing**: shots 13-21, all in the start yard (`art/ext/start/build_start_scene.py`, the game's real layout; the crash
  after `story/crash_site.gd`). Reuse round 2's eyes shot (`source/ground/s07_eyes.py`) and S10 hand-off where they fit, but
  everything must agree with the crash (the pod half-sunk in a furrow, not standing on legs).

## Output
`art/ext/opening/film3/NN_<id>.mp4` + poster `.jpg` (NN = shot number, two digits), exact length, 960x540, 24 fps, H.264
yuv420p crf 20, no letterbox and no subtitles burned in (the lead adds both in the cut). Scripts in
`art/ext/opening/source/<helper>3/`. `art/ext/opening/film3/README_<helper>.md` with honest weak points. Frames in
`/tmp/gf3/<helper>/` (scratch). Never run git commands that change state.

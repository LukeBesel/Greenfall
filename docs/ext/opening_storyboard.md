# Opening storyboard: "Landfall" (57 s)

Direction for the opening film and the loading screen. This page and the art under `art/ext/opening/` decide how the opening
looks and sounds. The film's code and shot table stay with their owner (`story/intro.gd`, `data/intro_shots.json`; track G8
in `docs/HELPERS.md`), and so does the loading screen (`ui/loading_screen.gd`, track G5). This page is what they build toward.
Nothing here has been seen on a real GPU: every frame was rendered with Cycles on a CPU, and the music sync was measured as
loudness numbers, not listened to.

| | |
|---|---|
| Panels (one per shot) and animatic | `art/ext/opening/boards/` (`storyboard_sheet.jpg`, `animatic.mp4`) |
| Colour script | `art/ext/opening/boards/colorscript.jpg`, `value_check.jpg` |
| Key art (final look of a shot) | `art/ext/opening/orbit/`, `harbour/`, `lumi/`, `title/` |
| Motion tests, one per hero shot | `art/ext/opening/previz/` |
| Loading screen art and concept scene | `art/ext/opening/loading/`, `ext/opening/` |
| The start yard it hands off to | `docs/ext/start_scene_design.md`, `art/ext/start/` |

## 1. Why a new cut

The film today runs 115 s across 21 shots (`data/intro_shots.json`). A new player waits two minutes before touching a key, and the film
contradicts the art direction in several places. Three of those are visible in the frames in `docs/art/review/base/`
on `art/direction`:

- **Loud** (meteor barrage, the dome shattering, sirens) where the game is quiet.
- **Toy-clean sets**: the ark's dome room is flat-shaded next to a realistic town (`ART_DIRECTION.md` "Do not" 8).
- **It lands in the wrong place**: the bench shot ends on a rainbow mural and an even carpet of pale trash (Do not 1 and 2).

The owner's target picture (`art/concept/world_target.jpg`) is the brief: a wet harbour quay at low sun, trash you can name,
and a small clean robot. "Landfall" gets there in under a minute and spends most of that minute on the ground.

**The story is kept and told quietly.** The ark is old and failing, and WREN, its tired ship's mind, can't land it. So
WREN sends Lumi down in the pod with the last plants to start the clean-up. There is no meteor storm and no explosion: the
danger is that the ship is running out, and the planet looks it. If the owner wants the disaster back, section 6 shows
where a short, quiet version fits.

## 2. Rules for every shot

- **One idea per shot**, and slow cameras: no shot moves its camera faster than a person walking (about 1.4 m/s). The only
  exception is the descent, and there the clouds supply the speed, not the camera.
- **Colour**: space is cold and nearly colourless. Re-entry is the only saturated moment. The ground is the warm grey-gold of
  the target picture. Cyan appears for the first time when Lumi's eyes open (S7), and the single amber guide appears in the
  last shot (S10). No other accent colours.
- **Calm**: no lens flares, sparkles, rings, screen shake, speed lines or flashes. Dust is low and warm grey.
- **Text**: the title card, and at most two subtitle lines from WREN. Both lines already exist and are translated in all six
  languages, so this cut adds no player text.
- **Skip**: any key skips, as today (`tools/check_intro.sh`, `tools/check_rewatch.sh` stay the contract).
- **Letterbox**: keep the 2.39:1 bars (`letterbox_px`). They open over the last shot as the camera becomes the play camera.

## 3. Music and sound

**Music**: `audio/songs/greenfall_main.mp3`, the owner's main theme, from 0.0 s, played from the first frame. Its loudness
was measured in 0.5 s steps (RMS, dBFS; nobody has listened to it here). Its shape fits this cut without editing:

| Song time | What the song does (measured) | Picture on it |
|---|---|---|
| 0.5 s | first note out of silence (+11.6 dB step) | black (S1) |
| 6.0 s | second entry (+6.8 dB) | title card begins to fade in (S2) |
| 11-16 s | first swell, -22 to -14 dB | the pod drops from the keel (S3) |
| 21.5 s | entry (+5.8 dB) | the clouds open on the coast (S4) |
| 29.0 s | entry (+4.0 dB) | the retro burn lights (S5) |
| 34.0 s | entry (+5.1 dB) | cut to the dark cabin (S7) |
| 43-44 s | rise to -15 dB after a dip at 42 s | the crane reaches the top of the reveal (S8) |
| 57.0 s | entry (+3.6 dB) | the hand-off completes (S10) |

From 53 s the song ducks 6 dB under the ambience and fades out by 60 s, and the game's own music director takes over
(`audio/music_director.gd`). Caveat: the owner's songs are Suno free-plan tracks, licensed for non-commercial use only
(`audio/songs/README.md`). A Steam release needs this cue re-made, and the brief for a composer is the same table:
sparse felt piano and a soft string pad, no percussion, in the main theme's key and tempo, with the first swell at 12 s
and the lift at 43 s.

**Sound**: quiet and natural, with no bleeps or chirps. Every name below already exists in `autoload/Audio.gd` or the
ambience (`audio/ambience.gd`, `audio/life_ambience.gd`). dB values are starting points relative to the SFX bus.

| Shot | Sound |
|---|---|
| S1-S2 | nothing but the music: space is silent |
| S3 | the clamp letting go felt through the hull: `clunk` pitch 0.55, -10 dB; `servo` 0.6, -18 dB just before |
| S4 | re-entry as a low, rising rumble, not a roar: `roar` pitch 0.5, -16 dB rising to -9; `whoosh` 0.35, -14 dB as the clouds pass |
| S5 | the rumble falls away; `wind_sea` ambience fades in at -20 dB; the retro burn is `steam` pitch 0.5, -12 dB, held |
| S6 | touchdown: `thud` 0.6, -6 dB, then `hydraulic` 0.7, -12 dB as the legs settle; `steam` 0.8, -16 dB; `waves` comes up to the ambience level; one `bird` (gull) far off, once |
| S7 | inside the cabin the world is muffled (low-pass about 800 Hz on the ambience bus); metal ticks cooling: `tick` 0.5, -22 dB, three of them, irregular (0.0 s, 1.3 s, 2.9 s); the eyes open in silence |
| S8 | the hatch: `hydraulic` 0.8, -10 dB; the low-pass opens over 1.0 s as Lumi rolls out, and the harbour is there: `waves`, `wind_sea`, `amb_creak` (moored metal), `amb_buoy` once |
| S9 | `scoop` and `beam_hum` at their game levels, so the first scoop in the film is the same sound as every scoop in play |
| S10 | ambience at its game level; music fading out |

## 4. The shots

Times are film time from the first black frame, and the camera is given two ways. **Lens** is a full-frame equivalent;
**fov** is Godot's vertical `Camera3D.fov` (keep_height), which is the value `data/intro_shots.json` takes.
Space shots use the `space` set and ground shots the `world` set with the landing point as origin, the same split as
today's shot table. Shot ids in brackets are today's ids whose code can be reused.

### S1 BLACK (0:00-0:04, 4.0 s)
- **Picture**: black. At 2.5 s a faint, slow fade-in of the star field (`art/ext/opening/skybox/space_stars.exr`) to 30%.
- **Camera**: static.
- **Sound**: the song's first note at 0.5 s.
- **Why**: one breath before anything happens. Players hear the theme before they see the world.

### S2 LIMB (0:04-0:12, 8.0 s) [`planet`]
- **Picture**: Verdance from high orbit, lit as a thin crescent. The sun breaks over the limb at 6.5 s: a small, hard,
  warm-white point, not a flare. The atmosphere is a thin amber-brown rim of haze, not a blue one. The lit crescent shows
  grey-brown and ochre land, pale scars of towns on the coasts, and dark grey-green ocean. The night side is dark but
  readable (faint airglow). The ark is small and dark against the planet, low in the right third, drifting left with two
  or three tiny warm running lights.
- **Title**: the wordmark fades in from 6.0 s (1.5 s ease-in-out) and out from 10.5 s (1.0 s). It sits in the empty upper
  half (`art/ext/opening/title/`). It doesn't move or glow.
- **Camera**: 135 mm (fov 10.2°), a very slow push of 3% of the distance with an ease-out, no roll and no hand-held sway.
- **Key art**: `orbit/key_limb.jpg`, `title/title_card.jpg`. **Previz**: `previz/s2_limb.mp4`.

### S3 KEEL (0:12-0:18, 6.0 s) [`release`]
- **Picture**: under the ark's keel, looking along it toward the planet below. At 13.5 s the clamp lets go. The pod (warm
  white shell, graphite heat shield, one orange band) drops straight down, turning a few degrees and shrinking toward the
  planet. The ark's hull is lit warm from below by the planet.
- **WREN** at 12.6 s, an existing line (`send`): "I can't keep you safe here. I have to let you go."
- **Camera**: 28 mm (fov 46°), locked to the ark, with a slow tilt down that follows the pod for its first 2 s and then lets
  it go. Hand-held 0.05°.
- **Key art**: `orbit/key_keel.jpg`. **Previz**: `previz/s3_keel.mp4`.

### S4 DESCENT (0:18-0:25, 7.0 s) [`reentry`]
- **Picture**: beside the pod, slightly above, as it falls into the upper cloud deck. A soft orange heat bloom grows on the
  shield's leading edge (the film's only saturated colour) with a thin grey smoke trail. At 21.5 s, on the music's entry,
  the cloud parts and shows a coastline far below: grey-brown towns and a curved harbour on the ocean.
- **Camera**: 24 mm (fov 53°), riding with the pod, a slow 6° drift around it, hand-held 0.2°. Speed comes from the
  clouds streaming past, not from the camera. Dip to a warm off-white (`fade_col` [1.0, 0.92, 0.82]) over the last 0.4 s.
- **Key art**: `orbit/key_descent.jpg`. **Previz**: `previz/s4_descent.mp4`.

### S5 HARBOUR (0:25-0:31, 6.0 s) [`sky`]
- **Picture**: under the cloud: a wide aerial of the harbour town at low sun. The brick and stone town wraps a curved quay
  with a breakwater and two old cranes in silhouette. The ocean fills the left third. Trash lies in pale drifts on the quays
  and streets, readable as heaps rather than confetti. The town has no lake in its middle. The pod is small in frame under a
  drogue chute. The warm retro burn lights at 29.0 s for the last metres.
- **Camera**: 50 mm (fov 27°), from about 120 m up and 200 m out over the water, a slow descending push that tracks the pod.
  No sway.
- **Key art**: S5 panel `boards/s05_harbour.jpg`. **Previz**: `previz/s5_harbour.mp4`.

### S6 TOUCHDOWN (0:31-0:34, 3.0 s) [`impact`, `dust`]
- **Picture**: at ground level on the quay, 12 m from the pod. The pod settles onto its legs (a landing, not a crash:
  0.3 m of compression, a small rebound, still). Warm grey dust rolls out low and thins over 2 s. Steam ticks from the
  vents. A gull lifts from a heap in the foreground and flies out of frame, the only animal in the film.
- **Camera**: 40 mm (fov 33°), static, 0.6 m above the ground, the horizon in the upper third. Hand-held 0.08°.
- **Previz**: `previz/s6_touchdown.mp4`.

### S7 EYES (0:34-0:39, 5.0 s) [`hatch`]
- **Picture**: the dark cabin, with graphite walls, a harness and a thin warm line of daylight at the hatch seam. Lumi's
  visor is dark. At 35.2 s two cyan eyes fade on (0.6 s), the first cyan in the film. At 36.8 s they blink once, softly.
  The cyan lightly lights the inside of the visor and the harness. The frame is dark but not crushed: the cabin's shapes
  read.
- **Camera**: 65 mm (fov 21°), straight on at eye height, a push-in of 5 cm over the shot.
- **Key art**: `lumi/s7_eyes.jpg`. **Previz**: `lumi/s7_eyes.mp4`.

### S8 FIRST LOOK (0:39-0:47, 8.0 s) [`look`]
- **Picture**: the hatch opens at 39.2 s and daylight floods the frame. Lumi rolls out and stops on the quay. Over Lumi's
  shoulder, a slow crane up reveals the world: wet dark asphalt with puddles mirroring the sky, heaps of nameable trash
  (monitors, crates, bottles, a keyboard, cardboard), the ocean on the left with pilings and a rusted railing, and the
  town in warm haze. The old teal workbench sits far off on the paved square. The crane reaches the top at 43.5 s, on
  the music's rise.
- **WREN** at 40.4 s, an existing line (`brief_0`): "Lumi... it's WREN. Can you hear me? I can hardly reach you down there."
- **Camera**: 24 mm (fov 53°). It starts 1.5 m behind and 0.9 m above Lumi and cranes to 6 m up and 7 m back (orbit
  mode around `lumi`, angle 170° to 180°, ease in-out). Lumi ends in the lower third, and the horizon sits in the upper
  third.
- **Key art**: `harbour/key_first_look.jpg`. **Previz**: `previz/s8_first_look.mp4`.

### S9 FIRST STEPS (0:47-0:53, 6.0 s) [new]
- **Picture**: low and close. Lumi glides 2 m to a crushed red can and stops. At 49.0 s a thin, soft cyan scoop beam
  lifts the can into Lumi's hold. Under where it lay, the ground is clean: a small patch of darker, wetter asphalt that
  mirrors the sky, with a crisp edge against the grime. The camera settles on that patch. **This is the game's reward
  in one image**: the clean patch, not the can.
- **Camera**: 35 mm (fov 38°), 0.35 m above the ground. It tracks sideways with Lumi, slows, and tilts down 6° onto the
  clean patch for the last 2 s.
- **Key art**: `harbour/key_first_steps.jpg`. **Previz**: `previz/s9_first_steps.mp4`.

### S10 HAND-OFF (0:53-0:57, 4.0 s) [`handoff`]
- **Picture**: the camera rises and swings behind Lumi into the play camera. The letterbox opens over 1.1 s. As it does, the
  ONE amber guide appears at the workbench: a thin, soft amber light column with no ring. The goal card arrives in the
  top right with WREN's second brief line (`brief_1`) as card text, not as a subtitle, so it is said once.
- **Camera**: `handoff` mode, ease inout_cubic, 2.2 s glide. It must end on the exact game camera.
- **Target frame**: `art/ext/start/play_dusk.jpg`.

## 5. The loading screen

Today's loading screen is a 2D cartoon: a sea-and-grass planet with a red Lumi orbiting it and a ring progress bar. It
doesn't match the film or the game.

Direction: **a still, painted frame of the world, with one thin progress line and one short line of text.**
- **The image**: one of the three paintings in `art/ext/opening/loading/` (quay at dusk, the pod at night, the sea at
  first light), each with a quiet area kept free for the bar. Rotate them by save, or pick by the time of day of the save
  being loaded. A slow 2% scale drift over the whole load (Ken Burns, no pans) is the only motion. A seamless 6 s loop of
  the quay with only the water moving is there as an option (`loading_quay_dusk_loop.ogv`).
- **The bar**: a hairline (2 px) in cream `#e9e2d4` at 35% opacity for the track and 90% for the fill, 560 px wide, centred
  in the quiet area. No ring and no percentage.
- **The text**: one short line above the bar in the interface font, cream, small: the existing tips, or the place being
  loaded ("Old Town quay"). No "Loading..." with animated dots.
- **The cyan rule holds**: Lumi appears in the paintings, small, and is the only cyan.
- **Fades**: 0.4 s in from black, 0.6 s out to the scene. The bar's last 5% eases, so it never sits at 100%.
- A working concept: `ext/opening/loading_concept.tscn` (section 7).

## 6. Options the owner may want

- **Keep the disaster, quietly**: insert one 6 s shot between S2 and S3. Seen from far off, the ark's engine section goes
  dark (lights going out deck by deck), with no explosion, and WREN says the existing `engines` line ("My engines are gone.
  I can't come after you."). Total 63 s.
- **Keep the garden dome**: the existing `window` shot (Lumi at the glass looking down), re-lit to match the ground's
  materials, fits between S1 and S2 with the existing `first` line. Total 63-64 s.
- **Shorter (40 s)**: drop S3 and S6 and dissolve S4 straight into S5.
- **The long film stays watchable**: if the owner likes today's 120 s film, it can stay as "Watch the opening again" in
  the Codex while New Game plays "Landfall". That is a decision for the owner, through the film track.

## 7. How to wire it in (for the film and loading-screen tracks)

Nothing here changes game code, and the art folder `art/ext/` has a `.gdignore`, so none of it is imported or exported
until it is adopted.

1. **Shot table**: S1-S10 map onto today's ids as marked in brackets. Durations, cameras (fov, ease, sway) and sound go
   into `data/intro_shots.json` as written above. New cues needed in `story/intro.gd`: `stars_in` (S1), `clamp_release`
   (S3, reusing `let_go`), `retro_burn` (S5), `settle` (S6, the landing rebound in place of the crash), `scoop_can` and
   `clean_patch` (S9), and `guide_on` (S10). The two lines (`send`, `brief_0`) are existing keys, so there is no
   translation work.
2. **Space sky**: copy `art/ext/opening/skybox/space_stars.exr` into the film's art folder and use it as a
   `PanoramaSkyMaterial` on the space set's `WorldEnvironment` (energy about 0.6).
3. **The planet**: `textures/verdance_albedo.jpg` on the planet sphere, and `verdance_clouds.png` on a second sphere at
   1.01x radius with alpha blending, turning 0.2°/s slower than the ground. Use `verdance_height.png` as a normal or bump
   map at a low strength. For the rim, use a Fresnel term in the planet's shader, coloured `#cda287` fading to `#7f8ea6`.
4. **Title**: `title/greenfall_wordmark.png` as a `TextureRect` (centred, 38% of screen width) on the film's canvas
   layer, with its alpha tweened by the `title_in` and `title_out` cues.
5. **Ground shots**: they play in the real start yard, so the look comes from the town and light tracks. Their target
   frames are `art/ext/start/play_*.jpg` and the light values are in `docs/ext/start_scene_design.md`.
6. **Loading screen**: see `ext/opening/README.md`. The concept scene runs on its own and shows the intended look and
   timing. Adopting it means moving its drawing into `ui/loading_screen.gd` and copying the chosen loading images into
   `ui/` or the film's art folder.
7. **Checks after adopting**: `tools/check_intro.sh`, `tools/check_rewatch.sh`, `--walk-opening`, the film rendered with
   `--intro-frames` and `python3 tools/intro_sheet.py` beside `art/ext/opening/boards/storyboard_sheet.jpg`.

## 8. Corrections from the renders (8 Dec)

The Blender boards and key art showed that some camera numbers in section 4 can't hold the framing they describe inside
the 2.39:1 bars. The art uses these numbers instead; the film track should start from them.

| Shot | Section 4 says | Works in the renders | Why |
|---|---|---|---|
| S5 | 120 m up, 200 m out, 50 mm | late in the push, about 70 m up | from 120 m a 50 mm frame on the pod holds no horizon |
| S6 | 12 m from the pod, 40 mm | about 20 m back | at 12 m the pod and an upper-third horizon don't both fit |
| S8 | crane to 6 m up, 7 m back | 4.4-5.2 m up, 8-11 m back | 6 m / 7 m puts Lumi under the bottom bar |
| S9 | 0.35 m up, 35 mm | 0.6 m up, 28 mm; about 1 m up with 15-20° tilt for the last 2 s | from 0.35 m the clean patch is a thin strip, and it is the film's key image |

Open points:
- **The pod**: `ship.glb` has no escape pod, so the space helper and the harbour helper each built their own capsule (warm
  white, graphite, one orange band). The film's pod is `story/escape_pod.gd`; S3, S4 and the ground shots should be re-rendered
  with one shared pod before this goes in front of players.
- **Lumi's eyes**: the in-game face reads as round rings with a pupil, the concept as crescents. `art/ext/opening/lumi/`
  (the Lumi thread's film model) is the reference to settle it.
- **Two sets of space key art**: `orbit/key_*.jpg` (helper set) and `orbit/key_*_v2.jpg` (the orbit thread's set). Pick one.
- **Existing film**: this cut replaces today's 117 s, 21-shot film (`data/intro_shots.json`, timed to `fall_of_lm1.mp3`)
  and so overlaps PR 33 (`game/film`), which re-shoots that film on the new art. It is a proposal for the owner to choose,
  not a change to the film's code.

# Ochre

Planet 2, the desert strip-mine world. Each worker's piece has its own section here.

## Finish moment

When Ochre reaches 100% clean, a short film plays before the usual "Ochre is restored. System: N%." line and the letter: **the spring breaks through and runs across the pit**. 39 seconds, no words, no new characters, calm. Space or A pauses it, Esc or B skips it.

What the player sees:

| # | Shot (`id`) | Seconds | What happens |
|---|---|---|---|
| 1 | `dome` | 0 to 5.5 | Spring Terraces, the Spring Dome behind the dry pool bed. The bed darkens from the middle out and beads with water. Lumi and Juno stand by the wall, watching. |
| 2 | `well` | 5.5 to 11.5 | Low over the pool. Water wells up, fills it and leaves through the gap in the terrace walls. The gardens begin to green. |
| 3 | `rim` | 11.5 to 17 | From a bench just under the rim: the water comes over the edge, falls down the first wall and runs on along the bench. |
| 4 | `benches` | 17 to 22 | From across the pit: a thin bright stream down all nine benches. |
| 5 | `pond` | 22 to 27.5 | The pit floor. The stream comes down the last two steps into the old pond, which fills and clears, the two suns on it. |
| 6 | `green` | 27.5 to 33 | The wide bench. Green follows the water's edge, the wind pump begins to turn, the mirrors of Mirror Field catch the suns once, one after another. |
| 7 | `air` | 33 to 39 | Ochre's pit from the air: a blue thread from the spring on the rim to the pond. Fade to black, then the game's own report. |

### Where it lives

| File | What it is |
|---|---|
| `data/planets/ochre/finish_shots.json` | Every number: shots, cameras, what happens when (`tracks`), sounds, the set's layout and light. The `_doc` at its top explains each field. |
| `story/finish/ochre_finish.gd` | The film (`OchreFinish`). `OchreFinish.play(host, {"world": world}, done)` adds it under `host` and calls `done` when the game has the screen back. Built on `story/cine.gd` (black bars, pause, skip, hand-back of camera, HUD and controls). |
| `story/finish/ochre_finish_set.gd` | The set (`OchreFinishSet`): a pit of its own in its own 3D world, shown under the bars. Built from Ochre's kit: `OchrePit`, the planet's terrain material, the `oasis` prefab, Bench Cut's wind pump, Mirror Field's mirrors, the game's Lumi and Juno. |
| `story/finish/ochre_finish_*.gdshader` | The stream, its banks (damp, then green), the darkening pool bed, the mirrors' glint. |
| `tools/ochre_finish_preview.tscn` | Plays the film without the globe. |
| `tools/ochre_finish_stills.sh`, `tools/ochre_finish_render.sh`, `tools/ochre_finish_check.sh` | Pictures of single moments, the whole film as a contact sheet, and the "same world" check. |
| `tests/test_ochre_finish.gd` | The shot table is whole; a skipped film hands the screen back. |

The film is not in the game world. It writes nothing to the save and moves nothing in the world, so watching it, skipping it at any moment or closing the game in the middle leaves the same world. It is not stored as "seen": if the game is closed during the film, the report after it is still owed, so the film should play again on the next load (not tried).

### Changing it

- **Timing, cameras, what happens when:** edit `data/planets/ochre/finish_shots.json`. A camera position is `[x, y, z]` in metres from a named place: x is to the right when looking down the stream, y is up, z is back up the slope. How far the water has come (`tracks.front`) is in metres along the stream or a place name (`crest`, `bench_top+40`). The film prints the real lengths when it starts: `[ochre-finish] set built: stream 439 m (crest 43, bench 242-393, pond 431)`.
- **Sound:** `beds` are loops from the planets' own ambience (`wind_warm`, `water`), `sfx` are the game's sounds by name, `sting:first_sprout` is the music's own swell. No audio files were added.
- **Look of the set:** `place` (where the spring stands, the channel, the plants) and `light` (the suns, haze, exposure) in the same file.

### Seeing it

One picture at chosen seconds (about two minutes, through the render lock):

    tools/ochre_finish_stills.sh 4.5,9,15,20,26,31,37

The whole film as a contact sheet (one picture a second; 10 to 15 minutes on the shared box; `5` instead of `10` gives two a second on two sheets):

    tools/ochre_finish_render.sh screenshots/ochre_finish 10
    # writes screenshots/ochre_finish/frames/f_*.jpg and sheet_01.jpg

Headless, script errors only:

    godot --headless --path . --fixed-fps 10 res://tools/ochre_finish_preview.tscn -- --no-intro

In the real game (needs the hook in `systems/homeward_director.gd`, see below):

    godot --path . -- --fresh --planet-start=ochre --orbit-planet=ochre --orbit --no-intro --all-tech --planet-restore=3

`--all-tech` is needed on a fresh Ochre: without the later planets' tools the planet stops at 75% and `--planet-restore` does nothing.

Dev flags: `--ochre-finish-at=S` starts S seconds in, `--ochre-finish-skip-at=S` presses Esc at S, `--ochre-finish-pause-at=S` presses Space at S and again 30 frames later, `--ochre-finish-state` prints what the film could have disturbed before and after (`same world: true`), `--no-finish-film` (read by the hook) goes straight to the report. `--intro-frames=DIR --intro-every=K` saves the film as pictures, as for the opening film.

The check that the world is the same however the film ends:

    tools/ochre_finish_check.sh          # watched, skipped at the start, the middle, the last fade, paused then skipped
    tools/ochre_finish_check.sh --quick  # watched and skipped in the middle

Each case is the real game, headless. The game keeps running under the film and writes a few notes of its own in that time (time of day, the sky's turn), so the check first runs the same stretch with no film (`--ochre-finish-control`) and a film case may only show notes that run shows too.

### The hook in the game

`HomewardDirector._restored_beat` plays a planet's film when `story/finish/<planet id>_finish.gd` exists, then carries on with the report. Until the shared "one celebration film per planet" hook is merged this is a local patch (`/workspace/shared_patches/finish.patch`, 13 lines). Whatever the shared hook looks like, it only has to call `OchreFinish.play(host, {"world": world}, done)`.

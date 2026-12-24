Requested by Lucas (job 3 of docs/PLAYTEST_TASKS.md)

**In progress, UNTESTED. Please don't merge yet.** The state that is here now has not run at all: no test, no start, no timing. The numbers
below are from earlier states of this branch.

Paused on 23 December: the game is in its final test and speed work waits. Before it goes on, `team/lead` `f4181369` has to be merged
(two conflicts: `story/space_stage.gd` and `ui/profile_picker.gd`).

## What was wrong

On the Windows laptop, on Low, the title came after about 40 s and New Game took 43 to 49 s more.

The 24 to 30 s before "scripts ready" are one thing: Godot compiling scripts. A script that names a class makes Godot compile
that class's script first, and every script that one names. The autoloads and the title named classes that led to almost the
whole game: about 238,000 lines, compiled one after another on one thread, before anything else could start.

## What changed

1. **The title compiles only what it needs**: about 65,000 lines instead of 238,000. The autoloads and the title reach the rest of
   the game through `core/later.gd` (`Later.of("res://...")`), and the rest compiles on a thread of its own: on Low as soon as
   the title's scripts are in, with a higher preset once the title is up. `tests/test_title_scripts.gd` fails when a name
   brings the game back.
2. **The wait for those scripts is used**: models, shaders and the trash's meshes that the game needs next are made meanwhile
   (`ui/title_ahead.gd`), and files are read while the shaders are made. On Low all of `ShaderPreheat.run()` moves into it.
3. **The trash's meshes** are made on several workers instead of one (`planet/orbit/junk_meshes.gd`).
4. **The opening film's rehearsal** runs while the world is being built. It used to stand still until the end, and the loading
   screen then waited for it. The film's stage goes up over many frames instead of in one.
5. Repairs found on the way: the profile page says "Loading" and takes nothing but "back" while it waits for scripts, and a first
   landing that was cut off is no longer taken for a save.

No new words for the player.

Lines in files that others work on, all small: `player/patch_model.gd`, `systems/camp/yard_models.gd`, `systems/glim/glim.gd`,
`story/space_stage.gd`, `planet/sphere/sphere_motor.gd`, `autoload/SaveManager.gd`, `robots/robots_ahead.gd`,
`plants/auto_grow.gd`, `plants/garden_save_job.gd`, and in `ui/`: `loading_screen.gd`, `profile_picker.gd`, `subtitles.gd`,
`notify_stack.gd`, `colorblind_palette.gd`. `systems/shader_preheat.gd` and `systems/shader_warmup.gd` are not changed.

## How it was tested

Timed on 23 December from 06:59 to 07:11: exported build, 1280x720, Low, before and after by turns.
Before = `c93c7528` (`team/lead` then), after = `712d748d` (this branch then, points 1 and 2 only).

| start | charger before/after | free memory before/after, MB | scripts ready, s | title, s | New Game to the film, s | longest frame, s |
|---|---|---|---|---|---|---|
| before 1 | off/off | 2971/3794 | 28.3 | 40.6 | 46.5 | 3.7 |
| after 1 | off/off | 3345/3177 | 11.3 | 37.0 | 37.5 | 1.6 |
| before 2 | on/on | 2637/4100 | 27.7 | 39.3 | 43.2 | 3.4 |
| after 2 | on/off | 4077/4123 | 7.5 | 31.2 | 36.9 | 1.4 |
| before 3 | off/on | 4070/4056 | 29.3 | 42.9 | 48.5 | 4.3 |
| after 3 | off/off | 4031/4425 | 8.5 | 33.8 | 39.0 | 1.7 |
| **middle, before** | | | 28.3 | **40.6** | **46.5** | 3.7 |
| **middle, after** | | | 8.5 | **33.8** | **37.5** | 1.6 |

All six starts reached the film, and the event log shows no standby during any of them. The aim is 15 s and 25 s, so this state was
still far from it.

Tests of `712d748d`: 49 files, 499 of 500 passed. The one that failed belonged to a change that has been taken out since.

Tests of a later state, `f3ab8a3f`: 36 files, 326 of 336 passed. Three of the ten were a mistake in a new test (repaired, not run
again yet). Four in the Steam and achievements files probably follow from it: it stopped half way and left its save folder set.
Three are not explained yet: the trash's meshes, one shader that is missing in the preload list, and three ready-made sounds.

## UNTESTED

- This state as a whole: merged with `team/lead` `4d873be9`, no test, no start and no timing yet.
- Points 3 and 4 in the exported game, and how much time they save.
- The very first start (empty shader cache), Continue with an older save, ten starts in a row.
- A computer with two processor threads, the Light renderer, macOS and Linux.
- Quitting in the first seconds of the title, while scripts still compile: the window goes at once, but the game ends only when the
  script in work is done, and that may take many seconds.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

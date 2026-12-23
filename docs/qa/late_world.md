# Scripts in a green, late world

The second MacBook showed the game's scripts going from about 5.5 ms a frame early on to 14.6 ms in a green, late world, with `fauna/fauna.gd` the largest part (0.75 to about 4 ms). This is what it spent the time on, what changed, and how to measure it again.

## Before and after

Cloud machine, no graphics, base b23e8a75 and this branch side by side, 20 s each after 30 s of settling. Microseconds a frame: mean / worst 1%.

| Script | Early | Late, standing | Late, walking |
|---|---|---|---|
| fauna.gd, before | 202 / 1006 | 1241 / 3805 | 1162 / 4921 |
| **fauna.gd, after** | **163 / 1020** | **695 / 2063** | **644 / 3504** |
| waypoint.gd (2), before | 191 / 320 | 210 / 385 | 242 / 457 |
| **waypoint.gd (2), after** | **155 / 254** | **165 / 300** | **196 / 321** |
| objectives.gd, before | 80 / 756 | 155 / 1587 | 303 / 4592 |
| objectives.gd, after | 82 / 727 | 157 / 1682 | 300 / 4637 |

Runs differ by about 10%, so `objectives.gd` has not changed. The kinds and numbers of animals are the same in the early and the standing late world (10 rats; 62 entries, with 71 bees in swarms). A walk loads different ground at slightly different moments, so its count varies (69 and 62 here, with the same census). The Macs have not run this yet.

## What changed in the animals

- **Bumping into each other.** Every grounded animal looked at every other one, every frame: the largest single part. Now each keeps a list of who is within about 3 m of touching it, made again every 0.35 to 0.5 s, and one that stands still in a free spot looks every 4th update. Whoever walks into it still steps back every frame.
- **Drawing.** All animals were posed and written to the graphics card every frame, also those that `_process` had not moved because they are far off or out of view. These now keep the instance they had (`_still_drawn`).
- **Calm animals more than 14 m from the camera** (standing, sitting, eating, a bird's or a mossback's slow walk) move every 2nd frame. This is the one change that could be seen. Closer ones, and anything that flies, flees or hops, still move every frame.
- **Replanning.** Every 2.5 s the ground near Lumi was read in one frame. It is now read for about 1 ms a frame (`FaunaRules.CellScan`), with the same result. The plan itself (about 2 ms) is still one step.

`waypoint.gd`: the second guide arrow asked every frame whether a screen or the credits are up while it had nothing to point at. It now rests.

## Left alone

- `sphere_streamer.gd` and `town_green.gd` already work in small shares a frame.
- `objectives.gd`: its spikes while walking are the search for the next tile to clean, which lays a tile's pieces for up to 2.5 ms a refresh on purpose.
- The skeletons of cats, foxes and deer (about 0.07 ms).

## Measure it

```
godot --headless --fixed-fps 60 --path . res://tools/late_world/bench.tscn -- --fresh --orbit --no-intro --no-steam --lw-late [--lw-walk]
xvfb-run -a godot --rendering-driver opengl3 --path . res://tools/late_world/draw_check.tscn
```

The first takes about a minute; without `--lw-late` it measures the early world. The second moves, hides, adds and removes animals at random for 400 rounds and compares every instance with a full redraw: 35,512 compared, 0 differ.

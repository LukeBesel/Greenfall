# What a frame costs on Windows (job 4, frame rate)

**In progress.** Measured on 23 December 2026 on the Windows laptop: Intel Core 7 150U with its built-in Intel graphics, 16 GB of memory, Windows 11, Godot 4.7.2, Standard renderer (Forward+, Vulkan), Low, 1280x720 in a window. Nothing in the game has been changed yet.

**Low is at 24.6 frames a second, and the graphics chip alone does not allow 30.** At 30 FPS a frame may take 33 ms. The chip needs 25 to 43 ms, and more than 33 ms in four of the seven parts of the speed test. The processor needs about as long as a whole frame too, so both sides have to get cheaper.

## How far these numbers can be trusted

- **The charger's contact is loose.** Windows' own log shows the power changing between charger and battery 16 to 60 times a minute all day (141 changes during the 8 minutes of the split below, 175 in the 14 minutes around the speed test).
- **During the split below the screen was off,** and with each of those changes Windows went into standby and came back, 119 times in 8 minutes. That gave single frames of about one second. Pairs of readings hit by this are left out and marked "one pair".
- **The speed test (F9) counts every frame,** such one-second frames too, in its average and in its slowest 1%. The test with the 24.6 has none of them: its longest frame is 196 ms.
- A row from one pair is weak: the other pair fell into a standby. The tool now leaves such frames out, holds each state longer and says how many it dropped. The list is measured again with it.
- The split's own check, where nothing is switched, came out at 2.3 and 5.2 ms. **So a single value under about 5 ms proves nothing yet.** It will be measured again with more pairs.

## A whole frame, as played

Speed test (F9) after about two minutes of walking, exported build of `418a4040f`, charger connected at the start, processor 67 to 85% busy with Windows' own work before it. Times in ms.

| Part of the route | FPS | Slowest 1% | Graphics chip | Scripts | Drawing | Physics | Engine | Between | Triangles | Draw calls |
|---|---|---|---|---|---|---|---|---|---|---|
| Standing in the yard | 22.2 | 8.9 | **42.9** | 10.3 | 19.5 | 6.1 | 5.5 | 3.8 | 3.75 million | 1195 |
| Looking over the lake | 23.3 | 9.7 | **38.2** | 13.0 | 13.6 | 5.2 | 4.8 | 6.4 | 3.15 million | 1063 |
| Map open | 23.9 | 7.5 | **38.2** | 10.3 | 18.8 | 4.7 | 5.2 | 2.8 | 3.55 million | 1072 |
| Walking in the yard | 23.5 | 9.1 | **37.4** | 12.0 | 14.4 | 6.1 | 5.0 | 5.1 | 3.57 million | 1114 |
| Scooping | 25.1 | 9.1 | 30.6 | 12.1 | 11.5 | 5.8 | 4.6 | 5.8 | 2.98 million | 941 |
| Boost along the street | 23.3 | 7.9 | 29.7 | 16.0 | 10.2 | 6.1 | 4.9 | 5.8 | 2.96 million | 900 |
| At a trash heap | 29.1 | 12.3 | 25.0 | 11.5 | 8.9 | 4.4 | 4.5 | 5.1 | 2.34 million | 681 |
| **All frames** | **24.6** | **8.3** | **33.1** | **12.4** | **12.9** | **5.4** | **4.9** | **5.1** | | |

- The chip works beside the processor. The five processor columns add up to the frame: 40.6 ms. "Drawing" is about half real work (6.2 ms), the rest is mostly waiting for the chip.
- One physics step costs 3.9 to 4.4 ms.
- In these seven parts the chip's time rises with the number of triangles. That is a hint, not a proof.
- Medium: 18.0 FPS, chip 39 to 66 ms. High: 16.5 FPS, chip 43 to 68 ms. Same build, same hour.

## The most expensive parts of the picture

One thing switched off at a time, standing in the start yard of a new game, `b5526428` run from source with `--pix-split`, charger connected at the start and the end, no other game or test running. A frame took 26 to 34 ms there and drew 2.0 million triangles, much less than the 3.75 million of the speed test. The rows overlap, so they do not add up.

| | Part | Frame gets shorter by | The two pairs | What going without does to the look |
|---|---|---|---|---|
| 1 | The whole 3D picture | 18.0 ms | 15.1 / 20.9 | Only the measure: without it a frame takes 7.8 ms |
| 2 | The start town: houses, street furniture (734,000 triangles, 262 draws) | 7.9 ms | 7.5 / 8.3 | Can't go, only get simpler far away |
| 3 | Sky and lights changing in every frame | 7.1 ms | one pair | None if they follow a few times a second; not compared yet |
| 4 | Trash lying about (792,000 triangles, 140 draws) | 6.8 ms | one pair | Can't go, only get simpler |
| 5 | Full 3D size instead of 75% | 6.7 ms | 9.8 / 3.5 | Visibly softer |
| 6 | The far ring of trash, nearly all of 4 (486,000 triangles, 78 draws) | 6.3 ms | 5.0 / 7.5 | Can't go. The part behind the camera is drawn for nothing |
| 7 | Street furniture, part of 2 (88,000 triangles) | 4.0 ms | 6.3 / 1.7 | Can't go |
| 8 | Light and shade on every surface | 3.9 ms | 7.1 / 0.7 | Only the measure: flat colours |
| 9 | Light and reflections taken from the sky | 3.8 ms | 5.2 / 2.5 | Flatter, wet ground loses its shine |
| 10 | The sky behind it all | 2.8 ms | 4.5 / 1.0 | Can't go, can be simpler |

**Corrected on the same day:** the first version of this list had "drawing solid things twice, first their depth alone" at 10.1 ms. That number is wrong. Godot builds the colour pass for one way or the other when a material is first drawn, so switching it off in a running game leaves solid things out of the picture. It is measured again with the setting off from the start.

**No gain that can be told from chance:** the sun's shadow, a smaller shadow map, FXAA, fog, colour adjustment, decals, lamps, particles, and the near trash.

**Spoiled by the standby:** pausing all scripts, and shapes simplified earlier (LOD threshold). Both are measured again.

## Not measured yet

| What | State |
|---|---|
| The scripts, one by one | Next turn. A profile from before (`db0fcc14`, 00:08) is no longer counted. It named the trash near Lumi, the start yard's tidying, Lumi, the roads and houses ahead and the litter first |
| Vulkan against d3d12 and opengl3 | d3d12 is in the build and starts (`c93c7528`), but its first load took 151 s against 45 s with Vulkan, and the time ran out before a result. opengl3: UNTESTED |
| Before and after PRs 260 and 262, start yard and open Bellford street | UNTESTED. Both builds are ready: `c93c7528` before, `418a4040f` after |
| The open map's picture | UNTESTED. From reading the code: its own small stage is not drawn in play, but the yard behind it still is |
| 1920x1080 | UNTESTED on these versions |
| 300 and 1,000 robots | After the start yard |

One earlier run on `c93c7528` (exported build, 07:37, charger off at the start and on at the end, processor 76% busy with other programs) gave 19 FPS. It ran under other conditions than the 24.6, so it says nothing about PRs 260 and 262.

## What stands in the way of 30 FPS

- **Triangles:** the far ring of trash and the town are 60% of them. Godot draws solid things twice; what that costs here is not measured yet.
- **The processor's 40 ms** a frame. Scripts and physics together are 18 ms of it.
- **The loose charger contact,** for measuring and for playing: please try another cable or socket.

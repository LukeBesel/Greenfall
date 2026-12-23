# Big crews: 50 to 3,000 robots

What a crew of hundreds or thousands costs, what it earns, and what was changed so it stays
cheap. Measured 23 Dec 2026 on `team/lead` c0a3312 ("before") and `team/big-crews` ("after").

## Reproduce

Godot 4.7.2, from the imported project root. One size takes 4 to 10 minutes.

```sh
tools/big_crews/run.sh 1000 /tmp/big_crews 240     # robots, output folder, game seconds
```

It writes `1000_run.json`, `1000_reload.json` and the two logs (`[big-crews]` lines). Extra
arguments go to the game: `--bc-far-work=0.25 --bc-bale-lists=0` switches two of the three changes
below off again, `--bc-seed=N` changes the random seed.

## What the bench does

[The probe](../../tools/big_crews/bench_probe.gd) boots the real game on a fresh Verdance at a
fixed 60 frames a second, headless. It adds robots with the production `SphereCrew.spawn`, spread
over all ten bases, three Scoopies to one Haul Bug, all Mk I. Nothing is bought and the Fabricator
and Bay limits are bypassed, so it says nothing about balance. Lumi stays at the start base: that
base's robots have bodies (48 at most, `SphereCrew.max_near`), every other robot is a record. It
plays 240 game seconds, saves with the real `SaveManager`, then a second process loads that save
with Continue and compares the roster.

## Results

Times in milliseconds. "Crew" is `SphereCrew.tick`, "frame" the whole headless frame (no drawing).
Mean / worst 1% of frames.

| Robots | Crew before | Crew after | Frame before | Frame after | Physics | Memory | Save file | Save (main thread) | Continue |
|---|---|---|---|---|---|---|---|---|---|
| 50 | 0.7 / 2.9 | 0.5 / 2.7 | 7.2 / 11.9 | 7.1 / 11.6 | 5 | 1.90 GB | 78 KB | 67 ms | 11.0 s |
| 200 | 2.2 / 6.0 | 1.7 / 5.0 | 10.3 / 16.7 | 9.4 / 15.4 | 5 | 2.02 GB | 115 KB | 82 ms | 11.3 s |
| 1,000 | 6.8 / 26.1 | 4.3 / 15.9 | 19.1 / 43.3 | 16.4 / 32.6 | 5 | 1.99 GB | 302 KB | 151 ms | 11.1 s |
| 3,000 | 15.1 / 63.5 | 6.7 / 21.2 | 30.8 / 85.8 | 22.1 / 49.3 | 5 | 2.00 GB | 677 KB | 286 ms | 11.8 s |

- Physics time does not grow with the crew (3.6 to 5.3 ms at every size; robots are not physics bodies).
- Memory does not grow in any way that matters: a record is a dictionary, and bodies stop at 48.
- The save grows by about 200 bytes a robot on disk (550 bytes of JSON); reading the crew back
  (`from_dict`) is 12 ms at 50 robots and 275 ms at 3,000. Continue takes the same 11 to 12 s.
- No robot was lost, added, changed or doubled through the save and Continue at any size.

What the crew did in those 240 game seconds:

| Robots | Tiles cleaned before / after | Cubes sold before / after | Loads carried before / after |
|---|---|---|---|
| 50 | 40 / 40 | 368 / 363 | 216 / 213 |
| 200 | 150 / 150 | 1,440 / 1,415 | 845 / 830 |
| 1,000 | 745 / 745 | 4,916 / 4,939 | 2,885 / 2,899 |
| 3,000 | 2,095 / 2,095 | 9,564 / 9,600 | 5,648 / 5,669 |

Tiles are identical. Sales differ by up to 2% either way; two runs of the same build with another
seed differ by 1%. The junk counter in the report reads 0.3 to 1.4% lower after the change because a
far robot's log is now written when it is stepped, so the last seconds of work are not in it yet.

## What was slow, and what changed

All in `robots/sphere/sphere_crew.gd`.

1. **Drivers searched every waiting bale on the planet.** With thousands of bales and hundreds of
   drivers one search took 17 ms, and it was 60% of the crew's time at 3,000 robots. Each base now
   keeps its own list of the bales it could fetch (`hub_bales`); the exact rules still run on each
   one. Piles of 200 bales or fewer are read whole, as before.
2. **Every far cleaner rewrote its tile four times a second.** A write wakes everything that
   listens to the tile (0.1 to 0.3 ms). A far cleaner on a tile with no real pieces is now stepped
   when its tile or its hopper is due to finish, and otherwise every 2 s (up to 8 s in a crew of
   2,000), with all the time since its last step (`_far_work_wait`). Tiles with real pieces near
   Lumi are worked piece by piece as before.
3. **Every frame walked the whole roster** to find the 48 near robots and the far group whose turn
   it was: 2.6 ms at 3,000. The crew now keeps the near robots in a list and the far groups per round.

4. **A cleaner at work looked up its stats five times a frame.** `Economy.robot_stat` builds the
   stat's name and runs it through upgrades, research, designs and base boosts on every call.
   The crew now works each (type, stat, tier) out once per tick (`_stat`). This is the cost of
   the few robots round Lumi, not of the far crew: with 48 near robots the crew tick went from
   4.0 to 2.3 ms a frame (480 robots, 120 game seconds, same junk and sales). A real 2019 Intel
   MacBook measured 2.2 ms for six robots before this change.

5. **One robot asking for a way surveyed the whole yard** (added 23 December). To know whether a wall
   cuts two tiles apart, the crew flooded all the open land round the base: 16 to 19 ms in one frame, after
   every change to the buildings. It now floods from both ends and stops where they meet, or when one
   end has nowhere left to go (`_joined`): about 2 ms. Same answers as the full search (test_g11_robots).
6. **A dozen robots got their bodies in one frame** when Lumi came to a busy base, about 2 ms each. Now one
   robot a frame gets its body (`_next_body`), at 260 m from Lumi, so nobody sees them wait.

   300 robots, 200 game seconds, two seeds: tiles cleaned the same (230), sales within the difference between
   seeds. The longest crew frame was about 20 ms and is 13 to 17 ms; what is left is the bench's own doing:
   it starts all robots in the same second, so they finish their tiles together.

Tried and dropped: two savings in the robot body (one neighbour lookup instead of two, no ground
lookup while standing still) measured as no gain, 85 microseconds a step either way.

Tried and dropped: a limit on far job searches per frame. It removed the worst frames but starved
the crew (12% less junk at 1,000 robots), because most searches are the cheap "nothing here" kind.

## What is left

- The worst 1% of frames at 3,000 robots is still 21 ms of crew time: several robots finishing a
  tile and searching for the next in the same frame (a search is 0.5 to 2 ms).
- A robot body costs about 0.085 ms a step on the cloud box: steering round its neighbours and
  walls, then its animation (about 40% of it). That is how robots move and look, so it was left.
  48 of them are about 2 ms a frame here and more on a slow laptop.
- `SphereBales.sync` reads every bale three times a second.

## Not measured here

- Anything drawn. The cloud box has no graphics card: the cost of 48 robot bodies on screen, the
  bales, and the map with thousands of dots need a real computer.
- A long game. Robots start round the bases of a fresh world; after hours the crew is spread
  differently and most of the world is clean.
- Other planets, other robot types (only Scoopies and Haul Bugs), upgraded robots (faster robots
  finish tiles more often, so they search more often).
- The box is four shared cores. An ordinary laptop's single core is likely faster, an old one slower.

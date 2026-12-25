Requested by Lucas

NOT READY: the tests are asked for and have no result yet, and it needs a review.

# Tidewell's chapters, first half of the folder: one bug found by reading, with a test

## What was wrong
**E at a job's spot put Lumi back on the hover-sled.** Ride the sled up to the crane's lever at the Far Rig, get off with E and press E again: he was on the sled again instead of working the lever, and so on, until he walked more than 3 m from the sled. The same at the valves, the lens, the terns, the islands' jobs, the lost ferry's lookouts, the mangroves and the harbour's answer. The mail boat, the rocket and the races had this repaired before, each for itself.

## What changed
- `player/vehicle.gd`, one line: a job's own spot (marked `free` in `Interactables.mark_build`) counts like the rocket. Right after getting off, E is the spot's; later the nearer of the two has it. A spot with nothing to do leaves E to the sled.
- This is shared code: the jobs on Ochre, Rime and Anvil and the trash bin's spot use the same mark, so they get the same rule. Build spots that cost something, and the other machines, are as before.

No new words.

## How it was tested
Not run yet. Asked for: `test_bughunt_tidewell_one` (new; also without the repair, where it must fail), `test_bughunt_sled_spot`, `test_bughunt_sled_off`, `test_tidewell_mail`, `test_far_yard`, `test_island_jobs`, `test_tidewell_outer`.

## UNTESTED
The drawn game, a controller, and riding up to the spots on the other planets.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

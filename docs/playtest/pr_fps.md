# Pull request text: team/playtest-fps

Title: **Frame rate on Windows: the list of costs, and better measuring tools**

Requested by Lucas (job 4 of docs/PLAYTEST_TASKS.md)

**What was wrong.** On this Windows laptop with built-in Intel graphics, Low runs at 24.6 frames a second at 1280x720. Nobody knew what the frame's time goes into, so every fix would have been a guess.

**What changed.** Nothing in the game itself. This pull request holds:
- `docs/playtest/fps_costs.md`: what a frame costs on Low, part by part, with the conditions of each number.
- `--pix-split` tries more things: simpler shapes, the sky's light one layer at a time, no sky, a sky that stands still, see-through things hidden, and the open map (`--pix-view=map`).
- `--pix-split` leaves out frames in which the whole computer stood still (over 400 ms) and says how many, takes as many pairs as asked (`--pix-pairs`), and saves and compares pictures of each case (`--pix-shots`).
- `--perf-split` has cases for the interface, the physics engine, 30 physics steps a second and the sky.

The fixes follow in small pull requests of their own, each with its number before and after.

**How it was tested.** `--pix-split` was run in the start yard on b5526428. The list gives its numbers and says which of them are weak: this laptop's charger has a loose contact, and with the screen off every dropout sends Windows into standby.

**UNTESTED.**
- The new cases of `--perf-split`, and `--pix-view=map`.
- The three ways Windows can draw, the comparison before and after PRs 260 and 262, 1920x1080 and big robot crews: not measured yet.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

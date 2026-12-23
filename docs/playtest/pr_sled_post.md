# Pull request text for `team/playtest-sled-post`

**Title:** Every far base can have a Sled Post of its own

**Merge order:** `team/playtest-sled-bugs` first. It makes a called sled land on Tidewell's raised decks instead of
inside them (10133f89). The two branches change different files.

---

Requested by Lucas (job 6 of docs/PLAYTEST_TASKS.md, job 8 in the older list).

**What was wrong**
- The Sled Post, where a player calls the hover-sled, could be built only at the start yard.
- A workbench at a far base offered the start yard's Locker (and would have offered its Sled Post). Buying it there put it
  up in the start yard, while the marked spot beside the player stayed empty.

**What changed**
- Every far base has a marked spot for a Sled Post by its rocket, where the start yard's stands. It is marked and sold once a
  hover-sled is owned and costs the same as at home (800 cubes, 40 Parts). It never stands after a landing: the player
  builds it. Each base's post is its own and is saved with that base's other machines. Older saves have none.
- On Ochre, Tidewell, Rime and Anvil it is placed after the other machines, so none of them moves. A base without room gets
  no spot. A post that was paid for stays, also when a later base level leaves it no room.
- At a far base the workbench's list leaves out the Locker and the Sled Post: both are bought at their marked spots there.
  The Bot Bay stays on the list, because buying the start yard's is also the workbench's second tier.
- A stack of crates on the edge of every Verdance far yard is gone: it stood on the new spot.
- No decoration can be put where a sled called to a far post parks, as at home.
- No new words for the player.

**How it was tested** (Windows 11, Godot 4.7.2, without a window)
- The job's round trip in the running game (`--walk-sled`): fly to Garden Row, nothing stands, E at the spot builds the post
  for its price, the sled is 1,786 m away, E at the post calls it, it is put far away again, Quit, Continue, the post still
  stands, the sled is where it was left, E calls it again. 52 checks passed, 0 failed (before the lead 4d873be9 was merged).
- `--walk-stations` (Garden Row and Gantry Works): 46 checks passed, 0 failed (before that merge).
- 15 test files of the touched code: 150 of 150 tests passed (before that merge).
- `tests/test_far_yard.gd`: 55 of 56 passed. The one that failed also looked at the other machines' spots and is now about
  the Sled Post's only. Again on the merged version, and against the old code: in progress.
- Every far base of Anvil has room for a post (15 bases, levels 1, 3 and 5; the last base at level 5 did not run). Tidewell,
  Ochre, Rime and Verdance: in progress.
- Tidewell's raised decks, the same round trip there with and without 10133f89: in progress.
- `tests/test_bughunt_decor_spots.gd`, against the old code and the new: in progress.

**UNTESTED**
- A real keyboard and mouse, and how the spot and the post look on screen (in progress).
- The round trip on Ochre, Rime and Anvil in the running game.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

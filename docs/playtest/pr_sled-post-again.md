# Pull request text for `team/playtest-sled-post`

**Title:** Every far base can have a Sled Post of its own

**Merge order:** after `team/playtest-sled-bugs`. That branch makes a called sled land on Tidewell's raised decks instead of
inside them. The two branches change different files.

---

Requested by Lucas (job 6 of docs/PLAYTEST_TASKS.md, job 8 in the older list).

**What was wrong**
- The Sled Post, where a player calls the hover-sled, could be built only at the start yard.

**What changed**
- Every far base has a marked spot for a Sled Post by its rocket, where the start yard's stands. It is marked and sold once a
  hover-sled is owned and costs the same as at home (800 cubes, 40 Parts). It never stands after a landing: the player
  builds it. Each base's post is its own and is saved with that base's other machines. Older saves have none.
- A player who rides up to the spot can buy it: the first E gets off, the next one is the spot's and not the parked sled's.
- On Ochre, Tidewell, Rime and Anvil it is placed after the other machines, so none of them moves, and the called sled parks
  out of reach of the other machines' E. A base without room gets no spot. A post that was paid for stays, also when a later
  base level leaves it no room: it then takes the nearest place Lumi can walk to.
- At a far base the workbench's list leaves out the Sled Post: from there it would go up in the start yard.
- A stack of crates on the edge of **every** Verdance far yard is gone: it stood on the new spot. The look of those yards
  changes by that one stack.
- No decoration can be put where a sled called to a far post parks, as at home.
- No new words for the player.

**Known limits**
- In an older save a decoration may already stand on the new spot or where the sled parks. It stays there.
- The spot has no picture sign, because there is no picture of a Sled Post. Its name and price show within 2.2 m.
- The price is the start yard's at every base. Lucas may want the far ones cheaper (`data/planets.json`, docs/ADJUSTING.md).

**How it was tested** (Windows 11, Godot 4.7.2, without a window)
- On an earlier version of this branch (d1f9c467, before the lead 4d873be9 was merged and before the last four repairs):
  - The job's round trip in the running game (`--walk-sled`): fly to Garden Row, nothing stands, E at the spot builds the post
    for its price, the sled is 1,786 m away, E at the post calls it, it is put far away again, Quit, Continue, the post still
    stands, the sled is where it was left, E calls it again. 52 checks passed, 0 failed.
  - `--walk-stations` (Garden Row and Gantry Works): 46 checks passed, 0 failed.
  - 15 test files of the touched code: 150 of 150 tests passed.
  - `tests/test_far_yard.gd`: 55 of 56 passed. The one that failed also looked at the other machines' spots and is now about
    the Sled Post's only.
  - Every far base of Anvil had room for a post (15 bases, levels 1, 3 and 5; the last base at level 5 did not run).
- On this version: in progress. `tests/test_far_yard.gd` with the new code and against the old, the touched test files,
  `tests/test_bughunt_decor_spots.gd` with the new code and against the old, both walks, the round trip on Tidewell's raised
  decks with and without `team/playtest-sled-bugs`, and the room at every base of Tidewell, Ochre, Rime, Anvil and Verdance.

**UNTESTED**
- The four last repairs (riding up to the spot, the Locker back on the workbench's list, a paid post without room, the sled's
  place away from the other machines' E): their tests are written and have not run yet.
- A real keyboard and mouse, and how the spot and the post look on screen (in progress).
- The round trip on Ochre, Rime and Anvil in the running game.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

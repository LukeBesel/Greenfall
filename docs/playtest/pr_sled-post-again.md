# Every far base can have a Sled Post of its own

Requested by Lucas (job A20: the Sled Posts at the far bases, brought into the update).

**State:** NOT READY only because one test has no result yet: `test_hub_plan` on this branch alone. It is asked for, but the laptop is saving its battery. 242 of 243 tests passed. The one failure comes from another branch (see "How it was tested").

**Reviewed by a second helper** on 25 December, by reading every changed line. Nothing was changed.

**Merge order:** after `team/playtest-sled-again` (the hover-sled repairs). That one makes a called sled land on Tidewell's raised decks instead of inside them. The two change no file in common. Git merges each of them, and both together, into the update at b54dbc967 without a conflict. Their tests have not run on both together.

This is the finished work of `team/playtest-sled-post` on top of the update, with nothing added to the game. Another helper (`team/playtest-bugs-travel`) looks for bugs in `player/` and `planet/` at the same time.

## What was wrong

The Sled Post, where a player calls the hover-sled, could be built only at the start yard.

## What a player gets

- Every far base has a marked spot for a Sled Post by its rocket, where the start yard's stands. It is marked and sold once a hover-sled is owned and costs the same as at home (800 cubes, 40 Parts). It never stands after a landing: the player builds it. Each base's post is its own and is saved with that base's other machines. Older saves have none.
- A player who rides up to the spot can buy it: the first press of the use key gets off, the next one is the spot's and not the parked sled's.
- On Ochre, Tidewell, Rime and Anvil it is placed after the other machines, so none of them moves, and the called sled parks out of reach of the other machines' use key. A base without room gets no spot. A post that was paid for stays, also when a later base level leaves it no room: it then takes the nearest place Lumi can walk to.
- At a far base the workbench's list leaves out the Sled Post: from there it would go up in the start yard.
- A stack of crates on the edge of **every** Verdance far yard is gone: it stood on the new spot. The look of those yards changes by that one stack.
- No decoration can be put where a sled called to a far post parks, as at home.
- No new words for the player.

## Files

- `planet/sites/far_yard.gd`, `planet/sites/verdance_site.gd`
- `systems/camp/sled_post.gd`, `systems/camp/hub_builds.gd`, `systems/decor.gd`
- `data/builds.json`, `data/planets.json`
- `tests/test_far_yard.gd`, `tests/test_bughunt_decor_spots.gd`
- `tools/walk_sled.gd`, `tools/walk_stations.gd` (the walks for the running game)
- `docs/ADJUSTING.md`, `docs/TOOLS.md`

**The one clash in the merge:** `docs/TOOLS.md`. The update had a new line about the road to Garden Row right above the one about the sled. Both stay.

## Known limits

- In an older save a decoration, or a washing line, may already stand on the new spot or where the sled parks. It stays there.
- The spot has no picture sign, because there is no picture of a Sled Post. Its name and price show within 2.2 m.
- The price is the start yard's at every base. Lucas may want the far ones cheaper (`data/planets.json`, docs/ADJUSTING.md).

## How it was tested

Godot 4.7.2 on the Windows laptop, headless, on 24 December, on the update at 0fcf2fc52 merged with this branch and with ten other branches (among them `team/playtest-words-de-es`):

- `test_far_yard`: 58 tests, `test_bughunt_decor_spots`: 2 tests, no failure of the game's. One in each ends red on this laptop only because of its known texture warnings.
- 16 test files of the touched code (builds, decorations, boost, bales on build spots, saves of empty bases, base plans, yard spots and obstacles, the way to every machine, Rime's yard, parties and walks, stations, pace, town lawns, bases): 183 tests, one failure and one more with the texture warnings.
- The failure is `test_hub_plan`, `test_gantry_quotes_the_outpost_at_a_distance_only_after_the_ground_is_ready`: the German line is too wide for the goal card. It comes from `team/playtest-words-de-es`, where "Posten reparieren" became "Außenposten reparieren". This branch changes no words: here and in the update at b54dbc967 the line is still "Posten reparieren". That test file is asked for again on this branch alone, no result yet.

The new tests have not run on the update without the change.

On an earlier version (d1f9c467 of 23 December, Godot 4.7.2 on the Windows laptop, without a window), before its last four repairs, so these say little about today's code:

- The round trip in the running game (`--walk-sled`): fly to Garden Row, nothing stands, the spot builds the post for its price, the sled is 1,786 m away, the post calls it, it is put far away again, Quit, Continue, the post still stands, the sled is where it was left, the post calls it again. 52 checks passed, 0 failed.
- `--walk-stations` (Garden Row and Gantry Works): 46 checks passed, 0 failed.
- Every far base of Anvil had room for a post (15 bases, levels 1, 3 and 5; the last base at level 5 did not run).

## UNTESTED

- The running game on this version: both walks above, and the round trip on Ochre, Tidewell, Rime and Anvil.
- Whether every base of Verdance, Ochre, Tidewell and Rime has room for a post.
- How the spot, the post and the Verdance yards without the crate stack look on a screen.
- A keyboard, a controller and the bar for the mouse alone, used by hand.
- A real save from before this change.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

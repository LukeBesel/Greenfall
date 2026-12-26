# Yard games: small games to replay

Short games the Scoopies set up beside the story. The first win is easy on purpose and unlocks something for
good; a second, much higher score wins a hat. Nothing in the story waits for them, losing costs nothing, and
each can be played again as often as one likes.

| Game | Where | First win | Master score |
|---|---|---|---|
| Trash Toss | Verdance, first base | 8 points: throwing trash anywhere | 24 points: the bucket hat |
| Can Alley | Verdance, second base | 8 points: a strong arm, throws go 1.44 times as far | 20 points: the propeller cap |
| Beetle Bop | Ochre, base 4 | 10 points: gliding (press the hop key again in the air and hold it) | 25 points: beetle feelers |
| Gull Drop | Tidewell, base 3 | 10 points: a lucky hand, throws near a bin curve in | 32 points: a gull for his head |
| Snowball Fight | Rime, base 11 | 8 points: snowballs anywhere on Rime, with an empty chest | 26 points: earmuffs |
| Bale Tower | Anvil, base 10 | 7 points: steady hands, one more bale to carry | 26 points: a tiny bale to wear |

- **What there is:** `data/yard_games.json`; its `_doc` line explains each field.
- **Code:** `planet/games/`. `yard_games.gd` puts up the boards, starts and ends a game and keeps the scores.
  `yard_game.gd` is what every game builds on, `throw_game.gd` what the games with a throw share.
- **Start:** a board goes up once the ground of the game is clean. E at the board starts, E ends early.
- **Saved:** `GameState.flags["yard_games"][id]` (best, won, master, tries), `flags["games_won"]` and
  `flags["throw_best"]` (both travel between planets, `systems/locker_items.gd`), stats `yard_games_won`,
  `throw_far_m`, `throw_bin_m` and `game_<id>_master`.
- **While one runs** `Races.running(world)` is true, so storms and story lines wait as they do in a race.

## Throwing trash (`free_throw.gd`)

Hold the drop button with trash in the chest and no bale in hand, look, let go. The piece stays in the chest's
count while it flies. In a trash bin it leaves the chest and is paid once, at the loose price; anywhere else it
flies back. So it is never lost, never counted twice, and never lies on ground that counts as clean.

Two hidden achievements, in the game only because Steam's list is full: a throw of 40 m, and one of 20 m into a
bin. Until then the Codex shows them as "Secret achievement".

## Adding one

1. Find free ground: `--games-lane=SITE` (with `--lane-long --lane-wide --lane-far`) prints places;
   `--lane-map=FILE.png` (drawn) shows the base from above. Look at it: some heaps and drifts have no body.
2. Add it to `data/yard_games.json`, write `planet/games/<script>.gd` on top of `yard_game.gd` (`begin`, `tick`, `end`).
3. Name its stats in `tools/goal_audit.gd` SOURCES. Put its words in `tools/words/new/`, then run `tools/extract_strings.py`.
4. Give `tools/games_play.gd` a `_play_<id>` and play it: `--game=ID` (`--game-miss=0.5` aims worse,
   `--game-runs=N` plays again, `--game-free` tries throwing anywhere, `--game-save` and `--game-look` a quit and a load,
   `--game-level=2` wakes the base first, `--game-away` leaves and comes back, `--game-perks` and `--game-glide` try the
   unlocks, `--game-film=DIR` keeps pictures).

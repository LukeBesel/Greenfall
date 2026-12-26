# Yard games beside the story

The Scoopies run six optional games. A first win unlocks a move or improves one. A master
score earns a hat. One round can earn both. Losing costs nothing, and the board stays open for another try.

| Board | Town and site | First win | Master score |
|---|---|---|---|
| Trash Toss | Landing Yard, Verdance 0 | 8 points unlock throwing trash from the chest | 24 points earn the Bucket |
| Can Alley | Crane Court, Verdance 1 | 8 points make chest throws faster once Trash Toss is won | 20 points earn the Propeller cap |
| Beetle Bop | Bench Cut, Ochre 3 | 10 points unlock gliding | 25 points earn Beetle feelers |
| Gull Drop | Tidewell, base 3 | 10 points make throws near a bin curve in | 32 points earn a gull for his head |
| Snowball Fight | Rime, base 11 | 8 points unlock snowballs anywhere on Rime with an empty chest | 26 points earn earmuffs |
| Bale Tower | Anvil, base 10 | 7 points: one more bale to carry | 26 points earn a tiny bale to wear |

## Starting, scoring and leaving

At home or at an awakened base, clean the game's ground and approach the line. Put down any bale
and use **Interact** at the board. The board shows the target and the move, then the best score and
master target after a win.

- In the throwing games, hold **Drop** or **Scoop**, aim and release. There is no clock.
  Trash Toss gives 12 throws. A hit scores 1, 2 or 3 points by row, plus one for going through the rim.
  Can Alley gives 8 balls. Each tin knocked off scores one. Clear all 18 and each ball left earns two more.
- In Beetle Bop, steer into the beetles as they pop up. Each hit scores one. Hitting a duck costs one
  point, down to zero. The round ends after all 30 beetles and the last guests have gone.
  To glide after winning, jump, then press **Jump** again in the air and hold it.
- In Gull Drop, glide under what the gulls let go. A ring on the ground or the water shows where it lands.
  Each piece scores one, a rubber duck three.
- In Snowball Fight, throw as above at the Frost Plows behind the snow walls and move aside when one throws
  back. A hit costs a point.
- In Bale Tower, **Interact** lets the swinging bale go. A nearly true one counts double, three may fall.

**To leave early, walk away from the line.** Go more than 11 m from its centre in Trash Toss or Can Alley,
or more than 15 m in Beetle Bop and Gull Drop. Mounting the sled or leaving by rocket also ends the game. Interact has
no second press to quit. The start still counts as a try. An abandoned round posts no score or prize.

## What the game keeps

`data/yard_games.json` names the games, sites, ground, scores and prizes. In `planet/games/`,
`yard_games.gd` manages the boards, starts and results. All games extend `yard_game.gd`.
The two throwing games share `throw_game.gd`.

- `GameState.flags["yard_games"][id]` holds `told` (the board announcement), `tries`, `best`, `won`
  and `master` as they are earned. `flags["games_won"]` and the `far` and `bin` records in
  `flags["throw_best"]` travel between planets through `systems/locker_items.gd`. Records use centimetres.
- Stats use `yard_games_won`, `game_<id>_master`, `throw_far_m` and `throw_bin_m`. Throw stats use metres.
- A round counts as `Races.running(world)`. The weather holds new spells and fades an active storm.
  The subtitle bar holds notices except warnings. `YardGames.on_screen(world)` also covers the result.

## Throwing trash outside a game

After Trash Toss, walk on foot in follow view with trash in the chest and no bale in hand.
Hold **Drop**, aim and release. Can Alley multiplies launch speed by 1.2 outside games.
The distance also depends on the aim and Lumi's movement.

`free_throw.gd` leaves the piece in the chest count while it flies. A bin takes up to the amount
of that kind still in the chest and pays the loose price once. A miss flies back. A throw never
puts loose trash on clean ground.

The in-game achievements are A Good Arm (15 m) and Saved a Trip (6 m into a bin).
Out of Here (35 m) and Nothing but Bin (20 m into a bin) appear in the Codex as
“Secret achievement” until earned.

## Adding one

1. Find free ground with `--games-lane=SITE`. The default search uses
   `--lane-long=28 --lane-wide=12 --lane-far=90`. A drawn run with `--lane-map=FILE.png` shows the base from
   above. Check it for heaps and drifts without collision bodies.
2. Add an entry to `data/yard_games.json`. Extend `yard_game.gd` in `planet/games/<script>.gd`
   and implement `begin`, `tick` and `end`.
3. Register any new stats in `tools/goal_audit.gd` under `SOURCES`. Put translations in
   `tools/words/new/` and run `tools/extract_strings.py`.
4. Give `tools/games_play.gd` a `_play_<id>` and run it with `--game=ID`. Use `--game-miss=0.5`
   to vary aim in the throwing games or set the response delay in Beetle Bop. `--game-runs=N`
   repeats the game. `--game-level=2` wakes the base first. `--game-away` leaves by foot and rocket.
   `--game-free` and `--game-glide` try chest throws and gliding. `--game-film=DIR` saves pictures.
   Run with `--game-save`, then `--game-look` on a second run without `--fresh` to see what was kept.

`--game-perks` tries two unlocks outside their games: the lucky hand on Tidewell (a throw beside the bin,
with and without it) and snowballs on Rime. It writes its own list of won games, so leave it out of a run
whose save `--game-look` reads afterwards.

Requested by Lucas

NOT READY: the tests are still in the queue. Needs a review.

# Five robot bugs: orders refused, a Parts Finder that stood still for good, bales left lying, speed lost

## What was wrong and what changed

1. **"No available robot can reach this hex" while a free robot stood near.** In Juno's view the nearest robot was picked even when it had the hiccups and waits for Lumi. It took no order, and the search ended there. Clicking a row for painted ground then sent nobody. Now a robot that waits is passed over (`robots/sphere/sphere_command.gd`).
2. **The Parts Finder stood still for good.** A planet has one, and a second one is not sold. Once the trash its own base can reach was searched, it stood there "Looking for work". Now it rides to the open base with the most trash that nobody has searched, at any time, not only in the last tenth of the planet. It does not leave while Lumi is close enough to see it. A message says so once per planet (`robots/sphere/crew_ride.gd`, words in six languages in `tools/words/new/playtest-bugs-robots.json`).
3. **Lumi's bales stayed where they lay.** An idle Multibot carries them to the scale, but not once the last dirty hexes lay on an islet. Then nobody took them at a base without a Haul Bug (`robots/sphere/sphere_bales.gd`).
4. **A bought speed was taken away again.** A robot on its way out of a corner drives carefully and gets its old speed back at the end. An upgrade or level bought in those seconds was lost for that robot until the game was loaded again (`robots/sphere/yard_drive.gd`, `robots/sphere/sphere_fleet.gd`).
5. **A robot with the hiccups was flown to another base.** The shuttle and the ride at the end of a planet took it along, and the spot where Lumi can help went with it (`robots/sphere/crew_ride.gd`).

No price, no route and nothing in the save changed, apart from one new flag for the message in 2 (`finder_moves_on`). Old saves need nothing.

## How it was tested

Not run yet.

## UNTESTED

- The drawn game: nobody has watched the finder leave or the robots drive.
- The new message on screen, and its translations by a native reader.
- A real save from a player with a finder that already stands still.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

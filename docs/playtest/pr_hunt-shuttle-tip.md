Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Juno: a word about the Crew shuttle when every robot's place is taken and some have nothing left to do

**What was wrong**
An old note, and still true: late on Rime, with the robot limit reached, the crews of finished bases rest while the last bases hardly move. The free Crew shuttle would take them there, but it is off until the player switches it on, and only a page of the Bot Bay speaks of it. From 90% of the planet on they ride by themselves; before that nobody says a word. Found by reading the code.

**What changed**
- `systems/glim/glim_guide.gd`: Juno says once on each planet: "Some robots have nothing left to do. Switch on the free Crew shuttle at the Bot Bay. It takes them where there is work."
- `robots/fabricator/bot_fabricator.gd`, `shuttle_tip`: only when no robot can be bought any more, the shuttle can be switched on and is off, less than 90% is clean, and somebody would really ride. It looks at most every 10 seconds.
- `robots/sphere/crew_ride.gd`: the search for who rides next stands by itself (`next_ride`), so that asking moves nobody.
- One new sentence, with six translations in `tools/words/new/playtest-hunt-shuttle-tip.json`. No price, route or pace changes.

`team/playtest-bugs-robots` changes other lines of `robots/sphere/crew_ride.gd`.

**How it was tested**
Not run yet: one new test in `tests/test_robots_every_planet.gd`, one in `tests/test_glim_guide.gd`.

**UNTESTED**
- The line in a real late game on Rime.
- The translations: written with the words the game already uses, no native reader has seen them.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

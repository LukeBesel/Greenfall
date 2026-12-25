Requested by Lucas

NOT READY: the tests have not run yet, and it needs a review.

# Story, films and endings: bugs found by reading, each with a test

## What was wrong
1. **The party of a finished town.** Press E at the party and ride off while the robots dance: the dance stood still from then on. The game's music stayed silent for as long as that base was awake, and the group photo never came up.
2. **A parcel for another world, on the old planet.** Say yes to a parcel, fly back, take the rocket to another base there, save and Continue: the goal card was empty and nothing said where to go. Without the reload the card asked for pieces that were not there.
3. **The last look at a parcel.** The film began 1.6 seconds after the last piece whatever was on screen. With Esc or the map in that moment it played on behind the menu, and closing the menu let Lumi walk about in the middle of the film. On Anvil the water comes down by itself for about half a minute: whoever took the rocket meanwhile got the film in the middle of the flight.
4. **Rime's film at 100%.** It waits up to 18 seconds until WREN has finished, then runs 48 seconds. The director stopped waiting after 60, so the look back and the letter could come up over the film's last shot.

## What changed
- `story/town_evenings.gd`: a dance that has begun goes on wherever Lumi is.
- `story/world_parcels.gd`: away from the old home base the card says "Back to ..." and the rocket's list marks that base. No card while a base still builds up.
- `story/parcels/work.gd`, `story/parcels/anvil_ice.gd`: the last look waits for a free screen, and is left out when Lumi has flown off. On Anvil it then waits for his next visit.
- `systems/homeward_director.gd` (outside `story/`, one small function): the time limit does not break into a film that still has the screen.

No new words.

## How it was tested
Not run yet: `test_fun_parties`, `test_world_parcels`, `test_planet_hooks`.

## UNTESTED
The drawn game, sound, a controller, and the whole way through a real save.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

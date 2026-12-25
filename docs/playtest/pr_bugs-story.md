Requested by Lucas

NOT READY: the tests have not run yet, and it needs a review.

# Story, films and endings: bugs found by reading, each with a test

## What was wrong
1. **The party of a finished town.** Press E at the party and ride off while the robots dance: the dance stood still from then on. The game's music stayed silent for as long as that base was awake, and the group photo never came up.
2. **A parcel for another world, on the old planet.** Say yes to a parcel, fly back, take the rocket to another base there, save and Continue: the goal card was empty and nothing said where to go. Without the reload the card asked for pieces that were not there.
3. **The last look at a parcel.** The film began 1.6 seconds after the last piece whatever was on screen. With Esc or the map in that moment it played on behind the menu, and closing the menu let Lumi walk about in the middle of the film. On Anvil the water comes down by itself for about half a minute: whoever took the rocket meanwhile got the film in the middle of the flight.
4. **Rime's film at 100%, the end.** It waits up to 18 seconds until WREN has finished, then runs 48 seconds. The director stopped waiting after 60, so the look back and the letter could come up over the film's last shot.
5. **Rime's film at 100%, the beginning.** While it waits, the map and the rocket's list still open. It began over them, took the map's camera for Lumi's, and gave that one back at the end.
6. **The last scene of "The long night" on Rime.** The same in the 1.8 seconds between the last lamp and the scene. After a Continue it could also begin behind the loading screen, or for a Lumi who was hundreds of metres away.
7. **The snail, the gnomes and the old screens.** With E pressed quickly the snail stayed a little higher each time, and the arcade, the microwave and the radio stayed bright in the wrong colour.

## What changed
- `story/town_evenings.gd`: a dance that has begun goes on wherever Lumi is.
- `story/world_parcels.gd`: away from the old home base the card says "Back to ..." and the rocket's list marks that base. No card while a base still builds up.
- `story/parcels/work.gd`, `story/parcels/anvil_ice.gd`: the last look waits for a free screen, and is left out when Lumi has flown off. On Anvil, where the water runs by itself, it then comes on his next visit.
- `story/eggs.gd`: a second press ends the first movement before it begins its own.
- Outside `story/`, each as small as possible:
  - `systems/homeward_director.gd`: the time limit does not break into a film that still has the screen or still waits for its turn.
  - `planet/planets/rime/rime_finish.gd`: the film never begins over a menu, the map, the rocket's list or a flight, and its 18 seconds stand still meanwhile.
  - `planet/planets/rime/tales/long_night.gd`: the same; when Lumi has flown off, the scene comes when he is back at the glasshouse.

No new words.

## How it was tested
Not run yet: `test_fun_parties`, `test_world_parcels`, `test_planet_hooks`, `test_rime_finish`, `test_rime_night`, `test_eggs2`.

## UNTESTED
The drawn game, sound, a controller, and the whole way through a real save.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

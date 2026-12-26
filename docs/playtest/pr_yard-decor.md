Requested by Lucas

# Eight more things to build in the yard, made of scrap

Not READY yet: nobody has seen the eight drawn in the game, and the tests are asked for again after the last repair, no
result yet. Reviewed by a second helper (what changed: below).

## What is new

Garden Mode had ten decorations. Now there are eighteen. The eight new ones are scrap turned into something
good, two that suit each later planet. They can be bought on every planet, as the first ten.

| Decoration | Price (cubes) | Charm | Made of |
|---|---|---|---|
| Truck Door Bench | 7000 | 1.7 | planks on two wheel rims, a truck's door as its back (Ochre) |
| Hubcap Flowers | 4500 | 1.2 | hubcaps and cut tin on rods, in a tyre (Ochre) |
| Spoon Wind Chime | 8000 | 1.6 | spoons and forks between two oars; they sway (Tidewell) |
| Boat Flower Bed | 9000 | 2.0 | an old rowing boat full of flowers (Tidewell) |
| Washing Drum Lantern | 5500 | 1.3 | a washing machine's drum with a lamp inside (Rime) |
| Kettle Bird House | 6500 | 1.5 | an enamel kettle, a teaspoon as its doorstep (Rime) |
| Cog Sundial | 10000 | 1.8 | a cog on a piece of rail, a rail spike for the shadow (Anvil) |
| Scrap Heron | 14000, 4 finds | 2.4 | shovel blades, a spring for its neck (Anvil) |

- The prices lie between the first ten: charm for each cube is never better or worse than theirs.
- Lumi can step up onto the bench and the boat. He walks round the other six.
- The lantern is one of the yard's night lights: bright at night, faint by day, off from 48 m away, no shadow.
- The spoons sway only near the camera, and hang still with Reduced motion.
- `systems/decor.gd` did not change. A game without this change keeps the new kinds in the save and does not show
  them. The rocket already sends Lumi to another side when something tall stands where he climbs out (merged with
  bugs-travel).

## What changed

- `art/decor_scrap.gd`: new, all eight shapes in code. No outside files.
- `art/decor_props.gd`: hands the new ids on. The first Bench is now solid at its back, up to 0.64 m (Lumi walked up
  through it from behind; from the front he still stands on the seat, and the robots' way round it is as wide as
  before). The light of the first Garden Lamp now follows the sun as the yard's own lamps do (it shone all day).
- `data/decor.json`: the eight entries.
- `data/achievements.json`: "Full Catalogue" asks for every kind of decoration, so its number goes from 10 to 18.
  Who has it keeps it.
- `tools/words/new/playtest-yard-decor.json`: names and descriptions in six languages.
- `tests/test_decor_scrap.gd`, `tests/test_decor_scrap_world.gd`: new.

## What the review changed

- The helper class for free shapes was called `Skin`, as a class of Godot's own is. Godot refuses that,
  so nothing that uses the decorations would have loaded (found by reading, the old state was never run). It is
  called `Faces` now.
- The boat took the first plant of each flower file. For the blue ones that is a clump which would have been 1.3 m
  wide, far over the boat's sides. It takes the slimmest one now, as thin as the gardens have it.
- The Truck Door Bench could lift Lumi when he pushed at it from behind: its back is 3 cm thicker inside.
- The Scrap Heron's collider ended 15 cm short of its beak: when Lumi hopped in front of it, the tip went into him (the
  one failure of the first run). It now reaches as far as the beak; the test's measure was right and stays.
- The first Bench and the first Garden Lamp, see above. Three tests more.
- Not changed: the first Flower Bed puts whole rows of plants (1.3 to 4 m long) where one flower belongs, so they
  hang over its kerb. Beds that players have would look different, and nobody can look at it here.

Who has "Full Catalogue" keeps it, in the game and on Steam (an unlock is never taken back). Who had 9 of 10 now
sees 9 of 18.

## How it was tested

The first run (with the review's first two commits, merged with three other branches): 63 tests in the ten files
below, 1 real failure (the heron, above; repaired since), 1 test marked only for this laptop's known texture warnings.
Asked for again after the repair and after merging the newest `team/update-one`, no result yet:

- `test_decor_scrap`: bought, turned, moved, saved and loaded; prices; inside their own cells; solid where they are
  seen; triangles and draws; Lumi walks and hops at each from four sides and stands on the low ones; out of the
  rocket with each one in the way.
- `test_decor_scrap_world`: the same through the real Garden Mode on the home base, robots drive round them,
  refused on the machines and on the rocket's pad.
- Neighbours: `test_decor`, `test_bughunt_decor_lumi`, `test_bughunt_decor_robots`, `test_bughunt_decor_sled`,
  `test_bughunt_decor_spots`, `test_bughunt_garden_mode`, `test_achievements`, `test_hunt_travel_step_out`.

The shapes were looked at in a simple drawing made outside the game, not in the game itself.

## UNTESTED

- The boat's chosen flowers: the test only measures how wide one plant is, not where all ten stand.
- The drawn game: looks, light, colours, the flowers in the boat, the green and red ghost while placing.
- The translations: by eye only. The Japanese and Chinese characters are all in the game's fonts.
- A far base on another planet.

To look at them: start with `--fresh --orbit --no-intro --garden`, open Garden Mode from Pause, and turn the wheel
to items 11 to 18. Look at the lantern by night too.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

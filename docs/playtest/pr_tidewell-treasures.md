Requested by Lucas

# Eight more things to find on Tidewell

Needs a review.

## What is new

Tidewell's bases 4 to 11 each hide a second thing somebody left behind. Four lie by the water and four on higher ground,
each for a reason. Each has an owner, a short note on paper, a hint that says where to look, and one warm line from Juno
when Lumi picks it up.

| Base | What | Where and why |
|---|---|---|
| Coral Reach | Reef Slate | by the water: Ines counted the corals and dived twice for the pink one |
| Bell Moorings | Knot Board | by the water: the mooring keeper's knots, one that nobody can undo |
| Pim's Hill | Cardboard Spyglass | high up: Pim looked at the sea through it |
| Old Ferry Dock | Ticket Punch | by the water: fish in every ticket, hearts on the last day |
| Kelp Shallows | Kelp Fiddle | high up, where its kelp strings stay dry |
| Tern Rocks | Tally Counter | high up: the terns were counted there, it still says one |
| Sunk Pier | Can of Sea Air | by the water: the cannery's last can, with no fish in it |
| Far Rig | Rail Lantern | high up: the cook hung it out for boats every night at seven |

They are kept, shown and counted like the nine that were there: on the Treasures shelf, in the Codex and in the Museum's
case for Tidewell (17 things in place of 9). No step, price or letter waits for them. An old save keeps what it has, reads
9 of 17, and finds the new ones when Lumi comes back to a base.

## Shared files

This branch contains `team/playtest-ochre-treasures` (5a41b6b74) as a merge, so that both use one version of
`story/treasure_props.gd`, `story/treasures.gd` and `tools/extract_strings.py`. All three are Ochre's. The first and the last
are unchanged here. `story/treasures.gd` has four extra lines in `_plan`: a find with `by` asks `story/treasure_places.gd` for
its place first. Finds without `by` are laid as before.

Why `by` and not `near`: the shared planner does not know the slope of a beach, which the drawn ground has and the height
field has not, and it only looks 26 m around for a way out. On Tidewell a thing could hang over the sand, or lie on
an islet of its own.

Both branches are in `team/update-one` (this one as 059c47c94). What came after that, on top of it:

- The painted pictures of the eight shapes take less work: fewer points and shorter sums, and what repeats is painted once.
  A base is built in one frame with its finds, so the time counts there. They should look the same.
- The test also asks whether the race courses belong to this globe, and prints how long each shape takes to make.

## Own files

- `data/planets/tidewell/treasures.json`: eight entries at the end.
- `story/things/tidewell_more.gd`: the eight shapes, in code, welded into one mesh for each surface and made once.
- `story/treasure_places.gd`: by the shore or on the heights, on the base's own island, on dry and level ground.
- `tools/words/new/playtest-tidewell-treasures.json`: the new texts in six languages.
- `tests/test_tidewell_treasures.gd`: lays them on the real Tidewell, with what stands between the bases and the three
  races, and walks from each to its base. Also: with everything clean already, old saves, texts, models, picking up.
- `docs/ADJUSTING.md`: the field `by`.

## How it was tested

Asked for, no result yet: `test_tidewell_treasures`, `test_treasures`, `test_find_everything`, `test_museum_hall`,
`test_museum_route`, `test_crew_finds`, `test_every_test_loads`.

## UNTESTED

- This laptop has no test result yet, and the game was not started with it. How long the shapes take to make is not measured.
- Nobody has seen the eight models, on the ground, on the shelf or in the Museum.
- The test knows the ground and the outskirts, not the finished decks with their ramps, nor what the islands' own jobs
  put down while they run.
- Juno's lines in the running game: when they come, and whether they get in the way of the message above.
- The words in German, Spanish, French, Japanese, Portuguese and Chinese were only read, not checked by the script (no
  Python here) and not by anybody who speaks them at home.
- Codex pictures (`ui/pictures/codex/treasure_<id>.webp`) are not made. The shelf shows the live model without them.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

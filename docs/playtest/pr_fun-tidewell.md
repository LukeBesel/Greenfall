Requested by Lucas

**NOT READY: the tests have not been run yet. It needs a review.**

# The harbour band at North Quay (Tidewell)

A small new thing to find and mend on a walk, beside the story.

## What a player gets

- Five posts with empty hooks and a notice stand at the water's edge near North Quay. The harbour band used to practise there on Tuesdays. The wind took the instruments.
- Each instrument lies under the trash somewhere round the quay, below a little flag in its own colour: a bait drum, the other half of the tuba, a plank piano, a bottle rack and a steel pan.
- Lumi cleans the hex and picks the instrument up (the use key or button). He can carry one or all five, piled on his head.
- At the stand he hangs them up one by one. Each one joins the tune, so the music grows from one part to five.
- With the fifth the band is whole. Bunting and warm bulbs hang between the posts, and something rattles in the tuba: 4,500 cubes (scaled like the other rewards) and 50 parts, once.
- From then on the band plays by itself when Lumi comes by. At the stand he can ask for one of two tunes or let the band rest.
- Mr. Haddow's deck chair stands there with its back to the music. Once the band is whole it can be turned round. There is another letter on the other side, and a gull takes the seat.

No timer, nothing to lose, no card, no step of the story, no share of the 100 %. No new image, model or sound file: the props are made of the game's own kit, the music of the samples the score is made of.

## What was there already

The mail round, the walking forest, the song under the water, the lost ferry (chart, dive, bell), the big wind and its beach finds, the island jobs, the outer islands, the harbour radio, keepsakes, old TVs, the museum, the sea animals and the message in a bottle. None of them is about making music.

## Files

- New: `planet/planets/tidewell/tide_band.gd` (what happens), `tide_band.json` (numbers and tunes), `tide_band_player.gd` (music), `tide_band_props.gd` (looks), `tide_band_words.gd` (texts), `tests/test_tidewell_band.gd`, `tools/words/new/playtest-fun-tidewell.json` (all new texts in six languages).
- Changed: `planet/planets/tidewell/hooks.gd` (puts the band into the world, and tells the sea animals to keep clear of it).
- Saved in one new entry, `GameState.flags.tw_band`. A save without it simply starts with the band not yet found.

## Tests

Not run yet: test_tidewell_band, test_island_jobs, test_tidewell_animals, test_keys_in_text.

## UNTESTED

- The game itself, drawn or not: how the band looks, where it lands on the real North Quay, whether posts, flags and chair stand well on the ground.
- How it sounds, how loud it is, and whether the tunes are nice to hear.
- A real controller. The band uses the same use key or button and the same prompts as everything else.
- The six translations have not been read by a native speaker, and long lines were not looked at on the screen.
- Speed on Low.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

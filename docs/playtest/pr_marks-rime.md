Requested by Lucas

# Rime: something new at each "Clean N%" step (the Kettle Cup)

**Needs a review. Not READY: the tests are asked for and have no result yet, and nobody has looked at a picture of it.**
It stands on the shared part of the marks (`team/playtest-clean-marks`), which is in `team/update-one` since f58f42088; that version is merged into this branch, so nothing else has to come first.

**What is new**
Rime's crews had a winter game: they filled kettles with tea, let them freeze and slid them over the ice at a target, base against base. The last match was never finished. Each of 17 steps frees one more piece of that story from the snow. Every piece stays for good, stands beside a ploughed way out of its base (three stand in the way itself), and does something with the use key.

| Share | Base | What stands there | What the use key does |
|---|---|---|---|
| 1% | Drill Camp | a kettle with the number 1 | knock on it |
| 4% | Drill Camp | the score board, seven all | read the house rules |
| 10% | Thaw Springs | a kettle that melted through the ice | pull it up, it sinks again |
| 20% | Derrick Nine | a ramp | let the kettle go |
| 30% | Melt Works | the giant kettle | push it, one millimeter each time, and the sign counts |
| 40% | Lantern Lake | a target of ice lamps | change which rings glow |
| 50% | Drill Camp | twelve knitted hats | put the orange one on the first kettle |
| 55% | Weather Hut | a kettle as wind vane | spin the mugs |
| 60% | Ferry Cut | a kettle on skates | push it round its post |
| 65% | Pipe Bend | the referee's steam whistle | blow it |
| 70% | Glasshouse Ridge | a kettle with flowers under glass | turn it to the light |
| 75% | The Borehole | a listening pipe | drop a pebble |
| 80% | Relay Ridge | a loudspeaker and a bench | hear a bit of an old match |
| 85% | Mess Hall | a soup pot with a spout | lift the lid |
| 90% | Drill Camp | the lane and its rings | sweep the ice |
| 95% | Drill Camp | the flags of all bases, and the first kettle comes loose | slide the last kettle: eight all |
| 100% | Drill Camp | the cup | polish it; Lumi's name is on it once he has played |

Nothing is timed, counted against the player or paid. There are no new characters, and Rime's own story is not mentioned.

**What changed**
- New: `data/planets/rime/marks.json`, `planet/planets/rime/marks/` (17 marks, `kettle_mark.gd` for what they share, `kettle_props.gd` for the models; all shapes are built in code, no picture, sound or model file).
- `data/planets/rime/preload.json`: the new scripts are loaded one by one while the planet is built.
- New test: `tests/test_rime_marks.gd`. Words in six languages: `tools/words/new/playtest-marks-rime.json`.
- Saves: only what the shared part already keeps (`clean_marks`). An older save that is past a step finds its piece standing.

**How it was tested**
- Asked for, no result yet: `test_rime_marks` (all 17 on the real Rime: planned, played, used twice, saved, loaded, standing again), `test_clean_marks`, `test_planet_files` and `test_rime_hall`.
- Read, not run: the count of "marks" on the hall's card (c3eb7170f) is about the painted fields of its sliding blocks and lives in `stats` as `rime_hall_1` to `_8`; these marks live in `clean_marks`. The two share no key and no text. The new last chapter keeps clear too: its drawings stand within 18 m of Drill Camp's middle, the marks from 22 m on, and the Ice Run lies beside the way they stand on.
- A small script compared the words with the scripts: every text has six translations with the same placeholders, and every letter in them is already used in the older texts.

**UNTESTED**
- How it looks and sounds, by day, by night and on Low, and how well each piece meets the snow it stands on.
- How the robots walk past the three things in the way itself: the first kettle, the ice lamps and the lane.
- Playing it by hand with keyboard or controller.
- The translations were not read by native speakers, and `tools/words/check.py` could not run here (no Python).

🤖 Generated with [Claude Code](https://claude.com/claude-code)

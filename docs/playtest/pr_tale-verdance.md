Requested by Lucas

**READY.** 29 tests passed, none failed, on `team/update-one` 6f32fbec2, together with other branches, on the Windows laptop (headless), 25 December. Nobody has looked at it in the drawn game yet. Two more test files (texts without key names, parcels) still wait in the queue.

# Verdance: the story read through, 22 lines put right, and one small new thread


Reviewed by a second helper on 25 December: every changed line read, nothing found that changes the route, a goal, a price or a save. The review merged the newest `team/update-one` and changed:

- The card about the lake said "There's a sofa in the lake." There is no sofa in the game. It says "There's a tyre in the lake." now: old tyres do float there.
- Smoother German, Spanish, French, Japanese, Portuguese and Chinese in a few of the new lines.
- Four of the five key sentences and the note with "he" had come into `team/update-one` meanwhile, by other branches. Their words are out of this branch's words file. What this branch still adds there is the fifth sentence (`rime_moss.json`, `turn_why`) and a test that also finds "press of E".

One thing seen and left alone (`story/objectives.gd` is the lead's): a player who bought the base's level 4 before waking base 4 gets the notice "Four bases are awake, and the rocket has a star chart." straight after the notice of the waking itself. They come one after the other, not on top of each other. `complete()` could leave it out while `quiet_until_ms` runs, as `_complete_goal()` does.

## New: what the Settlers want to see first

Between "Clean the west bank" and base 6 the story had long quiet stretches. A small thread now runs through them. It uses only what the game already has.

- **Five cards in the paper trash** (`data/banter.json`, `card_*`). Before they slept, the Settlers wrote down what they want to see first. Lumi and Juno find the cards while picking up paper on Verdance, each once a game, in any order: a bed of one's own, the lake with fish in it, a robot called Helper (the one in Ellie's drawing), the Big Wheel with its lamps on, and nothing before ten o'clock.
- **Two new chapters** (`data/chapters.json`). "Bases by air" was one chapter from base 3 to base 6. It now ends at the star chart; "Big Wheel" starts with the flight to base 5 and "Tall Stack" with the flight to base 6. WREN says one line at each start and tells what was on the list. The titles are names the game already has, so they are translated.
- **One wish ticked off** (`data/story_arc.json`). On the first way back to Verdance WREN says that one Settler only asked to see grass again.

Verdance has nine chapters now instead of seven. No goal, price, reward or step changed. An older save takes its place in the new list and plays nothing afterwards.

## Changed lines, and why

| File | Before | Now | Why |
|---|---|---|---|
| `wren_lines.json` | One of the old cleaners, working again. I had stopped hoping to see that. | A new cleaner, built today. I had stopped hoping to see that. | It is said about the first robot Lumi builds, not an old one. The same moment with a clearer signal already calls it the first new robot. |
| `wren_lines.json` | That street is still there. You have driven down it. | That street is still there. You have been down it. | Lumi hovers, he has never driven. |
| `wren_lines.json` | They wanted gardens on every roof. Let's give them that. | They wanted gardens on every roof. We have started with the ground. | A promise the game does not keep: nobody makes roof gardens. |
| `wren_lines.json` | When the Greenfall comes, I will try to wake them. | You left them a flower, {name}. It was the best part of a long lunch. | A promise the game does not keep: the two never wake. Lumi leaves them a flower, so WREN speaks of that. |
| `wren_lines.json` | The blue door, the flower box, the tomato that counts as a flower. Let's find it. | The tomato that counts as a flower. I hope somebody watered it. | "Let's find it" sent the player looking for a blue door that is nowhere in the game. |
| `wren_lines.json` | Three beeps. | Three beeps. It has been trying to tell somebody for a long time. | Dull: it only named what one hears. |
| `wren_lines.json` | One sock. | One sock is a start. | Dull: it only named the thing. |
| `wren_lines.json` | One sock. The Settlers never found the other one either. | The Settlers never found the other one either. They did look. | Began with the same two words as the line above. |
| `wren_lines.json` | A very large potato. | I did not know they could grow that big. | Dull: it only named the thing. |
| `wren_lines.json` | A good catch. | That net held on for a very long time. Now it can rest. | Dull, and there is no catch: Lumi sets the net free. |
| `wren_lines.json` | Notes. From the builders. | Somebody wrote down how all of this was made. | Dull: it only named the thing. |
| `wren_lines.json` | A guard in the field. | An old robot in a hat, still on duty. | Dull: it only named the thing. |
| `wren_lines.json` | ...signal... old one... | There is an old message here, Lumi. Faint, but still there. | Broken speech with dots, which WREN no longer has (docs/LOCALIZATION.md). |
| `wren_lines.json` | Another world alive. I logged it for the Cradle: 'Planet restored. Robot insufferably pleased with itself.' Accurate? | Another world alive. I wrote it in the log: 'Planet restored by {name}.' I read that page twice. | Laughed at Lumi at the end of a whole planet, and called him "itself". |
| `eggs.json` | Mum says the cleaning robots will come back when the paperwork is sorted. I don't know what paperwork is but it sounds very slow. | Mum says the cleaning robots are only asleep, and they will come back when there is enough power. I don't know how much enough is but it sounds like a lot. | Left over from the office with its papers that the story no longer has. The memo on the same planet says the power ran low. |
| `eggs.json` | A hand-painted banner by the old landing field. The ground crew's robots repainted it every spring, so it would look fresh when the ark came down. Their spelling got better. | A hand-painted banner by the old landing field. The ground crew's robots painted it fresh every spring until their batteries ran out. The spelling got better. | Said the robots kept painting for all the years. Their batteries ran out, as everywhere else. |
| `codex.json` | White cranes circle high over the old landing field on slow wingbeats. The ark's seed vault carried their eggs; this flock is the first to fly. | White cranes circle high over the old landing field on slow wingbeats. Nobody knows where they waited all this time. This is the first place they came back to. | The ark never came down, so no eggs did either. The birds came back by themselves. |
| `story_reasons.json` | The more ground is clean, the more the crews can keep clean without you. | Six bases are awake. Now their crews can show what they can do. | Went round in a circle and gave no reason. It comes right after base 6 wakes. |
| `story_reasons.json (base2_4)` | A strong second base keeps its side of Verdance clean. | With more power, the second base can run a bigger crew. | Word for word the reason of the goal before it. |
| `planets.json` | Relight the last bus. Its route still leads home. | The last bus never left. Switch its lights back on. | The bus never drives, so its route leads nowhere. |
| `story_arc.json` | There's your first garden, Lumi. I can see it from the window now. | There's your first garden, Lumi. One Settler only asked to see grass again. I have ticked it off. | Now part of the new thread. |
| `chapters.json (by_air, done)` | All six bases are awake again. | Four bases are awake, and the rocket has a star chart. | The chapter now ends at base 4. The old line moved to the end of "Tall Stack". |

## Small wrong sentences (job C11)

- **Five sentences named the key "E"** on the card of the parcels between planets: `data/parcels/anvil_ice.json` (`push_why`), `rime_moss.json` (`turn_why`, `free_why`), `tidewell_lens.json` (`cloudy_why`, `turn_why`). That is wrong with a controller or a changed key. They say `{interact}` now, and the card puts the player's own key there: "[E]" on the keyboard, "[A]" on an Xbox controller. No parcel text did this before; other card texts do.
- **WREN is "he"**: no text of this branch calls him "she".
- "Roll 1 km." and "Roll 10 km." were already gone from the game. So were the Ochre lines that say "Dig".

All new words are in `tools/words/new/playtest-tale-verdance.json` in six languages. Until they are merged, the new lines show in English.

The branch `team/playtest-key-names` held a first version of the key repair. It is in `team/update-one` already.

## Files

`data/parcels/rime_moss.json`, `tests/test_texts_name_no_key.gd`, `data/banter.json`, `data/chapters.json`, `data/codex.json`, `data/eggs.json`, `data/planets.json` (one description, no numbers), `data/story_arc.json`, `data/story_reasons.json`, `data/wren_lines.json`, `tests/test_chapters.gd` (nine chapters), new `tests/test_tale_verdance.gd`, the words file, this text.

## Tested

No game test has run yet. These are asked for and wait in the queue: `test_tale_verdance`, `test_texts_name_no_key`, `test_chapters`, `test_banter`, `test_story_reasons`, `test_story_arc`, `test_late_eggs`, `test_curiosities`, `test_wren`, `test_visions`, `test_find_everything`, `test_ledger_gone`, `test_planet_words`, `test_l10n`, `test_hub_plan`, `test_bughunt_codex_text`, `test_parcel_anvil_ice`, `test_parcel_rime_moss`, `test_parcel_tidewell_lens`, `test_world_parcels`, `test_homeward`. The review asked for `test_wren_is_he`, `test_route_goals` and `test_story_lines_are_heard` as well.

Scripts (not the game) read the data after the merge: none of the 16,633 texts in `data/` names a key by its letter, and every text in the words file is in the game, has six languages and keeps its `{name}`, `{interact}` and `%d`. The Japanese and Chinese lines use no character that the game's own translations do not have yet.

## UNTESTED

- The drawn game: the parcel card with the five key sentences, how the cards look in the bubbles, how often they come in a real hour of play, and the two chapter lines on screen.
- The translations were written and checked for marks and known characters by a script, not read by a native speaker. `tools/words/check.py` was not run.
- A whole new game from the start, and an old save opened by hand.

## Seen on the way, not changed (other people's files)

- Notes for writers that still call WREN "she": the first lines of `data/signal_tower.json` and `data/research.json` (line 7). No player sees them.
- `story/eggs.gd`: a curiosity found by walking up to it never gets WREN's line, so the lines for the mural, the cairn, the bonsai, the hopscotch, the welcome banner and the tin are never heard.
- A search found no code that says these pools in `data/wren_lines.json`: `night`, `low_core`, `core_25`, `core_50`, `core_75`, `frontier_*`, `cradle_pad`, `cradle_complete`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

# QA log (second Claude owns this file)

## Summary, 22 December 2026 (cloud run, no graphics card)

- **Open blockers:** none found so far.
- **Fixed on `team/qa`, waiting for the lead to merge:** QA-001 and QA-002.
- **Unit tests:** 3,748 passed, 0 failed, 2 retired, 346 files, on `c57056c3`.
- **Cannot be judged here:** frame rate, feel, how anything looks in motion, how sounds wear over ten minutes. They need the Mac.

**Next step:** merge `team/lead` once the shorter west bank lands, then replay from a new save and look at minutes 41 to 54 (bridge, east bank, the walk to Garden Row).

## Bugs

| ID | Severity | Steps | Expected | Actual | Evidence | Status |
|---|---|---|---|---|---|---|
| QA-001 | Blocker, late in Planet 1, only with a very large crew | Fill Verdance to 98 robots (the Bot Fabricator does it alone), then land at a base that is still asleep and reach the step "Build a robot at the Bot Bay" | The base gets its first robot and can be woken | The Bay says "No room for more robots." A base needs one local robot before it wakes, the Crew page can only send robots to a base that is awake, and robots cannot be removed, so the base stays asleep for good | `test_bot_fabricator.gd` `test_full_planet_still_lets_a_new_base_hire_its_first_robot` fails before the fix, passes after. Found by reading the code, then reproduced in the test, not in a played save | Fixed on `team/qa` |
| QA-002 | Major | Play with a full disk, or with the save file held by another program | The player hears about it | Every save fails without a word. The last good save stays, everything after it is lost on quit | `test_save_damage.gd` `test_a_failed_save_tells_the_player_and_keeps_the_last_one` | Fixed on `team/qa`: a warning at once, then every five minutes, in all languages |
| QA-003 | Major (pacing) | New game, follow the goals | Something new to do or buy every few minutes | "Clean the west bank" needs 100 blocks before the bridge can be repaired. The scripted player got the card at minute 17.6 and had 57 of 100 at minute 46, with 5,900 cubes and 1,180 Parts and nothing asking for them. `tools/verdance_pace.py` assumes 16 blocks, so its "no wait over six minutes" was not about the real game | autoplay, 8x, seed 4471, `c57056c3`, one run, stopped at minute 46 | Lead is fixing: 100 to 50 blocks, more early Parts |
| QA-004 | Minor | Pause, Quit to title while saving fails | A warning before the game leaves | `ui/pause_menu.gd` `_quit_to_title` ignores a failed save and leaves. The QA-002 warning goes away with the scene | Read in the code, UNTESTED in play | Open, for the lead |

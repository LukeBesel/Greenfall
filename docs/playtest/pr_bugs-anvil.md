Requested by Lucas. Bug hunt by reading: everything in `planet/planets/anvil/`. Needs a review. Eight repairs, one commit each, each with its test. **The tests have not run yet** (asked for, no result), so every find below is from reading the code.

## What was wrong, and what is changed

Engine Nine (`engine_nine.gd`)

1. **The engine ran on after the rocket took him out of the cab.** Sent off from the map while driving, with no mark on the rails (looking for the stray wagon, the book, after the chapter), nobody told the engine: its sounds went on at every other base and the save had him still in the seat. It knows now that somebody was on duty.
2. **The water crane ran on.** With the key still down he drove off or climbed down: the water poured beside the rails, the spout hung over them. It stops and swings back.
3. **The camera went wrong on foot.** The view swinging from the cab over the yard went on after he had climbed down. It ends with the seat.
4. **A garden stood bare after a load.** Backing gently into a garden after the last delivery coupled the wagon again, and no key lets go of it then. Nothing couples after the deliveries; a save that has the wagon on the train gets it back in its garden.

The home light (`home_light.gd`)

5. **Pulled back to a machine he had left.** The crane sets down the last metre and the ladle runs out by themselves; had he stepped off and walked away, he was put beside the machine 1.6 s later. Now only if he still sits there.
6. **Pulled to the yard after a load.** The rocket took him from a machine, but the save said he sat there: after a load, coming within 900 m of the yard put him in it. The seat tells the yard that he left; an old save counts only within 60 m of the yard.
7. **One ring brighter than the others.** The last film skipped while a ring warmed up: that ring went on to full until the next load.

Both (`foundry_trail.gd`, new `stage_free`)

8. **The last films ran out unseen.** The pause menu or the map opened in the half second to second before the film: it played behind that screen and the step was done. It waits for a free picture now. If he flew off instead, the book and the switch wait for him.

No new words, no change to prices, route or pace, nothing outside `planet/planets/anvil/` and the two test files.

## Tests

New, in `tests/test_anvil_engine_nine.gd`: `test_the_rocket_takes_him_off_a_running_engine`, `test_the_water_crane_stops_when_he_leaves_it`, `test_his_own_view_stays_when_he_climbs_down`, `test_a_delivered_wagon_stays_in_its_garden`, `test_the_evening_waits_for_a_free_picture`.

New, in `tests/test_anvil_home_light.gd`: `test_a_machine_that_ends_by_itself_leaves_him_where_he_is`, `test_the_rocket_takes_him_off_a_machine_for_good`, `test_a_load_puts_him_beside_his_machine_only_if_he_is_there`, `test_a_skipped_film_leaves_the_five_rings_alike`, `test_the_last_film_waits_for_a_free_picture`.

Asked for: these two files with and without the repairs, and `test_anvil_machine_seat`, `test_anvil_cast_machines`, `test_anvil_rail_line`, `test_anvil_story`. No result yet.

## Seen, not repaired

- `engine_nine.gd` `_places()`: for the stages fetch, bay, quarry and deliver the engine never comes round by itself when it was left kilometres away. He has to walk back to it.
- `home_light.gd` `_find_ground()`: if no level place exists round The Pour, the heavy search runs again every 0.4 s and the last chapter cannot begin. Not seen on a real map.
- `anvil_outskirts.gd` `entry_rect()`: turned pieces are measured the wrong way round (the comment says it makes no difference, for pieces that stand cornerwise to each other it does), so two may stand closer than 3 m. A repair would move what stands on everybody's land.

## UNTESTED

The drawn game, sound, a controller, the whole chapters played through, every language. The model files (`anvil_hubs.gd`, `anvil_kit.gd`, `anvil_props.gd`, the `cast_*_props`, `rail_*_props`, `foundry_job_props*`) were only searched for timers, saves, sounds and signals (there are none), not read line by line.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

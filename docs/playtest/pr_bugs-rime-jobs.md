Requested by Lucas

NOT READY: tests asked for, no result yet. Needs a review.

# Rime's own jobs: a black screen at the Borehole, and two smaller bugs

Found by reading every file in `planet/planets/rime/jobs/` and the shared code it calls.

## What was wrong and what changed

1. **Black screen after the map at the Borehole.** While Lumi works the lamp in the shaft, the planet map can be opened (it does not stop the game). The job then let go of the lamp, as it should, but the map remembered the shaft's camera. When the map closed it gave the screen back to that camera, whose picture was already put away: nothing but black, until Lumi flew to another base or the game was loaded again. Taking the lever again did not help. A film that starts over the shaft did the same. Now the job looks once more after it has let go, and gives the screen back to Lumi's own camera (`planet/planets/rime/jobs/shaft.gd`, `_give_view_back`).
2. **The shaft stayed cold after its last mark.** With all five marks read the lamp stays below and the view rides up while the warmth comes. Opening the map (or a film) during that ride ended it before the warmth was there: the hole stayed dark until Lumi left the base and came back. Now it is warm at once (`planet/planets/rime/jobs/shaft.gd`, `_let_go`).
3. **Laps with the snowcat combed the same snow over and over.** At Snowcat Depot a strip of combed snow ended where it met an older strip, but not where it met itself. Driving round the track again without a stop laid it over itself: the save grew with every lap, and after about 700 m without a stop the strips combed before vanished to make room. Now a strip also ends where it comes to its own beginning (`planet/planets/rime/jobs/snowcat_track.gd`, `_on_combed`).

No text and no price changed, and nothing in the save has a new form. Old saves load as before.

## How it was tested

Asked for, no result yet:

- on this branch: `test_rime_job_shaft`, `test_rime_job_snowcat`, `test_rime_jobs`
- with `--base` (without the repairs), where the three new tests must fail: `test_rime_job_shaft`, `test_rime_job_snowcat`

The new tests: `test_the_map_over_the_shaft_gives_the_screen_back_to_lumi`, `test_a_last_ride_cut_short_still_warms_the_hole`, `test_laps_without_a_stop_do_not_pile_up`.

## UNTESTED

- The drawn game: nobody has opened the map over the shaft on a screen yet, or looked at the place where a strip of combed snow meets its own beginning.
- A film that starts over the shaft (same cause, same repair, by reading only).

## Seen, not changed

- `planet/planets/rime/jobs/fishing.gd:603`: leaving in the two seconds after the last pull would write the wrong hole into the save. No way to leave that fast was found: the rocket is too far from the ice.
- `planet/planets/rime/jobs/shaft.gd`: Juno's view of the robots, opened over the shaft, keeps the shaft's picture until it is closed.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

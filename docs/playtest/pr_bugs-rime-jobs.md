Requested by Lucas

NOT READY: tests asked for, no result yet. Needs a review.

# Rime's own jobs: two bugs at the Borehole's shaft

Found by reading every file in `planet/planets/rime/jobs/` and the shared code it calls.

## What was wrong and what changed

1. **Black screen after the map at the Borehole.** While Lumi works the lamp in the shaft, the planet map can be opened (it does not stop the game). The job then let go of the lamp, as it should, but the map remembered the shaft's camera. When the map closed it gave the screen back to that camera, whose picture was already put away: nothing but black, until Lumi flew to another base or the game was loaded again. Taking the lever again did not help. A film that starts over the shaft did the same. Now the job looks once more after it has let go, and gives the screen back to Lumi's own camera (`planet/planets/rime/jobs/shaft.gd`, `_give_view_back`).
2. **The shaft stayed cold after its last mark.** With all five marks read the lamp stays below and the view rides up while the warmth comes. Opening the map (or a film) during that ride ended it before the warmth was there: the hole stayed dark until Lumi left the base and came back. Now it is warm at once (`planet/planets/rime/jobs/shaft.gd`, `_let_go`).

No text, no price and nothing in the save changed.

## How it was tested

Asked for, no result yet: `test_rime_job_shaft` on this branch, and the same with `--base`, where the two new tests must fail:

- `test_the_map_over_the_shaft_gives_the_screen_back_to_lumi`
- `test_a_last_ride_cut_short_still_warms_the_hole`

## UNTESTED

- The drawn game: nobody has opened the map over the shaft on a screen yet.
- A film that starts over the shaft (same cause, same repair, by reading only).

🤖 Generated with [Claude Code](https://claude.com/claude-code)

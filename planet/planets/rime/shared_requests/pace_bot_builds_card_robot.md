# The autoplay bot builds the robot the card names (tools/autoplay.gd)

**What:** `AutoplayBot._next_robot()` puts the card's own robot first when the current step is
`type: robot` with a named `key` (not `any`) and the crew has fewer than `target` of it.

**Why:** the bot's shopping order only knows scoopie, haulbug, skimmer, seedling, drip and multibot.
On a planet whose card asks for its own robot (Rime: `rime_plow`, `rime_plow2`, the Frost Plow) the bot
never builds it, so the card stands on that step for the rest of the run and no later base is flown
to. Seen on Rime: the card reached "Build a Frost Plow" at 17.0 game minutes and was still there at
48.8, with the price on the card paid the whole time. With the patch the step takes 3.1 minutes.

**Repro without the patch:**
`godot --headless --path . -- --fresh --planet-start=rime --orbit-planet=rime --orbit-arrive --rocket-tier=3 --no-intro --autoplay --time-scale=8 --keep-report --game-minutes=50 --save-dir=x_1 --quit-after=6000`
and read the `[card]` lines: nothing after `rime_plow`.

Not committed on team/rime-pace (shared file). Apply with `git apply planet/planets/rime/shared_requests/pace_bot_builds_card_robot.patch`.

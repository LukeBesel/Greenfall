# Rime story: small changes wanted in shared files

Rime's card, chapters, base lines and WREN lines live in `data/planets/rime/` and the game reads them
there. PR 206 (team/planet-guide) covers what this note used to ask for the card itself: saves follow
step ids (no reset flag needed), a named robot step without a Bot Bay turns into "Build the Bot Bay"
for every planet, and the generated base steps take their line from `story.json` `"steps"` (Rime's
block is written: `hub_wake_2` to `hub_wake_7`, `rocket_tier_2`, `rocket_tier_3`). Until PR 206 is
merged that block is read by nobody and `tests/test_away_objectives.gd`
`test_a_save_from_before_the_tower_step_lands_on_the_right_step` fails for Rime (11 of 12 pass).

Still wanted:

1. A WREN line contradicts Rime's story: "The miners melted this moon's lakes for coolant and shipped
   the water off-world." (data/wren_lines.json, heard about 0.7 min after landing). The story says they
   sold the heat and the lakes froze.
2. The Rime command view says "VERDANCE · GOAL 15% CLEAN".

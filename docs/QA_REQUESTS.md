# QA requests (lead writes, second Claude reads)

"Main branch" means `lead`. Log results in docs/QA_LOG.md, pacing in docs/PACING.md.

**Balance and economy data QA owns:** data/upgrades.json, parts.json, camp.json (costs only), workbench.json (costs only), research.json, robots.json (costs and rates), fabricator.json, hex_levels.json, goals.json (targets), lumi_level.json, currencies.json, bellford.json (costs), and each world's prices in data/frontiers.json. Everything else in data/ belongs to the lead.

**Much already exists, so do not rebuild it:** about 670 files in tests/ (GUT), tools/run_tests.sh, tools/autoplay*.gd, tools/walk_*.gd, tools/check_exit.sh. Start from docs/PACING.md, docs/BALANCE.md and docs/archive/QA_STATUS.md.

1. Run the smoke test and the existing test suite on this Mac and record the real pass and fail counts.
2. Play the first 15 minutes from a new save and write the honest review.
3. Planting (Seedling) and watering (Drip) robots now exist, unlocked by the studies seedling_blueprint and drip_blueprint. Multibots do all four jobs. Check them in real play: are they worth their price, do they ever stop working, does the land visibly change?
4. When does the first helper bot arrive for a person? The latest scripted run said minute 8, the second robot minute 13. Play it and write the real minute.
5. Requests now have a cap (data/events.json). Try to break it: sell a huge load, then claim.
6. Play with a controller only, from the title to the second base. Note every place you need a mouse.
7. Listen: do any of the new cleaning sounds get tiring after ten minutes?
8. New pacing from 22 Dec: 50 west bank blocks (was 100), more early Parts, Haul Bug card at 5 hexes. Play from a new save with your own style and compare with docs/PACING.md. Minute 41 to 54 (bridge, east bank, walk) has nothing to buy: does it feel empty?
9. tools/walk_opening.gd is flaky: it gives up on the first hex at about 94% when it cannot get a clear line to the last pieces, and once the outlined hex changed after Continue while saving up for Juno (hex 99759 to 25024). Find out whether a real player can see either, and make the walk itself steady.
10. Judge loading only on the second start of a copy from GitHub: the first start prepares all files once.
11. **Replay minutes 43 to 58** on `721606e7a` or later: a find of 400 cubes and 30 Parts comes at 25 of the 50 west bank blocks, the Depot costs 6,000 cubes instead of 7,500, and Juno offers it as soon as the Depot, the wake and the bench are covered. Is it offered and bought now, and how long is the gap?
12. **Base 3 took no payment twice.** In a scripted run at minutes 71.4 and 72.6 the ruined outpost paid "0 of 450 cubes / 0 of 26 parts", then accepted the payment at about 75. Can a player hit that, or is it the script?
13. After the ending the money grows from 2 to 42 million cubes in 64 idle minutes. Lucas wants the robots to go on cleaning by themselves: slow the money, not the cleaning.
14. From base 6 to the ending are 23 minutes of percent goals with no new place or machine. Suggest one beat for the middle of it that uses what exists.
15. **Time the first hour again** on `f346e5058` or later: boost, the called sled, simple keys and robot levels are in. Compare with docs/PACING.md.
16. A crew with a Seedling or Drip earned 60% more on landing than the map said; it now earns what the map says (PR 214). Is money still enough at bases 3 to 6?

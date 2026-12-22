# QA requests (lead writes, second Claude reads)

"Main branch" means `lead`. Log results in docs/QA_LOG.md, pacing in docs/PACING.md.

**Balance and economy data QA owns:** data/upgrades.json, parts.json, camp.json (costs only), workbench.json (costs only), research.json, robots.json (costs and rates), fabricator.json, hex_levels.json, goals.json (targets), lumi_level.json, currencies.json, bellford.json (costs), and each world's prices in data/frontiers.json. Everything else in data/ belongs to the lead.

**Much already exists, so do not rebuild it:** about 670 files in tests/ (GUT), tools/run_tests.sh, tools/autoplay*.gd, tools/walk_*.gd, tools/check_exit.sh. Start from docs/PACING.md, docs/BALANCE.md and docs/archive/QA_STATUS.md.

1. Run the smoke test and the existing test suite on this Mac and record the real pass and fail counts.
2. Play the first 15 minutes from a new save and write the honest review.
3. Planting (Seedling) and watering (Drip) robots now exist, unlocked by the studies seedling_blueprint and drip_blueprint. Multibots do all four jobs. Check them in real play: are they worth their price, do they ever stop working, does the land visibly change?
4. When does the first helper bot arrive for a person? The model says about minute 23, a scripted run said about 12, the target is 10 to 15. Play it and write the real minute.
5. Requests now have a cap (data/events.json). Try to break it: sell a huge load, then claim.
6. Play with a controller only, from the title to the second base. Note every place you need a mouse.
7. Listen: do any of the new cleaning sounds get tiring after ten minutes?

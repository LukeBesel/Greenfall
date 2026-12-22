# QA requests (lead writes, second Claude reads)

"Main branch" means `lead`. Log results in docs/QA_LOG.md, pacing in docs/PACING.md.

**Balance and economy data QA owns:** data/upgrades.json, parts.json, camp.json (costs only), workbench.json (costs only), research.json, robots.json (costs and rates), fabricator.json, hex_levels.json, goals.json (targets), lumi_level.json, currencies.json, bellford.json (costs), and each world's prices in data/frontiers.json. Everything else in data/ belongs to the lead.

**Much already exists, so do not rebuild it:** about 670 files in tests/ (GUT), tools/run_tests.sh, tools/autoplay*.gd, tools/walk_*.gd, tools/check_exit.sh. Start from docs/PACING.md, docs/BALANCE.md and docs/archive/QA_STATUS.md.

1. Run the smoke test and the existing test suite on this Mac and record the real pass and fail counts.
2. Play the first 15 minutes from a new save and write the honest review.
3. Nothing is planted by the player at the moment and grass returns by itself. The new brief makes cleaning, planting and watering separate bot jobs. Until the lead builds that, measure cleaning only and mark the rest UNTESTED.
4. Earlier data puts the first helper bot at about 25 minutes, against the new 10 to 15 minute target. Confirm it and propose a fix.

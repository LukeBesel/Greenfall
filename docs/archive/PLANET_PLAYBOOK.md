# PLANET PLAYBOOK

Follow [planet progression](../LUCAS_PLAN.md#planet-progression). For each world record area, playable hexes, typical crew throughput and time between meaningful upgrades. Measure active time to the next world separately. Check 15% in 3½–5 hours for Verdance and tune the later planets against their own mechanics. Compare an arrival with earned mastery to an untutored crew. Keep funds local and Parts shared. Test departure, return with later tools and the separate 100% finish.

1. Duplicate a planet definition into a new content directory with a stable ID. Keep identifiers independent of translated labels.
2. Specify biomes, zone adjacency, drop weights, station access, narrative thresholds, light palette and music. Verify every prerequisite has a reachable source before its first sink.
3. Record asset origin and license before import. Check dimensions in metres, normals, collision and LOD from the fixed game camera.
4. Test an empty profile, partially restored profile, depleted scrap reserves, closed-game return with no earnings and the five-world homecoming. Compare untouched and restored screenshots with identical camera settings on desktop and Mobile.
5. Keep existing planet IDs and test a migration before releasing changes to serialized fields.

## Implementation notes from the five-world build
- Start from docs/NEW_PLANET.md and data/planets.json. PlanetCfg.value supplies arrival_yaw_deg (default zero). Choose the angle from the actual bench and bin anchors. Confirm a fresh profile faces both, a loaded heading survives and scripted routes still work.
- Keep every existing site index and order stable. Provide hubs[] for every campaign site through globe.hub_count minus one. Missing optional entries can strand region crews even if the main chain works. Check PlanetCfg.problems and test_hub_plan.
- Check data/homeward.json tech sources and caps for cycles. Sum data/story_arc.json contributions, then test with one unfinished planet and with empty balances. Use the planet's own coordinate frame for all interactables. A global offset near the origin is inside the globe.
- Snapshotting crew.hub_log across a visit loses the nearby crew's sales when its report resets. Count hub_bale_cashed events by hub cell instead.
- Avoid capturing a field in a callback it owns. Create every packed array for resumable vegetation before the first frame budget yield. Always inspect script errors alongside a walk's final status.
- Keep real screenshots outside the Godot import pipeline with .gdignore. Compare the same camera and quality first. A timed capture can show the loader on a cold cache.

## Station, crew and flight checks

1. Keep the site index, order, piece ID and visible name separate. A landmark mission should read its own saved visit or wake. Test walking to an optional town first. Retain the aggregate-counter fallback for older profiles.
2. For planets with an existing crew, define a local route and test the inherited rocket tier. The localization extractor reads top-level data files. Check the catalogs after editing story text.
3. Put the rocket pad beyond cables and overhead dressing. Measure terrain and structures on both legs. Wait for the built pad and collider pass before computing the approach. Check a rapid turn while the canopy opens, a skip, reduced motion and an immediate second departure.
4. Test cleaner-only, hauler-first and mixed crews with a shared hauler for land and water. Save assigned roles and the rates needed by the telescope. Track the fully cleaned land IDs after travel without re-awarding cleanup. Build packed arrays in local variables and return them in the result after mutation.
5. Check quitting before the destination has its first save, then during a return with pending earnings. Profile and world saves do not necessarily occur together. Compare the landing claim against the checkpoint in that world.

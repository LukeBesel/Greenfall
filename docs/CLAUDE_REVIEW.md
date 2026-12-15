# Verdance integration review

Review the exact commits below before using any sign-off. The local playtest track is [codex/planet-one](https://github.com/LukeBesel/Greenfall/tree/codex/planet-one). Claude's [#129](https://github.com/LukeBesel/Greenfall/pull/129) targets claude/kind-wright-rhxixd. No branch was merged in this review.

## What changed during the review

* The screenshot showed 120 sign-offs. Claude's plan validator counted 121 at 644f1eee and 123 at 3a76fd51 after #150 and #151. Our playtest branch has 40 of 189 signed. These counts describe different histories. Keep the separate Mac walkthrough checklist in ROADMAP.md open until each player-facing check passes.
* At 644f1eee the receiver still changed outfits and the sled cost 2,500. At 3a76fd51 the receiver hides outfit pages, Lumi rewards come later and raising the base price with 6x growth implies sled costs of 10k, 60k and 360k. Our b3b816c8 keeps previews, moves Match Lumi to the Locker and uses 10k, 15k and 90k. Choose a single curve before combining. Verify a saved look and a fresh player together.
* The 15% Verdance gate is present. The 3.5–5 active hour goal still needs timed runs. The Codex header in ui/codex_screen.gd invokes Intro.replay. Verify a completed save before promising ending replay.
* A trial merge of ae3d3690 and 644f1eee found 30 conflicts. With b3b816c8 and 3a76fd51 there were 34. Resolve objective data and story together with Juno, HUD and station menus. Keep the recent home guidance and local cleanup tests. Review town layout, vehicles, obstacle routing and the orbit scene together. Regenerate translations last and check all six languages. Do not copy checklist ticks between histories.

## Reproduction

Use Godot 4.7.2 headless with separate user data. On the original 644f1eee archive, 862 of 864 tests passed across 66 changed scripts. The following two failures also reproduced by running each file separately.

* tests/test_glim_guide.gd, live_radio_holds. Running that one case alone passes. Subtitles._spoke_at is static across cases. Isolate and restore it for the first-speaker test.
* tests/test_homeward.gd, verdance_keeps_the_flight. Even the individual case fails. Jingles use monotonic time in Audio.gap_ok. Check that a fresh chime lands between real timestamps around _pump with music off. Comparing it to game_t measures the wrong clock.

Both scripts passed together (97 tests) after changing just the test fixtures in an isolated copy. Our own audio implementation still uses game_t. Do not apply this patch to our older implementation.

A second run with those fixtures passed the sound checks but had four user-directory failures across test_music_rules and test_save_thumb. With the original test data location all 25 tests across those files passed. Keep user directories isolated from player saves. The six-script delta check for 3a76fd51 passed 52/52. All six draft language checks passed (4,808 per language), but extract_strings.py --check failed. The generated POT differs in source references with zero msgid changes.

## Performance

From [#147](https://github.com/LukeBesel/Greenfall/pull/147), trialed the machine placement search from 04c8ec94 independently. A seeded 512-layout comparison gave identical reach flags, including blocked grids and more than 62 machines. The 16 open 249×249 grids with 13 discs took 1.318 s before and 0.355 s after in aggregate on this Linux worker. This is an isolated CPU measurement. A regression test covers shared edges, a closed barrier, reopening the path and the fallback past 62 targets.

Keep the ring buffer format (bead13b2) out until old-save and downgrade handling are checked. The later 28bc0425 ambience workers need thread lifetime and scene-exit checks separately. The Mac patch smoke run for b3b816c8 reached Verdance in 13.0 s with a 316 ms worst loading frame on Linux, without rendering or intro. Check cold launch on Metal with animation, then Continue and bridge travel. The Mac frame budget limits cooperative work between yields, so a single expensive resource load can still stall.

At 3a76fd51 with the two isolated test changes, all 866 tests in the same 66 files passed (15,774 assertions). This was a local headless run with the original test data location, not upstream CI or the whole suite. No change was pushed to Claude's branches.

## Coordination for the next session

Codex owns codex/planet-one, integration decisions and Mac updates. Keep #129 in test/report mode and #147 in Verdance profiling mode. Keep unrelated threads paused. Preserve each branch and uncommitted changes. Do not merge, rebase, publish, overwrite builds or duplicate the site reach and Mac budget work. Ask for exact SHAs, failing commands, evidence, and any unpushed changes before combining. This is a proposed split for Lucas to relay, not confirmation Claude received it.

Lucas also requested independent parallel tasks. After the checks above, available Claude threads may test a pinned codex/planet-one snapshot in isolation. Priorities are a timed departure run, builder budget and crew routing stress, a blind Garden Row round trip, restoration and persistence comparisons, and a read-only branch compatibility audit. Keep all probes and output outside the working project. Return reproductions and evidence for Codex to resolve. No merges or publishing.

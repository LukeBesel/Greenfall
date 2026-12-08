# Greenfall draft PR review · #52–#74

Static review of the open draft diffs and their recorded checks. “Reported” means reproduced or recorded by the branch author. “Risk” identifies a path that still needs a check on the integrated five-world build. Shared filenames indicate overlap. A stacked PR can legitimately carry the same change as its parent.

## #52 · Sky and light

- **Integration risk.** #52 carries local air and rain from #11 and edits `SkyDirector`. #56 edits the same class for film light, and #59 carries a second lighting ancestry. Keep the local air and rain setup single-instanced and restore the live planet's sky after a film skip or finish.
- **Visual check.** Your first departure can occur at 25% while full sky clarity is at 60%. Capture fresh, loaded 25%, and late-return saves on all five worlds. Check that Rime's sky and Anvil's smog still communicate cleanup by the travel gate and that night remains readable at the start. [Diff](https://github.com/LukeBesel/Greenfall/pull/52/files)

## #53 · Machine screens

- **Cross-UI risk.** `HoloFrame.glass()` now delegates to the painted plate and ignores parameters that previously controlled its edge and cut. Shared callers outside machine panels can change visually even where the PR has no equivalent preview.
- **Conflict.** `ui_theme.gd`, `list_detail.gd`, and card styles overlap #55 and the font/project edits overlap #65 and #56. Check CJK fallback, text scale, button focus, and tooltip anchoring on a real Bot Bay and Locker after the style union. [Diff](https://github.com/LukeBesel/Greenfall/pull/53/files)

## #54 · Sound polish

- **Reported verification gap.** The author measured the synthetic instruments and mix. Listening remains unverified. The WREN UI voice, rewards, and the robot-start mallet tail are worth checking in a busy crew scene for repeated pitched cues.
- **Conflict.** #65 also edits the Audio autoload, and #68 edits `data/sound.json` and the audio check tool. Keep the same mixer groups and ducking paths for new and old calls. Test a find, a menu confirmation, and several animals active under WREN. [Diff](https://github.com/LukeBesel/Greenfall/pull/54/files)

## #55 · HUD, controls, and accessibility

- **Conflict.** The HUD's `InputFeel` shapes the direct stick path using its own inner dead zone. #65's slider changes InputMap's dead zone. Raising the displayed slider can leave direct movement clipping unchanged unless the two paths are wired together.
- **Conflict.** Preserve four subtitle sizes, three backing options, and color modes across the alternate settings UI in #65. Check old settings, saved new settings, and maximum text and UI scale with a pad. Preserve the new glyph logic in the mission cards and #70 camera. [Diff](https://github.com/LukeBesel/Greenfall/pull/55/files)

## #56 · Opening film and loading

- **Story conflict.** The added `story/verdance_ending.gd` declares the Cradle home in a Verdance-specific ending. #57 gates the Homeward ending on all five worlds. Resolve the ending trigger and after-film toast together and try a Verdance-only clear before any other world is visited.
- **Integration risk.** #52 changes `SkyDirector` and #65 changes the loading screen. Check preload, first-frame exposure, input restoration, and motion/flash behavior from New Game, skip, and replay. [Diff](https://github.com/LukeBesel/Greenfall/pull/56/files)

## #57 · Five-world progression

- **Cache risk.** `RemoteProgress.snapshot()` reads a profile-specific path but stores its entry by slot and modified time. Two profiles with the same slot and file modification time can collide if the map reads before the arrival cache clear. Recheck profile switches, two writes in the same timestamp interval, and Steam restore.
- **Conflict.** #74 still pins a one-world ending and #60/#61 split the local failed flight from departing Verdance. Keep the 25% planetary gate separate from the first local launch. Check that a saved 100% remote estimate and the actual landed state agree before firing homecoming. [Diff](https://github.com/LukeBesel/Greenfall/pull/57/files)

## #58 · Water and shorelines

- **Conflict.** #59 also changes the near-water shader and ground shader. The new clarity easing and shoreline distance encoding need matching shader inputs for near, far, and shell water.
- **Classification risk.** Sea classification is a capped fill and the fauna and Bellford branches have independent coast and water work. Exercise Bellford's river and lake, the coast by Garden Row, and Tidewell before/after cleanup. Verify the same coast classification in driving, visuals, and animal placement at each supported globe resolution. [Diff](https://github.com/LukeBesel/Greenfall/pull/58/files)

## #59 · Verdance base looks

- **Conflict.** The 489-file draft includes older changes to `data/objectives.json`, `data/journey.json`, `data/planets.json`, and air and water files. Resolve these with #60, #52, and #58 before judging the base layer. A successful art tour does not exercise the current first route.
- **Collision risk.** `BaseCharacter` contributes both solid shapes and trash keep-outs before outskirts generation. Verify both Wend banks, all pad and machine approaches, and #67's note recovery at every base. Retake the graphics budget after #62 changes imports. [Diff](https://github.com/LukeBesel/Greenfall/pull/59/files)

## #60 · Bellford and the Wend

- **Reported blocker.** The author says robots and autoplay do not path over the repaired bridge. Lumi's `Patch._water_at` exception handles player crossing, while a crew routing through the same span still sees the river. Try a hauling route over the repaired deck and back with a loaded bale.
- **Save and route conflict.** The river is new-game-only and #61 proposes gating the short rocket on `bellford_banks_clean`. Old saves that never receive bridge state need a coherent route into the revised story. Check a clean pre-Bellford save, a newly repaired bridge, and a save made on either side. [Diff](https://github.com/LukeBesel/Greenfall/pull/60/files)

## #61 · Fitted rocket pieces and wreck

- **Reported integration gap.** `ShipModel.set_look()` and the part nodes render, but the draft changes no gameplay caller to persist pieces, set the wreck state, or resume from the crash. A successful lineup only verifies model combinations.
- **Conflict.** #59 and #74 also change `automation/ship_model.gd`. Test the fitted pieces alongside their livery and plume changes. Pair with #60 for the first local launch and #57 for the later departure gate. Save during the repair chain and verify each piece is still attached on Continue. [Diff](https://github.com/LukeBesel/Greenfall/pull/61/files)

## #62 · Texture imports and runtime speed

- **Platform risk.** Most of the 401-file pass changes texture import flags. The reported memory and load wins are from software GL. Reimport from a clean cache and render the compressed normal maps and low-mip cutouts on the Mac renderer and Windows/Linux targets before relying on those numbers.
- **Conflict.** #59 adds or replaces art and import files. The census should include those assets and the five-world content, and should distinguish a renderer regression from a stale cached import. [Diff](https://github.com/LukeBesel/Greenfall/pull/62/files)

## #63 · WREN lines at bases

- **Ordering bug.** `_on_hex()` only records a clean event for the cached `_hub`, and `_process()` resets `_cleaned` when the one-to-two-second poll notices a new hub. A clean between arrival and that poll can be dropped. Exercise a first clean immediately after a hop, a crew finishing it during arrival, and a save before the scheduled line.
- **Conflict.** #60 changes the arrival route and shares `orbit_sites.gd`. #64 documents the opening chatter that already competes for speaking time. Route the two sets through the same speaking budget. The localization draft supplies the 29 missing keys. [Diff](https://github.com/LukeBesel/Greenfall/pull/63/files)

## #64 · Opening clarity

- **Reported bugs.** Around the signal tower, a hex instruction can precede Glim's greeting, and several cues compete in roughly 40 seconds. Near the first base wake in the earlier route, the objective briefly says to go home. The draft's text edits leave both ordering problems open.
- **Conflict.** #43 still carries the old Garden Row walk, and #60/#61 implement a different sequence. Re-read the chipout and WREN order on the new route. Confirm that the older timed 3x event and its copy are gone from the combined branch. The localization draft supplies the 10 missing keys. [Diff](https://github.com/LukeBesel/Greenfall/pull/64/files)

## #65 · Menus, settings, and saves

- **Conflict.** #55 uses more expressive subtitle and color-vision settings. A manual union needs to preserve the old Boolean values on load, retain new explicit presets, and route all styles through both the title and pause screens.
- **Save risk.** The thumbnail code and save timing touch paths also modified by #74. Test that failed saves leave the previous slot and preview together, that archive/restore keeps the right picture, and that Play/Continue returns focus after a failure. [Diff](https://github.com/LukeBesel/Greenfall/pull/65/files)

## #66 · Robot faces and specialist robots

- **Reported integration gap.** `KeeperPost.place()` provides a stationary model. Posting a Keeper at a base is progression work. Check the actual leave/return lifecycle before counting Keeper visuals as evidence of remote production.
- **Conflict.** #73 carries the earlier planet robot layer and #70 changes `RobotVisual`. Keep #66's later faces and express/idle hooks when resolving them. Test the same type switching from near animation to far proxy and back while working, including the Dredger over water and the Scrap Cutter at rest. [Diff](https://github.com/LukeBesel/Greenfall/pull/66/files)

## #67 · Settler notes by base

- **Completeness risk.** `_place_hub_shards()` warns and skips a shard when the preferred index is beyond the available land array. An otherwise eligible earlier cell can be left unused. The achievement still expects all 18 notes. Test small or shoreline regions, changed hub footprints, and reopening a pre-update save with a partially read collection.
- **Conflict.** #59 and #60 change Verdance terrain and base layouts. Stable hub IDs protect the association, while the selected cell and real walk-up reach still need checking. The localization draft supplies the 32 missing keys. [Diff](https://github.com/LukeBesel/Greenfall/pull/67/files)

## #68 · Wildlife return

- **Scale risk.** `FaunaSea` uses a threshold in cells, and neighboring code in #58 classifies near/far water separately. Both hold similar assumptions to the old route. Check that lakes and coasts stay classified the same at supported survey frequencies, and that a clean shore still draws the right animals if the river changes the connected water body.
- **Conflict.** The audio tests and `data/sound.json` overlap #54. Listen in a quiet shoreline area for stacking calls and exercise the cleaned-shore threshold over a late normal-input return. [Diff](https://github.com/LukeBesel/Greenfall/pull/68/files)

## #69 · Ochre bases

- **Reported verification gap.** The smoke walk covers arrival and a hop, then wake and load. The later route and Sand Sifter assignment remain untested across all eight bases, especially the narrower Mirror Field and Truck Stop OH-7 approaches.
- **Conflict.** The shared prefab, look, and landmark files also change in #71/#72/#73. Keep the eight Ochre entries, the feature passed by `opts`, and the corrected smoke handling for `rocket_tier_2`. Extract the new names, hints, and reasons for translation. [Diff](https://github.com/LukeBesel/Greenfall/pull/69/files)

## #70 · Lumi movement and follow camera

- **Conflict.** The follow-camera patch includes #39 and #28 ancestry. It overlaps the input shaping of #55 and the inversion and stick settings of #65. Try mouse, pad, and trackpad after opening and closing a panel, with automatic follow and reduced motion varied independently.
- **Readability risk.** The scoop pose depends on a real pickup, but the delayed fidgets and the camera's follow/zoom add movement between inputs. Check that a sleeping Lumi wakes on held and tapped actions and that the follow camera doesn't hide Lumi behind a street post from #59. [Diff](https://github.com/LukeBesel/Greenfall/pull/70/files)

## #71 · Shared later-planet site and junk layer

- **Async placement risk.** `FarYard.prefab_layout()` yields for a reachability audit. It returns an empty layout if the node leaves. Exercise a fast hop, save/resume during arrival, and rebuild at a far base. The yard must retry at the new site and the marker must wait for a real interactable.
- **Conflict.** #69, #72, and #73 each carry shared builder work. Preserve per-site `opts`, the existing four-argument builders, and prefab landmark metadata. Include a bad-ID diagnosis and play a far-yard bin/bench/Locker/Bot Bay loop on all four later worlds. [Diff](https://github.com/LukeBesel/Greenfall/pull/71/files)

## #72 · Anvil bases

- **Reported blocker.** The author reports that Haul Bugs find no routes on Anvil. A direct walk to Coilworks and wake/save smoke pass can still leave an automated base unable to earn Ingots. Observe a bale carried from the yard edge to its destination at both Cinder Gate and a far base.
- **World risk.** Barge Cut's canal needs the world water callback, and site indices are survey order. Verify traversal and landing clearances as the main path goes outward. Resolve `data/planets.json` by planet with #69 and #73. [Diff](https://github.com/LukeBesel/Greenfall/pull/72/files)

## #73 · Tidewell bases and chain

- **Reported smoke failures.** Prefab landmarks are missing at wake targets and a fresh direct start sees Mk II already open. Test the authored landmark/anchor functions with #71, distinguish a travel arrival from a developer start, and exercise a real next-base unlock. Sail or route a crew between machines on an outer island with the same tests.
- **Chain and overlap risk.** `PlanetSteps.own_chain()` falls back if its JSON is missing. Verify `data/chains/tidewell.json` in each packaged export and that a loaded save finds the same step IDs. This draft includes older robot and look commits. Preserve #66's work and #57's rate and currency rules. [Diff](https://github.com/LukeBesel/Greenfall/pull/73/files)

## #74 · Integrated playtest fixes

- **Reported blocker to retain.** The branch fixed disappearing Far Yard Bot Bays by keeping `orbit.bot_bays` on autosave. Carry the small save fix and regression check onto the current five-world stack. Verify with existing Bot Bays on both Verdance and a prefab planet and with the save/preview code in #65.
- **Integration conflict.** The 407-file diff deliberately contains the previous one-world stack and its ending assertions, Garden Row journey order, and earlier catalog union. The GUT pass applies to that stack. Isolate still-relevant fixes by commit and rerun the current save migration, Bellford opening, crash, later launches, input, and end-to-end five-world checks. [Diff](https://github.com/LukeBesel/Greenfall/pull/74/files)

# Which signals outlive a visit?

A town could finish building twice from the streamer's point of view. Three other hosts could still hear events during the frame in which a hop replaced them. No repeated payment or permanent growth in listeners across profile loads was established.

## What happens twice

Line references point to `14b4dc060`, before the repairs. In `planet/sites/site_manager.gd:128–141,170–183` a streamed build connected the same close function to both `rebuilt` and `tree_exiting`. Each connection fired once. Completing town A closed its budget, but leaving A later cleared the manager's busy flag again, even if town B was being built. The budget identity check already protected the global budget. The local flag controlled whether another town could start (`491–498`).

The first event now disconnects the other. The manager clears only the matching build and delivers completion only for the current prefab. The separate listener at `218–228` that lets Lumi out after **each** level change stays.

A covered landing calls `switch_to` in `planet/sites/hub_hop.gd:469–486`. In `planet/orbit/hub_frame.gd:125–129,170–193` the frame removes the old hosts, queues them for deletion and creates their replacements immediately. Removal runs `_exit_tree`. Automatic signal cleanup at deletion comes later. A signal between the two can reach both hosts. The spread path at `136–165` also removes the old hosts but waits before adding the next ones.

| Host built by `scenes/slice_orbit.gd` | Earlier listeners and effect | Change |
| --- | --- | --- |
| Easter eggs, lines 1018–1026 | `story/eggs.gd:73–75,156–158,558–572,784–799`. The two placement paths are alternatives. After a move the old host still scanned its props on a clean hex, potentially using a detached prop's position and sending a discovery toast. A scoop also walked the old list, though it already skipped detached props. | Both paths use one named pair of listeners. Removal disconnects both. Late placement cannot reconnect a detached host. |
| Crew finds, lines 1041–1049 | `story/crew_finds.gd:52–58,98,205–217`. A robot finishing a cell woke both hosts. If the old cooldown had expired, a matching cell entered the old list. Switching crews without freeing the first could also leave both sources feeding a live list. | Leaving or changing crews releases the waiting robot while the old crew is still known and disconnects its cell signal. |
| Animals, lines 994–1000 | `fauna/fauna.gd:216–220,641–655,3514–3537`. Level and clean events rescheduled both plans. A capture could search both sets of animals. A retained town could call the departed host on a repair. | Exit disconnects both field signals, the original photo source and the bound town. A live host still advances its plan to 0.4 seconds for field changes and 0.2 for a nearby repair. |

## Screen and load checks

The source scan covered 1,408 production GDScript files under art, audio, autoload, automation, core, fauna, planet, plants, player, robots, scenes, steam, story, systems and ui. It found 1,003 explicit `connect(` sites in 296 files, including 463 in 89 UI files. I followed repeatable entry points to the signal owner, checked what survives a close, load or reparent, and looked for the second observable action. A connection count alone does not establish duplicate delivery. The scan excludes test fixtures, add-ons, tooling and scene-file wiring.

| Path inspected | Why it can stay |
| --- | --- |
| `ui/profile_picker.gd:286–295`, `ui/settings_panel.gd:1045–1056,1289–1299` | The picker wires a fresh child. Licenses has one open instance. Quality changes restart one timer whose timeout is wired when created. |
| `ui/codex_screen.gd:325–328`, `ui/goals_panel.gd:150–162`, `systems/camp/bot_bay.gd:236–247` | The codex coalesces a pending frame callback. Goals binds only while missing its source. Bot Bay connects when making its screen. |
| `ui/readable_ui.gd:27–45`, `ui/ui_sounds.gd:26–48,64–68`, `ui/mouse_close.gd:29–49` | Metadata protects reused controls. The sound installer disconnects on exit. The inline mouse button checks the settings connection on entry and releases it on exit. |
| `autoload/Settings.gd:1407–1466` | Text bindings use weak control references. The next bind prunes dead controls, and the callbacks also release themselves when they find the control gone. |
| `planet/sites/wake/wake_moment.gd:360–366`, `story/story_scene.gd:105–114`, `story/cine.gd:56–59,289–290` | A wake stamps its owner on the prefab. Story frames check the callable and disconnect on exit. The film releases its frame relay. |
| `systems/homeward_director.gd:946–977` | Finish and timeout can both arrive, but the first clears the matching planet key before starting the look back. |

## Checks to run in Godot

- `tests/test_site_build_signals.gd` counts the actual close and delivery hooks. Three visits, each with a rebuild, a level change and exit, should close **three** times instead of six. The other cases cover early removal followed by a late rebuild, replacement, immediate completion and loader ownership.
- `tests/test_hub_frame_signals.gd` switches through three visits and then sleeps the frame. It sends an event after each switch and after closing, all before deletion. With no exit cleanup the listener counts for a shared source would be 1, 2, 3, 3. The expected counts are **1, 1, 1, 0**. This compressed sequence exposes the overlap without depending on a player's input timing. The test uses the registered EventBus callables for its own hosts only to avoid spending a story beat or playing a sound. It emits the crew, photo and town signals directly. A separate case switches between two surviving crews and back.
- A separate event-order model checked 4,480 synthetic three-build schedules, varying exit versus completion first and loader takeover. It counted 26,880 close calls under the old two-listener rule and 13,440 under the paired rule, exactly one per build. Some schedules deliberately send a late completion after removal.

These are source and model checks. Godot and GUT were unavailable for this pass.

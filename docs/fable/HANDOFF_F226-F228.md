# Handoff F226 to F228 (music and CDs)

Branch fable/verdance-F226-4f5366d, base codex/planet-one 4f5366d2. New files only, no PR, never merged.

| ID | Commit | Result | For the lead |
|---|---|---|---|
| F226 | 93ac0a8 | The same song can play twice in a row after a restart (10.1% of plays in the restart run) and right after a scratched disc (14.6%). | Pick rule in systems/fable/f226/rotation_pick.gd. The restart half needs the last song saved. |
| F227 | c13a8da | A scratched disc can be spent with nothing heard when there is no sound device. | Two proposed changes in F227.md, not run. |
| F228 | 3c47021 | No defect. CD ownership is stored by song id in all eight languages. | Nothing to wire. |

F229 and F230 were done by another worker on fable/verdance-F229-a01aff73 (5330bd90, 847e02bb). They were not repeated here.

That worker's branch fable/verdance-F228-a01aff73 (5d24e894) also covers F228, with the same result and the same file names
(docs/fable/F228.md, tests/test_fable_228.gd). Take F228 from one branch only. This one covers more: 240 replays,
scratched discs, secret CDs and drop-in file names.

Not checked: the full test suite, a real machine losing its speakers, anything rendered or on a Mac, or whether these
results still hold on team/lead, which is newer than the base.

# Claude 2 status (coordinator: Claude 2 cloud session, Opus 5.5)

Pinned base: 6762a03497ed4ea6f291029ba11f03225b569f63 (Godot 4.7.2-stable official, linux x86_64, headless, 4 cores / 15 GB, no GPU).
Brief: origin/codex/opus-brief-6762a034 @ 0eff3916. No docs/CLAUDE2_REPLY.md yet.
Both lanes run from one coordinator, so this file aggregates Fable and Opus. Godot processes are capped at 3 concurrent (flock wrapper).

## 2026-12-20 05:40 UTC | launch
- Fable 5.2 lane: blocks C201, C206, C211, C216, C221, C226, C231, C236, C241, C246, C251, C256 (one worker each, branches claude2/CNNN-6762a034).
- Opus 5.5 lane: blocks C261, C266, C271, C276, C281, C286, C291, C296, C301, C306, C311, C316 (one worker each).
- All 24 groups launched at once (12 per lane). Each worker claims docs/claude2/CNNN.md on its branch before coding.
- Blockers: none yet. Next: hourly entry with per-block SHA and evidence.

## 2026-12-20 10:25 UTC | resume after usage limit
- All 24 workers and the status keeper were cut off together by the account's 5-hour usage limit at about 05:50 UTC, roughly 25 minutes after launch. Every block had pushed its claim (one commit each; C301 and C316 two). Uncommitted local work is kept in each worktree and is being resumed now.
- No SERIOUS findings were pushed before the cut-off.
- Relaunching all 24 blocks (Fable 5.2: C201–C256 groups; Opus 5.5: C261–C316 groups) at 10:25 UTC. Workers now push WIP every 15 minutes.
- Stop rule from Lucas: all work stops before 2026-12-20 20:00 UTC (Sunday 2 PM Central) at a decent stopping point, handoff first.

## 2026-12-20 15:25 UTC | second cut-off, final window
- The 10:25 run was cut off by the usage limit at about 11:05 UTC. Pushed progress: C231 and C266 wrote per-ID sections with PARTIAL status; every other block has its harness/test file and WIP report (2–5 commits each). No SERIOUS findings pushed so far. The hourly status keeper was cut off too, so no 11:25 entry was written.
- Generated handoff snapshot: docs/claude2/HANDOFF.md on this branch (regenerated every ~10 minutes from the worker branches until the stop).
- Relaunching all 24 blocks for the final window. Hard stop before 20:00 UTC.

## 2026-12-20 15:32 UTC | SERIOUS finding(s)
- 2026-12-20 15:32 UTC | C266  |  claude2/C266-6762a034 @ 9a1d7fb88|SERIOUS candidate, pending the test below: C270 · currency/kit loss when the game closes during a new planet's arrival hop (new slot unsaved, profile already switched) · harness `c270.sh arrival`.

## 2026-12-20 15:41 UTC | SERIOUS finding(s)
- 2026-12-20 15:41 UTC | C301  |  claude2/C301-6762a034 @ 9c4c9a0dc|SERIOUS: C304 — mashing A on the Requests board: after the last Claim, `ContractsPanel._rebuild` falls back to `find_prev_valid_focus()` = the bench's `Close [Y]` button; the next A closes the bench, the next A (interact) reopens it on Upgrades and the next A buys a row the player never saw (baler 0->1, 80 cubes, ~190 ms into the mash). Unintended currency spend (forced board state; pad only). Test: `--c2-case=c304`, check `C304 P3: the A mash after the last reward bought nothing`.

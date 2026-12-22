# Independent tasks for another checkout
> **Fable 5 only** — Use [the 100-task engineering queue](FABLE_QUEUE.md). Older queues and schedules below are historical. Do not restart them.

**December 12 update for helpers** — Pick Verdance work only, including from the older queues below. Keep later planets in the backlog. Use a fresh profile for the opening or an earned save for a specific town. Record a short reproduction and what the player actually sees.

1. Compare the optional early Haul Bug with waiting for ten cleared hexes. Does the player notice who sells the bales and how to hire the driver? Check a reload while the offer is available.
2. Cross the Wend both ways on foot after paying for the bridge. Check both ramp approaches in sun and shade, stop at the west console, then save and return.
3. At Stack Works, compare the suggestions to the actual Models tab and the Mk V bill. Try leaving a request in progress and completing one without claiming the reward.
4. Revisit a cleared street after a distant crew finishes the last hex. Check a storefront, the verge, returned wildlife, a readable path to the bench and restored ground after Continue.

## Standing queue through Sunday, December 13 at 2 PM Central

[GitHub #98](https://github.com/LukeBesel/Greenfall/issues/98) holds 53 initial independent jobs and a rolling site checklist following [#97](https://github.com/LukeBesel/Greenfall/issues/97). Use its latest comments for claims, branches and results. The [Verdance extension](https://github.com/LukeBesel/Greenfall/issues/98#issuecomment-7655911853) adds twelve jobs. An hourly check at 55 past the hour is scheduled to keep at least twelve unclaimed jobs available, including five feasible without a renderer. Check the latest replies for actual claims and results. Use the separate integration snapshot in that issue and identify the commit tested. Review before merging. The full local plan is [here](../LUCAS_PLAN.md).

Work on an isolated branch. The integration baseline is int/merge-all at 6742f510. For current behavior apply the codex/planet-one branch first. Read AGENTS.md and docs/TASKS.md. Include commit, hardware and reproducible evidence. Keep the three reports separate.

## 1. Playtest the first hour
Use a new isolated profile, normal speed and real controls. At each checkpoint in docs/PACING.md record elapsed time, balances, the action you expected, the action required and any unclear wait over two minutes. Try a mid-step reload and leave robots at the first base. Note when you understand why reaching the next base matters. Report unvisited stages explicitly. Deliver docs/qa/first-hour.md with three screenshots and five ranked fixes. No game edits.

## 2. Compare the yard on real hardware
Capture the spawning camera, a half-cleared street and a restored waterfront under Low and High. Include display size, GPU, preset and F9 report. Compare the shadow edge, wet surface response, silhouette and task contrast to docs/reference. Repeat late with a full crew. Deliver docs/qa/yard-gpu.md and uniquely named images. No shader edits in this pass.

## 3. Check regional progress across saves
In an isolated profile visit Garden Row, then Gantry Works and return. Reopen the game on each side of a flight. Check the first crew, local cash, remaining junk, active objective, last camera heading and map. Use tools/walk_planets.gd as a second automated check. Deliver docs/qa/region-save.md with exact steps, logs, expected values and observed values. No changes to the shared save format.

## Active implementation handoff

[GitHub issue 97](https://github.com/LukeBesel/Greenfall/issues/97) covers the crane lifting a hull plate at Gantry Works and the first pump cycle at Garden Row. The helper starts on the public integration snapshot c11b84d9 and works on a separate art branch. The local campaign work starts at 6742f510. Bring across the site animation commits separately and check both live repairs on the campaign branch. The river fix in c11b84d9 is integrated in 2772f736. New v4 maps retain the port basin and previous maps rebuild their saved bank.

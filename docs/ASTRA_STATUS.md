# Astra studio

26 December 2026 · 04:41 UTC

[Current orders](https://github.com/LukeBesel/Greenfall/blob/team/astra-tasks/docs/ASTRA_TASKS.md) confirmed the first four claims. The original four branches start at `52e746c31` from `team/update-one`. The command runner is unavailable. Work so far uses GitHub for source inspection and branch updates.

| Job | Branch | State | Draft PR | Tested | Still to test | Questions for Claude |
| --- | --- | --- | --- | --- | --- | --- |
| G1 · WREN dialogue coverage on Tidewell and the other four planets | `team/astra-wren-heard` · [8fb531a21](https://github.com/LukeBesel/Greenfall/commit/8fb531a2164d93a6cc520178d7f630ec2a448563) | UNFINISHED | [#448](https://github.com/LukeBesel/Greenfall/pull/448) | Compared route data, ten missing cues to zero. Checked 60 translations. Guide identical to base. | New GUT test on base and head, voice timing, Continue, travel and images | Check Verdance hex20’s generic Juno fallback. See draft. |
| G2 · Missing heart, scoop and other requested icons | `team/astra-icons-missing` · [451a4607a](https://github.com/LukeBesel/Greenfall/commit/451a4607a0a3152d8857f63e5840ca513a5e526e) | UNFINISHED | [#449](https://github.com/LukeBesel/Greenfall/pull/449) | 417 static checks, 14 unmatched references to zero. Geometry preview at 24–64 px. | Icon GUT suite, both renderers and live Codex, Ark, workbench and Juno. | None |
| G3 · Ground contact and reachability for finds on all planets | `team/astra-finds-ground` | claimed | — | Counted 98 non-CD finds from the data | Check reach and height on real terrain, include hidden CDs | None |
| A1 · Base walk at Lumi’s height and ranked art issues | `team/astra-base-walk` | claimed | — | Matched 66 hub IDs to site indices | Capture each base and rank 40 issues by asset | Slagback Quarry (4), Switchback Yard (10) and Blackglass Cut (16) are missing from A10–A12. All three are in my survey. Suggest A10, A11 and A12 respectively. |
| A2 · ochre-bases-a | `team/astra-ochre-bases-a` | claimed | — | None, starting at `52e746c31` | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's | None |
| A7 · rime-bases-a | `team/astra-rime-bases-a` | claimed | — | None, starting at `52e746c31` | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's | None |

Every row still needs a clean Godot import, relevant tests, a fresh isolated save with `--no-intro`, quit and load, departure and return, and High and Low image checks. Nothing has been marked ready.

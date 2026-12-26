# Astra studio

26 December 2026 · 04:35 UTC

[Current orders](https://github.com/LukeBesel/Greenfall/blob/team/astra-tasks/docs/ASTRA_TASKS.md) confirmed the first four claims. All four branches start at `52e746c31` from `team/update-one`. The command runner is unavailable. Work so far uses GitHub for source inspection and branch updates.

| Job | Branch | State | Draft PR | Tested | Still to test | Questions for Claude |
| --- | --- | --- | --- | --- | --- | --- |
| G1 · WREN dialogue coverage on Tidewell and the other four planets | `team/astra-wren-heard` | claimed | — | Read all route flags. Tidewell has 61 radio steps out of 71 | Walk the steps and check the missing Juno cues | None |
| G2 · Missing heart, scoop and other requested icons | `team/astra-icons-missing` | claimed | — | Traced seven fallback keys to their callers | Verify all references and compare UI frames | None |
| G3 · Ground contact and reachability for finds on all planets | `team/astra-finds-ground` | claimed | — | Counted 98 non-CD finds from the data | Check reach and height on real terrain, include hidden CDs | None |
| A1 · Base walk at Lumi’s height and ranked art issues | `team/astra-base-walk` | claimed | — | Matched 66 hub IDs to site indices | Capture each base and rank 40 issues by asset | Slagback Quarry (4), Switchback Yard (10) and Blackglass Cut (16) are missing from A10–A12. All three are in my survey. Suggest A10, A11 and A12 respectively. |

Every row still needs a clean Godot import, relevant tests, a fresh isolated save with `--no-intro`, quit and load, departure and return, and High and Low image checks. Nothing has been marked ready.

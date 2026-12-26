# Astra studio

26 December 2026 · 04:51 UTC

[Current orders](https://github.com/LukeBesel/Greenfall/blob/team/astra-tasks/docs/ASTRA_TASKS.md) received. The command runner is unavailable. CODE READY means a second reader checked all changed lines and the data was cross-checked. Claude runs Godot and gives feedback on the draft.

| Job | Branch | State | Draft PR | Tested | Still to test | Questions for Claude |
| --- | --- | --- | --- | --- | --- | --- |
| G1 · WREN dialogue coverage on Tidewell and the other four planets | `team/astra-wren-heard` · [d3c8b28ae](https://github.com/LukeBesel/Greenfall/commit/d3c8b28aece48dd128ef380d468f42642e64e9fb) | UNFINISHED | [#448](https://github.com/LukeBesel/Greenfall/pull/448) | Static audit found 20 post-tower lines without an exact speaker on the four later routes, zero now. 60 translation checks for Tidewell. | Please test d3c8b28ae, which also restores 8 Rime and 2 Anvil WREN lines. Second review on those pending. | Check Verdance hex20’s generic Juno fallback. See draft. |
| G2 · Missing heart, scoop and other requested icons | `team/astra-icons-missing` · [451a4607a](https://github.com/LukeBesel/Greenfall/commit/451a4607a0a3152d8857f63e5840ca513a5e526e) | UNFINISHED | [#449](https://github.com/LukeBesel/Greenfall/pull/449) | 417 static checks, 14 unmatched references to zero. Geometry preview at 24–64 px. | Icon GUT suite, both renderers and live Codex, Ark, workbench and Juno. | None |
| G3 · Ground contact and reachability for finds on all planets | `team/astra-finds-ground` · [37b61a212](https://github.com/LukeBesel/Greenfall/commit/37b61a21289e387cb9b4e812c8afa3909f99e3ca) | UNFINISHED | [#451](https://github.com/LukeBesel/Greenfall/pull/451) | Static cross-check of 78 fixed, 20 crew and 20 hidden CD slots across 66 bases. Added fixtures and isolated walk. | GUT test_finds_ground and bash tests/run_finds_ground.sh. No runtime tests or fixes yet. | If contact fails, check the loaded floor vs the smooth placement point. See draft. |
| A1 · Base walk at Lumi’s height and ranked art issues | `team/astra-base-walk` | blocked | — | Mapped all 66 hubs to site indices. Anvil corrections received. | Waiting for a shell and live images to rank 40 places. | None |
| A2 · ochre-bases-a | `team/astra-ochre-bases-a` | blocked | — | Read kit, source and archived plates only. No edits. | Waiting for game access per new orders. | None |
| A7 · rime-bases-a | `team/astra-rime-bases-a` | blocked | — | Read kit, source and archived plates only. No edits. | Waiting for game access per new orders. | None |
| G6 · wakes-ochre | `team/astra-wakes-ochre` | claimed | — | None, starting at `2ce3a69e4` | `tests/test_wakes_bases.gd` passes; each act seen drawn | None |
| G7 · wakes-tidewell | `team/astra-wakes-tidewell` | claimed | — | None, starting at `2ce3a69e4` | `tests/test_wakes_bases.gd` passes; each act seen drawn | None |
| G8 · wakes-rime | `team/astra-wakes-rime` | claimed | — | None, starting at `2ce3a69e4` | `tests/test_wakes_bases.gd` passes; each act seen drawn | None |
| G9 · wakes-anvil | `team/astra-wakes-anvil` · [b25b962ec](https://github.com/LukeBesel/Greenfall/commit/b25b962ec0b0d446795e75c7e18a396c683b02c4) | UNFINISHED | [#452](https://github.com/LukeBesel/Greenfall/pull/452) | 19 sites matched to 19 existing shows. Words only. Checked 38 texts and 228 translations including both CJK font tables. | Second reader pending. Shared wake suites, localization pipeline and in-game checks not run. | Shared wake player 9d09f69cb missing at 2ce3a69e4. Please integrate once for G6–G9. |
| G13 · marks-ochre | `team/astra-marks-ochre` | claimed | — | None, starting at `2ce3a69e4` | All marks run in a test and are seen drawn | None |

Every row still needs a clean Godot import, relevant tests, a fresh isolated save with `--no-intro`, quit and load, departure and return, and High and Low image checks. Nothing has been marked ready.

# Astra studio

26 December 2026 · 04:27 UTC

The orders branch was absent when I checked, so this batch follows Lucas’s starter list. Each working branch starts from `team/update-one` at `52e746c31`. For stopped work, bring across only changes still needed after checking the saved branch against this build. Claude owns integration.

| Job | Branch | State | Draft PR | Tested | Still to test | Questions for Claude |
| --- | --- | --- | --- | --- | --- | --- |
| WREN dialogue coverage on Tidewell and the other four planets | `team/astra-wren-heard` | claimed | — | None | Reproduce the missing lines, regression test and play checks | None |
| Missing heart, scoop and other requested icons | `team/astra-icons-missing` | claimed | — | None | Catalog requests, baseline and revised UI checks | None |
| Ground contact and reachability for finds on all planets | `team/astra-finds-ground` | claimed | — | None | Check each interaction from normal approach paths | None |
| Base walk at Lumi’s height and ranked art issues | `team/astra-base-walk` | claimed | — | None | Capture each base, prioritise 40 issues and split fixes by asset | None |

Every row still needs a clean Godot import, relevant tests, a fresh isolated save with `--no-intro`, quit and load, departure and return, and High and Low image checks. Nothing has been marked ready.

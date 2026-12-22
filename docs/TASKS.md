# Lead board (22 Dec 2026)

**NEEDS FROM LUCAS:** which ChatGPT Lumi and Juno: A, the ones in the game now, or B, Codex's new models (docs/bakeoff/IN_GAME_VS_CODEX.png). A stays until they answer.

**In progress:** launch audit from a new save.

**Exact next step:** audit the game from a new save with screenshots, rank the gaps here, then split them into jobs that touch different files and run them with subagents (Lucas, 22 Dec: more subagents, launch ready very soon).

**Known failing unit tests** (6 of 3,659 on 22 Dec, all there before the team started): test_deferred_calls (ui/lumi_builder.gd:331), test_goal_audit (cat trail stats have no source), test_one_planet (auto_baler names Ochre), test_planets_gate (one Rime line untranslated), test_worker_detail (two).

**Queue**
1. DONE: the face-off. Lucas rejected Claude's Lumi and Juno on 22 Dec and wants ChatGPT's designs. Do not use docs/bakeoff/claude/ in the game. DONE: docs and entry points cleaned up; old plans are in docs/archive/.
2. Full audit from a new save with screenshots. Rank the gaps here by how much a player would notice.
3. Trash piles (brief C2): one excellent pile first, before and after from the play camera, then six types in three sizes.
4. Review the Opus fix patch (branch opus/X015-6762a034, all_ready v2, about 143 fixes, two reported to break things) and the 17 check fixes on claude/kind-wright-rhxixd. Merge what passes the tests.
5. Planting and watering as bot jobs beside cleaning.

**Base:** `lead` starts at 6762a0349 (codex/night-skies-659d3015, 16 Dec), which contains all of codex/planet-one. Tag: `before-big-push`. Not contained: game/chatgpt-fold (310 commits) and its open pull requests.

Open items from before 22 Dec: docs/archive/TASKS_2026-12-16.md (feeds the audit).

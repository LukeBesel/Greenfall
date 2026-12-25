Requested by Lucas

**Not ready yet: the tests are waiting in the queue.** Reviewed by a second helper.

# Documents that match the game

Only documents. No code, no data, nothing a player sees. Job F3 of the lead's list.

**What was wrong**

- docs/BALANCE.md (1,018 lines) and docs/PACING.md (1,250 lines) were mostly history: seeds, planting, the flat world, digging, prices from November.
  Old numbers stood where people look for today's (speed of the whole planet 2.0 instead of 3.2, the drive 500K instead of 1,200,000).
- docs/ADJUSTING.md had no way in for someone new, and named rows and rules that are gone.
- Small things: files, flags and keys that don't exist any more, the same walk described twice, the map closing with M, a branch that is not the newest.

**What is new**

- docs/ADJUSTING.md begins with "Three small changes to start with": a price, a robot and a goal, step by step, with the tests to run. Three rows are new: Lumi's tools,
  the better robot models, the Bot Fabricator.
- docs/BALANCE.md is one page: the two currencies, every formula of today, how to measure and tune a planet, the Lumi Level, crews on other planets.
- docs/PACING.md holds the runs from 22 December on, with a table on top that says where the rest is and what to run after a change.
- The older parts are whole in docs/archive/PACING_2026-12-13.md and docs/archive/BALANCE_2026-11.md. All links into them lead there now.
- docs/README.md lists twelve documents that were missing.
- ARCHITECTURE, BUILDS, TOOLS, PLAYTEST, STORY_VERDANCE, UI_STYLE, GAME_DESIGN (a note on what is different today), planets/OCHRE: put right against code and data.

**Look at these first**

- docs/archive/ is touched: two new files, the list in README.md, and link targets in ROADMAP.md, TASKS_2026-12-16.md and VISUAL_AUDIT.md. No word of them changed.
- docs/LUCAS_PLAN.md: only the targets of links. Lucas's words are as they were.
- AGENTS.md gives docs/PACING.md to QA. It was named in this job, so it was changed here.
- docs/FINISHED.md is left alone: the newest one is on `team/lead`.

**How tested**

- Links: a script followed every link and heading link in docs/. Before, 8 led nowhere; now none.
- Second look: a helper used only the new section of ADJUSTING.md to change two prices, a robot and two goals on paper, then checked it and BALANCE.md against data
  and code. The prices went well. For the Parts Finder and for goals on other planets it found gaps, and in BALANCE.md and PACING.md seven wrong facts, for example that robots' bales are
  priced like Lumi's, and that the Mk VI opens at 15% of Tidewell (it is 25% and a story step). Each was looked up in the code again and repaired.
- Tests: waiting in the queue (test_tunes and test_area_sounds read documents; the others are the ones the guide names).

**UNTESTED**

- The three changes were tried on paper only, not in a running game or with their tests: the queue tests several branches together, and a changed price would have spoiled the others' results.
- Measured times in PACING.md were not measured again. The commands in TOOLS.md were compared with the code, not run.
- Documents not named above were only checked for links.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Requested by Lucas

# Tidewell: goals of its own after the story

Not READY yet: work is going on, and no test has run.

**What is new for a player**
- The five cleaning goals after the story ("Clean 30% of Tidewell" and so on) now show their own line on the card. The card writes a goal's pay over its `desc` and shows only its `why` (`Objectives.current()`), so these lines were never seen.

**Files**
- `data/planets/tidewell/route.json`: only the goals.
- `tests/test_tidewell_goals.gd`: new. `tests/test_tidewell_story.gd`: a goal's line is its `why`.

**How it was tested**
- Not run yet.

needs a review

🤖 Generated with [Claude Code](https://claude.com/claude-code)

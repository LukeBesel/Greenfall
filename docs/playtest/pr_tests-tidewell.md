Requested by Lucas

# Tests for what Tidewell's lost ferry and big wind are built of

Not READY yet: the tests are written and asked for, none of them has run.

**What is new.** No test named most of the files `planet/planets/tidewell/lost_*.gd` and `wind_*.gd`. New tests build
each piece directly, without a planet, and ask: does it stand where it should (on the ground, on the sand, or on the
water where it floats), are all its numbers finite, has every surface a material, does it stay under a sensible number
of triangles, and is it really gone once it is freed. The pictures (water glass, spyglass, chart) are opened, played
through, left early and torn away, and must give back the HUD, the controls and the pause each time.

**Files.** Only new ones: `tests/support/pieces.gd` (the shared questions), `tests/test_tidewell_lost_pieces.gd`
(lost_wreck, lost_dive, lost_scope, lost_chart, lost_chart_card, lost_sounds, lost_props). The big wind follows.

**Tested.** Not run yet.

**UNTESTED.** Everything: how it looks, the sound, the drawn game, other languages. Needs a review.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

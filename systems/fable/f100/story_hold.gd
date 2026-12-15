extends RefCounted
## [F100] PR 143 (game/story-port) on the current branch: WREN's held story beats.
##
## PR 143 holds a planet's story lines while WREN is silent there (systems/story_arc.gd speak():
## the lines go into GameState.flags["wren_held"]) and says them when the signal tower goes up
## (story/wren.gd on_signal_raised). On codex/planet-one the first change still fits as a patch and
## the second does not (on_signal_raised has another shape here). Carried over as it fits, the
## lines are held and never said.
##
## hold() is PR 143's added block, word for word, as a function. release() is the candidate that
## fits this branch's on_signal_raised. Neither is wired into the game.

const HELD_KEY := "wren_held"


## PR 143, systems/story_arc.gd speak(), the block added at its top. Returns true when it held
## the lines (the PR's function returns lines.size() there and says nothing).
static func hold(wr: Wren, lines: Array[String]) -> bool:
	if wr != null and not wr.awake():
		var held: Array = GameState.flags.get(HELD_KEY, [])
		for l: String in lines:
			if not (l in held):
				held.append(l)
		GameState.flags[HELD_KEY] = held
		return true
	return false


## CANDIDATE for story/wren.gd on_signal_raised on this branch (see docs/fable/F100.md): after the
## wake line, on the first tier only, say what was held and clear it. Call after on_signal_raised.
static func release(wr: Wren, tier_: int) -> int:
	if tier_ > 1:
		return 0
	var held: Array = GameState.flags.get(HELD_KEY, [])
	for l: Variant in held:
		wr.speak(str(l), wr.stage(), true)
	GameState.flags.erase(HELD_KEY)
	return held.size()

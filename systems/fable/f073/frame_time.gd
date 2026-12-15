extends RefCounted
## F073: one place to make a frame time safe before the crew uses it.
##
## The crew's clock is the frame time the engine hands to SphereCrew._process. That is a
## real time span, so it is never negative in normal running, but it has no upper bound:
## a stall (a dragged window, a debugger pause, a machine waking from sleep) arrives as
## one long frame. GameState's play clock is already bounded (the engine runs a fixed
## number of physics steps per frame); the crew is not.
##
## safe() turns anything that is not a real, positive time span into 0. A long positive
## frame passes through by default: the crew code already bounds it (each robot can at
## most finish the cell it is on, and nothing is paid in that frame), and capping it
## would throw away real elapsed work (tests/test_fable_073.gd measures both). `cap_s`
## is there for a caller that wants a hard ceiling anyway.
##
## Not wired: SphereCrew.tick is group 3's file. Proposed diff in docs/fable/F073.md.

static func safe(delta: float, cap_s: float = INF) -> float:
	if is_nan(delta) or delta <= 0.0:
		return 0.0
	return minf(delta, cap_s)

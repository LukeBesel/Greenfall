extends RefCounted
## [F094] Far robots stepped in turns instead of all in one frame.
##
## SphereCrew.tick steps every far robot in the same frame, once every far_every seconds (0.25).
## With many far robots that frame carries the whole far crew's cost. Here the far robots are
## split into `groups` by their index; the groups take turns, far_every / groups apart. Each
## robot is still stepped once every far_every seconds and is handed all the time since its own
## last step, so nothing is lost or counted twice; only which frame pays changes.
##
##     var turns := FarTurns.new(4, crew.far_every)
##     var due: int = turns.advance(delta)     # -1: no far step this frame, else the group
##     if due >= 0 and index % 4 == due: step the robot with turns.dt
##
## Bounds: one frame steps at most ceil(far / groups) far robots; a robot waits at most
## far_every plus one frame between steps (as now).

var groups: int = 1
var every: float = 0.25
var dt: float = 0.0          # time owed to the group that is due (valid after advance() >= 0)

var _acc: float = 0.0
var _owed: PackedFloat64Array = []
var _next: int = 0


func _init(p_groups: int = 1, p_every: float = 0.25) -> void:
	groups = maxi(1, p_groups)
	every = p_every
	_owed.resize(groups)
	_owed.fill(0.0)


func advance(delta: float) -> int:
	for k: int in groups:
		_owed[k] += delta
	_acc += delta
	if _acc < every / groups:
		return -1
	_acc = 0.0
	var due: int = _next
	_next = (_next + 1) % groups
	dt = _owed[due]
	_owed[due] = 0.0
	return due

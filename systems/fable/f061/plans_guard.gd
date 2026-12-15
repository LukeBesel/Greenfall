extends RefCounted
## [F061] PENDING INTEGRATION (story/objectives.gd is not this group's file).
##
## flags.shuttle_plans opens the rocket spot on Garden Row's pad (FarYard.rocket_wanted). Today it
## is set when the step "Build the rocket" starts, after the Windpump gave the lift coil. A save
## from the main line's goal order (Objectives.ORDER_V4) that stood on "Build the shuttle" carries
## the flag already, and its migration (_drop_planting_steps) puts it on "Walk to Garden Row"
## without taking the flag back, so the rocket can be built on arrival, before the coil.
## _journey_steps does take it back, but only for saves of the order just before the walk.
##
## apply() is that same rule for every load: while the save is before "Build the rocket" and no
## rocket stands, the plans are not out yet. The step sets the flag again when it starts.

## Call after the step migrations of Objectives._ready. Returns whether it took the flag back.
static func apply(ob: Objectives) -> bool:
	var at := -1
	for i: int in ob.chain.size():
		var d: Dictionary = ob.chain[i]
		if d.get("id") == "shuttle" and d.has("far_pad"):
			at = i
	# The flag first: Hub.rocket_built() makes flags.yard_global on a save that has none.
	if not GameState.flags.has("shuttle_plans") or at < 0 or ob.step >= at or Hub.rocket_built():
		return false
	GameState.flags.erase("shuttle_plans")
	return true

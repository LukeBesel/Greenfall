extends RefCounted
## Verdance's own scenes, plugged into the shared game (core/planet_hooks.gd): the film at 100%,
## Bellford's river at dusk with every window lit (story/finish/verdance_finish.gd), and at the home
## base the old town clock, for after the ending (story/town_clock.gd).
## No `outskirts` here on purpose: that hook would stand in for Verdance's own land.


static func finish(world: Node, ctx: Dictionary) -> Node:
	return VerdanceFinish.hook(world, ctx)


static func hub(frame: Node3D, ctx: Dictionary) -> Node:
	if int(ctx["hub"]) != 0:
		return null
	var clock := TownClock.new()
	clock.world = ctx["world"]
	frame.add_child(clock)
	clock.setup()
	return clock

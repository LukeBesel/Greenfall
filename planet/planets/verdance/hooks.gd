extends RefCounted
## Verdance's own scene, plugged into the shared game (core/planet_hooks.gd): the film at 100%,
## Bellford's river at dusk with every window lit (story/finish/verdance_finish.gd).
## No `outskirts` here on purpose: that hook would stand in for Verdance's own land.


static func finish(world: Node, ctx: Dictionary) -> Node:
	return VerdanceFinish.hook(world, ctx)

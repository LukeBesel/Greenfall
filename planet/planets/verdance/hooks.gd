extends RefCounted
## Verdance's own scenes, plugged into the shared game (core/planet_hooks.gd): the film at 100%,
## Bellford's river at dusk with every window lit (story/finish/verdance_finish.gd), and at the home
## base the old town clock, for after the ending (story/town_clock.gd).
## The other bases can have a small repair of their own after their wake.
## No `outskirts` here on purpose: that hook would stand in for Verdance's own land.

const FAVOURS := "res://planet/planets/verdance/favours/favours.gd"


static func finish(world: Node, ctx: Dictionary) -> Node:
	return VerdanceFinish.hook(world, ctx)


static func hub(frame: Node3D, ctx: Dictionary) -> Node:
	if ctx.get("planet", "verdance") != "verdance" or not is_instance_valid(ctx.get("world")):
		return null
	if int(ctx["hub"]) != 0:
		# The repairs ship independently of the home clock. The host checks
		# the actual yard on each visit, including a wake while Lumi is there.
		if not frame is HubFrame or (frame as HubFrame).hub != int(ctx["hub"]):
			return null
		if not ResourceLoader.exists(FAVOURS):
			return null
		var repairs := load(FAVOURS) as GDScript
		return repairs.call("hook", frame, ctx) as Node
	var clock := TownClock.new()
	clock.world = ctx["world"]
	frame.add_child(clock)
	clock.setup()
	return clock

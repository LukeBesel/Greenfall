extends RefCounted
## Anvil's own scenes, plugged into the shared game (core/planet_hooks.gd).
## Each hook lives with its scene: the land between the bases in anvil_outskirts.gd, the late
## bases' own jobs in foundry_jobs.gd, the small
## surprises in fun/anvil_fun.gd, the moment at 100% in finish_scene.gd.


static func outskirts(host: Node3D, ctx: Dictionary) -> Node3D:
	host.add_child((load("res://planet/planets/anvil/foundry_jobs.gd") as GDScript).new())
	AnvilFun.attach(host)
	if DevHooks.has("fun-play"):  # dev: walks Anvil's small surprises (fun/fun_play.gd)
		host.add_child((load("res://planet/planets/anvil/fun/fun_play.gd") as GDScript).new())
	if DevHooks.has("tw-jobs"):  # dev: walks the bases' own jobs (tools/tw_jobs_preview.gd)
		host.add_child((load("res://tools/tw_jobs_preview.gd") as GDScript).new())
	return AnvilOutskirts.hook(host, ctx)


static func finish(world: Node, ctx: Dictionary) -> Node:
	return AnvilFinish.hook(world, ctx)
